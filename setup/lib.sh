# Shared helpers for setup/setup.sh and setup/steps/*.sh. Sourced, not run.
# SPDX-License-Identifier: MIT

SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SETUP_DIR")"
FIXES="$REPO_DIR/fixes"
FILES="$SETUP_DIR/files"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/sgo3-setup"
ANSWERS="$STATE_DIR/answers"
EXT_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/gnome-shell/extensions"
mkdir -p "$STATE_DIR"

say()  { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '\033[1;33m!!  %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31mXX  %s\033[0m\n' "$*" >&2; exit 1; }

# ask "Question" default(y|n) -> returns 0 for yes
ask() {
    local q=$1 def=${2:-y} a hint="[Y/n]"
    [ "$def" = n ] && hint="[y/N]"
    read -r -p "$q $hint " a </dev/tty || a=
    a=${a:-$def}
    [[ $a =~ ^[Yy] ]]
}

answer() { [ -f "$ANSWERS" ] && sed -n "s/^$1=//p" "$ANSWERS" | tail -1; }
set_answer() { touch "$ANSWERS"; sed -i "/^$1=/d" "$ANSWERS"; echo "$1=$2" >> "$ANSWERS"; }

done_mark() { touch "$STATE_DIR/done-$1"; }
is_done()   { [ -e "$STATE_DIR/done-$1" ]; }

# sudo that works from a terminal (password prompt) or with SUDO_ASKPASS set
SUDO() { if [ -n "${SUDO_ASKPASS:-}" ]; then sudo -A "$@"; else sudo "$@"; fi; }

dnf_install() { SUDO dnf install -y "$@"; }

shell_major() { gnome-shell --version | sed -E 's/[^0-9]*([0-9]+).*/\1/'; }

# Add a UUID to org.gnome.shell enabled-extensions (works before the shell has loaded it)
ext_enable() {
    local uuid=$1 cur
    cur=$(gsettings get org.gnome.shell enabled-extensions)
    case "$cur" in
        *"'$uuid'"*) ;;
        "@as []"|"[]") gsettings set org.gnome.shell enabled-extensions "['$uuid']" ;;
        *) gsettings set org.gnome.shell enabled-extensions "${cur%]}, '$uuid']" ;;
    esac
    # and make sure it isn't in disabled-extensions
    cur=$(gsettings get org.gnome.shell disabled-extensions)
    case "$cur" in *"'$uuid'"*)
        gsettings set org.gnome.shell disabled-extensions \
            "$(python3 -c "import ast,sys; l=ast.literal_eval(sys.argv[1].replace('@as ','')); print([x for x in l if x!=sys.argv[2]])" "$cur" "$uuid")" ;;
    esac
}

# Install the newest extensions.gnome.org release of UUID for the running shell
ego_install() {
    local uuid=$1 tmp url
    tmp=$(mktemp -d)
    url=$(curl -fsSL "https://extensions.gnome.org/extension-info/?uuid=$uuid&shell_version=$(shell_major)" |
          python3 -c 'import json,sys; print(json.load(sys.stdin)["download_url"])') ||
        die "extensions.gnome.org has no $uuid for GNOME $(shell_major)"
    curl -fsSL -o "$tmp/ext.zip" "https://extensions.gnome.org$url"
    gnome-extensions install --force "$tmp/ext.zip"
    rm -rf "$tmp"
    info "installed $uuid"
}

# gsettings against an extension's own schema (works before the shell has loaded it)
ext_gsettings() {
    local uuid=$1; shift
    gsettings --schemadir "$EXT_DIR/$uuid/schemas" "$@"
}
