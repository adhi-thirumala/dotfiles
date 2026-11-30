#!/usr/bin/env bash

empty_marker="__WAYBAR_LEFT_STATUS_EMPTY__"

print_window() {
    local window

    window=$(niri msg --json focused-window 2>/dev/null |
        jq -r 'if . then "\(.app_id) | \(.title)" else empty end')
    printf '%s\n' "${window:-$empty_marker}"
}

print_media() {
    local media

    # Fed by a single long-lived `playerctl --follow` below; polling playerctl
    # here opened a new D-Bus connection 4x/s and flooded the session bus.
    [[ -r ${2-} ]] && media=$(<"$2")
    printf '%s\n' "${media:-$empty_marker}"
}

emit_status() {
    local window=$1
    local media=$2
    local text class

    [[ $window == "$empty_marker" ]] && window=
    [[ $media == "$empty_marker" ]] && media=

    if [[ -n $window && -n $media ]]; then
        text="$window | $media"
    elif [[ -n $window ]]; then
        text=$window
    else
        text=$media
    fi

    if [[ -n $text ]]; then
        class=active
    else
        class=inactive
    fi

    jq --compact-output --null-input \
        --arg text "$text" --arg class "$class" \
        '{text: $text, class: $class}'
}

case ${1-} in
    --print-window)
        print_window
        exit
        ;;
    --print-media)
        print_media "$@"
        exit
        ;;
esac

script_path=$(readlink -f -- "$0")
media_file=${XDG_RUNTIME_DIR:-/tmp}/waybar-left-status-media.$$
: >"$media_file"
printf -v window_command '%q --print-window' "$script_path"
printf -v media_command '%q --print-media %q' "$script_path" "$media_file"

(
    while :; do
        playerctl --follow metadata --format 'Now {{status}} - {{title}} - {{artist}}' 2>/dev/null |
            while IFS= read -r line; do
                printf '%s\n' "$line" >"$media_file.tmp" && mv -f "$media_file.tmp" "$media_file"
            done
        : >"$media_file"
        sleep 2
    done
) &
follow_pid=$!

exec {window_fd}< <(
    zscroll -l 40 -d 0.25 -u true -U 0.2 -e true "$window_command"
)
window_pid=$!
exec {media_fd}< <(
    zscroll -l 40 -d 0.25 -u true -U 0.2 -e true "$media_command"
)
media_pid=$!

cleanup() {
    trap - EXIT
    pkill -P "$follow_pid" 2>/dev/null
    kill "$window_pid" "$media_pid" "$follow_pid" 2>/dev/null
    wait "$window_pid" "$media_pid" "$follow_pid" 2>/dev/null
    exec {window_fd}<&-
    exec {media_fd}<&-
    rm -f -- "$media_file" "$media_file.tmp"
}

trap cleanup EXIT
trap 'exit 0' HUP INT TERM

window=$empty_marker
media=$empty_marker
window_seen=false
media_seen=false

while kill -0 "$window_pid" 2>/dev/null &&
    kill -0 "$media_pid" 2>/dev/null; do
    changed=false

    if IFS= read -r -t 0.05 -u "$window_fd" text; then
        window=$text
        window_seen=true
        changed=true
    fi
    if IFS= read -r -t 0.05 -u "$media_fd" text; then
        media=$text
        media_seen=true
        changed=true
    fi

    if [[ $changed == true && $window_seen == true && $media_seen == true ]]; then
        emit_status "$window" "$media"
    fi
done
