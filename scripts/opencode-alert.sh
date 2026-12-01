#!/usr/bin/env bash
# Alert script for the opencode-tmux-alert CLI plugin (see opencode/cli.json).
#
# Marks the tmux window whose OpenCode needs you, so the tab bar shows a dot on
# it, and posts a macOS notification when the terminal is not the frontmost app.
# The plugin's bundled clear script removes the mark, so only alerting is
# customised here. Do not read stdin: the plugin leaves it open.

set -euo pipefail

PANE_ID="${TMUX_PANE:-}"
[ -z "$PANE_ID" ] && exit 0

# No dot on the tab you're already looking at: nothing would clear it until you
# left and came back.
visible=$(tmux display-message -p -t "$PANE_ID" '#{&&:#{window_active},#{session_attached}}' 2>/dev/null || echo 0)

# Same options the bundled alert script sets, so the bundled clear script
# still works. One command list, so another pane's clear can't interleave.
# refresh-client redraws the tab bar now instead of on the next status-interval.
if [ "$visible" != "1" ]; then
  tmux set-option -p -t "$PANE_ID" @opencode-alert-pane 1 \; \
    set-option -w -t "$PANE_ID" @opencode-alert 1 \; \
    refresh-client -S 2>/dev/null || true
fi

[ "$(uname)" = "Darwin" ] || exit 0

# lsappinfo needs no Automation permission, unlike asking System Events.
front=$(lsappinfo info -only name "$(lsappinfo front)" 2>/dev/null || true)
case "$front" in
  *Ghostty* | *ghostty*) exit 0 ;;
esac

case "${OPENCODE_ALERT_REASON:-}" in
  permission) message="Needs permission" ;;
  question) message="Has a question" ;;
  error) message="Turn failed" ;;
  *) message="Finished" ;;
esac

window=$(tmux display-message -p -t "$PANE_ID" '#{window_index}: #{window_name}' 2>/dev/null || echo "tmux")

osascript - "$message" "OpenCode ($window)" <<'EOF' >/dev/null 2>&1 || true
on run argv
  display notification (item 1 of argv) with title (item 2 of argv)
end run
EOF
