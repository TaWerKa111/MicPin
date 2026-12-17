func runTests() {
    let usb = Input(id: 1, uid: "USB", name: "Desk", builtIn: false)
    let mac = Input(id: 2, uid: "Mac", name: "Mac", builtIn: true)
    let known = Input(id: 3, uid: "BuiltInMicrophoneDevice", name: "Internal", builtIn: false)
    let bluetooth = Input(id: 4, uid: "Bluetooth", name: "Headset", builtIn: false)
    let inputs = [bluetooth, mac, known]

    let auto = Input.target(in: inputs, uid: nil)
    precondition(auto?.input.id == known.id && auto?.fallback == false)
    let missing = Input.target(in: inputs, uid: usb.uid)
    precondition(missing?.input.id == known.id && missing?.fallback == true)
    precondition(Input.target(in: [bluetooth, mac], uid: usb.uid)?.input.id == mac.id)
    precondition(Input.target(in: [bluetooth], uid: usb.uid) == nil)
    precondition(Input.target(in: [], uid: nil) == nil)
    let restored = Input.target(in: inputs + [usb], uid: usb.uid)
    precondition(restored?.input.id == usb.id && restored?.fallback == false)

    precondition(Pinning.retryMilliseconds == [250, 750, 2000])
    precondition(Pinning.pauseSeconds == 30)
    var window = Pinning()
    for second in 0..<8 {
        precondition(window.allowWrite(at: Double(second)))
    }
    precondition(!window.allowWrite(at: 9.99))
    precondition(window.allowWrite(at: 10))
    precondition(!window.allowWrite(at: 10.01))
    precondition(window.allowWrite(at: 11))
    print("Pinning tests passed")
}
