# Desk Ask

**Ask about anything you select on your Mac.** Press **⌥ ⇧ Space** to bring the selection into a floating assistant powered by your Codex, Claude Code, or Gemini CLI.

[Download for macOS](https://github.com/buraktnrvrdi/desk-ask/releases/download/v0.3.0/Desk-Ask-MVP.zip) (Apple Silicon · macOS 13+) · [Read in Turkish](README.tr.md)

![Illustrated walkthrough for selecting a terminal error, asking how to fix it, and copying the corrected command](docs/demo.gif)

| Select this | Ask in one click |
| --- | --- |
| A terminal error | What caused it? How do I fix it? |
| A code snippet | Explain the code. Show an example. |
| A paragraph | Summarize, explain, or translate it into Turkish. |

You can also type your own question, capture text from a screen region, open web links in answers, and copy code blocks. The current app interface is in Turkish.

## Get started

You need macOS 13 or later and at least one supported CLI installed and signed in.

1. Open **Desk Ask.app** from the release archive, or build it with the commands below. The packaged app targets Apple Silicon.
2. Use the menu bar icon and choose **Seçili metin izni…** to allow Accessibility access for reading selections. You can also type a question directly.
3. Select text in another app, then press **Option + Shift + Space** or click the floating **?** button.
4. Choose a provider, check the quoted text, and choose a quick action or type a question. Press **Esc** to hide the panel.

To capture text from a screen region, choose **Alandan metin al**. macOS may prompt for Screen Recording access.

## Build from source

With Xcode Command Line Tools installed, run these commands from the repository directory.

    sh build.sh
    open "build/Desk Ask.app"

The build uses the Mac's native architecture and signs the app locally. The downloadable MVP is not notarized. If macOS blocks it, build from source.

## Data flow

macOS Accessibility reads selected text when you open the panel. Screen-region OCR runs on your Mac using Vision. When you submit a question, Desk Ask sends the question, captured text, and recent conversation context to your chosen CLI. The provider's own data and billing terms apply. Conversations are held in memory for the current app session.

## Contribute

Issues with reproducible examples are welcome. Include your macOS version, selected CLI, and the source app. Replace private text with a sample before posting.

Run the fixtures after changing a provider adapter or the answer renderer:

    mkdir -p build/cache
    xcrun swiftc -module-cache-path build/cache Provider.swift CodexConnection.swift AnswerContent.swift tests/main.swift -o build/provider-tests
    ./build/provider-tests

## Roadmap

- English and Turkish interface options.
- A first-run check for CLI sign-in and macOS permissions.
- Editable quick actions for repeated tasks like reviewing diffs or explaining logs.
