import AppKit
import SwiftUI

@MainActor
final class StatusMenu: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate, NSToolbarDelegate {
    let library = Library()
    let hotKey = QuickBookmarkHotKey()
    private let menu = NSMenu()
    private var statusItem: NSStatusItem?
    private var manager: NSWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "bookmark", accessibilityDescription: "Linkler")
        statusItem.button?.toolTip = "Linkler"
        statusItem.menu = menu
        menu.delegate = self
        self.statusItem = statusItem
        hotKey.start { [weak self] in Task { await self?.library.quickBookmark() } }
    }

    func applicationWillTerminate(_ notification: Notification) { hotKey.stop() }

    func menuNeedsUpdate(_ menu: NSMenu) {
        library.refreshIfChanged()
        hotKey.loadPreference()
        let browser = library.captureBrowser
        menu.removeAllItems()
        for file in library.files {
            menu.addItem(bookmarkItem(file.root, file: file, browser: browser))
        }
        if !library.files.isEmpty { menu.addItem(.separator()) }
        add("Manage Bookmarks…", to: menu, action: showManager)
        add("Import Bookmarks…", to: menu) { [unowned self] in
            showManager()
            library.importBookmarks()
        }
        add("Export Bookmarks…", to: menu, action: library.exportBookmarks)
        add("Refresh", to: menu) { [unowned self] in
            refresh()
            if library.subscriptionWarning != nil { showManager() }
        }
        add("Open Configuration Folder", to: menu, action: library.openConfigurationFolder)
        if library.actionError != nil { add("Show Browser Error…", to: menu, action: showManager) }
        menu.addItem(.separator())
        add("Settings…", to: menu, action: showSettings)
        add("About Linkler", to: menu, action: library.showAbout)
        add("Linkler Help", to: menu, action: library.showHelp)
        menu.addItem(.separator())
        add("Quit Linkler", to: menu) { NSApp.terminate(nil) }
    }

    func showSettings() { library.showSettings(hotKey: hotKey) }

    func showManager() {
        library.refreshIfChanged()
        if manager == nil {
            let content = Manager(library: library)
                .frame(minWidth: 450, idealWidth: 640, minHeight: 300, idealHeight: 480)
            let window = NSWindow(contentViewController: NSHostingController(rootView: content))
            window.title = "Linkler Manager"
            window.isReleasedWhenClosed = false
            window.isRestorable = false
            window.collectionBehavior.insert(.fullScreenNone)
            let toolbar = NSToolbar(identifier: "Bookmark Manager")
            toolbar.delegate = self
            toolbar.displayMode = .iconAndLabel
            window.toolbar = toolbar
            window.toolbarStyle = .expanded
            window.center()
            window.delegate = self
            manager = NSWindowController(window: window)
        }
        NSApp.activate()
        manager?.showWindow(nil)
        manager?.window?.makeKeyAndOrderFront(nil)
    }

    func windowDidBecomeKey(_ notification: Notification) {
        library.refreshIfChanged()
        if let mainMenu = NSApp.mainMenu {
            for item in mainMenu.items {
                guard let submenu = item.submenu else { continue }
                let fullScreen = submenu.items.filter { $0.action == #selector(NSWindow.toggleFullScreen(_:)) }
                guard !fullScreen.isEmpty else { continue }
                for command in fullScreen { submenu.removeItem(command) }
                if submenu.items.allSatisfy(\.isSeparatorItem) { mainMenu.removeItem(item) }
            }
        }
    }

    private let toolbarItems: [NSToolbarItem.Identifier] = [
        .flexibleSpace, .init("addFolder"), .init("subscribe"), .init("refresh")
    ]

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { toolbarItems }
    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { toolbarItems }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier identifier: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        let title: String
        let symbol: String
        let tooltip: String
        let action: Selector
        switch identifier.rawValue {
        case "addFolder":
            (title, symbol, tooltip, action) = ("Add Folder…", "folder.badge.plus", "Create a top-level bookmark folder", #selector(addFolder))
        case "subscribe":
            (title, symbol, tooltip, action) = ("Subscribe…", "link", "Subscribe to an existing Markdown file", #selector(subscribe))
        case "refresh":
            (title, symbol, tooltip, action) = ("Refresh", "arrow.clockwise", "Reload subscriptions and bookmarks", #selector(refresh))
        default:
            return nil
        }
        let item = NSToolbarItem(itemIdentifier: identifier)
        item.label = title
        item.toolTip = tooltip
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        item.target = self
        item.action = action
        return item
    }

    @objc private func addFolder() { library.addingRoot = true }
    @objc private func subscribe() { library.subscribe() }
    @objc func refresh() {
        hotKey.loadPreference()
        library.refresh()
    }

    private func bookmarkItem(_ node: BookmarkNode, file: BookmarkFile, browser: NSRunningApplication?) -> NSMenuItem {
        guard let children = node.children else {
            guard let url = node.url else { return NSMenuItem(title: node.title, action: nil, keyEquivalent: "") }
            let bookmark = NSMenuItem(title: node.title, action: nil, keyEquivalent: "")
            let browsers = browserMenu(title: node.title) { [unowned self] app in
                library.open(url, browser: app)
            }
            if !browsers.items.isEmpty { browsers.insertItem(.separator(), at: 0) }
            browsers.insertItem(item("Open in Default Browser") { [unowned self] in
                library.open(url)
            }, at: 0)
            bookmark.submenu = browsers
            return bookmark
        }
        let title = node.line == 0 && library.isQuickLinks(file) ? Subscriptions.quickLinksName : node.title
        let folder = NSMenu(title: title)
        if file.isWritable, let browser {
            add("Bookmark Current URL Here", to: folder) { [unowned self] in
                Task { await library.bookmarkCurrentPage(in: node, file: file, browser: browser) }
            }
            add("Bookmark All Tabs in Current Window", to: folder) { [unowned self] in
                Task { await library.bookmarkWindowTabs(in: node, file: file, browser: browser) }
            }
            if !children.isEmpty { folder.addItem(.separator()) }
        }
        for child in children { folder.addItem(bookmarkItem(child, file: file, browser: browser)) }
        if !node.directBookmarks.isEmpty {
            folder.addItem(.separator())
            add("Open All in Default Browser", to: folder) { [unowned self] in
                library.openFolder(node, browser: nil)
            }
            let openIn = NSMenuItem(title: "Open All In", action: nil, keyEquivalent: "")
            openIn.submenu = browserMenu(title: "Open All In") { [unowned self] app in
                library.openFolder(node, browser: app)
            }
            folder.addItem(openIn)
        }
        let folderItem = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        folderItem.submenu = folder
        return folderItem
    }

    private func browserMenu(title: String, open: @escaping (URL) -> Void) -> NSMenu {
        let menu = NSMenu(title: title)
        for id in library.browserIDs {
            if let app = library.browserURL(id) {
                let name = FileManager.default.displayName(atPath: app.path).replacingOccurrences(of: ".app", with: "")
                add(name, to: menu) { open(app) }
            }
        }
        return menu
    }

    private func add(_ title: String, to menu: NSMenu, action: @escaping () -> Void) {
        menu.addItem(item(title, action: action))
    }

    private func item(_ title: String, action: @escaping () -> Void) -> NSMenuItem {
        let target = MenuAction(action)
        let item = NSMenuItem(title: title, action: #selector(MenuAction.invoke), keyEquivalent: "")
        item.target = target
        item.representedObject = target
        return item
    }
}

@MainActor
private final class MenuAction: NSObject {
    let action: () -> Void

    init(_ action: @escaping () -> Void) { self.action = action }

    @objc func invoke() { action() }
}
