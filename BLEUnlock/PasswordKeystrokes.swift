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
        post(down)
        post(up)
        return true
    }

    func typeText(_ text: String) -> Bool {
        withUnsafeTemporaryAllocation(of: UniChar.self, capacity: 20) { buffer in
            var count = 0
            func flush() -> Bool {
                let sent = send(49, text: UnsafeBufferPointer(rebasing: buffer[..<count]))
                count = 0
                return sent
            }
            for unit in text.utf16 {
                if count == buffer.count || (count == buffer.count - 1 && UTF16.isLeadSurrogate(unit)) {
                    guard flush() else { return false }
                }
                buffer[count] = unit
                count += 1
            }
            return count == 0 || flush()
        }
    }

    @discardableResult
    func pressReturn() -> Bool { send(36) }
}
