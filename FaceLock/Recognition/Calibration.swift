import Vision

/// Auto-calibrates the owner match threshold at enrollment time.
///
/// Vision image feature-print distances aren't on a fixed 0...1 scale, so a
/// hardcoded threshold is meaningless. Instead we measure how much the owner's
/// own samples vary (max pairwise distance) and set the baseline a margin above
/// that spread — anything farther than "the owner's own variation + margin" is
/// treated as a stranger. The sensitivity slider then scales this baseline.
enum Calibration {
    static func baseline(for prints: [VNFeaturePrintObservation]) -> Float {
        guard prints.count >= 2 else { return 1.0 } // not enough samples to measure spread
        var maxPair: Float = 0
        for i in 0..<prints.count {
            for j in (i + 1)..<prints.count {
                var d: Float = 0
                if (try? prints[i].computeDistance(&d, to: prints[j])) != nil {
                    maxPair = max(maxPair, d)
                }
            }
        }
        // 1.6x the owner's own spread, with a small floor so identical samples
        // don't collapse the threshold to zero.
        return max(maxPair * 1.6, 0.25)
    }
}
