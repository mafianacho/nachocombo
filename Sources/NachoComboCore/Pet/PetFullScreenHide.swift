import Foundation

/// Hide the pet while a full-screen app on its screen is playing media (NACHO-1961). Pure: the app feeds it what it
/// saw and the time (any monotonic clock, seconds); it says whether the pet should be hidden. No timers, no AppKit.
public struct PetFullScreenHide: Equatable {
    /// The hide conditions must hold this long before the pet goes away, and be gone this long before it returns.
    public static let hideDelay = 1.0
    public static let showDelay = 1.0

    public private(set) var hidden = false
    private var pendingSince: Double?

    public init() {}

    /// Hide wanted = full-screen app in front on the pet's screen AND media playing AND the user not using the pet.
    public static func wantsHidden(fullScreen: Bool, playing: Bool, interacting: Bool) -> Bool {
        fullScreen && playing && !interacting
    }

    /// Feed the latest observation; returns whether the pet should be hidden now.
    @discardableResult
    public mutating func update(fullScreen: Bool, playing: Bool, interacting: Bool, now: Double) -> Bool {
        let wanted = PetFullScreenHide.wantsHidden(fullScreen: fullScreen, playing: playing, interacting: interacting)
        if interacting {  // being used: show at once, never wait
            hidden = false
            pendingSince = nil
            return hidden
        }
        if wanted == hidden {  // nothing to change; a blip that went back cancels the pending change
            pendingSince = nil
            return hidden
        }
        let since = pendingSince ?? now
        pendingSince = since
        if now - since >= (wanted ? PetFullScreenHide.hideDelay : PetFullScreenHide.showDelay) {
            hidden = wanted
            pendingSince = nil
        }
        return hidden
    }

    /// Back to shown (full-screen watch stopped, pet turned off).
    public mutating func reset() { hidden = false; pendingSince = nil }
}

/// One power assertion as `IOPMCopyAssertionsByProcess` reports it.
public struct PetPowerAssertion: Equatable {
    public var pid: Int32
    public var type: String
    public var name: String
    public init(pid: Int32, type: String, name: String) { self.pid = pid; self.type = type; self.name = name }
}

/// Video players and browsers hold a "keep the display awake" assertion while a video plays and let go when it pauses.
/// Needs no permission. The app (not Nacho Combo) in front must own one, itself or through a helper process.
public enum PetPlaybackDetector {
    static let displayTypes: Set<String> = ["PreventUserIdleDisplaySleep", "NoDisplaySleepAssertion"]
    static let ownReasons = ["Nacho Combo"]
    static let maxDepth = 8

    public static func isPlaying(assertions: [PetPowerAssertion], frontPID: Int32, ownPID: Int32,
                                 parentOf: (Int32) -> Int32?, isHelperOfFront: (Int32) -> Bool = { _ in false }) -> Bool {
        assertions.contains { a in
            guard displayTypes.contains(a.type), a.pid != ownPID, !ownReasons.contains(where: { a.name.contains($0) }) else { return false }
            return belongs(a.pid, to: frontPID, parentOf: parentOf) || isHelperOfFront(a.pid)
        }
    }

    static func belongs(_ pid: Int32, to front: Int32, parentOf: (Int32) -> Int32?) -> Bool {
        var cur = pid
        for _ in 0..<maxDepth {
            if cur == front { return true }
            guard let p = parentOf(cur), p > 1, p != cur else { return false }
            cur = p
        }
        return false
    }
}
