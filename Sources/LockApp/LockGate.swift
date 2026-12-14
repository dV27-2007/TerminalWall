// A one-shot gate; unknown session state never authorizes an action.
struct LockGate {
    enum Decision: Equatable { case wait, fire }
    private var consumed = false
    private var lockedSince: Double?
    mutating func observe(locked: Bool?, now: Double) -> Decision {
        guard !consumed else { return .wait }
        guard locked == true else { lockedSince = nil; return .wait }
        if lockedSince == nil { lockedSince = now }
        guard let first = lockedSince, now - first >= 0.0 else { return .wait }
        consumed = true // Consume before any external call, even if it fails.
        return .fire
    }
}
