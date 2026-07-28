// UserPromptSubmit hook: fix prompts accidentally typed in Hebrew keyboard layout.
// Reads {"prompt": ...} JSON on stdin. If the prompt contains >= TRIGGER chars of
// Hebrew-layout text whose QWERTY remap looks like English, emits hook JSON with
// the corrected text and switches the macOS input source back to English.
// Compile: swiftc -O -o ../bin/hebrew-fix hebrew-fix.swift
import Foundation
import Carbon

let TRIGGER = 10

let hebToEng: [Character: String] = [
    "א": "t", "ב": "c", "ג": "d", "ד": "s", "ה": "v", "ו": "u", "ז": "z",
    "ח": "j", "ט": "y", "י": "h", "כ": "f", "ך": "l", "ל": "k", "מ": "n",
    "ם": "o", "נ": "b", "ן": "i", "ס": "x", "ע": "g", "פ": "p", "ף": ";",
    "צ": "m", "ץ": ".", "ק": "e", "ר": "r", "ש": "a", "ת": ",",
]
// Punctuation the Hebrew layout puts on letter-key positions; only remapped
// inside tokens that also contain Hebrew letters.
let punctToEng: [Character: String] = ["/": "q", "'": "w", ",": "'", ".": "/"]

func isHebrew(_ c: Character) -> Bool {
    guard let s = c.unicodeScalars.first else { return false }
    return (0x0590...0x05FF).contains(s.value)
}

let input = FileHandle.standardInput.readDataToEndOfFile()
guard let obj = (try? JSONSerialization.jsonObject(with: input)) as? [String: Any],
      let prompt = obj["prompt"] as? String else { exit(0) }

// Split into alternating runs of whitespace / non-whitespace.
var parts: [String] = []
var current = ""
var currentIsSpace: Bool?
for ch in prompt {
    let isSpace = ch.isWhitespace
    if currentIsSpace == nil || isSpace == currentIsSpace {
        current.append(ch)
    } else {
        parts.append(current)
        current = String(ch)
    }
    currentIsSpace = isSpace
}
if !current.isEmpty { parts.append(current) }

func hasHebrew(_ s: String) -> Bool { s.contains(where: isHebrew) }

let hebrewSize = parts.lazy.filter(hasHebrew).map { $0.count }.reduce(0, +)
if hebrewSize < TRIGGER { exit(0) }

func remap(_ s: String) -> String {
    var out = ""
    for c in s { out += hebToEng[c] ?? punctToEng[c] ?? String(c) }
    return out
}

let fixed = parts.map { hasHebrew($0) ? remap($0) : $0 }.joined()

// Sanity check: does the remapped text look like English? If not, the Hebrew
// was probably intentional — stay silent.
let vowels: Set<Character> = ["a", "e", "i", "o", "u", "y"]

func plausible(_ w: String) -> Bool {
    let letters = w.filter { $0 != "'" }
    guard letters.contains(where: { vowels.contains($0) }) else { return false }
    var run = 0
    for c in letters {
        if vowels.contains(c) { run = 0 } else { run += 1; if run >= 4 { return false } }
    }
    return true
}

var words: [String] = []
var word = ""
for c in fixed.lowercased() {
    if (c >= "a" && c <= "z") || c == "'" {
        word.append(c)
    } else {
        if word.count >= 2 { words.append(word) }
        word = ""
    }
}
if word.count >= 2 { words.append(word) }
guard !words.isEmpty else { exit(0) }
if Double(words.filter(plausible).count) / Double(words.count) < 0.7 { exit(0) }

// Switch the macOS input source back to English, in-process via the TIS API.
let englishID = ProcessInfo.processInfo.environment["HEBREW_AUTOFIX_ENGLISH_ID"]
    ?? "com.apple.keylayout.ABC"
var switched = false
let filter = [kTISPropertyInputSourceID as String: englishID] as CFDictionary
if let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource],
   let source = list.first {
    switched = TISSelectInputSource(source) == noErr
}

let context = "The prompt was typed with the keyboard accidentally in Hebrew layout. "
    + "The intended text is:\n\(fixed)\nRespond to that instead."
var message = "⌨️  Hebrew layout detected — reading it as: "
    + "\"\(fixed.trimmingCharacters(in: .whitespacesAndNewlines))\""
if switched { message += " · keyboard switched to English" }

let output: [String: Any] = [
    "hookSpecificOutput": [
        "hookEventName": "UserPromptSubmit",
        "additionalContext": context,
    ],
    "systemMessage": message,
]
FileHandle.standardOutput.write(try! JSONSerialization.data(withJSONObject: output))
