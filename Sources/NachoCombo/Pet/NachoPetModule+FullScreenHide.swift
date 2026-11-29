import AppKit
import Darwin
import IOKit.pwr_mgt
import NachoComboCore

// NACHO-1961: hide the pet and the windows attached to it while a full-screen app on the pet's screen is playing a
// video. Rules and timings: Core PetFullScreenHide.swift. Playback is read from power assertions (a playing video
// holds "keep the display awake"; pausing lets go): no permission needed. Checked only while a full-screen app is in
// front. `fullScreenHidden` is the one truth; only `setFullScreenHidden` hides or shows the windows for this.

/// Holds the state the module needs for hiding (stored properties cannot live in an extension).
final class PetFullScreenHideState {
    var machine = PetFullScreenHide()
    var timer: Timer?
    var hidden = false
    var restoreChat = false
    var playing = false
    var lastAssertionRead = 0.0
    var lastScreen: NSScreen?
    static let assertionEvery = 2.0
    static let tick = 0.5
}

extension NachoPetModule {
    /// True while the pet is away because of full-screen playback. Other code must not show pet windows meanwhile.
    var fullScreenHidden: Bool { fullScreenHide.hidden }

    /// Called from `updateGate()` with the full-screen answer it already computed.
    func fullScreenChanged(_ fullScreen: Bool) {
        let s = fullScreenHide
        if fullScreen {
            guard s.timer == nil else { return }
            let t = Timer(timeInterval: PetFullScreenHideState.tick, repeats: true) { [weak self] _ in self?.fullScreenTick() }
            RunLoop.main.add(t, forMode: .common)
            s.timer = t
            fullScreenTick()
        } else {
            stopFullScreenHide()
        }
    }

    /// Pet turned off or full-screen ended: stop watching and bring everything back.
    func stopFullScreenHide() {
        let s = fullScreenHide
        s.timer?.invalidate()
        s.timer = nil
        s.machine.reset()
        s.playing = false
        s.lastAssertionRead = 0
        if s.hidden { setFullScreenHidden(false) }
    }

    private func fullScreenTick() {
        guard let pet = petWindow else { stopFullScreenHide(); return }
        let s = fullScreenHide
        let now = ProcessInfo.processInfo.systemUptime
        let screen = pet.screen ?? s.lastScreen
        if let sc = pet.screen { s.lastScreen = sc }
        let fullScreen = NachoPetModule.fullScreenAppInFront(on: screen)
        if now - s.lastAssertionRead >= PetFullScreenHideState.assertionEvery {
            s.lastAssertionRead = now
            s.playing = fullScreen && NachoPetModule.frontAppIsPlaying()
        }
        let want = s.machine.update(fullScreen: fullScreen, playing: s.playing, interacting: userIsUsingPet, now: now)
        if want != s.hidden { setFullScreenHidden(want) }
        if !fullScreen { stopFullScreenHide() }
    }

    /// Dragging, recording or dictating, or typing in the chat.
    private var userIsUsingPet: Bool {
        petWindow?.characterView.gate.interacting == true || voice.holdRecording || serverRecorder.isRecording
            || dictationState.isListening || chatWindow?.isKeyWindow == true
    }

    private func setFullScreenHidden(_ hide: Bool) {
        let s = fullScreenHide
        guard hide != s.hidden, let pet = petWindow else { return }
        s.hidden = hide
        if hide {
            s.restoreChat = chatWindow?.isVisible == true
            pet.orderOut(nil)
            hideNameTag()
            selectionBar.hide()
            chatWindow?.orderOut(nil)  // not closed: scroll, input and the conversation stay
        } else {
            pet.orderFrontRegardless()
            if s.restoreChat { chatWindow?.orderFront(nil) }  // not key: do not pull focus from the video
            s.restoreChat = false
        }
        updateGate()
    }

    // MARK: reading playback

    static func frontAppIsPlaying() -> Bool {
        guard let app = NSWorkspace.shared.frontmostApplication else { return false }
        var raw: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&raw) == kIOReturnSuccess, let dict = raw?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return false }
        var list: [PetPowerAssertion] = []
        for (pid, items) in dict {
            for item in items {
                list.append(PetPowerAssertion(pid: pid.int32Value, type: item["AssertType"] as? String ?? item["AssertionTrueType"] as? String ?? "",
                                              name: item["AssertName"] as? String ?? ""))
            }
        }
        let bundlePath = app.bundleURL?.path ?? ""
        let webKit = app.bundleIdentifier == "com.apple.Safari"
        return PetPlaybackDetector.isPlaying(
            assertions: list, frontPID: app.processIdentifier, ownPID: ProcessInfo.processInfo.processIdentifier,
            parentOf: parentPID,
            isHelperOfFront: { pid in
                guard let path = executablePath(pid) else { return false }
                if !bundlePath.isEmpty, path.hasPrefix(bundlePath + "/") { return true }
                // Safari's video runs in WebKit's own helper processes, which live outside Safari.app.
                return webKit && path.contains("com.apple.WebKit.")
            })
    }

    private static func parentPID(_ pid: Int32) -> Int32? {
        var info = proc_bsdinfo()
        let n = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, Int32(MemoryLayout<proc_bsdinfo>.size))
        return n == Int32(MemoryLayout<proc_bsdinfo>.size) ? Int32(info.pbi_ppid) : nil
    }

    private static func executablePath(_ pid: Int32) -> String? {
        var buf = [CChar](repeating: 0, count: 4096)
        return proc_pidpath(pid, &buf, UInt32(buf.count)) > 0 ? String(cString: buf) : nil
    }
}
