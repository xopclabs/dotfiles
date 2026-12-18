# Serves clipboard images, never text, to a remote Claude Code over an SSH-forwarded socket.
# Protocol: one request line, "TYPES" or "GET <mime>"; the reply is the raw answer, then EOF.

image_types() {
    timeout 2 wl-paste --list-types 2>/dev/null | grep -E '^image/[A-Za-z0-9.+-]+$' || true
}

IFS=' ' read -r cmd mime || exit 0
mime=${mime%$'\r'}

case "$cmd" in
    TYPES)
        image_types
        ;;
    GET)
        # Check the live clipboard, so only a type it actually holds as an image is ever served.
        if image_types | grep -qxF -- "$mime"; then
            timeout 5 wl-paste --no-newline --type "$mime"
        fi
        ;;
esac
exit 0
