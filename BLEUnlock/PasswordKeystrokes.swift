import Cocoa

struct PasswordKeystrokes {
    let makeEvent: (CGKeyCode, Bool) -> CGEvent?
    let post: (CGEvent) -> Void

    static var system: Self {
        let source = CGEventSource(stateID: .hidSystemState)
        return Self(makeEvent: { CGEvent(keyboardEventSource: source, virtualKey: $0, keyDown: $1) },
                    post: { $0.post(tap: .cghidEventTap) })
    }

    private func send(_ key: CGKeyCode, text: UnsafeBufferPointer<UniChar>? = nil) -> Bool {
        guard let down = makeEvent(key, true), let up = makeEvent(key, false) else { return false }
        if let text {
            down.keyboardSetUnicodeString(stringLength: text.count, unicodeString: text.baseAddress!)
        }
        down.flags = []
        up.flags = []
        post(down)
        post(up)
        return true
    }

    func typeText(_ text: String, beforeNextChunk: () -> Bool = { true }) -> Bool {
        withUnsafeTemporaryAllocation(of: UniChar.self, capacity: 20) { buffer in
            var count = 0
            func flush() -> Bool {
                let sent = send(49, text: UnsafeBufferPointer(rebasing: buffer[..<count]))
                count = 0
                return sent
            }
            for unit in text.utf16 {
                if count == buffer.count || (count == buffer.count - 1 && UTF16.isLeadSurrogate(unit)) {
                    guard flush(), beforeNextChunk() else { return false }
                }
                buffer[count] = unit
                count += 1
            }
            return count == 0 || flush()
        }
    }

    @discardableResult
    func pressReturn() -> Bool { send(36) }

    func enterOnce(_ text: String, focusedCaret: @escaping () -> Int?, completion: @escaping (Bool) -> Void) {
        guard !text.isEmpty, !text.contains(where: { $0.isNewline }),
              focusedCaret() == 0,
              typeText(text, beforeNextChunk: { focusedCaret() != nil }) else {
            completion(false)
            return
        }
        let expected = text.utf16.count
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            completion(focusedCaret() == expected && pressReturn())
        }
    }
}

struct LoginPasswordField {
    private let element: AXUIElement

    private static func read(_ name: String, from element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    init?() {
        guard let value = Self.read(kAXFocusedUIElementAttribute, from: AXUIElementCreateSystemWide()),
              CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        let field = value as! AXUIElement
        var pid: pid_t = 0
        guard AXUIElementGetPid(field, &pid) == .success,
              NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == "com.apple.loginwindow",
              Self.read(kAXRoleAttribute, from: field) as? String == kAXTextFieldRole,
              Self.read(kAXSubroleAttribute, from: field) as? String == kAXSecureTextFieldSubrole,
              Self.read(kAXEnabledAttribute, from: field) as? Bool == true else { return nil }
        element = field
    }

    func focusedCaret() -> Int? {
        guard let value = Self.read(kAXSelectedTextRangeAttribute, from: element),
              CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var range = CFRange()
        guard AXValueGetValue(value as! AXValue, .cfRange, &range),
              range.length == 0, range.location >= 0,
              let current = LoginPasswordField(), CFEqual(current.element, element) else { return nil }
        return range.location
    }
}
