import Foundation

struct Input {
    let id: UInt32
    let uid: String
    let name: String
    let builtIn: Bool

    static func target(in inputs: [Input], uid: String?) -> (input: Input, fallback: Bool)? {
        if let uid, let selected = inputs.first(where: { $0.uid == uid }) {
            return (selected, false)
        }
        let builtIn = inputs.first { $0.uid == "BuiltInMicrophoneDevice" }
            ?? inputs.first { $0.builtIn }
        return builtIn.map { ($0, uid != nil) }
    }
}

struct Pinning {
    // The first check is synchronous. Delays are relative to the start of the settling pass.
    static let retryMilliseconds = [250, 750, 2000]
    static let pauseSeconds = 30
    private var writes: [TimeInterval] = []

    mutating func allowWrite(at now: TimeInterval) -> Bool {
        writes.removeAll { now - $0 >= 10 }
        guard writes.count < 8 else { return false }
        writes.append(now)
        return true
    }
}

#if PIN_TESTS
runTests()
#else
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

@MainActor
private extension Input {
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

private enum UI {
    static let russian = Locale.preferredLanguages.first?.hasPrefix("ru") == true

    static func text(_ ru: String, _ en: String) -> String {
        russian ? ru : en
    }

    static let starting = text("Запуск…", "Starting…")
    static let paused = text("Фиксация на паузе", "Pinning paused")
    static let conflict = text(
        "Конфликт: другая программа меняет вход, фиксация приостановлена на \(Pinning.pauseSeconds) с",
        "Conflict: another app is changing the input. Pinning paused for \(Pinning.pauseSeconds) seconds")
    static let monitoringError = text("Не удалось отслеживать аудиовход", "Could not monitor audio input")
    static let builtInMissing = text("Встроенный микрофон недоступен", "Built-in microphone unavailable")
    static let selectedMissing = text("Выбранный микрофон недоступен", "Selected microphone unavailable")
    static let unverified = text("Не удалось подтвердить смену входа", "Could not verify input change")
    static let pause = text("Приостановить фиксацию", "Pause pinning")
    static let resume = text("Возобновить фиксацию", "Resume pinning")
    static let automatic = text("Встроенный микрофон (авто)", "Built-in Microphone (auto)")
    static let unavailable = text("недоступен", "unavailable")
    static let login = text("Запускать при входе", "Launch at Login")
    static let settings = text("Разрешить автозапуск в настройках", "Allow launch at login in Settings")
    static let loginError = text("Не удалось изменить автозапуск", "Could not change launch at login")
    static let quit = text("Выйти из SteadyMic", "Quit SteadyMic")
    static let accessibility = text("SteadyMic — фиксация микрофона", "SteadyMic — microphone pinning")

    static func pinned(_ name: String, fallback: Bool) -> String {
        if fallback {
            return text("Выбранный микрофон недоступен, используется встроенный: \(name)",
                        "Pinned microphone unavailable, using built-in: \(name)")
        }
        return text("Закреплён: \(name)", "Pinned: \(name)")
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
    private var inputs: [Input] = []
    private var pinning = Pinning()
    private var generation = 0
    private var conflict = false
    private var expectedInput: AudioObjectID?
    private var updatePending = false
    private var displayedEnabled: Bool?
    private var status = UI.starting

    func applicationDidFinishLaunching(_ notification: Notification) {
        defaults.register(defaults: ["enabled": true])
        item.menu = menu
        menu.delegate = self
        let callback: AudioObjectPropertyListenerBlock = { [weak self] count, properties in
            let changes = UnsafeBufferPointer(start: properties, count: Int(count))
            let devicesChanged = changes.contains { $0.mSelector == kAudioHardwarePropertyDevices }
            MainActor.assumeIsolated { self?.scheduleUpdate(devicesChanged: devicesChanged) }
        }
        listener = callback
        for selector in selectors {
            var property = address(selector)
            if AudioObjectAddPropertyListenerBlock(system, &property, .main, callback) == noErr {
                subscribed.append(selector)
            }
        }
        settle()
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard let listener else { return }
        for selector in subscribed {
            var property = address(selector)
            AudioObjectRemovePropertyListenerBlock(system, &property, .main, listener)
        }
    }

    private func currentInput() -> AudioObjectID? {
        var id = AudioObjectID(kAudioObjectUnknown)
        return read(system, kAudioHardwarePropertyDefaultInputDevice, into: &id) ? id : nil
    }

    private func scheduleUpdate(devicesChanged: Bool) {
        guard defaults.bool(forKey: "enabled"), !conflict else { return }
        guard !updatePending else { return }
        // Only suppress acknowledgements of writes we already verified.
        if !devicesChanged, let expectedInput, currentInput() == expectedInput {
            self.expectedInput = nil
            return
        }
        // Invalidate retries immediately, then coalesce the burst on the main queue.
        invalidatePending()
        updatePending = true
        let token = generation
        DispatchQueue.main.async { [weak self] in
            guard let self, self.generation == token else { return }
            self.settle()
        }
    }

    private func invalidatePending() {
        generation += 1
        updatePending = false
        expectedInput = nil
    }

    private func settle() {
        invalidatePending()
        let token = generation
        guard defaults.bool(forKey: "enabled") else {
            show(UI.paused)
            return
        }
        let start = DispatchTime.now()
        apply()
        guard generation == token else { return }
        for delay in Pinning.retryMilliseconds {
            DispatchQueue.main.asyncAfter(deadline: start + .milliseconds(delay)) { [weak self] in
                guard let self, self.generation == token else { return }
                self.apply()
            }
        }
    }

    private func pauseForConflict() {
        conflict = true
        invalidatePending()
        let token = generation
        show(UI.conflict)
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(Pinning.pauseSeconds)) { [weak self] in
            guard let self, self.generation == token else { return }
            self.restart()
        }
    }

    private func restart() {
        conflict = false
        pinning = Pinning()
        settle()
    }

    private func show(_ message: String, current: AudioObjectID? = nil) {
        status = message
        let enabled = defaults.bool(forKey: "enabled") && !conflict
        if displayedEnabled != enabled {
            let symbol = enabled ? "mic" : "mic.slash"
            item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: UI.accessibility)
            displayedEnabled = enabled
        }
        let input = inputs.first { $0.id == current }
        let detail = input.map { UI.text("Вход: \($0.name)", "Input: \($0.name)") }
        let toolTip = [status, detail].compactMap { $0 }.joined(separator: "\n")
        if item.button?.toolTip != toolTip { item.button?.toolTip = toolTip }
    }

    private func apply() {
        inputs = Input.available()
        var current = currentInput()
        let uid = defaults.string(forKey: "inputUID")
        if let uid, let pinned = inputs.first(where: { $0.uid == uid }),
           defaults.string(forKey: "inputName") != pinned.name {
            defaults.set(pinned.name, forKey: "inputName")
        }
        guard subscribed.count == selectors.count else {
            show(UI.monitoringError, current: current)
            return
        }
        guard let target = Input.target(in: inputs, uid: uid) else {
            show(uid == nil ? UI.builtInMissing : UI.selectedMissing, current: current)
            return
        }
        if current != target.input.id {
            guard pinning.allowWrite(at: ProcessInfo.processInfo.systemUptime) else {
                pauseForConflict()
                return
            }
            var property = address(kAudioHardwarePropertyDefaultInputDevice)
            var next = target.input.id
            expectedInput = nil
            let result = AudioObjectSetPropertyData(system, &property, 0, nil,
                                                    UInt32(MemoryLayout<AudioObjectID>.size), &next)
            current = currentInput()
            guard result == noErr else {
                show(UI.text("Ошибка CoreAudio: \(result)", "CoreAudio error: \(result)"), current: current)
                return
            }
            guard current == target.input.id else {
                show(UI.unverified, current: current)
                return
            }
            expectedInput = target.input.id
        }
        show(UI.pinned(target.input.name, fallback: target.fallback), current: current)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        inputs = Input.available()
        menu.removeAllItems()
        let heading = NSMenuItem(title: status, action: nil, keyEquivalent: "")
        heading.isEnabled = false
        menu.addItem(heading)
        let enabled = defaults.bool(forKey: "enabled")
        add(enabled && !conflict ? UI.pause : UI.resume,
            action: #selector(toggleEnabled))
        menu.addItem(.separator())

        let uid = defaults.string(forKey: "inputUID")
        add(UI.automatic, action: #selector(selectInput(_:))).state = uid == nil ? .on : .off
        for input in inputs {
            let entry = add(input.name, action: #selector(selectInput(_:)))
            entry.representedObject = input.uid
            entry.state = uid == input.uid ? .on : .off
        }

        if let uid, !inputs.contains(where: { $0.uid == uid }) {
            let name = defaults.string(forKey: "inputName") ?? uid
            let missing = NSMenuItem(title: "\(name) (\(UI.unavailable))", action: nil, keyEquivalent: "")
            missing.state = .on
            missing.isEnabled = false
            menu.addItem(missing)
        }

        menu.addItem(.separator())
        let service = SMAppService.mainApp
        let loginStatus = service.status
        let login = add(UI.login, action: #selector(toggleLogin))
        login.state = loginStatus == .enabled ? .on : .off
        if loginStatus == .requiresApproval {
            add(UI.settings, action: #selector(openLoginSettings))
        }
        add(UI.quit, action: #selector(quit))
    }

    @discardableResult
    private func add(_ title: String, action: Selector) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self
        menu.addItem(entry)
        return entry
    }

    @objc private func toggleEnabled() {
        defaults.set(conflict || !defaults.bool(forKey: "enabled"), forKey: "enabled")
        restart()
    }

    @objc private func selectInput(_ sender: NSMenuItem) {
        let uid = sender.representedObject as? String
        defaults.set(uid, forKey: "inputUID")
        if uid != nil {
            defaults.set(sender.title, forKey: "inputName")
        } else {
            defaults.removeObject(forKey: "inputName")
        }
        restart()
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
            alert.messageText = UI.loginError
            alert.informativeText = error.localizedDescription
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }

    @objc private func openLoginSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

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
#endif
