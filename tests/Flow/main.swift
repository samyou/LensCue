import AppKit

let font = NSFont.systemFont(ofSize: 25, weight: .semibold)
func flow(_ text: String, width: CGFloat = 420) -> ScriptFlow {
    ScriptFlow(text: text, font: font, width: width)
}
func near(_ x: Double, _ y: Double, line: UInt = #line) {
    precondition(abs(x-y) < 1e-7, "line \(line): \(x) != \(y)")
}
var blank = flow(" \n\r\n \t \u{a0} \u{202f} \n")
blank.advance(seconds: 10, wpm: 120)
blank.move(lines: 20)
blank.seek(progress: 1)
precondition(blank.lines.isEmpty && blank.ended && blank.progress == 0)

var f = flow("\nOne\t two\n\nThree four\r\n five six \r \t ")
precondition(f.lines == ["One two", "Three four", "five six"])
precondition(f.wordCount == 6)
f.advance(seconds: 0.5, wpm: 120)
near(f.displayPosition, 0.5)
f.advance(seconds: 1, wpm: 60)
near(f.position, 1)
near(f.progress, 1/3)
f.advance(seconds: 1.75, wpm: 120)
near(f.position, 2.75)
near(f.displayPosition, 2)
precondition(!f.ended)
f.advance(seconds: 0.25, wpm: 120)
precondition(f.ended)
near(f.displayPosition, 2)
near(f.progress, 1)
f.move(lines: -1)
near(f.position, 1)
f.move(lines: 200)
near(f.position, 3)
f.seek(progress: 0.5)
near(f.position, 1.5)
f.move(lines: -200)
near(f.position, 0)
f.advance(seconds: -1, wpm: 100)
f.seek(progress: .nan)
f.move(lines: .infinity)
near(f.position, 0)

var single = flow("Only one")
single.advance(seconds: 0.99, wpm: 120)
near(single.displayPosition, 0)
precondition(!single.ended)
single.advance(seconds: 0.01, wpm: 120)
precondition(single.ended)

let unicode = "Hello👨‍👩‍👦🏽 A\u{301}B 2\u{FE0F}\u{20E3} \u{1F1FA}\u{1F1F8}これは毎朝読むための第一歩です。如果这话是真的，我会帮助你. العربية بهجة. test👨‍👨‍👦"
func packed(_ str: String) -> String { str.filter { !$0.isWhitespace } }
for phrase in [unicode, String(repeating: unicode + " ", count: 100),
               String(repeating: "supercalifragilisticexpialidocious", count: 100)] {
    for width: CGFloat in [1, 28, 89, 120, 240, 380] {
        let wrapped = flow(phrase, width: width)
        precondition(!wrapped.lines.contains(""))
        precondition(packed(wrapped.lines.joined()) == packed(phrase))
        for line in wrapped.lines {
            let size = (line as NSString).size(withAttributes: [.font:font]).width
            precondition(size <= width || line.count == 1, "Width \(size) > \(width) [\(line)]")
        }
    }
}
let script = String(repeating: "Utterly irrelevant content, in whole words, for testing. ", count: 1000)
let start = Date()
var large = flow(script, width: 310)
print("8,000 words wrapped in", Date().timeIntervalSince(start), "seconds")
precondition(large.wordCount == 8000)
precondition(packed(large.lines.joined()) == packed(script))
for i in 1...240000 {
    large.advance(seconds: 1/60, wpm: 120)
    near(large.progress, Double(i)/240000)
}
precondition(large.ended)
for fraction in stride(from: 1.0, through: 0.0, by: -0.01) {
    large.seek(progress: fraction)
    near(large.progress, fraction)
}
print("All script flow tests passed")
