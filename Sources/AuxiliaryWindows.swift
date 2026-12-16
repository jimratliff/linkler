import AppKit
import SwiftUI

@MainActor
final class AuxiliaryWindows {
    private var about: NSWindowController?
    private var settings: NSWindowController?

    func showAbout() {
        if about == nil { about = panel("About Linkler", content: AboutLinkler()) }
        show(about)
    }

    func showSettings(hotKey: QuickBookmarkHotKey, library: Library) {
        if settings?.window?.isVisible != true {
            settings = panel("Linkler Settings", content: TabView {
                ConfigurationSettings(library: library)
                    .tabItem { Label("Configuration", systemImage: "folder") }
                QuickBookmarkSettings(hotKey: hotKey)
                    .tabItem { Label("Shortcut", systemImage: "keyboard") }
            }
            .frame(minHeight: 245)
            .frame(width: 520))
        }
        show(settings)
    }

    func showHelp() {
        if !NSWorkspace.shared.open(URL(string: "https://github.com/jimratliff/Linkler#readme")!) {
            showError("Couldn’t Open Linkler Help", "macOS couldn’t open the Linkler README in your browser.")
        }
    }

    func showError(_ title: String, _ message: String, offerAccessibilitySettings: Bool = false) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        if offerAccessibilitySettings {
            alert.addButton(withTitle: "Open Privacy & Security Settings")
            alert.addButton(withTitle: "Cancel")
        }
        NSApp.activate()
        let response = alert.runModal()
        if offerAccessibilitySettings, response == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    private func panel<Content: SwiftUI.View>(_ title: String, content: Content) -> NSWindowController {
        let window = NSWindow(contentViewController: NSHostingController(rootView: content))
        window.title = title
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.collectionBehavior.insert(.fullScreenNone)
        window.center()
        return NSWindowController(window: window)
    }

    private func show(_ controller: NSWindowController?) {
        NSApp.activate()
        controller?.showWindow(nil)
        controller?.window?.makeKeyAndOrderFront(nil)
    }
}

private struct ConfigurationSettings: View {
    let library: Library
    @State private var path = ""
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Configuration Folder").font(.headline)
            HStack {
                TextField("Configuration folder path", text: $path)
                    .labelsHidden()
                Button("Choose…", action: chooseFolder)
            }
            Text("Linkler reads its subscription list and stores \(Subscriptions.quickLinksName) in this folder.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let error {
                Text(error)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button("Use Default") { path = Subscriptions.defaultPath }
                Spacer()
                Button("Apply", action: apply)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .onAppear { path = Subscriptions.configuredDirectory(.standard) }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.title = "Choose Configuration Folder"
        panel.prompt = "Choose"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        let expanded = (path as NSString).expandingTildeInPath
        if expanded.hasPrefix("/") { panel.directoryURL = URL(filePath: expanded, directoryHint: .isDirectory) }
        if panel.runModal() == .OK, let url = panel.url {
            path = url.path
            error = nil
        }
    }

    private func apply() {
        do {
            path = try library.setConfigurationFolder(path)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private struct AboutLinkler: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 72, height: 72)
                .accessibilityHidden(true)
            Text("Linkler").font(.title.bold())
            if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                Text("Version \(version)").foregroundStyle(.secondary)
            }
            Text("Copyright © 2026 Jim Ratliff")
            Text("Licensed under the MIT License.")
            Link("Linkler on GitHub", destination: URL(string: "https://github.com/jimratliff/Linkler")!)
            Divider()
            Text("Inspired by the functionality of Otto Bruni’s Bookmark Bar.")
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Link("Website", destination: URL(string: "https://www.8mobile.org/bookmarkbar/")!)
                Link("YouTube", destination: URL(string: "https://www.youtube.com/watch?v=bIzyYZa4hQo")!)
                Link("Mac App Store", destination: URL(string: "https://apps.apple.com/us/app/bookmark-bar-multi-browser/id6755682496")!)
            }
        }
        .padding(24)
        .frame(width: 390)
    }
}
