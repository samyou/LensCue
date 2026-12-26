import AppKit
import CoreText

/// Positions are measured in lines. Timing and the scrubber use cumulative words,
/// so changing speed never jumps to a different part of the script.
struct ScriptFlow {
    let lines: [String]
    let wordCount: Int
    private let starts: [Double]
    private(set) var position = 0.0

    init(text: String, font: NSFont, width: CGFloat) {
        let source = text.split(whereSeparator: \.isNewline).compactMap { paragraph -> String? in
            let words = paragraph.split { $0.isWhitespace && $0 != "\u{a0}" && $0 != "\u{202f}" }
            let line = words.joined(separator: " ").trimmingCharacters(in: .whitespaces)
            return line.isEmpty ? nil : line
        }.joined(separator: "\n") as NSString
        let wrapped = Self.wrap(source, font: font, width: max(1, width))
        lines = wrapped.map(\.text)

        // Count in the original text so a word that wraps still counts once.
        var counts = [Double](repeating: 0, count: wrapped.count)
        var line = 0
        var words = 0
        source.enumerateSubstrings(in: NSRange(location: 0, length: source.length),
                                   options: [.byWords, .substringNotRequired]) { _, token, _, _ in
            while line + 1 < wrapped.count && token.location >= wrapped[line + 1].offset { line += 1 }
            counts[line] += 1
            words += 1
        }
        wordCount = words

        // Share a quarter of each line's time with its neighbors. This keeps
        // short lines from flashing by and preserves the script's overall pace.
        let weights = counts.map { max(1, $0) }
        var offsets = [0.0]
        for i in weights.indices {
            let previous = weights[max(0, i - 1)]
            let next = weights[min(weights.count - 1, i + 1)]
            offsets.append(offsets[i] + (previous + 2 * weights[i] + next) / 4)
        }
        starts = offsets
    }

    /// Leave the last line under the camera for its entire reading interval.
    var displayPosition: Double { min(position, Double(max(0, lines.count - 1))) }
    var ended: Bool { position >= Double(lines.count) }
    private var durationInWords: Double { starts[lines.count] }
    private var elapsedWords: Double {
        guard !ended else { return durationInWords }
        let i = Int(position)
        return starts[i] + (position - Double(i)) * (starts[i + 1] - starts[i])
    }
    var progress: Double { lines.isEmpty ? 0 : elapsedWords / durationInWords }

    mutating func advance(seconds: Double, wpm: Double) {
        guard !ended, seconds.isFinite, wpm.isFinite, seconds > 0, wpm > 0 else { return }
        setElapsedWords(elapsedWords + seconds * wpm / 60)
    }

    mutating func move(lines delta: Double) {
        guard delta.isFinite, delta != 0 else { return }
        let start = delta < 0 ? displayPosition : position
        position = min(Double(lines.count), max(0, start + delta))
    }

    mutating func seek(progress: Double) {
        guard progress.isFinite else { return }
        setElapsedWords(min(1, max(0, progress)) * durationInWords)
    }

    private mutating func setElapsedWords(_ target: Double) {
        guard target < durationInWords - 1e-9 else {
            position = Double(lines.count)
            return
        }
        var low = 0
        var high = lines.count
        while high - low > 1 {
            let mid = (low + high) / 2
            if starts[mid] <= target { low = mid } else { high = mid }
        }
        position = Double(low) + (target - starts[low]) / (starts[high] - starts[low])
    }

    private static func wrap(_ source: NSString, font: NSFont, width: CGFloat) -> [(offset: Int, text: String)] {
        var result = [(offset: Int, text: String)]()
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        var cursor = 0
        // Bounded Core Text runs avoid quadratic layout time for long pastes.
        // Reflow the last incomplete line together with the following run.
        while cursor < source.length {
            let start = cursor
            var end = min(source.length, start + 1024)
            if end < source.length {
                end = NSMaxRange(source.rangeOfComposedCharacterSequence(at: end - 1))
            }
            let chunk = source.substring(with: NSRange(location: start, length: end - start))
            let text = NSAttributedString(string: chunk, attributes: attributes)
            let typesetter = CTTypesetterCreateWithAttributedString(text)
            while cursor < end {
                let length = CTTypesetterSuggestLineBreak(typesetter, cursor - start, width)
                let proposed = min(end, cursor + max(1, length))
                if proposed == end && end < source.length && cursor > start { break }
                let cluster = source.rangeOfComposedCharacterSequence(at: proposed - 1)
                var next = NSMaxRange(cluster) > proposed && cluster.location > cursor
                    ? cluster.location : NSMaxRange(cluster)
                // Joining scripts can change width when drawn in isolation.
                // Fit the actual display string, keeping whole graphemes.
                while true {
                    let range = NSRange(location: cursor, length: next - cursor)
                    let line = source.substring(with: range).trimmingCharacters(in: .whitespacesAndNewlines)
                    if line.isEmpty { break }
                    if (line as NSString).size(withAttributes: attributes).width > width {
                        let previous = source.rangeOfComposedCharacterSequence(at: next - 1).location
                        if previous > cursor {
                            next = previous
                            continue
                        }
                    }
                    result.append((cursor, line))
                    break
                }
                cursor = next
            }
        }
        return result
    }
}
