#!/bin/sh
# The launcher also queries this before it starts the session that stops Akai.
card_mount_id() {
    MPC_CARD_PATH=$1 awk '
        BEGIN {
            # mountinfo escapes these four characters in paths.
            escape["\\"] = "\\134"
            escape[" "] = "\\040"
            escape["\t"] = "\\011"
            escape["\n"] = "\\012"
            path = ENVIRON["MPC_CARD_PATH"]
            for (i = 1; i <= length(path); i++) {
                ch = substr(path, i, 1)
                mount_path = mount_path ((ch in escape) ? escape[ch] : ch)
            }
        }
        $5 == mount_path { id = $1 }
        END { if (id == "") exit 1; print id }
    ' /proc/self/mountinfo
}

if [ "$#" = 2 ] && [ "$1" = --card-mount-id ]; then
    card_mount_id "$2"
    exit $?
fi
# While another firmware's own start script runs, a stand-in keeps Akai's
# service "active": those scripts wait for Akai to be up, then stop it.
RUN_ROOT=/run/mpc-select
BOUND=$RUN_ROOT/bound
MADE=$RUN_ROOT/made
RUN_ROOT=${RUN_ROOT%/*}
STAND_IN=$RUN_ROOT/systemd/system/ac50.service.d
real_akai() {
    [ -e "$STAND_IN/mpc-select.conf" ] || return 0
    rm -f "$STAND_IN/mpc-select.conf"
    rmdir "$STAND_IN" 2>/dev/null
    systemctl daemon-reload
    systemctl stop ac50.service
}

release_raw() {
    [ ! -f "$BOUND" ] || while IFS= read -r path; do umount -l "$path"; done < "$BOUND"
    [ ! -f "$MADE" ] || while IFS= read -r path; do rmdir "$path" 2>/dev/null; done < "$MADE"
    rm -f "$BOUND" "$MADE"
    real_akai
}

clear_akai_dropins() {
    [ -d "$STAND_IN" ] || return 0
    rm -f "$STAND_IN"/*.conf
    rmdir "$STAND_IN" 2>/dev/null || true
    systemctl daemon-reload
}

if [ "$#" = 1 ] && [ "$1" = --restore-akai ]; then
    release_raw
    [ "$(systemctl is-system-running 2>/dev/null)" != stopping ] || exit 0
    # Keep a shutdown queued after the state check from being superseded.
    systemctl --job-mode=fail start ac50.service && exit 0
    [ "$(systemctl is-system-running 2>/dev/null)" != stopping ] || exit 0
    systemctl reset-failed ac50.service 2>/dev/null || true
    exec systemctl --job-mode=fail start ac50.service
fi

# ExecStopPost restores Akai on normal exit or failure.
case "$#:${4-}" in
    3:|4:--developer-mode) ;;
    *) exit 1 ;;
esac
[ -n "$3" ] || exit 1
RAM=$1
SD=$2
MOUNT_ID=$3
BOOT_MODE=${4-}
FW=$SD/firmware
STAGE=$RAM/fw
LAST=$FW/.last
FAVORITES_OUT=$RAM/favorites.next
VIEW_STATE=$RAM/view
message=
opening=

# The chosen cover turns on the screen until the firmware shows its own picture.
# It is a service of its own, so it is still there when this session ends and
# Akai has to load.
opening_screen() {
    systemctl stop mpc-select-opening.service 2>/dev/null
    systemd-run --unit=mpc-select-opening --collect --quiet --expand-environment=no --property=TimeoutStopSec=2s \
        --property=CPUSchedulingPolicy=fifo --property=CPUSchedulingPriority=1 \
        "$RAM/mpc-select" --opening "$SD" "$1" "$2" 2>> "$RAM/opening.log" &&
        opening=$(systemctl show mpc-select-opening.service -p MainPID --value)
}

opening_ends() {
    [ -z "$opening" ] || systemctl stop mpc-select-opening.service 2>/dev/null
    opening=
}

finish() {
    rm -rf "$STAGE"
    rm -f "$FAVORITES_OUT" "$VIEW_STATE"
    exit 0
}

mount_matches() {
    [ "$(card_mount_id "$SD")" = "$MOUNT_ID" ]
}

save_favorites() (
    # Hold the original directory so relative writes stay on its mount.
    cd "$FW" && mount_matches && [ ! -d .favorites ] || exit 1
    if [ -f .favorites ]; then
        cmp -s "$FAVORITES_OUT" .favorites && exit 0
    elif [ ! -s "$FAVORITES_OUT" ]; then
        exit 0
    fi
    temp=$(mktemp .favorites.tmp.XXXXXX) || exit 1
    trap 'rm -f "$temp"' 0
    trap 'exit 1' HUP INT TERM
    cat "$FAVORITES_OUT" > "$temp" && mount_matches && mv -f "$temp" .favorites && sync
)

# launch.sh has already checked the stock app for this exact version.
AKAI=1.4.0.8
AKAI_SHA256=473fb7260e597e61cc55d9d30595eb9d9aa1304ff1b88960e633ad19457dc91a
AKAI_HEAD_SHA256=2b1ce171e951c90bf08cf375d7db9065f1782745b07a436bb2d22fdaabba0af0

made_for() {
    [ -f "$FW/$choice/akai" ] && tr -d '\r' < "$FW/$choice/akai" | grep -qxF "$1"
}

made_for_first() {
    [ -f "$FW/$choice/akai" ] && tr -d '\r' < "$FW/$choice/akai" | sed -n '/^[0-9][0-9.]*$/{p;q;}'
}

# The MP Selector Standard: a firmware says how to open it in one small file
# of "key: value" lines in its autorun folder.
STANDARD=mpselector.txt
standard() {
    [ -f "$1/$STANDARD" ] && tr -d '\r' < "$1/$STANDARD" |
        sed -n "s/^$2:[[:space:]]*//p" | sed -n '1s/[[:space:]]*$//p' | grep .
}

# A folder that holds another firmware's own files, unchanged, is an entry too:
# its autorun folder, or everything its download puts on a card. Many downloads
# keep that one or two folders down, next to their manuals.
raw_root() {
    for root in "$1/autorun" "$1/SD/autorun" "$1" "$1"/*/autorun "$1"/* "$1"/*/*/autorun "$1"/*/*; do
        if [ -f "$root/$STANDARD" ] || [ -f "$root/autorun.sh" ] || [ -f "$root/autorun.json" ]; then
            printf '%s\n' "$root"
            return 0
        fi
    done
    return 1
}

# "SampQOL-OS-v0.5.2.zip" is SampQOL OS, so the next version lands in the same folder.
zip_name() {
    name=${1##*/}
    printf '%s\n' "${name%.*}" | tr '_-' '  ' | awk '{
        for (i = 1; i <= NF; i++) {
            word = tolower($i)
            if (i > 1 && (word ~ /^[vr]?[.]?[0-9]+[.][0-9]/ || word ~ /^[vr][.]?[0-9]/ || word ~ /^[(][0-9]+[)]$/ ||
                word ~ /^(alpha|beta)/ || (word == "mpc" && tolower($(i + 1)) == "sample"))) break
            out = out (i > 1 ? " " : "") $i
        }
        print out
    }'
}

# A download dropped into the firmware folder as a ZIP is unpacked into a folder
# of its own, and the ZIP is removed once its files are on the card. A newer
# version goes over the older one, so what the user saved in there stays.
ADDING=$FW/.adding
NOT_ADDED="$FW/Not added"
add_zip() {
    zip=$1
    number=$2
    count=$3
    name=$(zip_name "$zip")
    [ -n "$name" ] || name=Firmware
    rm -rf "$ADDING"
    if ! list=$(unzip -l "$zip" 2>/dev/null); then
        message="$name: the ZIP is damaged"
    elif printf '%s\n' "$list" | grep -q '/mpc-select$'; then
        message="MP Selector is already on this card"
    elif ! printf '%s\n' "$list" | grep -qE '(^|[ /])(autorun\.sh|autorun\.json|mpselector\.txt|run\.sh)$'; then
        message="$name does not run from a card"
    else
        # Each file takes up to a whole cluster on the card, half of one more on average.
        bytes=$(printf '%s\n' "$list" | awk 'END { print $1 + $2 * 16384 }')
        rm -f "$RAM/added"
        unpack | "$RAM/mpc-select" --adding "$name" "$bytes" "$FW" "$number" "$count" 2>> "$RAM/adding.log"
        mount_matches || return 1
        added=$(sed -n 1p "$RAM/added")
        last=${added:-$last}
        problem=$(sed -n 2p "$RAM/added")
        message=${problem:-$message}
    fi
    # Out of the way, so the next start does not try the same ZIP again.
    [ ! -f "$zip" ] || { mkdir -p "$NOT_ADDED" && mv -f "$zip" "$NOT_ADDED/"; }
    sync
}

# The progress screen stays up until this ends. It runs in a pipe, so it leaves
# the entry to show and a message in a file.
unpack() {
    entry=
    message="$name: the ZIP is damaged"
    if ! { unzip -q -o "$zip" -d "$ADDING" -x '__MACOSX/*' >> "$RAM/adding.log" 2>&1 && sync; }; then
        [ "$(df -Pk "$FW" | awk 'NR == 2 { print $4 }')" -ge 1024 ] || message="No room on the card for $name"
    elif ! mount_matches; then
        return
    elif raw=$(raw_root "$ADDING"); then
        # The Add Firmware page gave Melodee and MPC Simple a start script of its own.
        [ ! -f "$FW/$name/run.sh" ] || mv -f "$FW/$name/run.sh" "$FW/$name/run.sh.old"
        message="$name could not be added"
        ! place "${raw%/autorun}" "$FW/$name" || entry=$name
    else
        # An older download made for MP Selector carries firmware/<id>.
        message="$name does not run from a card"
        for dir in "$ADDING"/firmware/*/ "$ADDING"/*/firmware/*/; do
            [ -f "$dir/run.sh" ] && [ -f "$dir/name" ] || continue
            id=$(basename "$dir")
            message="$name could not be added"
            ! place "${dir%/}" "$FW/$id" || entry=$id
        done
    fi
    [ -z "$entry" ] || { message=; name_picture; rm -f "$zip"; }
    rm -rf "$ADDING"
    printf '%s\n' "$entry" "$message" > "$RAM/added"
}

# A picture next to the ZIP is its cover. It gets the name of the new folder.
name_picture() {
    for picture in "$FW"/*.[pP][nN][gG] "$FW"/*.[jJ][pP][gG] "$FW"/*.[jJ][pP][eE][gG] "$FW"/*.[bB][mM][pP]; do
        [ -f "$picture" ] && [ "$(zip_name "$picture")" = "$name" ] || continue
        named=$FW/$entry.${picture##*.}
        [ "$picture" = "$named" ] || mv -f "$picture" "$named"
    done
}

# An update moves in file by file, which needs no second copy on the card.
place() {
    if [ -e "$2" ]; then
        (cd "$1" && find . -type d -exec sh -c 'for dir; do mkdir -p "$0/$dir"; done' "$2" {} + &&
            find . -type f -exec sh -c 'for file; do mv -f "$file" "$0/$file"; done' "$2" {} +)
        [ -z "$(find "$1" -type f)" ]
    else
        mv "$1" "$2"
    fi && sync
}

raw_name() {
    for file in "$FW/$1/name" "$2/$STANDARD" "$2/sampleboot.txt"; do
        [ -f "$file" ] || continue
        if [ "$file" = "$2/$STANDARD" ]; then
            line=$(standard "$2" name)
        else
            IFS= read -r line < "$file" || :
            line=$(printf '%s' "$line" | tr -d '\r')
        fi
        [ -z "$line" ] || { printf '%s\n' "$line"; return; }
    done
    printf '%s\n' "$1"
}

# The start script is the first one its autorun.json names, as Akai 1.3 chose it.
raw_script() {
    if [ -f "$1/autorun.json" ]; then
        tr -d '\r' < "$1/autorun.json" | tr '{},' '\n\n\n' |
            sed -n 's/.*"path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' |
            while IFS= read -r path; do
                case "$path" in ''|/*|*..*) continue ;; esac
                [ ! -f "$1/$path" ] || { printf '%s\n' "$path"; exit 0; }
            done | grep . && return
    fi
    [ ! -f "$1/autorun.sh" ] || echo autorun.sh
}

service_running() {
    case "$(systemctl show "$1" -p ActiveState --value 2>/dev/null)" in
        active|activating) return 0 ;;
    esac
    return 1
}

akai_running() {
    service_running ac50.service
}

stand_in_akai() {
    mkdir -p "$STAND_IN" &&
        printf '%s\n' '[Service]' 'ExecStart=' 'ExecStart=/bin/sleep 2147483647' 'Restart=no' > "$STAND_IN/mpc-select.conf" &&
        systemctl daemon-reload &&
        { systemctl start ac50.service || { systemctl reset-failed ac50.service && systemctl start ac50.service; }; }
}

# Akai's splash service always holds the screen. An app is running while
# anything more than that and the opening screen holds the pads or the screen.
holders() {
    fuser /dev/snd/midiC0D0 /dev/dri/card0 2>/dev/null | tr -s ' \n' '\n' | grep -vxF "${opening:-0}" | tr '\n' ' '
}

services() {
    systemctl list-units --plain --type=service --state=running,activating --no-legend --no-pager 2>/dev/null |
        awk '$1 !~ /^(ac50|mpc-select|mpc-select-opening)[.]service$/ { print $1 }'
}

# DSB shows its splash, lets go of the screen and copies the app into memory
# for some seconds. Its start script or its own service is still at work then.
still_loading() {
    kill -0 "$pid" 2>/dev/null || services | grep -vxFf "$RAM/services" | grep -q .
}

cover() {
    mount --bind "$1" "$2" 2>/dev/null && printf '%s\n' "$2" >> "$BOUND"
}

raw_has() {
    if grep -qsE "$1" "$raw"/*.sh; then
        return 0
    fi
    [ "$raw" != "$entry" ] && [ -f "$entry/autorun.sh" ] && grep -qsE "$1" "$entry/autorun.sh"
}

run_raw() {
    entry=${raw%/autorun}
    ready=
    ac50_mod=
    [ ! -f "$raw/$STANDARD" ] || ready=1
    if [ -n "$ready" ]; then
        # It lists the Akai firmware it was run on, and is trusted on those.
        if [ "$(standard "$raw" standard || echo 1)" != 1 ]; then
            message="$label needs a newer MP Selector"
            return
        fi
        if [ "$BOOT_MODE" = --developer-mode ]; then
            made=$(standard "$raw" akai | tr -s ' \t,' '\n\n\n' | grep '^[0-9][0-9.]*$')
            if ! printf '%s\n' "$made" | grep -qxF "$AKAI"; then
                need=$(printf '%s\n' "$made" | sed -n 1p)
                message=${need:+Requires Akai firmware $need}
                [ -n "$message" ] || message="Not verified on Akai firmware 1.4"
                return
            fi
        fi
    # A firmware that loads itself into the Akai app fits one Akai version only.
    # Allow it on 1.4.0.8 only when its scripts explicitly check for 1.4.0.8.
    elif [ "$BOOT_MODE" = --developer-mode ] && raw_has 'LD_PRELOAD'; then
        if ! raw_has "$AKAI_SHA256|$AKAI_HEAD_SHA256"; then
            message="Requires Akai firmware 1.3.0.12"
            return
        fi
    fi
    if [ -z "$ready" ] && raw_has 'ac50\.service\.d'; then
        ac50_mod=1
    fi
    release_raw
    # A download for Akai 1.4 has its own autorun.sh next to its autorun folder.
    top=
    if [ -n "$ready" ]; then
        start=$(standard "$raw" start)
        case "$start" in ''|/*|*..*) start=missing ;; esac
        start=$raw/$start
    elif [ "$raw" != "$entry" ] && [ -f "$entry/autorun.sh" ]; then
        top=1
        start=$entry/autorun.sh
    else
        start=$raw/$(raw_script "$raw")
    fi
    if [ ! -f "$start" ]; then
        message="$label has no start script"
        return
    fi
    opening_screen "$choice" "$label"
    # Most firmware takes the folder above autorun for the card, so it runs as
    # if it were alone there. One that reads the mount table would take that
    # mount for the card, and runs from its own folder. MP DOOM and SampQOL read
    # /proc/mounts for other reasons and still expect the card's autorun folder.
    # Standard firmware, ac50.service.d mods, and nested MPC-Simple/System launchers
    # run from their own folder.
    if [ -n "$ready" ] || [ -n "$ac50_mod" ] || [ -f "$entry/MPC-Simple/System/start.sh" ]; then
        :
    elif [ -e "$raw/sampleboot.inplace" ] || [ -f "$raw/mpc-doom" ] || [ -f "$raw/qol-run.sh" ] || ! grep -rqs -e proc/mounts -e mountinfo "$raw"; then
        if cover "$raw" "$SD/autorun"; then
            if [ -z "$top" ]; then
                start=$SD/autorun/${start#"$raw"/}
            elif cover "$start" "$SD/autorun.sh"; then
                start=$SD/autorun.sh
            fi
        fi
    fi
    # Folders its download keeps at the top of the card show up there.
    for dir in "$entry"/*/; do
        name=$(basename "$dir")
        [ -z "$ready" ] && [ -z "$ac50_mod" ] && [ "$dir" != "$raw/" ] && [ -d "$dir" ] || continue
        mkdir "$SD/$name" 2>/dev/null
        [ -d "$SD/$name" ] && [ -z "$(ls -A "$SD/$name" 2>/dev/null)" ] || continue
        printf '%s\n' "$SD/$name" >> "$MADE"
        cover "${dir%/}" "$SD/$name"
    done
    # DFOS starts only beside the Akai app it was first tried with, by its size.
    # The program itself takes 1.3.0.12 or later, and starts on 1.4.0.8.
    if [ -f "$raw/dfos-stock-size" ]; then
        read -r size app < "$raw/dfos-stock-size"
        size=$(wc -c < "$app" 2>/dev/null | tr -d ' ')
        [ -z "$size" ] || { printf '%s %s\n' "$size" "$app" > "$RAM/stock-size" && cover "$RAM/stock-size" "$raw/dfos-stock-size"; }
    fi
    # An earlier Melodee adapter run leaves an empty /run/sample-base bind
    # mountpoint behind, which stops copy-in sample-base apps from replacing
    # it with their own 0700 symlink.
    if rmdir "$RUN_ROOT/sample-base" 2>/dev/null; then
        rm -f "$RUN_ROOT/sample-base.next"
    fi
    # DSB, SamplOS and 0DDFORM start once per power-on, and leave these to know.
    rm -f "$RUN_ROOT/hs-boot/started" "$RUN_ROOT/sample-base-sd-started"
    [ ! -d "$RUN_ROOT/ddmods-loader" ] || service_running ddmods-loader.service || service_running ddmods-runtime.service ||
        rm -rf "$RUN_ROOT/ddmods-loader"
    services > "$RAM/services"
    quiet=$(holders)
    if [ -n "$ac50_mod" ]; then
        # Mods that drop into ac50.service.d restart the real Akai service
        # themselves, so do not put our sleep stand-in over ac50.service.
        clear_akai_dropins
        [ "$(systemctl show ac50.service -p ActiveState --value 2>/dev/null)" != failed ] || systemctl reset-failed ac50.service 2>/dev/null || true
        # MINIMOD's second trap overwrites its cleanup of this staging lock.
        rmdir "$RUN_ROOT/minimod-sd-started" 2>/dev/null || true
    else
        if [ -f "$raw/qol-run.sh" ] && ! service_running qol-run.service; then
            rm -f "$RUN_ROOT/qol-stock"
        fi
        stand_in_akai
    fi
    # sample-base firmware starts once per boot unless the start was asked for,
    # and DFOS stays shut after its Stock OS button until the MPC restarts.
    # Some start scripts return at once, others stay until their app closes.
    (cd "$(dirname "$start")" && MPSELECTOR=1 MPSELECTOR_CARD="$SD" SAMPLE_BASE_ASKED=1 DFOS_AGAIN=1 exec /bin/sh "$start") >> "$log" 2>&1 &
    pid=$!
    seen=
    idle=0
    waited=0
    while mount_matches; do
        if [ -n "$ac50_mod" ]; then
            if ! kill -0 "$pid" 2>/dev/null; then
                wait "$pid" || true
                if akai_running; then
                    release_raw
                    finish
                fi
                clear_akai_dropins
                message="$label did not start"
                break
            elif [ "$waited" -ge 60 ]; then
                kill "$pid" 2>/dev/null || true
                if akai_running; then
                    release_raw
                    finish
                fi
                clear_akai_dropins
                message="$label did not start"
                break
            fi
            sleep 1
            waited=$((waited + 1))
            continue
        fi
        if [ -e "$STAND_IN/mpc-select.conf" ]; then
            # The firmware has stopped "Akai": from here the service is the real one.
            akai_running || real_akai
        elif akai_running; then
            release_raw
            finish
        fi
        if [ -n "$ready" ]; then
            # The standard's way out: its start script ends when the user quits.
            if ! kill -0 "$pid" 2>/dev/null && [ "$(holders)" = "$quiet" ]; then
                wait "$pid" || message="$label stopped with an error"
                break
            fi
        elif [ "$(holders)" != "$quiet" ]; then
            seen=1
            idle=0
        elif [ -n "$seen" ]; then
            idle=$((idle + 1))
            [ "$idle" -lt 3 ] || { [ "$idle" -lt 20 ] && still_loading; } || break
        elif [ "$waited" -ge 60 ]; then
            message="$label did not start"
            break
        fi
        sleep 1
        waited=$((waited + 1))
    done
    release_raw
}

stage_verified() {
    manifest=$STAGE/SHA256SUMS
    case "$choice" in
        sampqol) required='name run.sh sampler.sh mpcqol.so qol-snap.sh' ;;
        gridzilla) required='name run.sh sampler.sh' ;;
        melodee) required='name run.sh sample-base restore-selector.sh stems.sha256 caption' ;;
        mpc-simple) required='name run.sh app.sh mpcsimple caption' ;;
        *) required= ;;
    esac
    if [ -n "$required" ]; then
        [ ! -f "$STAGE/sampler-return.so" ] || required="$required sampler-return.so"
        [ -s "$manifest" ] || return 1
        for file in $required; do
            awk -v file="$file" 'substr($0, 67) == file { found = 1 } END { exit !found }' "$manifest" || return 1
        done
    fi
    [ ! -f "$manifest" ] || (cd "$STAGE" && sha256sum -c SHA256SUMS >/dev/null)
}

rm -f "$VIEW_STATE" && mount_matches || finish
clear_akai_dropins
last=$(cat "$LAST" 2>/dev/null)
while mount_matches; do
    set -- "$FW"/*.[zZ][iI][pP]
    number=0
    for zip; do
        number=$((number + 1))
        [ ! -f "$zip" ] || add_zip "$zip" "$number" "$#" || finish
    done
    set --
    for dir in "$FW"/*/; do
        id=$(basename "$dir")
        [ "$id" != akai ] || continue
        if [ -f "$dir/run.sh" ]; then
            [ -f "$dir/name" ] || continue
            IFS= read -r name < "$dir/name" || [ -n "$name" ] || continue
        elif raw=$(raw_root "$FW/$id"); then
            name=$(raw_name "$id" "$raw")
        else
            continue
        fi
        set -- "$@" "$id" "$name"
    done

    opening_ends
    rm -f "$FAVORITES_OUT" || finish
    choice=$(MPC_SELECT_CARD="$SD" MPC_SELECT_FAVORITES_OUT="$FAVORITES_OUT" MPC_SELECT_VIEW_STATE="$VIEW_STATE" \
        "$RAM/mpc-select" "$last" "$message" "$@") || finish
    mount_matches || finish
    message=
    if [ -f "$FAVORITES_OUT" ]; then
        save_favorites 2>/dev/null || message="Favorites could not be saved"
        rm -f "$FAVORITES_OUT"
        mount_matches || finish
    fi
    if [ "$choice" = /shutdown ]; then
        systemctl poweroff && finish
        message="Could not shut down"
        continue
    fi
    if [ "$choice" != akai ] && [ -f "$FW/$choice/unavailable" ]; then
        IFS= read -r message < "$FW/$choice/unavailable" || :
        [ -n "$message" ] || message="Preview only"
        last=$choice
        continue
    fi
    # An entry opens when its akai file lists this Akai firmware, one version per line.
    raw=
    [ "$choice" = akai ] || [ -f "$FW/$choice/run.sh" ] || raw=$(raw_root "$FW/$choice")
    if [ -z "$raw" ] && [ "$BOOT_MODE" = --developer-mode ] && ! made_for "$AKAI"; then
        case "$choice" in
            akai|mp-doom|pad-lights|melodee|mpc-simple) ;;
            *)
                need=$(made_for_first)
                case "$need:$choice" in
                    :sampqol|:gridzilla) need=1.3.0.12 ;;
                esac
                if [ -n "$need" ]; then
                    message="Requires Akai firmware $need"
                else
                    message="Not verified on Akai firmware 1.4"
                fi
                last=$choice
                continue ;;
        esac
    fi
    if [ "$choice" != "$last" ]; then
        { printf '%s\n' "$choice" > "$LAST" && sync; } 2>/dev/null
    fi
    last=$choice
    if [ "$choice" = akai ]; then
        opening_screen akai Akai
        finish
    fi

    log=$RAM/$choice.log
    if [ -n "$raw" ]; then
        label=$(raw_name "$choice" "$raw")
        run_raw
        continue
    fi

    # The SD card is noexec, and a firmware must not depend on the card staying put.
    IFS= read -r label < "$FW/$choice/name" || label=$choice
    opening_screen "$choice" "$label"
    rm -rf "$STAGE"
    if ! { mkdir -p "$STAGE" && cp -R "$FW/$choice"/* "$STAGE"/ && chmod -R 700 "$STAGE" && stage_verified; }; then
        message="$label is damaged on the card"
        continue
    fi
    (cd "$STAGE" && sh ./run.sh "$SD" "$log") >> "$log" 2>&1 || message="$label stopped with an error"
done
finish
