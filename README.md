# claude-code-hebrew-autofix

A [Claude Code](https://claude.com/claude-code) plugin for Hebrew speakers on macOS.

You know the moment: you type a prompt, hit Enter, and realize the keyboard was
still in Hebrew layout — `ךקא,ד דקק ןכ איןד 'םרלד` instead of
`let's see if this works`. This plugin makes that a non-event:

- **Reads the gibberish as the English you meant.** When you submit a prompt with
  10+ characters of Hebrew-layout text, it maps each character back to the English
  QWERTY key at the same physical position and tells Claude to respond to the
  intended text.
- **Switches your keyboard back to English** automatically (via the macOS Text
  Input Source API — no extra tools, no accessibility permissions).
- **Leaves real Hebrew alone.** The remapped text is only used if it actually
  looks like English; intentional Hebrew prompts pass through untouched, and so
  does your keyboard layout.

You just keep typing — no resubmitting, no manual layout switching.

## Install

In Claude Code:

```
/plugin marketplace add liorn/claude-code-hebrew-autofix
/plugin install hebrew-autofix@hebrew-autofix
```

## How it works

A `UserPromptSubmit` hook runs a small compiled Swift binary on every prompt
(compiled automatically from source on first run):

1. If the prompt has fewer than 10 characters of Hebrew-layout text, it exits
   immediately (~2ms — no model or token impact).
2. Otherwise it remaps Hebrew-token characters to the English QWERTY layout,
   including the punctuation the Hebrew layout puts on letter keys
   (`'` → `w`, `,` → `'`, `.` → `/`, `/` → `q`). English words mixed into the
   prompt are left untouched.
3. A plausibility check (vowel presence, consonant clusters) decides whether the
   result is English. If not, the Hebrew is treated as intentional and nothing
   happens.
4. On a match, the corrected text is injected as context for Claude, a
   `⌨️ Hebrew layout detected` notice is shown, and the input source is switched
   to English.

## Requirements

- macOS, with the **Hebrew-PC** layout (the standard SI-1452 / Windows-style
  layout). The Apple "Hebrew" layout differs slightly in punctuation placement.
- A Swift compiler for the one-time build (`xcode-select --install` if you don't
  have the Xcode Command Line Tools).

## Configuration

- `HEBREW_AUTOFIX_ENGLISH_ID` — the input source to switch to. Defaults to
  `com.apple.keylayout.ABC`; set to e.g. `com.apple.keylayout.US` if that's your
  English layout. Find yours with
  `defaults read com.apple.HIToolbox AppleEnabledInputSources`.

## Limitations

- Claude Code hooks fire at prompt **submit**, not per keystroke, so the fix
  happens when you press Enter — it can't rewrite text live as you type.
- Hooks can add context but can't replace the prompt, so the original Hebrew
  characters remain in the conversation alongside the correction (~30–50 extra
  tokens per corrected prompt; zero for everything else).

## License

MIT
