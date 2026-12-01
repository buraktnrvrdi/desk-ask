#!/bin/sh
set -eu

cd "$(dirname "$0")"
case "$(uname -s)" in
    Darwin) ;;
    *) echo "Desk Ask requires macOS 13 or later." >&2; exit 1 ;;
esac
version="$(sw_vers -productVersion)"
if [ "${version%%.*}" -lt 13 ]; then
    echo "Desk Ask requires macOS 13 or later." >&2
    exit 1
fi
if ! xcrun --find swiftc >/dev/null 2>&1; then
    echo "Install the Xcode Command Line Tools with xcode-select --install, then retry." >&2
    exit 1
fi

install_root="${DESK_ASK_INSTALL_ROOT:-$HOME}"
apps="$install_root/Applications"
bin="$install_root/.local/bin"
app="$apps/Desk Ask.app"
mkdir -p "$apps" "$bin"
if [ -d "$bin/desk-ask" ]; then
    echo "Cannot install launcher: $bin/desk-ask is a directory." >&2
    exit 1
fi
sh build.sh
stage="$(mktemp -d "$apps/.desk-ask.XXXXXX")"
cleanup() {
    if [ -d "$stage/previous.app" ] && [ ! -e "$app" ]; then
        mv "$stage/previous.app" "$app" || return
    fi
    rm -rf "$stage"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

ditto "build/Desk Ask.app" "$stage/Desk Ask.app"
codesign --verify --strict "$stage/Desk Ask.app"
cat > "$stage/desk-ask" <<'LAUNCHER'
#!/bin/sh
set -eu
install_root="${DESK_ASK_INSTALL_ROOT:-$HOME}"
exec open -a "$install_root/Applications/Desk Ask.app" "$@"
LAUNCHER
chmod 755 "$stage/desk-ask"

if [ -e "$app" ]; then
    mv "$app" "$stage/previous.app"
fi
mv "$stage/Desk Ask.app" "$app"
if ! mv -f "$stage/desk-ask" "$bin/desk-ask"; then
    mv "$app" "$stage/Desk Ask.app"
    exit 1
fi

echo "Installed $app"
echo "Open with: \"$bin/desk-ask\""
case ":$PATH:" in
    *":$bin:"*) ;;
    *) echo "Add $bin to PATH to launch with desk-ask." ;;
esac
