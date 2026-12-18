# Claude Code Stop/Notification hook: desktop notification naming the tmux location.
# Usage: claude-tmux-notify [--force] < hook-input.json
# --force skips the focus check (manual test). Always exits 0 so it never blocks Claude.

esc=$'\033'
st="$esc\\"
force=0
[ "${1:-}" = "--force" ] && force=1

sanitize() {
    # Control chars break the escape sequence, and ';' is the OSC 777 field separator.
    printf '%s' "$1" | tr '\000-\037\177' ' ' | tr ';' ','
}

wrap_for_tmux() {
    printf '%sPtmux;%s%s' "$esc" "${1//$esc/$esc$esc}" "$st"
}

# Notify unless focus can be proven: tmux only clears a client's "focused" flag when focus-events is on.
pane_is_focused() {
    [ "$(tmux show -sv focus-events 2>/dev/null)" = "on" ] || return 1
    tmux list-clients -F '#{client_flags}	#{pane_id}' 2>/dev/null \
        | awk -F '\t' -v pane="$TMUX_PANE" '$2 == pane && $1 ~ /(^|,)focused(,|$)/ { found = 1 } END { exit !found }'
}

main() {
    [ -n "${TMUX:-}" ] && [ -n "${TMUX_PANE:-}" ] || return 0

    local input=""
    [ -t 0 ] || input=$(timeout 1 cat)

    local event message cwd
    event=$(jq -r '.hook_event_name // empty' <<<"$input" 2>/dev/null)
    message=$(jq -r '.message // empty' <<<"$input" 2>/dev/null)
    cwd=$(jq -r '.cwd // empty' <<<"$input" 2>/dev/null)
    cwd=${cwd:-$PWD}

    if [ "$force" -eq 0 ] && pane_is_focused; then
        return 0
    fi

    local info session_display session window pane pane_count window_name tty
    info=$(tmux display-message -p -t "$TMUX_PANE" \
        '#{?session_group,#{session_group},#{session_name}}	#{session_name}	#{window_index}	#{pane_index}	#{window_panes}	#{window_name}	#{pane_tty}') || return 0
    IFS=$'\t' read -r session_display session window pane pane_count window_name tty <<<"$info"
    [ -n "$tty" ] && [ -w "$tty" ] || return 0

    local target="$session_display:$window"
    [ "${pane_count:-1}" -gt 1 ] 2>/dev/null && target+=".$pane"

    local status
    case "$event" in
        Stop) status="finished" ;;
        Notification) status=${message:-"needs your attention"} ;;
        *) status=${message:-"waiting"} ;;
    esac

    local home_cwd=$cwd
    case "$cwd" in
        "$HOME") home_cwd="~" ;;
        "$HOME"/*) home_cwd="~${cwd#"$HOME"}" ;;
    esac

    local title body
    title=$(sanitize "Claude Code — $target")
    body=$(sanitize "$status · ${window_name:-unnamed} · $home_cwd")

    local termnames
    termnames=$(tmux list-clients -t "$session" -F '#{client_termname}' 2>/dev/null)

    # OSC 99 is kitty's richer protocol; kitty and most other terminals also show OSC 777.
    local osc=${CLAUDE_NOTIFY_OSC:-auto}
    if [ "$osc" = "auto" ]; then
        osc=777
        if [ -n "${KITTY_WINDOW_ID:-}" ] || grep -q 'kitty' <<<"$termnames"; then
            osc=99
        fi
    fi

    local sequence
    if [ "$osc" = "99" ]; then
        local id="claude-$$"
        sequence="$esc]99;i=$id:d=0;$title$st$esc]99;i=$id:d=1:p=body;$body$st"
    else
        sequence="$esc]777;notify;$title;$body"$'\a'
    fi

    sequence=$(wrap_for_tmux "$sequence")
    # A tmux client inside another tmux (local tmux -> ssh -> this tmux) needs a second passthrough layer.
    if grep -qE '^(screen|tmux)' <<<"$termnames"; then
        sequence=$(wrap_for_tmux "$sequence")
    fi

    # BEL goes to the pane unwrapped, so tmux's bell monitoring marks the window too.
    printf '%s\a' "$sequence" >"$tty"
}

main || true
exit 0
