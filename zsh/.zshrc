export ZSH="$HOME/.oh-my-zsh"
export BAT_THEME="TwoDark"   # also delta's syntax theme
export BUN_INSTALL="$HOME/.bun"
export NVM_DIR="$HOME/.nvm"
export GOPATH="$HOME/go"

# --- PATH (set once, before plugins) ---
typeset -U path PATH
# Homebrew: /opt/homebrew on Apple Silicon, /home/linuxbrew on Linux. Absent on
# plain Ubuntu, where apt handles packages -- so probe rather than assume.
for _brew in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
  [[ -x "$_brew" ]] && eval "$("$_brew" shellenv)" && break
done
unset _brew
path=(
  "$HOME/.antigravity/antigravity/bin"
  "$BUN_INSTALL/bin"
  "$HOME/.local/bin"
  "$HOME/.fly/bin"
  "$GOPATH/bin"
  "$HOME/.cargo/bin"
  /usr/local/go/bin
  $path
)
export PATH

# --- Zsh Config ---
ZSH_THEME=""
ENABLE_CORRECTION="false"
plugins=(git zsh-autosuggestions zsh-syntax-highlighting web-search z)
source $ZSH/oh-my-zsh.sh

# --- History & Completion ---
HISTSIZE=10000; SAVEHIST=10000; HISTFILE=~/.zsh_history
setopt inc_append_history share_history hist_ignore_dups hist_ignore_space hist_verify
zstyle ':completion::complete:*' use-cache on
zstyle ':completion::complete:*' cache-path ~/.zsh/cache

# --- Tools Initialization ---
eval "$(starship init zsh)"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# .gitconfig sets core.editor to `code --wait`; over plain SSH there is no
# `code`, so commits would fail to open an editor. GIT_EDITOR overrides it.
command -v code >/dev/null 2>&1 || export GIT_EDITOR=nvim

# Conda (macOS install path; skipped where absent)
if [ -x /opt/anaconda3/bin/conda ]; then
  __conda_setup="$('/opt/anaconda3/bin/conda' 'shell.zsh' 'hook' 2> /dev/null)"
  if [ $? -eq 0 ]; then eval "$__conda_setup"; elif [ -f "/opt/anaconda3/etc/profile.d/conda.sh" ]; then . "/opt/anaconda3/etc/profile.d/conda.sh"; fi
  unset __conda_setup
fi

# --- Aliases ---
alias c='clear'
alias reload='source ~/.zshrc'
alias ls='eza'
alias ll='eza -la'
alias l='eza -l'
alias lt='eza --tree'

# Shared aliases (bash + zsh)
[ -f "$HOME/.shell_aliases" ] && source "$HOME/.shell_aliases"

# Navigation
alias v="nvim"
[[ "$OSTYPE" == darwin* ]] && \
  alias obi="cd $HOME/Library/Mobile\ Documents/iCloud~md~obsidian/Documents/obi"
alias codep='code .. --reuse-window'
alias cc='claude'
alias oc='opencode'
alias dc='dotcor'
ne() {
  if [[ -n "$1" ]]; then
    if [[ -d "$1" ]]; then
      NVIM_NO_DASHBOARD=1 nvim -c "cd $1" -c "Neotree reveal" -c "wincmd l" -c "close" -c "1bwipeout"
    else
      echo "Error: '$1' is not a directory"
      return 1
    fi
  else
    NVIM_NO_DASHBOARD=1 nvim -c "Neotree reveal" -c "wincmd l" -c "close" -c "1bwipeout"
  fi
}

# Git
alias lg="lazygit"
alias gmp="git checkout main && git pull"

# Dev / Misc
alias ports='lsof -nP -iTCP -sTCP:LISTEN'
alias py3='python3'
alias py='python'
alias fishy="asciiquarium"
alias ghd='gh dash'
# ngrok misparses TERM=tmux-256color as Solaris and disables its color UI
# (https://github.com/ngrok/ngrok/issues/100). Override TERM just for ngrok
# rather than changing tmux's default-terminal, which would break truecolor
# elsewhere (e.g. Neovim).
ngrok() { TERM=xterm-256color command ngrok "$@"; }

# --- Functions ---
mkcd() { mkdir -p "$1" && cd "$1"; }
if [[ "$OSTYPE" == darwin* ]]; then
  cot() { if [ $# -eq 0 ]; then open -a CotEditor; else open -a CotEditor "$@"; fi }
fi

idlem() {
  echo "1) Asciiquarium\n2) Pipes\n3) Cbonsai\n4) TTY Clock\n> "
  read -k 1 opt; echo ""
  case $opt in
    1) asciiquarium ;; 2) pipes.sh ;; 3) cbonsai ;; 4) tty-clock -s -c -C 5 -t ;; *) echo "Invalid option." ;;
  esac
}

# --- Auto-start ---
# Ghostty locally, or any SSH login (so work survives a dropped connection).
# Skipped inside VS Code's terminal, and with NO_TMUX=1 as an escape hatch:
#   ssh -t host NO_TMUX=1 zsh -l
if command -v tmux &>/dev/null && [ -z "$TMUX" ] && [ -z "$NO_TMUX" ] \
  && [ "$TERM_PROGRAM" != "vscode" ] \
  && { [ "$TERM_PROGRAM" = "ghostty" ] || [ -n "$SSH_CONNECTION" ]; }; then
  exec tmux new-session -A -s main
fi
