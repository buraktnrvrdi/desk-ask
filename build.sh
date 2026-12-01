#!/bin/sh
set -eu
cd "$(dirname "$0")"
bundle="build/Desk Ask.app/Contents"
mkdir -p "$bundle/MacOS" build/cache
cp Info.plist "$bundle/Info.plist"
xcrun swiftc -swift-version 5 -O -target "$(uname -m)-apple-macos13.0" -module-cache-path build/cache Provider.swift CodexConnection.swift AnswerContent.swift AnswerView.swift Context.swift App.swift main.swift -o "$bundle/MacOS/DeskAsk"
codesign --force --sign - "build/Desk Ask.app"
