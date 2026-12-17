import Foundation

struct BookmarkNode: Identifiable {
    let line: Int
    let title: String
    var url: URL?
    var children: [BookmarkNode]?
    var id: Int { line }

    func node(at line: Int) -> BookmarkNode? {
        if self.line == line { return self }
        for child in children ?? [] {
            if let node = child.node(at: line) { return node }
        }
        return nil
    }

    var directBookmarks: [URL] {
        children?.compactMap(\.url) ?? []
    }
}

struct BookmarkFile: Identifiable {
    let id: URL
    let snapshotID: UUID
    let root: BookmarkNode
    let isWritable: Bool
    private let text: String

    enum Problem: LocalizedError {
        case missingTitle, staleBookmark, staleFolder, invalidBookmark, readOnly, invalidFolder, duplicateFolder, staleMove, invalidMove, partialMove
        var errorDescription: String? {
            switch self {
            case .missingTitle: "The first line must be a level-one Markdown heading."
            case .staleBookmark: "The bookmark moved or changed. Refresh and try again."
            case .staleFolder: "The folder moved, changed, or has an ambiguous name. Refresh and try again."
            case .staleMove: "A Markdown file changed. Refresh and try moving the item again."
            case .invalidMove: "Drop bookmarks in a folder and keep subfolders below a top-level folder."
            case .partialMove: "The move could not finish. The original is still in its source file. Check the destination for a copy."
            case .readOnly: "Editing disabled for this file."
            case .invalidFolder: "Enter a folder name on one line."
            case .duplicateFolder: "A subfolder with that name already exists."
            case .invalidBookmark: "Enter a title and an HTTP, HTTPS, or absolute file URL."
            }
        }
    }

    init(_ path: URL, previous: BookmarkFile? = nil) throws {
        let text = try String(contentsOf: path, encoding: .utf8)
        let isWritable = FileManager.default.isWritableFile(atPath: path.path)
        if let previous, previous.id == path, previous.text == text, previous.isWritable == isWritable {
            self = previous
            return
        }
        self.snapshotID = UUID()
        self.id = path
        self.isWritable = isWritable
        self.text = text
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let name = path.deletingPathExtension().lastPathComponent
                .split(whereSeparator: \.isNewline).joined(separator: " ")
                .trimmingCharacters(in: .whitespaces)
            self.root = BookmarkNode(line: 0, title: name.isEmpty ? "Bookmarks" : name, children: [])
            return
        }
        let lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        guard let first = lines.first, first.hasPrefix("# "), first.count > 2 else {
            throw Problem.missingTitle
        }
        var stack = [(level: 1, node: BookmarkNode(line: 0, title: String(first.dropFirst(2)), children: []))]
        for (index, raw) in lines.enumerated().dropFirst() {
            let line = String(raw)
            let level = Self.headingLevel(in: raw)
            if level > 0 {
                while stack.count > 1 && stack.last!.level >= level {
                    let folder = stack.removeLast().node
                    stack[stack.count - 1].node.children?.append(folder)
                }
                stack.append((level, BookmarkNode(line: index, title: String(line.dropFirst(level + 1)), children: [])))
            } else if let bookmark = Self.bookmark(line, index: index) {
                stack[stack.count - 1].node.children?.append(bookmark)
            }
        }
        while stack.count > 1 {
            let folder = stack.removeLast().node
            stack[stack.count - 1].node.children?.append(folder)
        }
        self.root = stack[0].node
    }

    func hasSameContents(as other: BookmarkFile) -> Bool {
        id == other.id && isWritable == other.isWritable && text == other.text
    }

    private static func bookmark(_ line: String, index: Int) -> BookmarkNode? {
        var trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
            trimmed = String(trimmed.dropFirst(2))
        }
        guard trimmed.hasPrefix("["), trimmed.hasSuffix(")"),
              let divider = titleEnd(in: trimmed),
              let url = bookmarkURL(String(trimmed[divider.upperBound..<trimmed.index(before: trimmed.endIndex)]))
        else { return nil }
        return BookmarkNode(line: index, title: unescape(String(trimmed[trimmed.index(after: trimmed.startIndex)..<divider.lowerBound])), url: url)
    }

    private static func titleEnd(in line: String) -> Range<String.Index>? {
        var escaped = false
        for index in line.indices.dropFirst() {
            let character = line[index]
            if escaped {
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else if character == "]" {
                let next = line.index(after: index)
                guard next < line.endIndex, line[next] == "(" else { return nil }
                return index..<line.index(after: next)
            }
        }
        return nil
    }

    static func bookmarkURL(_ value: String) -> URL? {
        guard let url = URL(string: value), let scheme = url.scheme?.lowercased() else { return nil }
        if scheme == "file" {
            return url.path.hasPrefix("/") ? url : nil
        }
        guard ["https", "http"].contains(scheme), let host = url.host, !host.isEmpty else { return nil }
        return url
    }

    private static func unescape(_ value: String) -> String {
        var escaped = false
        var result = ""
        for character in value {
            if escaped {
                result.append(character)
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else {
                result.append(character)
            }
        }
        if escaped { result.append("\\") }
        return result
    }

    func edit(_ bookmark: BookmarkNode, title: String, address: String) throws {
        let latest = try BookmarkFile(id)
        guard latest.isWritable else { throw Problem.readOnly }
        let link = try Self.markdownLink(title: title, address: address)
        let ranges = latest.lineRanges
        guard ranges.indices.contains(bookmark.line) else { throw Problem.staleBookmark }
        let range = ranges[bookmark.line]
        let original = String(latest.text[range])
        guard let current = Self.bookmark(original, index: bookmark.line),
              current.title == bookmark.title, current.url == bookmark.url
        else { throw Problem.staleBookmark }
        let indentation = original.prefix(while: { $0 == " " || $0 == "\t" })
        let body = original.dropFirst(indentation.count)
        let bullet = body.hasPrefix("- ") || body.hasPrefix("* ") ? String(body.prefix(2)) : ""
        var updated = latest.text
        updated.replaceSubrange(range, with: "\(indentation)\(bullet)\(link)")
        try updated.write(to: id, atomically: true, encoding: .utf8)
    }
    func add(to folder: BookmarkNode, title: String, address: String) throws {
        try add(to: folder, bookmarks: [(title, address)])
    }

    func add(to folder: BookmarkNode, bookmarks: [(title: String, address: String)]) throws {
        guard !bookmarks.isEmpty else { return }
        let links = try bookmarks.map { "- " + (try Self.markdownLink(title: $0.title, address: $0.address)) }
        let latest = try BookmarkFile(id)
        let target = try latest.resolve(folder, in: root).node
        let directSection = target.children?.prefix(while: { $0.children == nil })
        let anchor = directSection?.last?.line ?? target.line
        let ending = latest.text.first(where: \.isNewline).map(String.init) ?? "\n"
        try latest.insert(links.joined(separator: ending), after: anchor)
    }

    static func folderTitle(_ name: String) throws -> String {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !title.contains(where: \.isNewline),
              !title.contains("\0") else { throw Problem.invalidFolder }
        return title
    }

    func addFolder(to folder: BookmarkNode, title: String) throws {
        let title = try Self.folderTitle(title)
        let latest = try BookmarkFile(id)
        let target = try latest.resolve(folder, in: root).node
        let level = latest.headingLevel(at: target.line)
        guard target.children?.contains(where: { $0.children != nil && $0.title == title }) != true else {
            throw Problem.duplicateFolder
        }
        // A deeper Markdown heading belongs to the preceding folder until one of
        // equal or shallower depth appears.
        let ranges = latest.lineRanges
        let nextFolder = ranges.indices.dropFirst(target.line + 1).first { line in
            let nextLevel = Self.headingLevel(in: latest.text[ranges[line]])
            return nextLevel > 0 && nextLevel <= level
        }
        var anchor = (nextFolder ?? ranges.count) - 1
        while anchor > target.line && latest.text[ranges[anchor]].allSatisfy(\.isWhitespace) {
            anchor -= 1
        }
        try latest.insert(String(repeating: "#", count: level + 1) + " " + title, after: anchor)
    }

    func renameFolder(_ folder: BookmarkNode, title: String) throws {
        let title = try Self.folderTitle(title)
        let latest = try BookmarkFile(id)
        let (target, parent) = try latest.resolve(folder, in: root)
        guard target.title != title else { return }
        guard parent?.children?.contains(where: { $0.children != nil && $0.title == title }) != true else {
            throw Problem.duplicateFolder
        }

        let heading = String(repeating: "#", count: latest.headingLevel(at: target.line)) + " " + title
        var updated = latest.text
        if updated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let ending = updated.first(where: \.isNewline).map(String.init) ?? "\n"
            updated = heading + ending + updated
        } else {
            updated.replaceSubrange(latest.lineRanges[target.line], with: heading)
        }
        try updated.write(to: id, atomically: true, encoding: .utf8)
    }

    private func resolve(_ folder: BookmarkNode, in previousRoot: BookmarkNode) throws -> (node: BookmarkNode, parent: BookmarkNode?) {
        guard isWritable else { throw Problem.readOnly }
        guard let path = Self.folderPath(to: folder.line, in: previousRoot),
              path.first == root.title else { throw Problem.staleFolder }
        var target = root
        var parent: BookmarkNode?
        for title in path.dropFirst() {
            let matches = target.children?.filter { $0.children != nil && $0.title == title } ?? []
            guard matches.count == 1, let match = matches.first else { throw Problem.staleFolder }
            parent = target
            target = match
        }
        return (target, parent)
    }

    private func headingLevel(at line: Int) -> Int {
        if line == 0 { return 1 }
        return Self.headingLevel(in: text[lineRanges[line]])
    }

    private static func headingLevel(in contents: Substring) -> Int {
        let level = contents.prefix(while: { $0 == "#" }).count
        return level >= 2 && contents.dropFirst(level).hasPrefix(" ") ? level : 0
    }

    private func insert(_ item: String, after line: Int) throws {
        let ending = text.first(where: \.isNewline).map(String.init) ?? "\n"
        var updated = text
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            updated = "# " + root.title + ending + item + ending + text
        } else {
            updated.insert(contentsOf: ending + item, at: lineRanges[line].upperBound)
        }
        try updated.write(to: id, atomically: true, encoding: .utf8)
    }

    private static func folderPath(to line: Int, in folder: BookmarkNode) -> [String]? {
        guard let children = folder.children else { return nil }
        if folder.line == line { return [folder.title] }
        for child in children {
            if let path = folderPath(to: line, in: child) { return [folder.title] + path }
        }
        return nil
    }

    private var lineRanges: [Range<String.Index>] {
        var ranges: [Range<String.Index>] = []
        var start = text.startIndex
        for index in text.indices where text[index].isNewline {
            ranges.append(start..<index)
            start = text.index(after: index)
        }
        ranges.append(start..<text.endIndex)
        return ranges
    }

    static func markdownLink(title: String, address: String) throws -> String {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !title.contains(where: \.isNewline),
              let url = Self.bookmarkURL(address.trimmingCharacters(in: .whitespacesAndNewlines))
        else { throw Problem.invalidBookmark }
        let escaped = title.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "[", with: "\\[")
            .replacingOccurrences(of: "]", with: "\\]")
        return "[\(escaped)](\(url.absoluteString))"
    }

    func delete(_ bookmark: BookmarkNode) throws {
        let latest = try BookmarkFile(id)
        guard latest.isWritable else { throw Problem.readOnly }
        let ranges = latest.lineRanges
        guard ranges.indices.contains(bookmark.line),
              let current = Self.bookmark(String(latest.text[ranges[bookmark.line]]), index: bookmark.line),
              current.title == bookmark.title, current.url == bookmark.url
        else { throw Problem.staleBookmark }
        var updated = latest.text
        updated.removeSubrange(latest.block(bookmark.line..<(bookmark.line + 1), ranges: ranges))
        try updated.write(to: id, atomically: true, encoding: .utf8)
    }

    func deleteFolder(_ folder: BookmarkNode) throws {
        guard folder.line > 0 else { throw Problem.staleFolder }
        let latest = try BookmarkFile(id)
        let target = try latest.resolve(folder, in: root).node
        let ranges = latest.lineRanges
        let end = latest.folderEnd(target, ranges: ranges)
        var updated = latest.text
        updated.removeSubrange(latest.block(target.line..<end, ranges: ranges))
        try updated.write(to: id, atomically: true, encoding: .utf8)
    }

    func move(
        _ node: BookmarkNode, to destination: BookmarkFile, parent: BookmarkNode,
        before sibling: BookmarkNode?, completingRootMove: (() throws -> Void)? = nil
    ) throws {
        let sameFile = id == destination.id
        if node.line == 0 {
            guard !sameFile, sibling == nil, completingRootMove != nil else { throw Problem.invalidMove }
            guard parent.children?.contains(where: { $0.children != nil && $0.title == node.title }) != true else {
                throw Problem.duplicateFolder
            }
        }
        let source = try BookmarkFile(id)
        let target = sameFile ? source : try BookmarkFile(destination.id)
        guard target.isWritable, node.line == 0 || source.isWritable else { throw Problem.readOnly }
        guard source.text == text, target.text == destination.text else { throw Problem.staleMove }

        let sourceRanges = source.lineRanges
        let sourceEnd = node.children == nil ? node.line + 1 : source.folderEnd(node, ranges: sourceRanges)
        let sourceLines = node.line..<sourceEnd
        let sourceBlock = source.block(sourceLines, ranges: sourceRanges)
        let targetRanges = sameFile ? sourceRanges : target.lineRanges
        let insertion: Int
        var levelShift = 0
        if node.children != nil {
            let level = target.headingLevel(at: parent.line) + 1
            if let sibling, sibling.children == nil { throw Problem.invalidMove }
            levelShift = (sibling.map { target.headingLevel(at: $0.line) } ?? level) - source.headingLevel(at: node.line)
            insertion = sibling?.line ?? target.folderEnd(parent, ranges: targetRanges)
        } else {
            let firstChildFolder = parent.children?.first { $0.children != nil }
            insertion = (sibling?.children == nil ? sibling?.line : nil) ?? firstChildFolder?.line ?? target.folderEnd(parent, ranges: targetRanges)
        }
        if sameFile {
            if sourceLines.contains(parent.line) { throw Problem.invalidMove }
            if insertion > sourceLines.lowerBound && insertion < sourceEnd { return }
            if (insertion == sourceLines.lowerBound || insertion == sourceEnd) && levelShift == 0 { return }
        }

        let ending = target.text.first(where: \.isNewline).map(String.init) ?? "\n"
        var addition: String
        if node.line == 0 && source.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            addition = String(repeating: "#", count: levelShift + 1) + " " + node.title
        } else {
            addition = try source.shiftedLines(sourceLines, ranges: sourceRanges, by: levelShift)
                .joined(separator: ending)
        }
        let offset = insertion < targetRanges.count ? targetRanges[insertion].lowerBound : target.text.endIndex
        if offset != target.text.startIndex, target.text[..<offset].last?.isNewline != true {
            addition = ending + addition
        }
        if offset != target.text.endIndex || target.text.last?.isNewline == true {
            addition += ending
        }
        var updatedSource = source.text
        if sameFile {
            if offset >= sourceBlock.upperBound {
                updatedSource.insert(contentsOf: addition, at: offset)
                updatedSource.removeSubrange(sourceBlock)
            } else {
                updatedSource.removeSubrange(sourceBlock)
                updatedSource.insert(contentsOf: addition, at: offset)
            }
            try updatedSource.write(to: source.id, atomically: true, encoding: .utf8)
        } else {
            var updatedTarget = target.text
            if target.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                updatedTarget = "# " + target.root.title + ending + addition + ending
            } else {
                updatedTarget.insert(contentsOf: addition, at: offset)
            }
            try updatedTarget.write(to: target.id, atomically: true, encoding: .utf8)
            do {
                if let completingRootMove {
                    try completingRootMove()
                } else {
                    updatedSource.removeSubrange(sourceBlock)
                    try updatedSource.write(to: source.id, atomically: true, encoding: .utf8)
                }
            } catch {
                do {
                    try target.text.write(to: target.id, atomically: true, encoding: .utf8)
                } catch {
                    throw Problem.partialMove
                }
                throw error
            }
        }
    }

    func promote(_ folder: BookmarkNode, in subscriptions: Subscriptions, before destination: URL?) throws {
        guard folder.line > 0, folder.children != nil else { throw Problem.invalidMove }
        let latest = try BookmarkFile(id)
        guard latest.isWritable else { throw Problem.readOnly }
        guard latest.text == text else { throw Problem.staleMove }
        let title = try Self.folderTitle(folder.title)
        let ranges = latest.lineRanges
        let lines = folder.line..<latest.folderEnd(folder, ranges: ranges)
        let ending = latest.text.first(where: \.isNewline).map(String.init) ?? "\n"
        let markdown = try latest.shiftedLines(lines, ranges: ranges, by: 1 - latest.headingLevel(at: folder.line), minimumLevel: 1)
            .joined(separator: ending) + ending
        var remaining = latest.text
        remaining.removeSubrange(latest.block(lines, ranges: ranges))

        try subscriptions.addFile(named: title, markdown: markdown, before: destination) {
            let current = try BookmarkFile(id)
            guard current.isWritable else { throw Problem.readOnly }
            guard current.text == latest.text else { throw Problem.staleMove }
            try remaining.write(to: id, atomically: true, encoding: .utf8)
        }
    }

    private func shiftedLines(
        _ lines: Range<Int>, ranges: [Range<String.Index>], by shift: Int, minimumLevel: Int = 2
    ) throws -> [String] {
        try lines.map { line in
            let contents = text[ranges[line]]
            let level = line == 0 ? 1 : Self.headingLevel(in: contents)
            guard shift != 0, level != 0 else { return String(contents) }
            guard level + shift >= minimumLevel else { throw Problem.invalidMove }
            return String(repeating: "#", count: level + shift) + contents.dropFirst(level)
        }
    }

    private func folderEnd(_ folder: BookmarkNode, ranges: [Range<String.Index>]) -> Int {
        let level = headingLevel(at: folder.line)
        let nextFolder = ranges.indices.dropFirst(folder.line + 1).first { line in
            let next = Self.headingLevel(in: text[ranges[line]])
            return next > 0 && next <= level
        }
        var end = nextFolder ?? ranges.count
        while end > folder.line + 1 && text[ranges[end - 1]].allSatisfy(\.isWhitespace) {
            end -= 1
        }
        return end
    }

    private func block(_ lines: Range<Int>, ranges: [Range<String.Index>]) -> Range<String.Index> {
        let end = lines.upperBound < ranges.count ? ranges[lines.upperBound].lowerBound : text.endIndex
        return ranges[lines.lowerBound].lowerBound..<end
    }

}
