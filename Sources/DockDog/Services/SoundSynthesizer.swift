import AppKit
import Foundation

@MainActor
public final class SoundSynthesizer {
    public static let shared = SoundSynthesizer()

    public var isEnabled: Bool = true
    private var activeSounds: [NSSound] = []

    private init() {}

    public func playBark(baseFreq: Double = 480, excited: Bool = false) {
        guard isEnabled else { return }
        let duration = excited ? 0.13 : 0.10
        let data = makeToneWAV(
            duration: duration,
            sampleRate: 22050,
            volume: 0.20
        ) { t, total in
            let progress = t / total
            // Quick pitch rise then drop like a cute cartoon bark
            let pitchCurve = progress < 0.35
                ? (1.0 + progress * 0.9)
                : (1.315 - (progress - 0.35) * 0.85)
            let freq = baseFreq * pitchCurve
            let env = sin(Double.pi * min(1.0, progress / 0.15) * 0.5) * pow(1.0 - progress, 1.35)
            let fundamental = sin(2.0 * .pi * freq * t)
            let harmonic = 0.35 * sin(2.0 * .pi * freq * 2.0 * t)
            return (fundamental + harmonic) * env
        }
        playWAVData(data)
    }

    public func playSnapChomp() {
        guard isEnabled else { return }
        // Crisp percussive tooth-click / chomp!
        let data = makeToneWAV(
            duration: 0.09,
            sampleRate: 22050,
            volume: 0.25
        ) { t, total in
            let p = t / total
            let env = exp(-p * 14.0)
            let click = sin(2.0 * .pi * (920.0 - p * 680.0) * t)
            let crunch = sin(2.0 * .pi * 1790.0 * t) * exp(-p * 28.0)
            return (click * 0.7 + crunch * 0.5) * env
        }
        playWAVData(data)
    }

    public func playJumpBoing() {
        guard isEnabled else { return }
        let data = makeToneWAV(
            duration: 0.14,
            sampleRate: 22050,
            volume: 0.14
        ) { t, total in
            let p = t / total
            let freq = 280.0 + p * 340.0
            let env = (1.0 - p) * min(1.0, p * 12.0)
            return sin(2.0 * .pi * freq * t) * env
        }
        playWAVData(data)
    }

    public func playHowl(baseFreq: Double = 420) {
        guard isEnabled else { return }
        let data = makeToneWAV(
            duration: 0.48,
            sampleRate: 22050,
            volume: 0.15
        ) { t, total in
            let p = t / total
            let vibrato = sin(2.0 * .pi * 7.5 * t) * 12.0
            let glide = p < 0.3 ? (0.82 + p * 0.7) : (1.03 - (p - 0.3) * 0.22)
            let freq = baseFreq * glide + vibrato
            let env = sin(.pi * p)
            return (sin(2.0 * .pi * freq * t) + 0.2 * sin(4.0 * .pi * freq * t)) * env
        }
        playWAVData(data)
    }

    public func playHappyChime() {
        guard isEnabled else { return }
        let data = makeToneWAV(
            duration: 0.18,
            sampleRate: 22050,
            volume: 0.13
        ) { t, total in
            let p = t / total
            let freq = p < 0.5 ? 587.33 : 783.99 // D5 -> G5
            let env = (1.0 - p * 0.75)
            return sin(2.0 * .pi * freq * t) * env
        }
        playWAVData(data)
    }

    private func playWAVData(_ data: Data) {
        guard let sound = NSSound(data: data) else { return }
        activeSounds.removeAll { !$0.isPlaying }
        if activeSounds.count < 4 {
            activeSounds.append(sound)
            sound.play()
        }
    }

    private func makeToneWAV(
        duration: Double,
        sampleRate: Int,
        volume: Double,
        generator: (Double, Double) -> Double
    ) -> Data {
        let numSamples = max(1, Int(duration * Double(sampleRate)))
        let bytesPerSample = 2
        let dataSize = numSamples * bytesPerSample
        var data = Data(capacity: 44 + dataSize)

        func appendASCII(_ s: String) {
            data.append(contentsOf: s.utf8)
        }
        func appendUInt32(_ v: UInt32) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func appendUInt16(_ v: UInt16) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        appendASCII("RIFF")
        appendUInt32(UInt32(36 + dataSize))
        appendASCII("WAVE")
        appendASCII("fmt ")
        appendUInt32(16) // PCM chunk size
        appendUInt16(1)  // PCM format
        appendUInt16(1)  // Mono
        appendUInt32(UInt32(sampleRate))
        appendUInt32(UInt32(sampleRate * bytesPerSample))
        appendUInt16(UInt16(bytesPerSample))
        appendUInt16(16) // 16-bit
        appendASCII("data")
        appendUInt32(UInt32(dataSize))

        for i in 0..<numSamples {
            let t = Double(i) / Double(sampleRate)
            let raw = generator(t, duration) * volume
            let clamped = max(-1.0, min(1.0, raw))
            var sample = Int16(clamped * Double(Int16.max)).littleEndian
            withUnsafeBytes(of: &sample) { data.append(contentsOf: $0) }
        }
        return data
    }
}
