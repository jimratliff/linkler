import AppKit

@MainActor
enum BrowserWindow {
    enum Problem: LocalizedError {
        case unsupported(String), safari(String)

        var errorDescription: String? {
            switch self {
            case .unsupported(let id): "Opening a folder in one window is unavailable for \(id)."
            case .safari(let message): "Safari couldn’t open the window. \(message)"
            }
        }
    }

    static func open(_ urls: [URL], in id: String, appURL: URL) throws {
        let addresses = urls.map(\.absoluteString)
        guard let first = addresses.first else { return }
        switch id.lowercased() {
        case "com.apple.safari":
            let lines = addresses.dropFirst().map {
                "make new tab at end of tabs of targetWindow with properties {URL:" + literal($0) + "}"
            }.joined(separator: "\n")
            let script = NSAppleScript(source: """
                tell application id "com.apple.safari"
                    make new document with properties {URL:\(literal(first))}
                    set targetWindow to front window
                    \(lines)
                    activate
                end tell
                """)
            var failure: NSDictionary?
            script?.executeAndReturnError(&failure)
            if let failure {
                throw Problem.safari(failure[NSAppleScript.errorMessage] as? String ?? failure.description)
            }
        case "com.google.chrome", "net.imput.helium":
            try launch(appURL, arguments: ["--new-window"] + addresses)
        case "net.waterfox.waterfox":
            // Waterfox opens multiple positional URLs together in a new window.
            let arguments = addresses.count == 1 ? ["-new-window", first] : addresses
            try launch(appURL, arguments: arguments)
        default:
            throw Problem.unsupported(id)
        }
    }

    private static func launch(_ appURL: URL, arguments: [String]) throws {
        guard let executable = Bundle(url: appURL)?.executableURL else {
            throw Problem.unsupported(appURL.lastPathComponent)
        }
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        try process.run()
    }

    private static func literal(_ string: String) -> String {
        "\"" + string.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
}
