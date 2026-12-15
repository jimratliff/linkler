import AppKit
import ApplicationServices
import Darwin

@MainActor
enum BrowserCapture {
    enum Problem: LocalizedError {
        case unavailable, accessibility, automation(String), unsupportedURL, noTabs, inaccessibleTabs
        case waterfoxWindow(String), waterfoxURL(String?, String)

        var errorDescription: String? {
            switch self {
            case .unavailable: "Linkler couldn’t read an active browser tab."
            case .accessibility:
                BrowserCapture.permissionInstructions
            case .waterfoxWindow(let details):
                "Waterfox didn’t expose its front window to Linkler. Bring a normal Waterfox window forward and try again. macOS Accessibility returned \(details)."
            case .waterfoxURL(let displayed, let details):
                if let displayed, !displayed.isEmpty {
                    "Waterfox returned this address-bar text without a complete URL:\n\n\(displayed)"
                } else {
                    "Linkler could read the Waterfox window, but Waterfox returned no URL or readable address-bar text for the selected tab.\n\n\(details)"
                }
            case .automation(let detail): detail
            case .unsupportedURL: "The active tab must have an HTTP, HTTPS, or absolute file URL."
            case .noTabs: "The front browser window has no tabs with a supported URL."
            case .inaccessibleTabs: "Linkler couldn’t read the tabs in the front Waterfox window. Keep that window active and try again."
            }
        }
    }

    nonisolated static var permissionPane: String {
        if #available(macOS 27.3, *) { return "System & App Protection Override" }
        if #available(macOS 27, *) { return "Device Control & Data Access" }
        return "Accessibility"
    }

    nonisolated static var permissionInstructions: String {
        if #available(macOS 27.3, *) {
            return "macOS still reports that Waterfox access is unavailable. If you already allowed temporary access, set Waterfox to At Any Time for Linkler under System Settings → Privacy & Security → System & App Protection Override, then quit and reopen Linkler."
        }
        return "Allow Linkler in System Settings → Privacy & Security → \(permissionPane), then try again."
    }

    // Support the newer runtime without requiring the macOS 27.3 SDK to build.
    private static let targetTrustKey: CFString? = {
        guard #available(macOS 27.3, *),
              let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "kAXTrustedCheckOptionTargetBundleIdentifier")
        else { return nil }
        return symbol.assumingMemoryBound(to: CFString?.self).pointee
    }()

    static func supports(_ bundleID: String) -> Bool {
        switch bundleID {
        case "com.apple.safari", "com.google.chrome", "net.imput.helium", "net.waterfox.waterfox": true
        default: false
        }
    }

    typealias Page = (title: String, url: URL)

    static func currentPage(in browser: NSRunningApplication) async throws -> Page {
        let id = try browserID(browser)
        if id == "net.waterfox.waterfox" {
            let window = try await authorizedWaterfoxWindow(browser)
            do {
                return try waterfoxPage(in: window)
            } catch Problem.waterfoxURL {
                try await Task.sleep(for: .milliseconds(400))
                return try waterfoxPage(in: waterfoxWindow(pid: browser.processIdentifier))
            }
        }

        let tab = id == "com.apple.safari" ? "current tab" : "active tab"
        let title = id == "com.apple.safari" ? "name" : "title"
        let result = try runScript(in: id, commands: """
            if (count of windows) is 0 then return {}
            set browserTab to \(tab) of front window
            return {URL of browserTab, \(title) of browserTab}
            """)
        guard let address = result.atIndex(1)?.stringValue else { throw Problem.unavailable }
        return try page(address: address, title: result.atIndex(2)?.stringValue)
    }

    static func windowPages(in browser: NSRunningApplication) async throws -> (pages: [Page], skipped: Int) {
        let id = try browserID(browser)
        if id == "net.waterfox.waterfox" { return try await waterfoxPages(browser) }

        let title = id == "com.apple.safari" ? "name" : "title"
        let result = try runScript(in: id, commands: """
            if (count of windows) is 0 then return {}
            set pageList to {}
            repeat with browserTab in (every tab of front window)
                try
                    set end of pageList to {URL of browserTab, \(title) of browserTab}
                on error
                    set end of pageList to {}
                end try
            end repeat
            return pageList
            """)
        guard result.numberOfItems > 0 else { throw Problem.noTabs }
        let pages = (1...result.numberOfItems).compactMap { index -> Page? in
            guard let entry = result.atIndex(index), let address = entry.atIndex(1)?.stringValue else { return nil }
            return try? page(address: address, title: entry.atIndex(2)?.stringValue)
        }
        guard !pages.isEmpty else { throw Problem.noTabs }
        return (pages, result.numberOfItems - pages.count)
    }

    private static func browserID(_ browser: NSRunningApplication) throws -> String {
        guard !browser.isTerminated, let id = browser.bundleIdentifier?.lowercased(), supports(id) else {
            throw Problem.unavailable
        }
        return id
    }

    private static func runScript(in id: String, commands: String) throws -> NSAppleEventDescriptor {
        let appID = switch id {
        case "com.apple.safari": "com.apple.Safari"
        case "com.google.chrome": "com.google.Chrome"
        default: "net.imput.helium"
        }
        let script = NSAppleScript(source: """
            tell application id "\(appID)"
                \(commands)
            end tell
            """)
        var error: NSDictionary?
        let result = script?.executeAndReturnError(&error)
        if let error {
            throw Problem.automation(error[NSAppleScript.errorMessage] as? String ?? error.description)
        }
        guard let result else { throw Problem.unavailable }
        return result
    }

    private static func page(address: String, title: String?) throws -> (title: String, url: URL) {
        guard let url = BookmarkFile.bookmarkURL(address) else { throw Problem.unsupportedURL }
        let title = title?.split(whereSeparator: \.isWhitespace).joined(separator: " ") ?? ""
        return (title.isEmpty ? url.absoluteString : title, url)
    }

    private static func waterfoxWindow(pid: pid_t) throws -> AXUIElement {
        // On macOS 27.3 the actual query is evaluated against the target app's grant.
        if #unavailable(macOS 27.3) {
            guard AXIsProcessTrusted() else { throw Problem.accessibility }
        }
        let app = AXUIElementCreateApplication(pid)
        // Gecko initializes the browser accessibility tree when a client reads the app’s role.
        var role: CFTypeRef?
        let roleStatus = AXUIElementCopyAttributeValue(app, kAXRoleAttribute as CFString, &role)
        if roleStatus == .apiDisabled { throw Problem.accessibility }
        var results: [(name: String, status: AXError)] = []
        for name in [kAXFocusedWindowAttribute, kAXMainWindowAttribute, kAXWindowsAttribute] {
            var value: CFTypeRef?
            let status = AXUIElementCopyAttributeValue(app, name as CFString, &value)
            if status == .apiDisabled { throw Problem.accessibility }
            if status == .success, let value {
                if CFGetTypeID(value) == AXUIElementGetTypeID() { return value as! AXUIElement }
                if let windows = value as? [AXUIElement], windows.count == 1 { return windows[0] }
            }
            results.append((name, status))
        }
        let details = results.map { "\($0.name): \($0.status.rawValue)" }.joined(separator: ", ")
        throw Problem.waterfoxWindow(details)
    }

    private static func authorizedWaterfoxWindow(_ browser: NSRunningApplication) async throws -> AXUIElement {
        let pid = browser.processIdentifier
        do {
            return try waterfoxWindow(pid: pid)
        } catch Problem.accessibility {
            guard #available(macOS 27.3, *) else { throw Problem.accessibility }
        }

        // The first denied query can open a system consent alert asynchronously.
        // Check the scoped grant without prompting again while that alert is open.
        if let targetTrustKey, let bundleID = browser.bundleIdentifier {
            let options = [targetTrustKey as String: bundleID] as CFDictionary
            for _ in 0..<60 {
                try await Task.sleep(for: .milliseconds(250))
                guard !browser.isTerminated else { throw Problem.unavailable }
                guard AXIsProcessTrustedWithOptions(options),
                      NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { continue }
                do {
                    return try waterfoxWindow(pid: pid)
                } catch Problem.accessibility {
                    continue
                }
            }
        } else {
            try await Task.sleep(for: .seconds(2))
        }

        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else {
            throw Problem.accessibility
        }
        return try waterfoxWindow(pid: pid)
    }

    private static func waterfoxPage(in window: AXUIElement) throws -> Page {
        let windowTitle = attribute(window, kAXTitleAttribute) as? String
        let title = windowTitle?.replacingOccurrences(of: " — Waterfox", with: "", options: .anchored.union(.backwards))
        if let address = findPageURL(in: window, remainingDepth: 24) ?? exactURLAttribute(window, kAXDocumentAttribute) {
            return try page(address: address, title: title)
        }

        let displayed = findAddress(in: window, remainingDepth: 24)
        if let exact = displayed?.exact { return try page(address: exact, title: title) }
        var children: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(window, kAXChildrenAttribute as CFString, &children)
        if status == .apiDisabled { throw Problem.accessibility }
        let details = status == .success
            ? "Window accessibility children: \((children as? [AXUIElement])?.count ?? 0)."
            : "Window accessibility children query returned \(status.rawValue)."
        throw Problem.waterfoxURL(displayed?.text, details)
    }

    private static func waterfoxPages(_ browser: NSRunningApplication) async throws -> (pages: [Page], skipped: Int) {
        var window = try await authorizedWaterfoxWindow(browser)
        var tabList = findTabs(in: window, remainingDepth: 24)
        if tabList == nil {
            try await Task.sleep(for: .milliseconds(400))
            window = try waterfoxWindow(pid: browser.processIdentifier)
            tabList = findTabs(in: window, remainingDepth: 24)
        }
        guard let tabs = tabList, let original = tabs.first(where: isSelected) else { throw Problem.inaccessibleTabs }

        var pages: [Page] = []
        var skipped = 0
        var changedTab = false
        defer {
            if changedTab, !isSelected(original) { AXUIElementPerformAction(original, kAXPressAction as CFString) }
        }
        for tab in tabs {
            if let address = exactURLAttribute(tab, kAXURLAttribute) {
                let title = attribute(tab, kAXTitleAttribute) as? String
                if let page = try? page(address: address, title: title) { pages.append(page) }
                else { skipped += 1 }
                continue
            }
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == browser.processIdentifier,
                  CFEqual(try waterfoxWindow(pid: browser.processIdentifier), window) else {
                throw Problem.inaccessibleTabs
            }
            if !isSelected(tab) {
                guard AXUIElementPerformAction(tab, kAXPressAction as CFString) == .success else {
                    throw Problem.inaccessibleTabs
                }
                changedTab = true
                var settled = false
                for _ in 0..<20 {
                    try await Task.sleep(for: .milliseconds(75))
                    if isSelected(tab) {
                        try await Task.sleep(for: .milliseconds(150))
                        settled = true
                        break
                    }
                }
                guard settled, isSelected(tab),
                      NSWorkspace.shared.frontmostApplication?.processIdentifier == browser.processIdentifier else {
                    throw Problem.inaccessibleTabs
                }
            }
            do {
                let current = try waterfoxPage(in: window)
                pages.append(current)
            } catch Problem.unsupportedURL {
                skipped += 1
            }
        }
        guard !pages.isEmpty else { throw Problem.noTabs }
        return (pages, skipped)
    }

    private static func isSelected(_ tab: AXUIElement) -> Bool {
        if let selected = attribute(tab, kAXSelectedAttribute) as? NSNumber { return selected.boolValue }
        return (attribute(tab, kAXValueAttribute) as? NSNumber)?.boolValue ?? false
    }

    private static func findTabs(in element: AXUIElement, remainingDepth: Int) -> [AXUIElement]? {
        guard remainingDepth > 0 else { return nil }
        let role = attribute(element, kAXRoleAttribute) as? String
        if role == "AXWebArea" { return nil }
        let children = childElements(of: element)
        if role == kAXTabGroupRole {
            if let tabs = attribute(element, kAXTabsAttribute) as? [AXUIElement], !tabs.isEmpty { return tabs }
            let tabs = children.filter { (attribute($0, kAXRoleAttribute) as? String) == kAXRadioButtonRole }
            if !tabs.isEmpty { return tabs }
        }
        for child in children {
            if let tabs = findTabs(in: child, remainingDepth: remainingDepth - 1) { return tabs }
        }
        return nil
    }

    private static func findPageURL(in element: AXUIElement, remainingDepth: Int) -> String? {
        guard remainingDepth > 0 else { return nil }
        let role = attribute(element, kAXRoleAttribute) as? String
        if role == "AXWebArea" || role == "AXDocument" {
            return exactURLAttribute(element, kAXURLAttribute)
                ?? exactURLAttribute(element, kAXDocumentAttribute)
        }
        for child in childElements(of: element) {
            if let url = findPageURL(in: child, remainingDepth: remainingDepth - 1) { return url }
        }
        return nil
    }

    private static func findAddress(in element: AXUIElement, remainingDepth: Int) -> (text: String?, exact: String?)? {
        guard remainingDepth > 0 else { return nil }
        let role = attribute(element, kAXRoleAttribute) as? String
        if role == "AXWebArea" || role == "AXDocument" { return nil }
        if role == kAXTextFieldRole || role == kAXComboBoxRole {
            let identifiers = [kAXIdentifierAttribute, "AXDOMIdentifier", kAXDescriptionAttribute, kAXTitleAttribute, "AXPlaceholderValue"]
                .compactMap { attribute(element, $0) as? String }
            if identifiers.contains(where: { ["urlbar", "urlbar-input", "search or enter address"].contains($0.lowercased()) }) {
                let text = attribute(element, kAXValueAttribute) as? String
                // Waterfox sometimes puts the untrimmed address in its tooltip.
                let exact = [kAXValueAttribute, kAXURLAttribute, kAXHelpAttribute]
                    .compactMap { exactURLAttribute(element, $0) }
                    .first { BookmarkFile.bookmarkURL($0) != nil }
                return (text, exact)
            }
        }
        for child in childElements(of: element) {
            if let address = findAddress(in: child, remainingDepth: remainingDepth - 1) { return address }
        }
        return nil
    }

    private static func childElements(of element: AXUIElement) -> [AXUIElement] {
        if let children = attribute(element, kAXChildrenAttribute) as? [AXUIElement], !children.isEmpty {
            return children
        }
        return attribute(element, kAXContentsAttribute) as? [AXUIElement] ?? []
    }

    private static func exactURLAttribute(_ element: AXUIElement, _ name: String) -> String? {
        let value = attribute(element, name)
        let address = (value as? URL)?.absoluteString ?? value as? String
        guard let address, let url = URL(string: address), url.scheme != nil else { return nil }
        return address
    }

    private static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }
}
