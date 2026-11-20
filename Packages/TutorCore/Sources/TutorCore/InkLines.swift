import Foundation

/// Groups pen strokes into written lines by their vertical extent, so each margin note can sit
/// beside the line it is about.
public enum InkLines {
    /// Each stroke's top and bottom, in any order. Returns one band per written line, top to bottom.
    /// Full-size strokes form the lines: a stroke joins a line when it overlaps it by more than
    /// `overlap` of the shorter of the two. Small marks (dots, the bars of "=", minus signs) then
    /// join the nearest line, so they never start one of their own.
    public static func group(_ strokes: [ClosedRange<Double>], overlap: Double = 0.3) -> [ClosedRange<Double>] {
        let heights = strokes.map { $0.upperBound - $0.lowerBound }.sorted()
        guard !heights.isEmpty else { return [] }
        let small = heights[heights.count / 2] * 0.35
        let (marks, full) = strokes.reduce(into: ([ClosedRange<Double>](), [ClosedRange<Double>]())) {
            if $1.upperBound - $1.lowerBound < small { $0.0.append($1) } else { $0.1.append($1) }
        }

        var lines: [ClosedRange<Double>] = []
        for s in full.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            if let last = lines.last {
                let shared = min(last.upperBound, s.upperBound) - max(last.lowerBound, s.lowerBound)
                let shorter = max(1, min(last.upperBound - last.lowerBound, s.upperBound - s.lowerBound))
                if shared > overlap * shorter || s.upperBound <= last.upperBound {
                    lines[lines.count - 1] = min(last.lowerBound, s.lowerBound)...max(last.upperBound, s.upperBound)
                    continue
                }
            }
            lines.append(s)
        }
        if lines.isEmpty { return marks.isEmpty ? [] : [marks.map(\.lowerBound).min()!...marks.map(\.upperBound).max()!] }

        for m in marks {
            let mid = (m.lowerBound + m.upperBound) / 2
            let i = lines.indices.min { distance(mid, lines[$0]) < distance(mid, lines[$1]) }!
            lines[i] = min(lines[i].lowerBound, m.lowerBound)...max(lines[i].upperBound, m.upperBound)
        }
        return lines
    }

    static func distance(_ y: Double, _ band: ClosedRange<Double>) -> Double {
        band.contains(y) ? 0 : min(abs(y - band.lowerBound), abs(y - band.upperBound))
    }
}
