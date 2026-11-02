import AppKit
import Carbon.HIToolbox

/// ⌃⌥N from any app. Carbon hot keys need no Accessibility permission, unlike a global key monitor.
@MainActor
final class GlobalHotKey {
    static let shared = GlobalHotKey()
    var onPress: (() -> Void)?
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?

    func setEnabled(_ enabled: Bool) {
        if enabled { register() } else { unregister() }
    }

    private func register() {
        guard hotKeyRef == nil else { return }
        if handlerRef == nil {
            var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            // Carbon delivers hot-key events on the main thread.
            InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
                MainActor.assumeIsolated { GlobalHotKey.shared.onPress?() }
                return noErr
            }, 1, &pressed, nil, &handlerRef)
        }
        let id = EventHotKeyID(signature: OSType(0x5355_4D4C), id: 1) // "SUML"
        RegisterEventHotKey(UInt32(kVK_ANSI_N), UInt32(controlKey | optionKey), id, GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    private func unregister() {
        guard let hotKeyRef else { return }
        UnregisterEventHotKey(hotKeyRef)
        self.hotKeyRef = nil
    }
}
