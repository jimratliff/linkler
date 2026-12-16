import Carbon
import SwiftUI

struct QuickBookmarkShortcut: Equatable {
    static let preference = "QuickBookmarkHotKey"
    static let defaultValue = "control+option+command+B"
    static let keys = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789").map(String.init)
    private static let codes: [Int] = [
        kVK_ANSI_A, kVK_ANSI_B, kVK_ANSI_C, kVK_ANSI_D, kVK_ANSI_E, kVK_ANSI_F, kVK_ANSI_G,
        kVK_ANSI_H, kVK_ANSI_I, kVK_ANSI_J, kVK_ANSI_K, kVK_ANSI_L, kVK_ANSI_M, kVK_ANSI_N,
        kVK_ANSI_O, kVK_ANSI_P, kVK_ANSI_Q, kVK_ANSI_R, kVK_ANSI_S, kVK_ANSI_T, kVK_ANSI_U,
        kVK_ANSI_V, kVK_ANSI_W, kVK_ANSI_X, kVK_ANSI_Y, kVK_ANSI_Z,
        kVK_ANSI_0, kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4,
        kVK_ANSI_5, kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9
    ]
    static let modifierNames = ["control", "option", "shift", "command"]
    private static let modifiers: [String: UInt32] = [
        "control": UInt32(controlKey), "option": UInt32(optionKey),
        "shift": UInt32(shiftKey), "command": UInt32(cmdKey)
    ]

    let key: String
    let modifiers: Set<String>
    var keyCode: UInt32 { UInt32(Self.codes[Self.keys.firstIndex(of: key)!]) }
    var flags: UInt32 { modifiers.reduce(0) { $0 | (Self.modifiers[$1] ?? 0) } }
    var preferenceValue: String { (Self.modifierNames.filter(modifiers.contains) + [key]).joined(separator: "+") }

    init?(_ value: String) {
        let parts = value.split(separator: "+", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        guard let key = parts.last?.uppercased(), Self.keys.contains(key) else { return nil }
        let names = parts.dropLast().map { $0.lowercased() }
        let modifiers = Set(names)
        guard names.count == modifiers.count, modifiers.isSubset(of: Self.modifierNames),
              modifiers.contains("command") || modifiers.contains("control") else { return nil }
        self.key = key
        self.modifiers = modifiers
    }
}

@MainActor @Observable
final class QuickBookmarkHotKey {
    @ObservationIgnored private var eventHandler: EventHandlerRef?
    @ObservationIgnored private var hotKey: EventHotKeyRef?
    @ObservationIgnored private var registered: QuickBookmarkShortcut?
    @ObservationIgnored private var registrationID: UInt32 = 0
    @ObservationIgnored private var action: (() -> Void)?
    private(set) var error: String?
    private(set) var configuredValue = QuickBookmarkShortcut.defaultValue

    func start(action: @escaping () -> Void) {
        self.action = action
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let result = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                           EventParamType(typeEventHotKeyID), nil,
                                           MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard status == noErr, id.signature == 0x4C4B4C52 else {
                return OSStatus(eventNotHandledErr)
            }
            MainActor.assumeIsolated {
                let owner = Unmanaged<QuickBookmarkHotKey>.fromOpaque(context).takeUnretainedValue()
                if owner.registrationID == id.id { owner.action?() }
            }
            return noErr
        }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), &eventHandler)
        guard result == noErr else {
            error = "Linkler couldn’t start the global shortcut."
            return
        }
        loadPreference()
    }

    func stop() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let eventHandler { RemoveEventHandler(eventHandler) }
        hotKey = nil
        eventHandler = nil
        registered = nil
        action = nil
    }

    func loadPreference() {
        let value = UserDefaults.standard.string(forKey: QuickBookmarkShortcut.preference) ?? QuickBookmarkShortcut.defaultValue
        guard configuredValue != value || registered == nil else { return }
        configuredValue = value
        _ = register(value)
    }

    func save(_ value: String) -> Bool {
        guard register(value) else { return false }
        let normalized = registered?.preferenceValue ?? value
        UserDefaults.standard.set(normalized, forKey: QuickBookmarkShortcut.preference)
        configuredValue = normalized
        return true
    }

    private func register(_ value: String) -> Bool {
        guard let shortcut = QuickBookmarkShortcut(value) else {
            error = "Use a letter or number and include Control or Command."
            return false
        }
        guard eventHandler != nil else { return false }
        if registered != shortcut {
            var replacement: EventHotKeyRef?
            let nextID = registrationID &+ 1
            let id = EventHotKeyID(signature: 0x4C4B4C52, id: nextID)
            let result = RegisterEventHotKey(shortcut.keyCode, shortcut.flags, id,
                                             GetApplicationEventTarget(), 0, &replacement)
            guard result == noErr, let replacement else {
                error = "This shortcut could not be registered. Try a different combination."
                return false
            }
            if let hotKey { UnregisterEventHotKey(hotKey) }
            hotKey = replacement
            registrationID = nextID
            registered = shortcut
        }
        error = nil
        return true
    }
}

struct QuickBookmarkSettings: View {
    let hotKey: QuickBookmarkHotKey
    @State private var key = "B"
    @State private var modifiers: Set<String> = ["control", "option", "command"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Form {
                Picker("Quick Bookmark Key", selection: $key) {
                    ForEach(QuickBookmarkShortcut.keys, id: \.self) { Text($0).tag($0) }
                }
                HStack {
                    ForEach(QuickBookmarkShortcut.modifierNames, id: \.self) { name in
                        Toggle(name.capitalized, isOn: Binding(
                            get: { modifiers.contains(name) },
                            set: { if $0 { modifiers.insert(name) } else { modifiers.remove(name) } }
                        ))
                    }
                }
            }
            Text("The global shortcut saves the active browser tab to \(Subscriptions.quickLinksName).")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let error = hotKey.error {
                Text(error)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button("Use Default") {
                    if hotKey.save(QuickBookmarkShortcut.defaultValue) { load() }
                }
                Spacer()
                Button("Save Shortcut") {
                    let value = (QuickBookmarkShortcut.modifierNames.filter(modifiers.contains) + [key]).joined(separator: "+")
                    if hotKey.save(value) { load() }
                }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 450)
        .onAppear {
            hotKey.loadPreference()
            load()
        }
    }

    private func load() {
        if let shortcut = QuickBookmarkShortcut(hotKey.configuredValue) {
            key = shortcut.key
            modifiers = shortcut.modifiers
        }
    }
}
