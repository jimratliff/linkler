import Foundation

struct Subscriptions {
    static let filename = "0_Linkler_list_of_subscriptions.jsonl"
    static let pathKey = "ConfigPath"
    static let quickLinksName = "⚡️ Quick Links"

    var quickLinksURL: URL {
        listURL.deletingLastPathComponent().appending(path: Self.quickLinksName + ".md").standardizedFileURL
    }

    static func configuredDirectory(_ defaults: UserDefaults) -> String {
        defaults.string(forKey: pathKey) ?? defaults.string(forKey: "LINKLER_CONFIG_PATH") ?? defaultPath
    }
    static let defaultPath = "~/Documents/Linkler"
    static let template = """
        # List of subscriptions, as a list of paths.
        # Supply one quoted JSON path per line.
        # Blank lines are OK.
        # A tilde ('~') is expanded to the user’s home directory.
        # E.g.,
        #   "~/Documents/Linkler/Test_bookmarks.md"

        """

    let listURL: URL
    var files: [BookmarkFile] = []
    var warnings: [String] = []

    init(directory: String, createIfMissing: Bool = false, previous: [BookmarkFile] = [], includeQuickLinks: Bool = false) {
        let expanded = (directory as NSString).expandingTildeInPath
        let base = URL(filePath: expanded, directoryHint: .isDirectory)
        listURL = base.appending(path: Self.filename)
        let previousFiles = Dictionary(uniqueKeysWithValues: previous.map { ($0.id, $0) })
        defer {
            if includeQuickLinks { loadQuickLinks(previous: previousFiles[quickLinksURL]) }
        }
        do {
            let contents = try subscriptionContents(createIfMissing: createIfMissing)
            loadSubscriptions(contents, previous: previousFiles)
        } catch {
            warnings.append("\(listURL.path): \(error.localizedDescription)")
        }
    }

    private func subscriptionContents(createIfMissing: Bool) throws -> String {
        do {
            return try String(contentsOf: listURL, encoding: .utf8)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            guard createIfMissing else { throw error }
            try FileManager.default.createDirectory(at: listURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            do {
                try Data(Self.template.utf8).write(to: listURL, options: .withoutOverwriting)
                return Self.template
            } catch let error as CocoaError where error.code == .fileWriteFileExists {
                return try String(contentsOf: listURL, encoding: .utf8)
            }
        }
    }

    func isLocalFile(_ file: URL) -> Bool {
        file.deletingLastPathComponent().standardizedFileURL.path
            == listURL.deletingLastPathComponent().standardizedFileURL.path
    }

    private mutating func loadSubscriptions(_ contents: String, previous: [URL: BookmarkFile]) {
        let base = listURL.deletingLastPathComponent()
        let entries: [URL]?
        do {
            entries = try FileManager.default.contentsOfDirectory(
                at: base, includingPropertiesForKeys: [.isRegularFileKey]
            ).map(\.standardizedFileURL)
        } catch {
            entries = nil
            warnings.append("\(base.path): \(error.localizedDescription)")
        }
        let localNames = entries.map { Set($0.map(\.lastPathComponent)) }
        let decoder = JSONDecoder()
        var seen = Set<URL>()
        var removed: [Range<String.Index>] = []
        for (index, raw) in contents.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#"), !line.hasPrefix("//") else { continue }
            guard let path = try? decoder.decode(String.self, from: Data(line.utf8)),
                  !path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !path.contains("\0") else {
                warnings.append("Subscription list, line \(index + 1): Expected a JSON string containing a Markdown path.")
                continue
            }
            let url = Self.resolve(path, relativeTo: base)
            if isLocalFile(url), localNames?.contains(url.lastPathComponent) == false,
               !FileManager.default.fileExists(atPath: url.path) {
                let end = raw.endIndex == contents.endIndex ? raw.endIndex : contents.index(after: raw.endIndex)
                removed.append(raw.startIndex..<end)
                continue
            }
            guard seen.insert(url).inserted else { continue }
            loadBookmarkFile(url, previous: previous[url])
        }

        let additions = (entries ?? []).filter { $0 != quickLinksURL && !seen.contains($0) && Self.isMarkdownFile($0) }
            .sorted { first, second in
                let order = first.lastPathComponent.localizedStandardCompare(second.lastPathComponent)
                return order == .orderedSame ? first.lastPathComponent < second.lastPathComponent : order == .orderedAscending
            }
        for url in additions { loadBookmarkFile(url, previous: previous[url]) }
        guard !removed.isEmpty || !additions.isEmpty else { return }

        do {
            var updated = contents
            for range in removed.reversed() { updated.removeSubrange(range) }
            let ending = contents.first(where: \.isNewline).map(String.init) ?? "\n"
            if !additions.isEmpty, !updated.isEmpty, updated.last?.isNewline != true { updated += ending }
            let encoder = JSONEncoder()
            for url in additions {
                updated += String(decoding: try encoder.encode(url.lastPathComponent), as: UTF8.self) + ending
            }
            guard FileManager.default.isWritableFile(atPath: listURL.path) else { throw BookmarkFile.Problem.readOnly }
            guard try readList() == contents else {
                warnings.append("The subscription list changed during refresh. Its latest changes will be picked up on the next refresh.")
                return
            }
            try updated.write(to: listURL, atomically: true, encoding: .utf8)
        } catch {
            warnings.append("\(listURL.path): \(error.localizedDescription)")
        }
    }

    private mutating func loadBookmarkFile(_ url: URL, previous: BookmarkFile?) {
        guard Self.isMarkdownFile(url) else {
            warnings.append("No Markdown file at \(url.path)")
            return
        }
        do {
            files.append(try BookmarkFile(url, previous: previous))
        } catch {
            warnings.append("\(url.path): \(error.localizedDescription)")
        }
    }

    private mutating func loadQuickLinks(previous: BookmarkFile?) {
        let url = quickLinksURL
        files.removeAll { $0.id == url }
        do {
            if !FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                do {
                    try Data("# \(Self.quickLinksName)\n".utf8).write(to: url, options: .withoutOverwriting)
                } catch let error as CocoaError where error.code == .fileWriteFileExists {
                    // Another process created the file. Read it below.
                }
            }
            files.append(try BookmarkFile(url, previous: previous))
        } catch {
            warnings.append("\(url.path): \(error.localizedDescription)")
        }
    }

    func hasSameContents(as other: Subscriptions) -> Bool {
        listURL == other.listURL && warnings == other.warnings
            && files.elementsEqual(other.files) { $0.hasSameContents(as: $1) }
    }

    private static func resolve(_ path: String, relativeTo base: URL) -> URL {
        let expanded = (path as NSString).expandingTildeInPath
        return URL(filePath: expanded, relativeTo: base).standardizedFileURL
    }

    private static func isMarkdownFile(_ url: URL) -> Bool {
        ["md", "markdown"].contains(url.pathExtension.lowercased())
            && (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
    }

    enum SubscribeProblem: LocalizedError {
        case invalidFile, alreadySubscribed

        var errorDescription: String? {
            switch self {
            case .invalidFile: "Choose an existing Markdown file."
            case .alreadySubscribed: "This Markdown file is already in your subscription list."
            }
        }
    }

    func subscribe(to selectedFile: URL) throws {
        let file = selectedFile.standardizedFileURL
        guard Self.isMarkdownFile(file) else { throw SubscribeProblem.invalidFile }
        let directory = listURL.deletingLastPathComponent()
        let list = try readList(ifMissing: Self.template)
        guard entryStart(for: file, in: list, relativeTo: directory) == nil else {
            throw SubscribeProblem.alreadySubscribed
        }
        _ = try BookmarkFile(file)
        if FileManager.default.fileExists(atPath: listURL.path),
           !FileManager.default.isWritableFile(atPath: listURL.path) {
            throw BookmarkFile.Problem.readOnly
        }

        let path = file.deletingLastPathComponent().path == directory.path ? file.lastPathComponent : file.path
        let entry = String(decoding: try JSONEncoder().encode(path), as: UTF8.self)
        let ending = list.first(where: \.isNewline).map(String.init) ?? "\n"
        let separator = list.isEmpty || list.last?.isNewline == true ? "" : ending
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try (list + separator + entry + ending).write(to: listURL, atomically: true, encoding: .utf8)
    }

    func addFolder(named name: String) throws {
        let title = try BookmarkFile.folderTitle(name)
        try addFile(named: title, markdown: "# \(title)\n")
    }

    func addFile(
        named title: String, markdown: String, before destination: URL? = nil,
        completingMove: (() throws -> Void)? = nil
    ) throws {
        let directory = listURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let list = try readList(ifMissing: Self.template)
        let insertionPoint: String.Index?
        if let destination {
            guard let index = entryStart(for: destination, in: list, relativeTo: directory) else {
                throw BookmarkFile.Problem.staleFolder
            }
            insertionPoint = index
        } else {
            insertionPoint = nil
        }
        let ending = list.first(where: \.isNewline).map(String.init) ?? "\n"
        let stem = title.replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        let visibleStem = stem.hasPrefix(".") ? "Folder " + stem : stem
        var number = 1
        while true {
            let filename = number == 1 ? "\(visibleStem).md" : "\(visibleStem) \(number).md"
            let file = directory.appending(path: filename)
            let entry = String(decoding: try JSONEncoder().encode(filename), as: UTF8.self)
            do {
                try Data(markdown.utf8).write(to: file, options: .withoutOverwriting)
            } catch let error as CocoaError where error.code == .fileWriteFileExists {
                number += 1
                continue
            }
            var updated = list
            if let insertionPoint {
                updated.insert(contentsOf: entry + ending, at: insertionPoint)
            } else {
                if !updated.isEmpty && updated.last?.isNewline != true { updated += ending }
                updated += entry + ending
            }
            do {
                try updated.write(to: listURL, atomically: true, encoding: .utf8)
            } catch {
                try? FileManager.default.removeItem(at: file)
                throw error
            }
            do {
                try completingMove?()
            } catch {
                do {
                    try list.write(to: listURL, atomically: true, encoding: .utf8)
                    try FileManager.default.removeItem(at: file)
                } catch {
                    throw BookmarkFile.Problem.partialMove
                }
                throw error
            }
            return
        }
    }

    private func entryStart(for url: URL, in list: String, relativeTo base: URL) -> String.Index? {
        let decoder = JSONDecoder()
        for raw in list.split(whereSeparator: \.isNewline) {
            if let path = try? decoder.decode(String.self, from: Data(raw.utf8)),
               Self.resolve(path, relativeTo: base) == url {
                return raw.startIndex
            }
        }
        return nil
    }

    func move(_ source: URL, before destination: URL?) throws {
        guard source != destination else { return }
        let list = try readList()
        let base = listURL.deletingLastPathComponent()
        var lines = list.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
        let ending = list.first(where: \.isNewline).map(String.init) ?? "\n"
        func matches(_ line: String, _ url: URL) -> Bool {
            guard let path = try? JSONDecoder().decode(String.self, from: Data(line.utf8)) else { return false }
            return Self.resolve(path, relativeTo: base) == url
        }
        let entries = lines.filter { matches($0, source) }
        guard !entries.isEmpty else { throw BookmarkFile.Problem.staleFolder }
        lines.removeAll { matches($0, source) }
        let index: Int
        if let destination {
            guard let found = lines.firstIndex(where: { matches($0, destination) }) else {
                throw BookmarkFile.Problem.staleFolder
            }
            index = found
        } else {
            index = (lines.lastIndex(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) ?? -1) + 1
        }
        lines.insert(contentsOf: entries, at: index)
        try lines.joined(separator: ending).write(to: listURL, atomically: true, encoding: .utf8)
    }

    func trashLocalFolder(_ file: BookmarkFile) throws {
        guard isLocalFile(file.id), file.id != quickLinksURL else { throw BookmarkFile.Problem.staleFolder }
        let current = try BookmarkFile(file.id)
        guard current.isWritable else { throw BookmarkFile.Problem.readOnly }
        guard current.hasSameContents(as: file) else { throw BookmarkFile.Problem.staleFolder }
        try FileManager.default.trashItem(at: file.id, resultingItemURL: nil)
    }

    func unsubscribe(from file: URL) throws {
        let list = try readList()
        let base = listURL.deletingLastPathComponent()
        let decoder = JSONDecoder()
        var updated = ""
        var found = false
        var start = list.startIndex
        while start < list.endIndex {
            let end = list[start...].firstIndex(where: \.isNewline) ?? list.endIndex
            let next = end == list.endIndex ? end : list.index(after: end)
            let line = list[start..<end]
            if let path = try? decoder.decode(String.self, from: Data(line.utf8)),
               Self.resolve(path, relativeTo: base) == file {
                found = true
            } else {
                updated.append(contentsOf: list[start..<next])
            }
            start = next
        }
        guard found else { throw BookmarkFile.Problem.staleFolder }
        guard FileManager.default.isWritableFile(atPath: listURL.path) else { throw BookmarkFile.Problem.readOnly }

        try updated.write(to: listURL, atomically: true, encoding: .utf8)
    }

    private func readList(ifMissing fallback: String = "") throws -> String {
        do {
            return try String(contentsOf: listURL, encoding: .utf8)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return fallback
        }
    }

}
