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

func checkSubmission(_ label: String, input: String = sample, initial: Int? = 0,
                     after: Int?, expectedChunks: Int, expectReturn: Bool) {
    var chunks = 0
    var returns = 0
    var submitted: Bool?
    let keys = PasswordKeystrokes(makeEvent: { key, down in
        let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down)
        event?.flags = [.maskControl, .maskCommand]
        return event
    }, post: { event in
        precondition(event.flags.isEmpty, "Modified key event")
        guard event.type == .keyDown else { return }
        if event.getIntegerValueField(.keyboardEventKeycode) == 36 {
            returns += 1
        } else {
            chunks += 1
        }
    })
    keys.enterOnce(input, focusedCaret: { chunks == 0 ? initial : after }, completion: { submitted = $0 })
    let limit = Date().addingTimeInterval(2)
    while submitted == nil && Date() < limit {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
    }
    guard submitted == expectReturn, chunks == expectedChunks, returns == (expectReturn ? 1 : 0) else {
        print("FAIL \(label): chunks=\(chunks), returns=\(returns), submitted=\(String(describing: submitted))")
        exit(1)
    }
    print("PASS \(label): chunks=\(chunks), returns=\(returns)")
}

checkSubmission("complete", after: 27, expectedChunks: 2, expectReturn: true)
checkSubmission("lost focus between chunks", after: nil, expectedChunks: 1, expectReturn: false)
checkSubmission("lost focus before Return", input: "sample", after: nil, expectedChunks: 1, expectReturn: false)
checkSubmission("dropped text", after: 0, expectedChunks: 2, expectReturn: false)
checkSubmission("partial input", after: 19, expectedChunks: 2, expectReturn: false)
checkSubmission("unavailable caret", initial: nil, after: nil, expectedChunks: 0, expectReturn: false)
checkSubmission("caret after existing text", initial: 1, after: nil, expectedChunks: 0, expectReturn: false)
checkSubmission("empty", input: "", after: 0, expectedChunks: 0, expectReturn: false)
checkSubmission("newline", input: "a\rb", after: 3, expectedChunks: 0, expectReturn: false)
