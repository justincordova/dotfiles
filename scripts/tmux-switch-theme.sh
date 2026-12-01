#!/usr/bin/env bash

THEME="$1"
THEME_FILE="$HOME/.tmux.theme.conf"

# Canonical Jellybeans theme lives in the dotfiles repo (single source of truth).
JELLYBEANS_SRC="$HOME/dotfiles/tmux/.tmux.theme.conf"

# ~/.tmux.theme.conf is normally a stow symlink to $JELLYBEANS_SRC. Writing
# through it would overwrite the tracked file, so other themes replace the
# link with a local file and Jellybeans restores the link.

# Jellybeans: static theme (no catppuccin plugin)
if [ "$THEME" = "jellybeans" ]; then
    ln -sfn "$JELLYBEANS_SRC" "$THEME_FILE"

    tmux source-file ~/.tmux.conf > /dev/null 2>&1
    tmux display-message "Theme switched to Jellybeans"
    exit 0
fi

rm -f "$THEME_FILE"

# Start writing the theme configuration
echo "# $THEME Theme (via catppuccin/tmux)" > "$THEME_FILE"
echo "set -g @plugin 'catppuccin/tmux'" >> "$THEME_FILE"

# Common Styling & Layout Configuration
# Set Flavor first to ensure it loads correctly
case "$THEME" in
    "catppuccin")
        echo "set -g @catppuccin_flavor 'frappe'" >> "$THEME_FILE"
        ;;
    "dracula")
        echo "set -g @catppuccin_flavor 'mocha'" >> "$THEME_FILE" # Dark/Contrast
        ;;
    "nord")
        echo "set -g @catppuccin_flavor 'macchiato'" >> "$THEME_FILE" # Cooler/Muted
        ;;
    "rose-pine")
        echo "set -g @catppuccin_flavor 'mocha'" >> "$THEME_FILE"
        ;;
    "gruvbox")
        echo "set -g @catppuccin_flavor 'mocha'" >> "$THEME_FILE" # Warm/Dark
        ;;
    "tokyo-night")
        echo "set -g @catppuccin_flavor 'mocha'" >> "$THEME_FILE"
        ;;
    "github-dark")
        echo "set -g @catppuccin_flavor 'mocha'" >> "$THEME_FILE"
        ;;
    *)
        echo "set -g @catppuccin_flavor 'frappe'" >> "$THEME_FILE"
        ;;
esac

echo "set -g @catppuccin_window_status_style 'basic'" >> "$THEME_FILE"
# The dot marks a window whose OpenCode needs you (set by opencode-tmux-alert)
echo "set -g @catppuccin_window_current_text ' #{?@opencode-alert,● ,}#{window_name}'" >> "$THEME_FILE"
echo "set -g @catppuccin_window_text ' #{?@opencode-alert,● ,}#{window_name}'" >> "$THEME_FILE"
echo "set -g @catppuccin_window_current_number_color \"#{ @thm_mauve}\"" >> "$THEME_FILE"
echo "set -g @catppuccin_window_number_color \"#{?window_zoomed_flag,#{ @thm_yellow},#{ @thm_overlay_2}}\"" >> "$THEME_FILE"

# Status Line Layout
echo "set -g status-right-length 100" >> "$THEME_FILE"
echo "set -g status-left-length 100" >> "$THEME_FILE"
echo "set -g status-left \"\"" >> "$THEME_FILE"
echo "set -g status-right \"#{E: @catppuccin_status_application}\"" >> "$THEME_FILE"
echo "set -ag status-right \"#{E: @catppuccin_status_session}\"" >> "$THEME_FILE"

# Set Flavor based on selection (Removed previous case statement block)

# Source and install plugins silently
tmux source-file ~/.tmux.conf > /dev/null 2>&1
~/.tmux/plugins/tpm/bin/install_plugins > /dev/null 2>&1

# Show a brief notification
tmux display-message "Theme switched to $THEME (mapped to Catppuccin flavor)"
