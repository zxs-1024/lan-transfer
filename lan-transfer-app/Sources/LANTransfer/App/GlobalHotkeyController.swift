import AppKit
import Carbon.HIToolbox
import Foundation
import LANTransferCore

extension GlobalHotkeyBinding {
    var cocoaModifierFlags: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if (modifiers & Self.modifierCommand) != 0 { flags.insert(.command) }
        if (modifiers & Self.modifierShift) != 0 { flags.insert(.shift) }
        if (modifiers & Self.modifierOption) != 0 { flags.insert(.option) }
        if (modifiers & Self.modifierControl) != 0 { flags.insert(.control) }
        return flags
    }

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var result: UInt32 = 0
        let clean = flags.intersection(.deviceIndependentFlagsMask)
        if clean.contains(.command) { result |= Self.modifierCommand }
        if clean.contains(.shift) { result |= Self.modifierShift }
        if clean.contains(.option) { result |= Self.modifierOption }
        if clean.contains(.control) { result |= Self.modifierControl }
        return result
    }

    static func from(event: NSEvent) -> GlobalHotkeyBinding {
        GlobalHotkeyBinding(
            keyCode: UInt32(event.keyCode),
            modifiers: carbonModifiers(from: event.modifierFlags)
        )
    }
}

@MainActor
final class GlobalHotkeyController {
    private static let signature: OSType = 0x4C4E5452 // 'LNTR'

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [GlobalHotkeyAction: EventHotKeyRef] = [:]
    private var currentConfig: GlobalHotkeyConfiguration = .default
    private var isSuspended = false
    private let onTrigger: (GlobalHotkeyAction) -> Void

    init(onTrigger: @escaping (GlobalHotkeyAction) -> Void) {
        self.onTrigger = onTrigger
        installEventHandler()
    }

    deinit {
        for ref in hotKeyRefs.values {
            UnregisterEventHotKey(ref)
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }

    @discardableResult
    func apply(_ configuration: GlobalHotkeyConfiguration) -> Set<GlobalHotkeyAction> {
        currentConfig = configuration
        guard !isSuspended else { return [] }
        return reregisterAll()
    }

    func setSuspended(_ suspended: Bool) -> Set<GlobalHotkeyAction> {
        guard isSuspended != suspended else { return [] }
        isSuspended = suspended
        if suspended {
            unregisterAll()
            return []
        } else {
            return reregisterAll()
        }
    }

    func unregisterAll() {
        for ref in hotKeyRefs.values {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
    }

    private func installEventHandler() {
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let userData = Unmanaged.passUnretained(self).toOpaque()
        let callback: EventHandlerUPP = { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard status == noErr, hotKeyID.signature == GlobalHotkeyController.signature else {
                return OSStatus(eventNotHandledErr)
            }
            let controller = Unmanaged<GlobalHotkeyController>.fromOpaque(userData).takeUnretainedValue()
            let rawID = hotKeyID.id
            Task { @MainActor in
                controller.dispatchHotKey(id: rawID)
            }
            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventSpec,
            userData,
            &eventHandlerRef
        )
    }

    private func dispatchHotKey(id: UInt32) {
        guard !isSuspended, currentConfig.isEnabled else { return }
        if let action = GlobalHotkeyAction.allCases.first(where: { $0.carbonID == id }) {
            onTrigger(action)
        }
    }

    private func reregisterAll() -> Set<GlobalHotkeyAction> {
        unregisterAll()
        guard currentConfig.isEnabled else { return [] }

        var conflicts = Set<GlobalHotkeyAction>()
        for action in GlobalHotkeyAction.allCases {
            guard let binding = currentConfig.binding(for: action), binding.isValid else {
                continue
            }
            let hotKeyID = EventHotKeyID(signature: Self.signature, id: action.carbonID)
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(
                binding.keyCode,
                binding.modifiers,
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &ref
            )
            if status == noErr, let ref {
                hotKeyRefs[action] = ref
            } else {
                conflicts.insert(action)
            }
        }
        return conflicts
    }
}
