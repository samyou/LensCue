import Foundation

var short = VoiceMatcher(lines: ["José, don’t go!", "Let's talk.", "", "Yes!"], from: 0)
assert(short.position == 0)
assert(short.receive("Um, José")! < 0.2)
assert(short.receive("Um, jose") == nil)
assert(short.receive("Um, Jose don't go") == 1)
assert(short.receive("um jose don't go let's talk") == 3)
assert(short.receive("um jose don't go let's talk yes") == 4)
assert(short.receive("um jose don't go let's talk yes yes") == nil)

var repeatLine = VoiceMatcher(lines: ["Go go go.", "Go go go!"], from: 0)
assert(repeatLine.receive("go")! < 1)
assert(repeatLine.receive("go") == nil)
assert(repeatLine.receive("go go go") == 1)
assert(repeatLine.receive("go go go") == nil)
assert(repeatLine.receive("go go go go go go") == 2)

var corrections = VoiceMatcher(lines: ["Read it again", "Read it again", "Finish here."], from: 0)
assert(corrections.receive("read it again") == 1)
assert(corrections.receive("read it agin") == nil)
assert(corrections.receive("read it again") == nil)
assert(corrections.receive("read it again read it again") == 2)
corrections.resetUtterance()
assert(corrections.receive("finish here") == 3)

var recovery = VoiceMatcher(lines: ["This was yesterday", "and this is today", "Let's start now", "Goodbye everyone"], from: 0)
assert(recovery.receive("this is yesterday") == 1)
assert(recovery.receive("this is yesterday hey everyone") == nil)
assert(recovery.receive("this is yesterday hey everyone let's start now") == 3)
assert(recovery.receive("goodbye everyone") == 4)

var manual = VoiceMatcher(lines: ["One two", "three four", "five six"], from: 1)
assert(manual.position == 1)
assert(manual.receive("one two") == nil)
assert(manual.receive("three four") == 2)
assert(manual.receive("three four five six") == 3)
assert(!VoiceMatcher(lines: ["—","","  "], from: 0).hasWords)
assert(!VoiceMatcher(lines: [], from: 12).hasWords)
assert(!VoiceMatcher(lines: ["one"], from: 1).hasWords)

// A silence timeout can start a fresh recognition request mid-script.
var paused = VoiceMatcher(lines: ["Sunlight fills the room", "I open the door", "The garden is quiet"], from: 0)
assert(paused.receive("Sunlight fills the room") == 1)
assert(paused.receive("Sunlight fills the room") == nil)
paused.resetUtterance()
assert(paused.receive("") == nil && paused.position == 1)
assert(paused.receive("I open the door") == 2)
assert(paused.receive("I open the door the garden is quiet") == 3 && paused.ended)

var longScript = VoiceMatcher(lines: Array(repeating: "One two three four", count: 1000), from: 0)
for i in 1...1000 {
    assert(longScript.receive("one two three four") == Double(i))
    longScript.resetUtterance()
}
print("All voice matching tests passed (no microphone access).")
