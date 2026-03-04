import AppKit
import ApplicationServices

/// Reads and writes text in any focused macOS text field via Accessibility APIs.
enum AXTextService {

    // Roles that accept text
    private static let textRoles: Set<String> = [
        kAXTextFieldRole as String,
        kAXTextAreaRole as String,
        kAXComboBoxRole as String,
        "AXSearchField",
    ]

    /// Capture the focused UI element. Sets 1s AX timeout. Returns nil if not trusted or no focus.
    static func captureFocusedElement() -> AXUIElement? {
        guard AXIsProcessTrusted() else { return nil }
        let systemWide = AXUIElementCreateSystemWide()
        var focusedRef: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedRef)
        guard err == .success else { return nil }
        let element = (focusedRef as! AXUIElement)
        AXUIElementSetAttributeValue(element, "AXTimeout" as CFString, Float(1.0) as CFTypeRef)
        return element
    }

    /// Check if the element is a password/secure text field. Returns true if secure.
    static func isPasswordField(_ element: AXUIElement) -> Bool {
        var subroleRef: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subroleRef)
        if err == .success, let subrole = subroleRef as? String {
            if subrole == kAXSecureTextFieldSubrole as String || subrole == "AXSecureTextField" {
                return true
            }
        }
        // Also check role directly
        var roleRef: CFTypeRef?
        let roleErr = AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef)
        if roleErr == .success, let role = roleRef as? String, role == "AXSecureTextField" {
            return true
        }
        return false
    }

    /// Read the selected text from the element. Returns nil if no selection or empty.
    static func readSelectedText(from element: AXUIElement) -> String? {
        var valueRef: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(element, kAXSelectedTextAttribute as CFString, &valueRef)
        guard err == .success, let text = valueRef as? String, !text.isEmpty else { return nil }
        return text
    }

    /// Read all text (the full value) from the element. Returns nil if empty or not a text element.
    static func readAllText(from element: AXUIElement) -> String? {
        var valueRef: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &valueRef)
        guard err == .success, let text = valueRef as? String, !text.isEmpty else { return nil }
        return text
    }

    /// Write text back to the element. If `selectionOnly` is true, writes to kAXSelectedTextAttribute
    /// (replacing selection). Otherwise writes to kAXValueAttribute (replacing all text).
    @discardableResult
    static func writeText(_ text: String, to element: AXUIElement, selectionOnly: Bool) -> Bool {
        let attribute = selectionOnly ? kAXSelectedTextAttribute : kAXValueAttribute
        let err = AXUIElementSetAttributeValue(element, attribute as CFString, text as CFTypeRef)
        return err == .success
    }

    /// Check if the element is a writable text field (not read-only).
    static func isWritableTextField(_ element: AXUIElement) -> Bool {
        var roleRef: CFTypeRef?
        let roleErr = AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef)
        guard roleErr == .success, let role = roleRef as? String, textRoles.contains(role) else { return false }

        var settableRef: DarwinBoolean = false
        let settableErr = AXUIElementIsAttributeSettable(element, kAXValueAttribute as CFString, &settableRef)
        return settableErr == .success && settableRef.boolValue
    }
}
