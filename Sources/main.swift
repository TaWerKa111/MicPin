import AppKit
import CoreAudio
import ServiceManagement

private let system = AudioObjectID(kAudioObjectSystemObject)

private func address(_ selector: AudioObjectPropertySelector,
                     scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
}

private func read<T>(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, into value: inout T) -> Bool {
    var property = address(selector)
    var size = UInt32(MemoryLayout<T>.size)
    return withUnsafeMutableBytes(of: &value) { bytes in
        AudioObjectGetPropertyData(id, &property, 0, nil, &size, bytes.baseAddress!) == noErr
    }
}

private struct Input {
    let id: AudioObjectID
    let uid: String
    let name: String
    let builtIn: Bool

    static func available() -> [Input] {
        var devices = address(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &devices, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.stride)
        let result = ids.withUnsafeMutableBytes { bytes in
            AudioObjectGetPropertyData(system, &devices, 0, nil, &size, bytes.baseAddress!)
        }
        guard result == noErr else { return [] }
        return ids.prefix(Int(size) / MemoryLayout<AudioObjectID>.stride).compactMap { id in
            var streams = address(kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeInput)
            var streamSize: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &streamSize) == noErr,
                  streamSize > 0 else { return nil }
            var uid: CFString = "" as CFString
            var name: CFString = "" as CFString
            var transport: UInt32 = 0
            guard read(id, kAudioDevicePropertyDeviceUID, into: &uid),
                  read(id, kAudioObjectPropertyName, into: &name) else { return nil }
            _ = read(id, kAudioDevicePropertyTransportType, into: &transport)
            return Input(id: id, uid: uid as String, name: name as String,
                         builtIn: transport == kAudioDeviceTransportTypeBuiltIn)
        }
    }
}

@MainActor
final class MicPin: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let defaults = UserDefaults.standard
    private let selectors = [kAudioHardwarePropertyDefaultInputDevice, kAudioHardwarePropertyDevices]
    private var listener: AudioObjectPropertyListenerBlock?
    private var subscribed: [AudioObjectPropertySelector] = []
    private var status = "Запуск…"

    func applicationDidFinishLaunching(_ notification: Notification) {
        defaults.register(defaults: ["enabled": true])
        item.menu = menu
        menu.delegate = self
        let callback: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            MainActor.assumeIsolated { self?.apply() }
        }
        listener = callback
        for selector in selectors {
            var property = address(selector)
            if AudioObjectAddPropertyListenerBlock(system, &property, .main, callback) == noErr {
                subscribed.append(selector)
            }
        }
        apply()
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard let listener else { return }
        for selector in subscribed {
            var property = address(selector)
            AudioObjectRemovePropertyListenerBlock(system, &property, .main, listener)
        }
    }

    private func apply() {
        let inputs = Input.available()
        let uid = defaults.string(forKey: "inputUID")
        let selected = uid.flatMap { value in inputs.first { $0.uid == value } }
        var current = AudioObjectID(kAudioObjectUnknown)
        let hasCurrent = read(system, kAudioHardwarePropertyDefaultInputDevice, into: &current)
        let currentInput = inputs.first { $0.id == current }
        let enabled = defaults.bool(forKey: "enabled")
        let target = uid == nil ? (inputs.first { $0.uid == "BuiltInMicrophoneDevice" }
                                  ?? inputs.first { $0.builtIn }) : selected

        if !enabled {
            status = "Фиксация на паузе"
        } else if subscribed.count != selectors.count {
            status = "Не удалось отслеживать аудиовход"
        } else if let target {
            if !hasCurrent || current != target.id {
                var property = address(kAudioHardwarePropertyDefaultInputDevice)
                var next = target.id
                let result = AudioObjectSetPropertyData(system, &property, 0, nil,
                                                        UInt32(MemoryLayout<AudioObjectID>.size), &next)
                status = result == noErr ? "Закреплён: \(target.name)" : "Ошибка CoreAudio: \(result)"
            } else {
                status = "Закреплён: \(target.name)"
            }
        } else {
            status = uid == nil ? "Встроенный микрофон недоступен" : "Выбранный микрофон недоступен"
        }

        let symbol = enabled ? "mic" : "mic.slash"
        item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "MicPin")
        item.button?.toolTip = [status, currentInput.map { "Вход: \($0.name)" }].compactMap { $0 }.joined(separator: "\n")
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        apply()
        menu.removeAllItems()
        let heading = NSMenuItem(title: status, action: nil, keyEquivalent: "")
        heading.isEnabled = false
        menu.addItem(heading)
        let enabled = defaults.bool(forKey: "enabled")
        add(enabled ? "Приостановить фиксацию" : "Возобновить фиксацию",
            action: #selector(toggleEnabled))
        menu.addItem(.separator())

        let uid = defaults.string(forKey: "inputUID")
        add("Встроенный микрофон (авто)", action: #selector(selectInput(_:))).state = uid == nil ? .on : .off
        for input in Input.available() {
            let entry = add(input.name, action: #selector(selectInput(_:)))
            entry.representedObject = input.uid
            entry.state = uid == input.uid ? .on : .off
        }

        menu.addItem(.separator())
        let service = SMAppService.mainApp
        let login = add("Запускать при входе", action: #selector(toggleLogin))
        login.state = service.status == .enabled ? .on : .off
        if service.status == .requiresApproval {
            add("Разрешить автозапуск в настройках", action: #selector(openLoginSettings))
        }
        add("Выйти из MicPin", action: #selector(quit))
    }

    @discardableResult
    private func add(_ title: String, action: Selector) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self
        menu.addItem(entry)
        return entry
    }

    @objc private func toggleEnabled() {
        defaults.set(!defaults.bool(forKey: "enabled"), forKey: "enabled")
        apply()
    }

    @objc private func selectInput(_ sender: NSMenuItem) {
        defaults.set(sender.representedObject as? String, forKey: "inputUID")
        apply()
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled: try service.unregister()
            case .requiresApproval: openLoginSettings()
            default: try service.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Не удалось изменить автозапуск"
            alert.informativeText = error.localizedDescription
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }

    @objc private func openLoginSettings() { SMAppService.openSystemSettingsLoginItems() }
    @objc private func quit() { NSApp.terminate(nil) }
}

if CommandLine.arguments.contains("--list-inputs") {
    for input in Input.available() { print("\(input.name)\t\(input.uid)") }
    exit(0)
}

let app = NSApplication.shared
let delegate = MicPin()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
