import Cocoa

_ = NSApplication.shared
let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 40),
                      styleMask: .titled, backing: .buffered, defer: false)
let field = NSSecureTextField(frame: window.contentView!.bounds)
window.contentView!.addSubview(field)
let sample = "0123456789012345678𝄞sample"

func checkInput(_ label: String, flags: CGEventFlags) {
    field.stringValue = ""
    field.selectText(nil)
    guard let editor = field.currentEditor(), window.firstResponder === editor else {
        fatalError("Secure field editor is not focused")
    }
    let keys = PasswordKeystrokes(makeEvent: { key, down in
        let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down)
        event?.flags = flags
        return event
    }, post: { event in
        guard event.type == .keyDown else { return }
        guard let key = NSEvent(cgEvent: event) else { fatalError("Cannot convert key event") }
        editor.keyDown(with: key)
    })
    guard keys.typeText(sample), editor.string == sample else {
        print("FAIL \(label): secure editor \(editor.string.isEmpty ? "empty" : "text mismatch")")
        exit(1)
    }
    print("PASS \(label): secure editor received exact text")
}

checkInput("neutral", flags: [])
checkInput("inherited Control+Command", flags: CGEventFlags(rawValue: 0x20140000))
