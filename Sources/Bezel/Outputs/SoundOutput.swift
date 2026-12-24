import BezelCore

/// Moves sound to the next output, and names it.
enum SoundOutput {
    @MainActor static func switchToNext() {
        let current = AudioDevice.current(.output)
        // A virtual output (a recorder, a meeting app's driver) is skipped, but can still be left.
        let devices = AudioDevice.outputs(including: current)
        guard let next = OutputCycle.next(after: current, in: devices) else {
            HUD.message("No sound output", symbol: "speaker.slash.fill")
            return
        }
        let name = next.name
        if next != current, !next.makeOutput() {
            Log.actions.error("could not switch output to \(name, privacy: .public)")
            return
        }
        HUD.message(name, symbol: OutputCycle.symbol(next.transport, name: name))
    }
}

/// The microphone's mute, which macOS shows nowhere but Control Centre.
enum Microphone {
    @MainActor static func toggleMute() {
        guard let device = AudioDevice.current(.input) else {
            HUD.message("No microphone", symbol: "mic.slash.fill")
            return
        }
        let silent: Bool
        if let muted = device.isMuted {
            silent = !muted
            device.setMuted(silent)
        } else if let level = device.level, device.canSetLevel {
            // Many USB microphones have no switch, only a level: take it to zero and back.
            silent = level > 0
            if silent { levelBefore = level }
            device.setLevel(silent ? 0 : levelBefore)
        } else {
            HUD.message("This microphone can't be muted", symbol: "mic.badge.xmark")
            return
        }
        HUD.message(silent ? "Microphone off" : "Microphone on", symbol: silent ? "mic.slash.fill" : "mic.fill")
    }

    @MainActor private static var levelBefore = 0.7
}
