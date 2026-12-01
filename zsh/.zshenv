# Sourced by EVERY zsh invocation (interactive or not), unlike .zshrc.
# Anything that spawns a non-interactive shell -- including the OpenCode
# background service that resolves {env:...} references -- picks secrets up here.
[ -f "$HOME/.config/opencode/secrets.env" ] && source "$HOME/.config/opencode/secrets.env"

# lazygit on macOS ignores ~/.config unless told; the tmux popup runs it via zsh -c.
export LG_CONFIG_FILE="$HOME/.config/lazygit/config.yml"
