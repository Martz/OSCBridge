import Foundation

/// Utility for converting between MIDI and OSC value ranges
enum ValueConverter {
    // MARK: - MIDI <-> OSC Linear Conversion

    /// Convert MIDI pitch bend (0-16383) to OSC float (0.0-1.0)
    static func midiToOSC(pitchBend: Int) -> Float {
        let clamped = max(0, min(16383, pitchBend))
        return Float(clamped) / 16383.0
    }

    /// Convert OSC float (0.0-1.0) to MIDI pitch bend (0-16383)
    static func oscToMIDI(value: Float) -> Int {
        let clamped = max(0.0, min(1.0, value))
        return Int(clamped * 16383.0)
    }

    /// Convert MIDI CC value (0-127) to OSC float (0.0-1.0)
    static func midiCCToOSC(cc: Int) -> Float {
        let clamped = max(0, min(127, cc))
        return Float(clamped) / 127.0
    }

    /// Convert OSC float (0.0-1.0) to MIDI CC value (0-127)
    static func oscToMIDICC(value: Float) -> Int {
        let clamped = max(0.0, min(1.0, value))
        return Int(clamped * 127.0)
    }

    // MARK: - Decibel Conversion

    /// TotalMix volume range: approximately -65 dB to +6 dB
    /// OSC value 0.0 = -inf (muted), 1.0 = +6 dB
    /// The mapping is roughly logarithmic

    /// Convert linear OSC value (0.0-1.0) to approximate dB display
    static func oscToDecibels(_ value: Float) -> Float {
        if value <= 0.001 {
            return -Float.infinity
        }

        // Approximate TotalMix mapping
        // 0.0 = -inf, ~0.77 = 0dB, 1.0 = +6dB
        if value >= 0.77 {
            // +0dB to +6dB range
            let normalized = (value - 0.77) / 0.23
            return normalized * 6.0
        } else {
            // -inf to 0dB range (logarithmic)
            let normalized = value / 0.77
            return 20.0 * log10(normalized)
        }
    }

    /// Convert dB value to OSC (0.0-1.0)
    static func decibelsToOSC(_ db: Float) -> Float {
        if db <= -65.0 {
            return 0.0
        }

        if db >= 0.0 {
            // 0dB to +6dB
            let normalized = min(db / 6.0, 1.0)
            return 0.77 + normalized * 0.23
        } else {
            // -65dB to 0dB
            let linear = pow(10.0, db / 20.0)
            return linear * 0.77
        }
    }

    /// Format dB value as string
    static func formatDecibels(_ db: Float) -> String {
        if db.isInfinite || db <= -65.0 {
            return "-∞"
        }
        if db >= 0 {
            return String(format: "+%.1f dB", db)
        }
        return String(format: "%.1f dB", db)
    }

    // MARK: - Pan Conversion

    /// Convert OSC pan (0.0-1.0) to bipolar (-1.0 to +1.0)
    /// Centre = 0.5 -> 0.0
    static func oscPanToBipolar(_ value: Float) -> Float {
        return (value - 0.5) * 2.0
    }

    /// Convert bipolar pan (-1.0 to +1.0) to OSC (0.0-1.0)
    static func bipolarToOSCPan(_ value: Float) -> Float {
        return (value / 2.0) + 0.5
    }

    /// Format pan value as string (L, C, R)
    static func formatPan(_ bipolar: Float) -> String {
        if abs(bipolar) < 0.02 {
            return "C"
        }
        let percent = Int(abs(bipolar) * 100)
        return bipolar < 0 ? "L\(percent)" : "R\(percent)"
    }

    // MARK: - Fader Scaling

    /// Apply logarithmic curve for more natural fader feel
    /// Makes lower portion of fader more sensitive
    static func applyLogCurve(_ linear: Float, amount: Float = 0.5) -> Float {
        // amount: 0.0 = fully linear, 1.0 = fully logarithmic
        let clamped = max(0.0, min(1.0, linear))
        let logValue = log10(clamped * 9.0 + 1.0) // log10 curve
        return (1.0 - amount) * clamped + amount * logValue
    }

    /// Remove logarithmic curve
    static func removeLogCurve(_ curved: Float, amount: Float = 0.5) -> Float {
        let clamped = max(0.0, min(1.0, curved))
        let linearFromLog = (pow(10.0, clamped) - 1.0) / 9.0
        return (1.0 - amount) * clamped + amount * linearFromLog
    }
}
