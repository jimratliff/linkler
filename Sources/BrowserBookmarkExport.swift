import Foundation

enum BrowserBookmarkExport {
    static func html(_ roots: [BookmarkNode]) -> String {
        var lines = [
            "<!DOCTYPE NETSCAPE-Bookmark-file-1>",
            "<META HTTP-EQUIV=\"Content-Type\" CONTENT=\"text/html; charset=UTF-8\">",
            "<TITLE>Bookmarks</TITLE>",
            "<H1>Bookmarks</H1>",
            "<DL><p>"
        ]
        for root in roots { append(root, depth: 1, to: &lines) }
        lines.append("</DL><p>")
        return lines.joined(separator: "\n") + "\n"
    }

    private static func append(_ node: BookmarkNode, depth: Int, to lines: inout [String]) {
        let indent = String(repeating: "    ", count: depth)
        let title = escape(node.title)
        if let url = node.url {
            lines.append("\(indent)<DT><A HREF=\"\(escape(url.absoluteString))\">\(title)</A>")
        } else {
            lines.append("\(indent)<DT><H3>\(title)</H3>")
            lines.append("\(indent)<DL><p>")
            for child in node.children ?? [] { append(child, depth: depth + 1, to: &lines) }
            lines.append("\(indent)</DL><p>")
        }
    }

    private static func escape(_ value: String) -> String {
        value.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }
}
