import Foundation

struct BrowserBookmarkImport {
    let title: String
    let markdown: String
    let skipped: Int

    enum Problem: LocalizedError {
        case unrecognized, noBookmarks

        var errorDescription: String? {
            switch self {
            case .unrecognized: "Choose an HTML bookmark export from a browser."
            case .noBookmarks: "The export contains no HTTP, HTTPS, or file bookmarks to import."
            }
        }
    }

    private struct Folder {
        let title: String
        var links: [String] = []
        var children: [Folder] = []

        func markdown(level: Int) -> [String] {
            var lines = [String(repeating: "#", count: level) + " " + title] + links
            for child in children {
                lines.append("")
                lines.append(contentsOf: child.markdown(level: level + 1))
            }
            return lines
        }
    }

    init(file: URL) throws {
        title = try BookmarkFile.folderTitle(Self.singleLine(file.deletingPathExtension().lastPathComponent))
        let data = try Data(contentsOf: file)
        let document = try XMLDocument(data: data, options: [.documentTidyHTML, .nodeLoadExternalEntitiesNever])
        let lists = try document.nodes(forXPath: "//dl[not(ancestor::dl)]")
        guard !lists.isEmpty else { throw Problem.unrecognized }
        var skipped = 0
        var accepted = 0
        var root = Folder(title: title)
        for list in lists {
            let section = Self.readList(list, title: title, accepted: &accepted, skipped: &skipped)
            root.links.append(contentsOf: section.links)
            root.children.append(contentsOf: section.children)
        }
        guard accepted > 0 else { throw Problem.noBookmarks }
        markdown = root.markdown(level: 1).joined(separator: "\n") + "\n"
        self.skipped = skipped
    }

    private static func readList(_ list: XMLNode, title: String, accepted: inout Int, skipped: inout Int) -> Folder {
        var folder = Folder(title: title)
        var pendingTitle: String?

        func addEmptyFolder() {
            if let pendingTitle {
                folder.children.append(Folder(title: pendingTitle))
            }
            pendingTitle = nil
        }

        func visit(_ node: XMLNode) {
            guard node.kind == .element else { return }
            switch node.name?.lowercased() {
            case "h3":
                addEmptyFolder()
                let title = singleLine(node.stringValue ?? "")
                pendingTitle = title.isEmpty ? "Untitled Folder" : title
            case "a":
                addEmptyFolder()
                let address = (node as? XMLElement)?.attribute(forName: "href")?.stringValue ?? ""
                let label = singleLine(node.stringValue ?? "")
                if let link = try? BookmarkFile.markdownLink(title: label.isEmpty ? address : label, address: address) {
                    folder.links.append("- " + link)
                    accepted += 1
                } else {
                    skipped += 1
                }
            case "dl":
                let section = readList(node, title: pendingTitle ?? title, accepted: &accepted, skipped: &skipped)
                if pendingTitle == nil {
                    folder.links.append(contentsOf: section.links)
                    folder.children.append(contentsOf: section.children)
                } else {
                    folder.children.append(section)
                }
                pendingTitle = nil
            case "dt", "dd", "p":
                for child in node.children ?? [] { visit(child) }
            default:
                break
            }
        }

        for child in list.children ?? [] { visit(child) }
        addEmptyFolder()
        return folder
    }

    private static func singleLine(_ value: String) -> String {
        value.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
