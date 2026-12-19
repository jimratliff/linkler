import AppKit
import SwiftUI
import UniformTypeIdentifiers

@main
struct Linkler: App {
    @NSApplicationDelegateAdaptor(StatusMenu.self) private var statusMenu

    var body: some Scene {
        Settings { EmptyView() }
            .commands {
                CommandGroup(replacing: .appInfo) {
                    Button("About Linkler", action: statusMenu.library.showAbout)
                }
                CommandGroup(replacing: .appSettings) {
                    Button("Settings…", action: statusMenu.showSettings)
                        .keyboardShortcut(",")
                }
                CommandGroup(after: .newItem) {
                    Button("Subscribe…") {
                        statusMenu.showManager()
                        statusMenu.library.subscribe()
                    }
                    Button("Import Bookmarks…") {
                        statusMenu.showManager()
                        statusMenu.library.importBookmarks()
                    }
                    Button("Export Bookmarks…", action: statusMenu.library.exportBookmarks)
                    Button("Open Configuration Folder", action: statusMenu.library.openConfigurationFolder)
                    Button("Refresh", action: statusMenu.refresh)
                        .keyboardShortcut("r")
                }
                CommandGroup(after: .windowArrangement) {
                    Button("Manage Bookmarks…", action: statusMenu.showManager)
                }
                CommandGroup(replacing: .help) {
                    Button("Linkler Help", action: statusMenu.library.showHelp)
                }
            }
    }
}

@MainActor @Observable
final class Library {
    static let defaultBrowsers = [
        "com.google.chrome", "net.imput.helium", "com.apple.safari", "net.waterfox.waterfox"
    ]

    var subscriptions: Subscriptions
    var subscriptionWarning: String?
    var actionError: String?
    var fileNotice: (title: String, message: String)?
    var browserIDs: [String] = []
    var addingRoot = false
    @ObservationIgnored private var isCapturing = false
    @ObservationIgnored private let auxiliaryWindows = AuxiliaryWindows()

    var captureBrowser: NSRunningApplication? {
        guard let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier?.lowercased(),
              browserIDs.contains(where: { $0.lowercased() == id }),
              BrowserCapture.supports(id) else { return nil }
        return app
    }

    var files: [BookmarkFile] { subscriptions.files }

    init() {
        subscriptions = Subscriptions(
            directory: Subscriptions.configuredDirectory(UserDefaults.standard),
            createIfMissing: true,
            includeQuickLinks: true
        )
        applyPreferences(UserDefaults.standard)
        subscriptionWarning = subscriptions.warnings.isEmpty ? nil : subscriptions.warnings.joined(separator: "\n\n")
    }

    func refresh() {
        let defaults = UserDefaults.standard
        reload(defaults)
        subscriptionWarning = subscriptions.warnings.isEmpty ? nil : subscriptions.warnings.joined(separator: "\n\n")
    }

    func refreshIfChanged() { reload(UserDefaults.standard) }

    private func reload(_ defaults: UserDefaults) {
        let latest = Subscriptions(directory: Subscriptions.configuredDirectory(defaults), createIfMissing: true, previous: subscriptions.files,
                                   includeQuickLinks: true)
        if !subscriptions.hasSameContents(as: latest) {
            subscriptions = latest
            subscriptionWarning = latest.warnings.isEmpty ? nil : latest.warnings.joined(separator: "\n\n")
        }
        applyPreferences(defaults)
    }

    private func applyPreferences(_ defaults: UserDefaults) {
        let currentIDs = defaults.stringArray(forKey: "BrowserBundleIDs") ?? Self.defaultBrowsers
        if browserIDs != currentIDs { browserIDs = currentIDs }
    }

    func showAbout() { auxiliaryWindows.showAbout() }
    func showSettings(hotKey: QuickBookmarkHotKey) { auxiliaryWindows.showSettings(hotKey: hotKey, library: self) }
    func showHelp() { auxiliaryWindows.showHelp() }

    enum ConfigurationProblem: LocalizedError {
        case absolutePathRequired

        var errorDescription: String? { "Enter an absolute folder path or a path beginning with ~/." }
    }

    func setConfigurationFolder(_ entry: String) throws -> String {
        let path = entry.trimmingCharacters(in: .whitespacesAndNewlines)
        let expanded = (path as NSString).expandingTildeInPath
        guard expanded.hasPrefix("/"), !expanded.contains("\0") else { throw ConfigurationProblem.absolutePathRequired }
        let directory = URL(filePath: expanded, directoryHint: .isDirectory).standardizedFileURL
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let latest = Subscriptions(directory: path, createIfMissing: true, previous: subscriptions.files, includeQuickLinks: true)
        let defaults = UserDefaults.standard
        defaults.set(path, forKey: Subscriptions.pathKey)
        if !subscriptions.hasSameContents(as: latest) { subscriptions = latest }
        subscriptionWarning = latest.warnings.isEmpty ? nil : latest.warnings.joined(separator: "\n\n")
        applyPreferences(defaults)
        return path
    }

    func openConfigurationFolder() {
        let directory = subscriptions.listURL.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            NSWorkspace.shared.open(directory)
        } catch {
            auxiliaryWindows.showError("Couldn’t Open Configuration Folder", error.localizedDescription)
        }
    }

    func isQuickLinks(_ file: BookmarkFile) -> Bool { file.id == subscriptions.quickLinksURL }

    func quickBookmark() async {
        guard !isCapturing, let browser = captureBrowser else { return }
        refreshIfChanged()
        guard let file = files.last, isQuickLinks(file) else {
            auxiliaryWindows.showError("Couldn’t Save Quick Bookmark", "Linkler couldn’t open \(Subscriptions.quickLinksName).md in the configuration folder.")
            return
        }
        await bookmarkCurrentPage(in: file.root, file: file, browser: browser)
    }

    func bookmarkCurrentPage(in folder: BookmarkNode, file: BookmarkFile, browser: NSRunningApplication) async {
        guard !isCapturing else { return }
        isCapturing = true
        defer { isCapturing = false }
        do {
            let page = try await BrowserCapture.currentPage(in: browser)
            try file.add(to: folder, title: page.title, address: page.url.absoluteString)
            refresh()
        } catch {
            showCaptureError("Couldn’t Bookmark Current URL", error: error)
        }
    }

    func bookmarkWindowTabs(in folder: BookmarkNode, file: BookmarkFile, browser: NSRunningApplication) async {
        guard !isCapturing else { return }
        isCapturing = true
        defer { isCapturing = false }
        do {
            let result = try await BrowserCapture.windowPages(in: browser)
            try file.add(to: folder, bookmarks: result.pages.map { ($0.title, $0.url.absoluteString) })
            refresh()
            if result.skipped > 0 {
                auxiliaryWindows.showError(
                    "Some Tabs Were Skipped",
                    "Saved \(result.pages.count) bookmarks. Skipped \(result.skipped) tabs without a supported URL."
                )
            }
        } catch {
            showCaptureError("Couldn’t Bookmark All Tabs", error: error)
        }
    }

    private func showCaptureError(_ title: String, error: Error) {
        let needsAccessibility = (error as? BrowserCapture.Problem).map {
            if case .accessibility = $0 { return true }
            return false
        } ?? false
        auxiliaryWindows.showError(title, error.localizedDescription, offerAccessibilitySettings: needsAccessibility)
    }

    func subscribe() {
        let panel = NSOpenPanel()
        panel.title = "Subscribe to Markdown File"
        panel.prompt = "Subscribe"
        panel.allowedContentTypes = ["md", "markdown"].compactMap { UTType(filenameExtension: $0) }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            if url.standardizedFileURL == subscriptions.quickLinksURL {
                throw Subscriptions.SubscribeProblem.alreadySubscribed
            }
            try subscriptions.subscribe(to: url)
            refresh()
        } catch {
            fileNotice = ("Couldn’t Subscribe", error.localizedDescription)
        }
    }

    func importBookmarks() {
        let panel = NSOpenPanel()
        panel.title = "Import Bookmarks"
        panel.prompt = "Import"
        panel.allowedContentTypes = [.html]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let imported = try BrowserBookmarkImport(file: url)
            try subscriptions.addFile(named: imported.title, markdown: imported.markdown)
            refresh()
            if imported.skipped > 0 {
                fileNotice = (
                    "Some Bookmarks Were Skipped",
                    "Imported into \(imported.title). Skipped \(imported.skipped) entries without valid HTTP, HTTPS, or file addresses."
                )
            }
        } catch {
            fileNotice = ("Couldn’t Import Bookmarks", error.localizedDescription)
        }
    }

    func exportBookmarks() {
        refreshIfChanged()
        let roots = files.map { file in
            isQuickLinks(file)
                ? BookmarkNode(line: file.root.line, title: Subscriptions.quickLinksName, children: file.root.children)
                : file.root
        }
        let panel = NSSavePanel()
        panel.title = "Export Bookmarks"
        panel.prompt = "Export"
        panel.allowedContentTypes = [.html]
        panel.nameFieldStringValue = "Linkler Bookmarks.html"
        NSApp.activate()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try BrowserBookmarkExport.html(roots).write(to: url, atomically: true, encoding: .utf8)
        } catch {
            auxiliaryWindows.showError("Couldn’t Export Bookmarks", error.localizedDescription)
        }
    }

    func browserURL(_ id: String) -> URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
    }

    func open(_ url: URL, browser: URL? = nil) {
        if let browser {
            NSWorkspace.shared.open([url], withApplicationAt: browser, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
        } else if url.scheme?.lowercased() == "file" {
            guard let app = defaultBrowser(for: url) else {
                actionError = "macOS could not find your default browser."
                return
            }
            open(url, browser: app)
        } else {
            NSWorkspace.shared.open(url)
        }
    }

    private func defaultBrowser(for url: URL) -> URL? {
        // Looking up a file URL would return its document handler.
        let address = url.scheme?.lowercased() == "file" ? URL(string: "https://example.com/") : url
        guard let address else { return nil }
        return NSWorkspace.shared.urlForApplication(toOpen: address)
    }

    func openFolder(_ folder: BookmarkNode, browser: URL?) {
        let urls = folder.directBookmarks
        guard let first = urls.first else { return }
        guard let app = browser ?? defaultBrowser(for: first),
              let id = Bundle(url: app)?.bundleIdentifier else {
            actionError = "macOS could not find a browser for these bookmarks."
            return
        }
        do {
            try BrowserWindow.open(urls, in: id, appURL: app)
        } catch {
            actionError = error.localizedDescription
        }
    }
}

struct BookmarkActions: View {
    let node: BookmarkNode
    let library: Library
    var beforeAction: () -> Void = {}

    var body: some View {
        if node.url != nil || !node.directBookmarks.isEmpty {
            Button(node.url == nil ? "Open All in Default Browser" : "Open in Default Browser") {
                open(nil)
            }
            let browsers = library.browserIDs.compactMap { library.browserURL($0) }
            if !browsers.isEmpty {
                if node.url != nil {
                    Divider()
                    browserCommands(browsers)
                } else {
                    Menu("Open All In") {
                        browserCommands(browsers)
                    }
                }
            }
        }
    }

    private func browserCommands(_ browsers: [URL]) -> some View {
        ForEach(browsers, id: \.self) { app in
            Button(FileManager.default.displayName(atPath: app.path).replacingOccurrences(of: ".app", with: "")) {
                open(app)
            }
        }
    }

    private func open(_ browser: URL?) {
        beforeAction()
        if let url = node.url {
            library.open(url, browser: browser)
        } else {
            library.openFolder(node, browser: browser)
        }
    }
}

struct Manager: View {
    let library: Library
    @State private var editing: BookmarkDraft?
    @State private var deleting: BookmarkDraft?
    @State private var mutationError: String?
    @State private var expanded: Set<RowID> = []
    @FocusState private var focusedDisclosure: RowID?

    private let disclosureWidth: CGFloat = 24

    private let rowHeight: CGFloat = 26

    struct RowID: Hashable {
        let file: URL
        let line: Int
    }

    var body: some View {
        @Bindable var library = library
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if library.files.isEmpty {
                        ContentUnavailableView(
                            "No Bookmark Files",
                            systemImage: "bookmark",
                            description: Text("Add a folder or subscribe to an existing Markdown file.")
                        )
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                        .contextMenu { rootCommands }
                    }
                    ForEach(library.files) { file in
                        dropSlot(file: file, parent: nil, sibling: file.root)
                        rows(file.root, file: file)
                    }
                    Color.clear
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .contentShape(Rectangle())
                        .contextMenu { rootCommands }
                        .dropDestination(for: BookmarkDrag.self) { items, _ in
                            acceptDrop(items, file: nil, parent: nil, sibling: nil)
                        }
                }
                .padding(.horizontal, 12)
                .padding(.top, 4)
                .frame(minHeight: geometry.size.height, alignment: .topLeading)
                .background {
                    Color.clear.contentShape(Rectangle())
                        .contextMenu { rootCommands }

                }
            }
            .background(Color(nsColor: .controlBackgroundColor))
        }
        .sheet(item: $editing) { edit in
            Editor(edit: edit, library: library)
        }
        .sheet(isPresented: $library.addingRoot) {
            RootFolderEditor(library: library)
        }
        .confirmationDialog(deleting.map { removalTitle(for: $0) + "?" } ?? "", isPresented: Binding(
            get: { deleting != nil },
            set: { if !$0 { deleting = nil } }
        ), titleVisibility: .visible, presenting: deleting) { draft in
            Button(removalTitle(for: draft), role: isExternalSubscription(draft) ? nil : .destructive) {
                perform {
                    if draft.node.line == 0 {
                        if isExternalSubscription(draft) {
                            try library.subscriptions.unsubscribe(from: draft.file.id)
                        } else {
                            try library.subscriptions.trashLocalFolder(draft.file)
                        }
                        expanded = expanded.filter { $0.file != draft.file.id }
                    } else if draft.isNew {
                        try draft.file.deleteFolder(draft.node)
                        expanded = expanded.filter { $0.file != draft.file.id }
                    } else {
                        try draft.file.delete(draft.node)
                    }
                }
            }
        } message: { draft in
            if isExternalSubscription(draft) {
                Text("“\(draft.node.title)” will be removed from this subscription list. The Markdown file will remain available to subscribers.")
            } else if draft.node.line == 0 {
                Text("“\(draft.file.id.lastPathComponent)” and all its bookmarks will be moved to the Trash.")
            } else if draft.isNew {
                Text("“\(draft.node.title)” and all its bookmarks and subfolders will be removed from the Markdown file.")
            } else {
                Text(draft.node.title)
            }
        }
        .alert(warningTitle, isPresented: Binding(
            get: { mutationError != nil || library.fileNotice != nil || library.actionError != nil || library.subscriptionWarning != nil },
            set: { if !$0 { dismissWarning() } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(mutationError ?? library.fileNotice?.message ?? library.actionError ?? library.subscriptionWarning ?? "")
        }
    }

    private func isExternalSubscription(_ draft: BookmarkDraft) -> Bool {
        draft.node.line == 0 && !library.subscriptions.isLocalFile(draft.file.id)
    }

    private func removalTitle(for draft: BookmarkDraft) -> String {
        draft.isNew ? "Remove Folder" : "Delete Bookmark"
    }

    @ViewBuilder private var rootCommands: some View {
        Button("Add Folder…") { library.addingRoot = true }
        Button("Subscribe…", action: library.subscribe)
    }

    private var warningTitle: String {
        if mutationError != nil { return "Couldn’t Update Bookmarks" }
        if let notice = library.fileNotice { return notice.title }
        return library.actionError != nil ? "Couldn’t Open Bookmarks" : "Subscription Warnings"
    }

    private func dismissWarning() {
        if mutationError != nil {
            mutationError = nil
        } else if library.fileNotice != nil {
            library.fileNotice = nil
        } else if library.actionError != nil {
            library.actionError = nil
        } else {
            library.subscriptionWarning = nil
        }
    }

    private func rows(_ node: BookmarkNode, file: BookmarkFile, parent: BookmarkNode? = nil) -> AnyView {
        let id = RowID(file: file.id, line: node.line)
        let isExpanded = expanded.contains(id)
        let isQuickLinksRoot = node.line == 0 && library.isQuickLinks(file)
        let displayTitle = isQuickLinksRoot ? Subscriptions.quickLinksName : node.title
        let label = HStack(spacing: 6) {
            if let children = node.children, !children.isEmpty {
                Button {
                    if isExpanded { expanded.remove(id) } else { expanded.insert(id) }
                } label: {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.semibold))
                        .frame(width: disclosureWidth, height: 22)
                        .background {
                            if focusedDisclosure == id {
                                RoundedRectangle(cornerRadius: 5)
                                    .strokeBorder(Color.accentColor, lineWidth: 1.5)
                            }
                        }
                }
                .buttonStyle(.borderless)
                .focused($focusedDisclosure, equals: id)
                .focusEffectDisabled()
                .accessibilityLabel(isExpanded ? "Collapse \(displayTitle)" : "Expand \(displayTitle)")
            } else {
                Color.clear.frame(width: disclosureWidth, height: 1)
                    .accessibilityHidden(true)
            }

            Label(displayTitle, systemImage: node.children == nil ? "link" : "folder")
            if node.line == 0 && !file.isWritable {
                Text("Editing disabled")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: rowHeight)
        .modifier(RowHoverHighlight())
        .contentShape(Rectangle())
        .contextMenu {
            if node.url != nil {
                bookmarkCommands(node, file: file)
            } else {
                BookmarkActions(node: node, library: library)
                if !file.isWritable {
                    Text("Editing disabled")
                } else {
                    Button("New Bookmark…") { editing = BookmarkDraft(file: file, node: node) }
                    Button("Add Folder…") { editing = BookmarkDraft(file: file, node: node, folderAction: .add) }
                    if !isQuickLinksRoot {
                        Button("Rename Folder…") {
                            editing = BookmarkDraft(file: file, node: node, folderAction: .rename)
                        }
                    }
                    if node.line != 0 {
                        Button("Remove Folder…", role: .destructive) {
                            deleting = BookmarkDraft(file: file, node: node)
                        }
                    }
                }
                if node.line == 0 && !isQuickLinksRoot {
                    Button("Unsubscribe/Remove Folder…") {
                        deleting = BookmarkDraft(file: file, node: node)
                    }
                    .disabled(library.subscriptions.isLocalFile(file.id) && !file.isWritable)
                }
            }
        }
        var row = AnyView(label)
        if !isQuickLinksRoot && (node.line == 0 || file.isWritable) {
            row = AnyView(row.draggable(BookmarkDrag(snapshotID: file.snapshotID, line: node.line, isFolder: node.children != nil)))
        }
        if let children = node.children {
            if node.line == 0 || file.isWritable {
                row = AnyView(row.dropDestination(for: BookmarkDrag.self) { items, location in
                    if node.line == 0, let drag = items.first,
                       drag.isFolder && location.y < rowHeight / 3 {
                        return acceptDrop(items, file: file, parent: nil, sibling: node)
                    }
                    guard file.isWritable else { return false }
                    if let parent, items.first?.isFolder == true {
                        if location.y < rowHeight / 3 {
                            return acceptDrop(items, file: file, parent: parent, sibling: node)
                        }
                        if location.y > rowHeight * 2 / 3 {
                            let nextFolder = parent.children?.first { $0.line > node.line && $0.children != nil }
                            return acceptDrop(items, file: file, parent: parent, sibling: nextFolder)
                        }
                    }
                    let moved = acceptDrop(items, file: file, parent: node, sibling: nil)
                    if moved { expanded.insert(id) }
                    return moved
                })
            }
            return AnyView(VStack(alignment: .leading, spacing: 0) {
                row
                if isExpanded {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(children) { child in
                            if file.isWritable { dropSlot(file: file, parent: node, sibling: child) }
                            rows(child, file: file, parent: node)
                        }
                    }
                    .padding(.leading, 16)
                }
            })
        }
        row = AnyView(row.onTapGesture(count: 2) {
            if let url = node.url { library.open(url) }
        })
        if file.isWritable, let parent {
            row = AnyView(row.dropDestination(for: BookmarkDrag.self) { items, _ in
                acceptDrop(items, file: file, parent: parent, sibling: node)
            })
        }
        return AnyView(row.modifier(BookmarkHoverMenu { dismiss in
            bookmarkCommands(node, file: file, beforeAction: dismiss)
        }))
    }

    @ViewBuilder
    private func bookmarkCommands(
        _ node: BookmarkNode, file: BookmarkFile, beforeAction: @escaping () -> Void = {}
    ) -> some View {
        BookmarkActions(node: node, library: library, beforeAction: beforeAction)
        Divider()
        if file.isWritable {
            Button("Edit Bookmark…") {
                beforeAction()
                editing = BookmarkDraft(file: file, node: node)
            }
            Button("Delete Bookmark…", role: .destructive) {
                beforeAction()
                deleting = BookmarkDraft(file: file, node: node)
            }
        } else {
            Text("Editing disabled")
                .foregroundStyle(.secondary)
        }
    }

    private func dropSlot(file: BookmarkFile?, parent: BookmarkNode?, sibling: BookmarkNode?) -> some View {
        RowDropSlot { items in
            acceptDrop(items, file: file, parent: parent, sibling: sibling)
        }
    }

    private func acceptDrop(_ items: [BookmarkDrag], file: BookmarkFile?, parent: BookmarkNode?, sibling: BookmarkNode?) -> Bool {
        guard items.count == 1, let drag = items.first,
              let source = library.files.first(where: { $0.snapshotID == drag.snapshotID }),
              let node = source.root.node(at: drag.line) else { return false }
        if let parent, let file {
            if node.line > 0 {
                return perform { try source.move(node, to: file, parent: parent, before: sibling) }
            }
            guard source.id != file.id, sibling == nil, !library.isQuickLinks(source) else { return false }
            return perform {
                try source.move(node, to: file, parent: parent, before: nil) {
                    if library.subscriptions.isLocalFile(source.id) {
                        try library.subscriptions.trashLocalFolder(source)
                    } else {
                        try library.subscriptions.unsubscribe(from: source.id)
                    }
                }
                expanded = expanded.filter { $0.file != source.id }
            }
        }
        let before = file.flatMap { library.isQuickLinks($0) ? nil : $0.id }
        if parent == nil, node.line == 0, !library.isQuickLinks(source) {
            return perform { try library.subscriptions.move(source.id, before: before) }
        }
        if parent == nil, node.line > 0, node.children != nil {
            return perform {
                try source.promote(node, in: library.subscriptions, before: before)
                expanded = expanded.filter { $0.file != source.id }
            }
        }
        return false
    }

    @discardableResult
    private func perform(_ operation: () throws -> Void) -> Bool {
        do {
            try operation()
            library.refresh()
            return true
        } catch {
            mutationError = error.localizedDescription
            return false
        }
    }

}

private extension UTType {
    static let linklerRow = UTType(exportedAs: "com.virtualperfection.linkler.bookmark-row", conformingTo: .data)
}

private struct BookmarkDrag: Codable, Transferable {
    let snapshotID: UUID
    let line: Int
    let isFolder: Bool

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .linklerRow).visibility(.ownProcess)
    }
}

private struct RowHoverHighlight: ViewModifier {
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: 5)
                    .fill(isHovered ? Color.accentColor.opacity(0.15) : Color.clear)
            }
            .onHover { isHovered = $0 }
    }
}

private struct BookmarkHoverMenu<MenuContent: View>: ViewModifier {
    @ViewBuilder let commands: (@escaping () -> Void) -> MenuContent
    @State private var isPresented = false
    @State private var rowHovered = false
    @State private var menuHovered = false
    @State private var pending: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onHover { inside in
                rowHovered = inside
                pending?.cancel()
                if inside && !isPresented {
                    pending = Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(450))
                        guard !Task.isCancelled, rowHovered, NSEvent.pressedMouseButtons == 0,
                              NSApp.currentEvent?.type != .leftMouseDragged else { return }
                        isPresented = true
                    }
                } else if !inside {
                    dismissAfterLeaving()
                }
            }
            .background {
                BookmarkPopoverAnchor(isPresented: $isPresented) {
                    VStack(alignment: .leading, spacing: 2) {
                        commands(dismiss)
                    }
                    .buttonStyle(BookmarkHoverButtonStyle())
                    .padding(6)
                    .frame(width: 220)
                    .fixedSize(horizontal: false, vertical: true)
                    .onHover { inside in
                        menuHovered = inside
                        pending?.cancel()
                        if !inside { dismissAfterLeaving() }
                    }
                }
            }
            .onChange(of: isPresented) { _, presented in
                if !presented {
                    pending?.cancel()
                    menuHovered = false
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSMenu.didBeginTrackingNotification)) { _ in
                dismiss()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
                dismiss()
            }
            .onDisappear { dismiss() }
    }

    private func dismissAfterLeaving() {
        guard isPresented, !rowHovered, !menuHovered else { return }
        pending = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled, !rowHovered, !menuHovered else { return }
            dismiss()
        }
    }

    private func dismiss() {
        pending?.cancel()
        menuHovered = false
        isPresented = false
    }
}

private struct BookmarkPopoverAnchor<MenuContent: View>: NSViewRepresentable {
    @Binding var isPresented: Bool
    @ViewBuilder let menuContent: () -> MenuContent

    final class Anchor: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    @MainActor
    final class Coordinator {
        let popover = NSPopover()
        private var mouseMonitor: Any?

        init() {
            popover.behavior = .applicationDefined
            popover.animates = false
        }

        func show(from anchor: Anchor, content: MenuContent, dismiss: @escaping () -> Void) {
            guard !popover.isShown, anchor.window != nil else { return }
            let controller = NSHostingController(rootView: content)
            popover.contentViewController = controller
            popover.contentSize = controller.view.fittingSize
            popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .maxX)
            mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .leftMouseDragged]) { [weak self] event in
                guard let self, event.window !== popover.contentViewController?.view.window else { return event }
                close()
                dismiss()
                // Pass the original event through to the row, including trackpad drags.
                return event
            }
        }

        func close() {
            if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
            mouseMonitor = nil
            if popover.isShown { popover.close() }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> Anchor { Anchor() }

    func updateNSView(_ anchor: Anchor, context: Context) {
        if isPresented {
            context.coordinator.show(from: anchor, content: menuContent()) { isPresented = false }
        } else {
            context.coordinator.close()
        }
    }

    static func dismantleNSView(_ anchor: Anchor, coordinator: Coordinator) {
        coordinator.close()
    }
}

private struct BookmarkHoverButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(RowHoverHighlight())
            .contentShape(Rectangle())
    }
}

private struct RowDropSlot: View {
    let drop: ([BookmarkDrag]) -> Bool
    @State private var targeted = false

    var body: some View {
        Rectangle()
            .fill(targeted ? Color.accentColor : .clear)
            .frame(height: 7)
            .contentShape(Rectangle())
            .dropDestination(for: BookmarkDrag.self) { items, _ in
                drop(items)
            } isTargeted: { targeted = $0 }
    }
}

private struct RootFolderEditor: View {
    let library: Library
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var error: String?

    var body: some View {
        Form {
            TextField("Folder Name", text: $title)
            if let error { Text(error).foregroundStyle(.red) }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                Button("Add Folder") {
                    do {
                        try library.subscriptions.addFolder(named: title)
                        library.refresh()
                        dismiss()
                    } catch {
                        self.error = error.localizedDescription
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 420)
    }
}

struct BookmarkDraft: Identifiable {
    let id = UUID()
    let file: BookmarkFile
    let node: BookmarkNode
    enum FolderAction {
        case add, rename
    }

    var folderAction: FolderAction? = nil
    var isNew: Bool { node.children != nil }
}

struct Editor: View {
    let edit: BookmarkDraft
    let library: Library
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var address: String
    @State private var error: String?

    init(edit: BookmarkDraft, library: Library) {
        self.edit = edit
        self.library = library
        _title = State(initialValue: edit.isNew && edit.folderAction != .rename ? "" : edit.node.title)
        _address = State(initialValue: edit.node.url?.absoluteString ?? "")
    }

    var body: some View {
        Form {
            if edit.isNew && edit.folderAction == nil {
                Text("New Bookmark").font(.headline)
                Text("Save in “\(edit.node.title)”").foregroundStyle(.secondary)
            } else if edit.folderAction == .add {
                LabeledContent("Parent Folder", value: edit.node.title)
            }
            TextField(edit.folderAction != nil ? "Folder Name" : "Title", text: $title)
            if edit.folderAction == nil { TextField("URL", text: $address) }
            if let error { Text(error).foregroundStyle(.red) }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                Button(edit.folderAction == .add ? "Add Folder" : "Save") {
                    do {
                        if edit.folderAction == .rename {
                            try edit.file.renameFolder(edit.node, title: title)
                        } else if edit.folderAction == .add {
                            try edit.file.addFolder(to: edit.node, title: title)
                        } else if edit.isNew {
                            try edit.file.add(to: edit.node, title: title, address: address)
                        } else {
                            try edit.file.edit(edit.node, title: title, address: address)
                        }
                        library.refresh()
                        dismiss()
                    } catch {
                        self.error = error.localizedDescription
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 420)
    }
}
