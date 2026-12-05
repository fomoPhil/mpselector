#!/bin/sh
# The selector verifies and stages the unmodified application in this directory.
set -eu
MPCS_INTERNAL=/data/UserContent
MPCS_CARD_DIR=$PWD
MPCS_SYSTEM_DIR=$PWD
unset MPCS_REMOTE MPCS_REMOTE_ADDR
export MPCS_EXTERNAL MPCS_INTERNAL MPCS_CARD_DIR MPCS_SYSTEM_DIR
export MPCS_DEVICE=1 MALLOC_ARENA_MAX=1
ulimit -S -s 1024
if [ ! -f "$MPCS_EXTERNAL/MPC-Simple/Models/spleeter-4stems.mpcsnn" ] &&
   [ ! -f "$MPCS_EXTERNAL/MPC-Simple/Models/htdemucs-4s.bin" ]; then
    echo 'Missing MPC Simple stem model on the card' >&2
    exit 1
fi

has_file() {
    for f in "$1"/$2 "$1"/*/$2; do [ -f "$f" ] && return 0; done
    return 1
}

# The SD card is noexec. Copy plugin binaries to RAM, with plugin resources on the card.
mirror_plugins() (
    mkdir -p "$2"
    for item in "$1"/*; do
        [ -e "$item" ] || continue
        dest="$2/${item##*/}"
        if [ -d "$item" ] && [ ! -L "$item" ]; then
            if has_file "$item" '*.[cC][lL][aA][pP]'; then
                mirror_plugins "$item" "$dest"
            else
                ln -s "$item" "$dest"
            fi
        else
            case "$item" in
                *.[cC][lL][aA][pP]) cp "$item" "$dest" ;;
                *) ln -s "$item" "$dest" ;;
            esac
        fi
    done
)
if [ -d "$MPCS_EXTERNAL/MPC-Simple/Plugins" ]; then
    MPCS_PLUGINS_DIR=$PWD/.plugins
    mirror_plugins "$MPCS_EXTERNAL/MPC-Simple/Plugins" "$MPCS_PLUGINS_DIR"
    export MPCS_PLUGINS_DIR
fi

mirror_vst2() (
    mkdir -p "$2"
    for item in "$1"/*; do
        [ -e "$item" ] || continue
        name=${item##*/}
        dest="$2/$name"
        if [ "$name" = plugin.json ]; then
            cp "$item" "$dest"
        elif [ -d "$item" ] && [ ! -L "$item" ] && has_file "$item" '*.so'; then
            mirror_vst2 "$item" "$dest"
        elif [ -f "$item" ] && case "$name" in *.so) true ;; *) false ;; esac; then
            cp "$item" "$dest"
        else
            ln -s "$item" "$dest"
        fi
    done
)
if [ -d "$MPCS_EXTERNAL/VST2 Plugins" ]; then
    MPCS_VST2_DIR=$PWD/.vst2
    mkdir -p "$MPCS_VST2_DIR"
    for dir in "$MPCS_EXTERNAL/VST2 Plugins"/*/; do
        [ -f "${dir}plugin.json" ] || continue
        dir=${dir%/}
        mirror_vst2 "$dir" "$MPCS_VST2_DIR/${dir##*/}"
    done
    export MPCS_VST2_DIR
fi

# The selector owns the display session and restores it after a normal app exit.
# MPC Simple itself presents its save-aware prompt when the user presses Power.
if command -v setarch >/dev/null 2>&1; then
    exec setarch -R -- ./mpcsimple
fi
exec ./mpcsimple
