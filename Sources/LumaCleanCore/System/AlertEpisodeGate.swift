import Foundation

/// Reintenta tras fallos de envío, y permite otro aviso solo tras recuperarse del umbral.
public struct AlertEpisodeGate {
    private var notified = Set<String>()
    public init() {}
    public mutating func shouldSend(_ key: String, critical: Bool) -> Bool {
        if !critical { notified.remove(key); return false }
        return !notified.contains(key)
    }
    public mutating func didSend(_ key: String) { notified.insert(key) }
}
