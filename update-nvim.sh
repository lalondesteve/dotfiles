#!/bin/bash
set -euo pipefail

INSTALL_DIR="$HOME/.local/nvim"
BIN_DIR="$HOME/.local/bin"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

get_latest_version() {
    curl -fsSL https://api.github.com/repos/neovim/neovim/releases/latest \
        | grep '"tag_name"' \
        | head -1 \
        | sed -E 's/.*"v?([^"]+)".*/\1/'
}

current_version() {
    "$INSTALL_DIR/bin/nvim" --version 2>/dev/null | head -1 | sed -E 's/.*v?([0-9.]+).*/\1/' || echo "none"
}

detect_asset() {
    local os arch
    os="$(uname -s)"
    arch="$(uname -m)"

    case "$os" in
        Linux)
            case "$arch" in
                x86_64|amd64)  echo "nvim-linux-x86_64.tar.gz" ;;
                aarch64|arm64) echo "nvim-linux-arm64.tar.gz" ;;
                *) echo "Unsupported Linux arch: $arch" >&2; return 1 ;;
            esac
            ;;
        Darwin)
            case "$arch" in
                arm64|aarch64) echo "nvim-macos-arm64.tar.gz" ;;
                x86_64)        echo "nvim-macos-x86_64.tar.gz" ;;
                *) echo "Unsupported macOS arch: $arch" >&2; return 1 ;;
            esac
            ;;
        *)
            echo "Unsupported OS: $os" >&2
            return 1
            ;;
    esac
}

ensure_path() {
    case ":$PATH:" in
        *":$BIN_DIR:"*|*":$BIN_DIR/:"*)
            local resolved
            resolved="$(command -v nvim 2>/dev/null || true)"
            if [[ -n "$resolved" && "$resolved" != "$BIN_DIR/nvim" ]]; then
                echo "Warning: '$resolved' precedes $BIN_DIR/nvim in PATH."
                echo "Prepend $BIN_DIR to PATH to use the tarball install."
            fi
            return 0
            ;;
    esac

    local shell_name rc_file
    shell_name="$(basename "${SHELL:-sh}")"
    case "$shell_name" in
        zsh)  rc_file="$HOME/.zshrc" ;;
        bash) rc_file="$HOME/.bashrc" ;;
        *)    rc_file="$HOME/.profile" ;;
    esac

    local line='export PATH="$HOME/.local/bin:$PATH"'
    if ! grep -qsE '(\$\{?HOME\}?|~)/\.local/bin' "$rc_file" 2>/dev/null && ! grep -qsF "$BIN_DIR" "$rc_file" 2>/dev/null; then
        printf '\n# Added by update-nvim.sh\n%s\n' "$line" >> "$rc_file"
        echo "Added $BIN_DIR to $rc_file"
    fi

    echo "Note: $BIN_DIR is not in your current PATH."
    echo "Run: export PATH=\"\$HOME/.local/bin:\$PATH\" (or open a new shell)"
}

ASSET="$(detect_asset)"
VERSION="$(get_latest_version)"
CURRENT="$(current_version)"

if [[ "$VERSION" == "$CURRENT" ]]; then
    echo "neovim v$CURRENT is already up to date ($ASSET)"
    ensure_path
    exit 0
fi

echo "Updating neovim ($ASSET): v$CURRENT -> v$VERSION"
URL="https://github.com/neovim/neovim/releases/download/v${VERSION}/${ASSET}"
curl -fsSL "$URL" -o "$TMP/nvim.tar.gz"

rm -rf "$INSTALL_DIR"
mkdir -p "$INSTALL_DIR"
tar -xzf "$TMP/nvim.tar.gz" -C "$INSTALL_DIR" --strip-components=1

mkdir -p "$BIN_DIR"
ln -sf "$INSTALL_DIR/bin/nvim" "$BIN_DIR/nvim"

"$INSTALL_DIR/bin/nvim" --version | head -1
ensure_path
