# Stands in for xclip/wl-paste on Claude Code's PATH: the two image reads its Ctrl+V makes go to the
# desktop over an SSH-forwarded socket, and every other call goes to the real tool.
# `tool` (xclip or wl-paste) is set by the Nix wrapper above this line.

sock="/tmp/claude-clip-${USER:-$(id -un)}.sock"

run_real() {
    local self dir candidate
    self=$(readlink -f "$0")
    local IFS=:
    for dir in $PATH; do
        candidate="$dir/$tool"
        if [ -x "$candidate" ] && [ "$(readlink -f "$candidate")" != "$self" ]; then
            exec "$candidate" "$@"
        fi
    done
    exit 1
}

ask() {
    [ -S "$sock" ] || return 1
    printf '%s\n' "$1" | socat -t 10 -T 10 - "UNIX-CONNECT:$sock" 2>/dev/null
}

# Parse just enough to recognise the reads; anything unrecognised falls through to the real tool.
request=""
target=""
case "$tool" in
    xclip)
        out=0
        selection=primary
        args=("$@")
        for ((i = 0; i < ${#args[@]}; i++)); do
            case "${args[i]}" in
                -o|-out) out=1 ;;
                -selection|-sel) selection=${args[i + 1]:-}; i=$((i + 1)) ;;
                -t|-target) target=${args[i + 1]:-}; i=$((i + 1)) ;;
            esac
        done
        if [ "$out" -eq 1 ] && [[ "$selection" == c* ]]; then
            case "$target" in
                TARGETS) request="types" ;;
                image/*) request="get" ;;
            esac
        fi
        ;;
    wl-paste)
        args=("$@")
        for ((i = 0; i < ${#args[@]}; i++)); do
            case "${args[i]}" in
                -l|--list-types) request="types" ;;
                -t|--type) target=${args[i + 1]:-}; i=$((i + 1)) ;;
                -p|--primary) request="none" ;;
            esac
        done
        if [ -z "$request" ] && [[ "$target" == image/* ]]; then
            request="get"
        fi
        ;;
esac

case "$request" in
    types)
        types=$(ask TYPES) || run_real "$@"
        [ -n "$types" ] || run_real "$@"
        if [ "$tool" = "xclip" ]; then
            echo TARGETS
        fi
        printf '%s\n' "$types"
        exit 0
        ;;
    get)
        tmp=$(mktemp)
        if ask "GET $target" >"$tmp" && [ -s "$tmp" ]; then
            cat "$tmp"
            rm -f "$tmp"
            exit 0
        fi
        rm -f "$tmp"
        run_real "$@"
        ;;
esac
run_real "$@"
