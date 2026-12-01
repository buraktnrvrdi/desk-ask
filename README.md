# Desk Ask

**Ask about anything you select on your Mac.** Press **⌥ ⇧ Space** to bring the selection into a floating assistant powered by your Codex, Claude Code, or Gemini CLI.

[Read in Turkish](README.tr.md)

![Illustrated walkthrough for selecting a terminal error, asking how to fix it, and copying the corrected command](docs/demo.gif)

| Select this | Ask in one click |
| --- | --- |
| A terminal error | What caused it? How do I fix it? |
| A code snippet | Explain the code. Show an example. |
| A paragraph | Summarize, explain, or translate it into Turkish. |

You can also type your own question, capture text from a screen region, open web links in answers, and copy code blocks. The interface is available in English and Turkish.

## Install from Terminal

Requires macOS 13+, Xcode Command Line Tools, and a signed-in Codex, Claude Code, or Gemini CLI. If you need the compiler tools, run `xcode-select --install` first.

```sh
git clone https://github.com/buraktnrvrdi/desk-ask.git
cd desk-ask
sh install.sh
~/.local/bin/desk-ask
```

The installer builds locally and puts the macOS panel in `~/Applications`. If `~/.local/bin` is on your PATH, you can launch it with `desk-ask`. Quit Desk Ask before reinstalling. After an update, macOS may ask you to grant Accessibility access again.

On first launch, check the CLI and Accessibility status in Setup. Select text in another app and press **Option + Shift + Space**. You can change language or reopen Setup from the gear menu.

## Data flow

macOS Accessibility reads selected text when you open the panel. Screen-region OCR runs on your Mac using Vision. When you submit a question, Desk Ask sends the question, captured text, and recent conversation context to your chosen CLI. The provider's own data and billing terms apply. Conversations are held in memory for the current app session.

## Contribute

Issues with reproducible examples are welcome. Include your macOS version, selected CLI, and the source app. Replace private text with a sample before posting.

Run the fixtures after changing a provider adapter or the answer renderer:

    mkdir -p build/cache
    xcrun swiftc -module-cache-path build/cache Provider.swift CodexConnection.swift AnswerContent.swift tests/main.swift -o build/provider-tests
    ./build/provider-tests

## Roadmap

- Editable quick actions for repeated tasks like reviewing diffs or explaining logs.
