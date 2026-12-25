#!/bin/bash
set -euo pipefail

INSTALL_DIR="$HOME/.local/nvim"
BIN_DIR="$HOME/.local/bin"
TMP="$(mktemp -d)"
STAGE_DIR=""
BACKUP_DIR=""

cleanup() {
    if [[ -n "$BACKUP_DIR" && -e "$BACKUP_DIR" && ! -e "$INSTALL_DIR" ]]; then
        mv "$BACKUP_DIR" "$INSTALL_DIR" || echo "Previous install kept at $BACKUP_DIR" >&2
    fi
    if [[ -n "$STAGE_DIR" ]]; then
        rm -rf "$STAGE_DIR"
    fi
    rm -rf "$TMP"
}
trap cleanup EXIT

fetch_release_json() {
    curl -fsSL https://api.github.com/repos/neovim/neovim/releases/latest -o "$TMP/release.json"
}

get_latest_version() {
    grep '"tag_name"' "$TMP/release.json" \
        | head -1 \
        | sed -E 's/.*"v?([^"]+)".*/\1/'
}

get_asset_sha256() {
    local asset="$1"
    if command -v jq >/dev/null 2>&1; then
        jq -r --arg name "$asset" '.assets[] | select(.name == $name) | .digest // empty' "$TMP/release.json" \
            | sed 's/^sha256://'
    elif command -v python3 >/dev/null 2>&1; then
        python3 - "$TMP/release.json" "$asset" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
for a in data.get("assets", []):
    if a.get("name") == sys.argv[2]:
        d = a.get("digest") or ""
        print(d.removeprefix("sha256:"))
        break
PY
    else
        awk -v name="\"$asset\"" '
            $0 ~ "\"name\"[[:space:]]*:[[:space:]]*" name { found = 1; next }
            found && /"digest"[[:space:]]*:[[:space:]]*"sha256:/ {
                sub(/.*sha256:/, "")
                sub(/".*/, "")
                print
                exit
            }
            found && /"browser_download_url"/ { exit }
        ' "$TMP/release.json"
    fi
}

verify_sha256() {
    local file="$1"
    local expected="$2"
    if [[ -z "$expected" ]]; then
        if [[ "${ALLOW_UNVERIFIED:-0}" == "1" ]]; then
            echo "Warning: no SHA256 digest published for asset; continuing because ALLOW_UNVERIFIED=1." >&2
            return 0
        fi
        echo "Error: no SHA256 digest published for asset (set ALLOW_UNVERIFIED=1 to override)." >&2
        return 1
    fi
    local actual
    if command -v sha256sum >/dev/null 2>&1; then
        actual="$(sha256sum "$file" | awk '{print $1}')"
    elif command -v shasum >/dev/null 2>&1; then
        actual="$(shasum -a 256 "$file" | awk '{print $1}')"
    else
        echo "Error: neither sha256sum nor shasum found to verify download." >&2
        return 1
    fi
    if [[ "$actual" != "$expected" ]]; then
        echo "Error: SHA256 mismatch for $file" >&2
        echo "  expected: $expected" >&2
        echo "  actual:   $actual" >&2
        return 1
    fi
    echo "SHA256 verified: $actual"
}

current_version() {
    local out
    out="$("$INSTALL_DIR/bin/nvim" --version 2>/dev/null | head -1 || true)"
    if [[ -n "$out" ]]; then
        printf '%s\n' "$out" | sed -E 's/^NVIM v([0-9]+\.[0-9]+\.[0-9]+[^ ]*).*/\1/'
    else
        echo "none"
    fi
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
fetch_release_json
VERSION="$(get_latest_version)"
CURRENT="$(current_version)"

if [[ "$VERSION" == "$CURRENT" ]]; then
    echo "neovim v$CURRENT is already up to date ($ASSET)"
    ensure_path
    exit 0
fi

echo "Updating neovim ($ASSET): v$CURRENT -> v$VERSION"
URL="https://github.com/neovim/neovim/releases/download/v${VERSION}/${ASSET}"
EXPECTED_SHA256="$(get_asset_sha256 "$ASSET")"
curl -fsSL "$URL" -o "$TMP/nvim.tar.gz"
verify_sha256 "$TMP/nvim.tar.gz" "$EXPECTED_SHA256"

# Extract into a sibling staging dir first so a failed extract never destroys the current install.
mkdir -p "$(dirname "$INSTALL_DIR")"
STAGE_DIR="$(mktemp -d "${INSTALL_DIR}.new.XXXXXX")"

tar -xzf "$TMP/nvim.tar.gz" -C "$STAGE_DIR" --strip-components=1
chmod 755 "$STAGE_DIR"

if [[ -e "$INSTALL_DIR" ]]; then
    BACKUP_DIR="${INSTALL_DIR}.old.$$"
    mv "$INSTALL_DIR" "$BACKUP_DIR"
fi
mv "$STAGE_DIR" "$INSTALL_DIR"
STAGE_DIR=""
if [[ -n "$BACKUP_DIR" ]]; then
    rm -rf "$BACKUP_DIR"
    BACKUP_DIR=""
fi

mkdir -p "$BIN_DIR"
ln -sf "$INSTALL_DIR/bin/nvim" "$BIN_DIR/nvim"

"$INSTALL_DIR/bin/nvim" --version | head -1
ensure_path
