#!/usr/bin/env bash
#
# Provision a Mac to match this one: Homebrew packages and apps, dotfiles,
# Node, Neovim plugins and agent config. Idempotent -- safe to re-run. Phases
# can be run in isolation.
#
#   ./bootstrap.sh                    # every phase
#   ./bootstrap.sh packages node      # only those phases
#   INSTALL_XCODE=1 ./bootstrap.sh packages   # also install Xcode (~15 GB)
#   DRY_RUN=1 ./bootstrap.sh          # print install actions, change nothing
#
# Phases run in this order, and the order matters:
#   preflight packages link node nvim agents
# preflight always runs: every later phase needs Homebrew on PATH.
#
set -euo pipefail

DOTFILES_DIR="${DOTFILES_DIR:-$HOME/dotfiles}"
AGENT_DIR="${AGENT_DIR:-$HOME/agent}"
DOTFILES_REPO="${DOTFILES_REPO:-git@github.com:justincordova/dotfiles.git}"
AGENT_REPO="${AGENT_REPO:-git@github.com:justincordova/agents.git}"
BREWFILE="$DOTFILES_DIR/macos/Brewfile"

FAILED=()
PHASES=("$@")

# All logging goes to stderr, matching linux/bootstrap.sh.
c_head() { printf '\n\033[1;36m%s\033[0m\n' "$*" >&2; }
c_good() { printf '  \033[0;32m%s\033[0m\n' "$*" >&2; }
c_warn() { printf '  \033[0;33m%s\033[0m\n' "$*" >&2; }
c_info() { printf '  \033[0;90m%s\033[0m\n' "$*" >&2; }
c_err()  { printf '  \033[0;31m%s\033[0m\n' "$*" >&2; }

phase() {
  local p
  [ ${#PHASES[@]} -eq 0 ] && return 0
  for p in ${PHASES[@]+"${PHASES[@]}"}; do [ "$p" = "$1" ] && return 0; done
  return 1
}

have() { command -v "$1" >/dev/null 2>&1; }

# True when a path resolves inside the dotfiles checkout. Stow folds a whole
# directory into one symlink when it can (~/.config/gh-dash -> the repo), so a
# file under it looks like a real file but is the tracked one.
in_dotfiles() {
  local dir
  dir=$(cd "$(dirname "$1")" 2>/dev/null && pwd -P) || return 1
  case "$dir/" in "$(cd "$DOTFILES_DIR" && pwd -P)/"*) return 0 ;; esac
  return 1
}

# Puts nvm's node and npm on PATH. nvm.sh references unset variables.
load_nvm() {
  export NVM_DIR="$HOME/.nvm"
  if [ -s "$NVM_DIR/nvm.sh" ]; then
    set +u
    # shellcheck disable=SC1091
    . "$NVM_DIR/nvm.sh"
    set -u
  fi
  return 0
}

run() {
  if [ -n "${DRY_RUN:-}" ]; then
    c_info "DRY: $*"
    return 0
  fi
  "$@"
}

# ------------------------------------------------------------------ preflight --

c_head 'Preflight'

if [ "$(uname -s)" != Darwin ]; then
  echo "This script is for macOS. On Linux use linux/bootstrap.sh." >&2
  exit 1
fi

# ${arr[@]+...}: macOS bash 3.2 treats an empty array as unset under set -u.
for p in ${PHASES[@]+"${PHASES[@]}"}; do
  case "$p" in
    packages|link|node|nvim|agents) ;;
    *) echo "Unknown phase: $p (expected: packages link node nvim agents)" >&2; exit 1 ;;
  esac
done

c_good "macOS $(sw_vers -productVersion) ($(uname -m))"

# Apple Silicon installs to /opt/homebrew, Intel to /usr/local.
for prefix in /opt/homebrew /usr/local; do
  if [ -x "$prefix/bin/brew" ]; then eval "$("$prefix/bin/brew" shellenv)"; break; fi
done

if ! have brew; then
  # The Homebrew installer also installs the Xcode Command Line Tools (git,
  # clang, make), so there is no separate xcode-select step.
  c_info 'installing Homebrew (asks for your password)'
  run /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  for prefix in /opt/homebrew /usr/local; do
    if [ -x "$prefix/bin/brew" ]; then eval "$("$prefix/bin/brew" shellenv)"; break; fi
  done
fi

if have brew; then
  c_good "$(brew --version | head -1)"
elif [ -n "${DRY_RUN:-}" ]; then
  c_info 'DRY: Homebrew would be installed; later phases assume it'
else
  c_err 'Homebrew is not on PATH after install -- open a new shell and re-run'
  exit 1
fi

run mkdir -p "$HOME/.local/bin"
export PATH="$HOME/.local/bin:$PATH"

# ------------------------------------------------------------------- packages --

if phase packages; then
  c_head 'Homebrew packages and apps'

  if [ -n "${DRY_RUN:-}" ]; then
    c_info "DRY: brew bundle --file $BREWFILE"
    # brew bundle check reports on stderr; show only the "needs install" lines.
    have brew && brew bundle check --file "$BREWFILE" --verbose 2>&1 \
      | grep '^→' | sed 's/^/    /' >&2 || true
  else
    # Homebrew refuses formulae from third-party taps until they are trusted.
    # Read them from the Brewfile (brew "owner/tap/formula") so the two can't
    # drift. Tap first: trusting a formula from a missing tap may not stick.
    third_party=$(sed -nE 's/^brew "([^"/]+\/[^"/]+\/[^"]+)".*/\1/p' "$BREWFILE")
    for f in $third_party; do
      brew tap "${f%/*}" >/dev/null 2>&1 || true
      brew trust --formula "$f" >/dev/null 2>&1 || FAILED+=("brew trust --formula $f")
    done

    # One bad cask must not abort the rest: brew bundle keeps going and exits
    # non-zero at the end, and the summary below says what to look at.
    if brew bundle --file "$BREWFILE"; then
      c_good 'Brewfile installed'
    else
      FAILED+=("brew bundle (re-run: brew bundle --file $BREWFILE)")
      c_err 'some Brewfile entries failed -- App Store entries need an App Store sign-in'
    fi
  fi

  if [ -n "${INSTALL_XCODE:-}" ]; then
    if [ -d /Applications/Xcode.app ]; then
      c_info 'Xcode (already installed)'
    elif run mas install 497799835; then
      c_good 'Xcode'
    else
      FAILED+=("Xcode (mas install 497799835)")
    fi
  fi
fi

# ----------------------------------------------------------------------- link --

if phase link; then
  c_head 'Repos + dotfiles'

  [ -d "$DOTFILES_DIR/.git" ] || run git clone "$DOTFILES_REPO" "$DOTFILES_DIR"
  # A new Mac has no GitHub SSH key yet; the clone failing must not stop the
  # rest of the phase.
  if [ ! -d "$AGENT_DIR/.git" ]; then
    run git clone "$AGENT_REPO" "$AGENT_DIR" \
      || { FAILED+=("clone $AGENT_REPO (add an SSH key to GitHub, then re-run: ./bootstrap.sh link)"); c_err 'agents repo clone failed'; }
  fi

  # Stow is all-or-nothing: one pre-existing real file aborts every package.
  # macOS ships none of these, but apps launched before bootstrap may create
  # some (opencode, lazygit, gh-dash, ghostty). Move any real file aside first.
  STOW_TARGETS=(
    "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.zshenv" "$HOME/.vimrc"
    "$HOME/.gitconfig" "$HOME/.gitignore_global" "$HOME/.shell_aliases"
    "$HOME/.config/starship.toml" "$HOME/.config/nvim"
    "$HOME/.config/opencode/opencode.json" "$HOME/.config/opencode/tui.json"
    "$HOME/.config/opencode/cli.json" "$HOME/.config/lazygit/config.yml"
    "$HOME/.config/ghostty/config" "$HOME/.config/ghostty/themes"
    "$HOME/.tmux.conf" "$HOME/.tmux.theme.conf" "$HOME/.config/gh-dash/config.yml"
  )
  for t in "${STOW_TARGETS[@]}"; do
    # -e and not -L: a real file/dir, not a symlink we own.
    if [ -e "$t" ] && [ ! -L "$t" ] && ! in_dotfiles "$t"; then
      run mv "$t" "$t.pre-stow"
      [ -z "${DRY_RUN:-}" ] && c_warn "moved $t -> $t.pre-stow"
    fi
  done

  packages=(zsh bash git nvim opencode starship vim shell tmux gh-dash lazygit ghostty)
  if [ -n "${DRY_RUN:-}" ]; then
    c_info "DRY: stow -R ${packages[*]}"
  elif have stow; then
    # Pre-create these so stow links their files one by one. Left absent, stow
    # symlinks the whole directory into the repo, and opencode (secrets.env,
    # node_modules) and lazygit (state.yml) then write inside the checkout.
    mkdir -p "$HOME/.config/opencode" "$HOME/.config/lazygit" "$HOME/.config/ghostty"
    if ( cd "$DOTFILES_DIR" && stow -R "${packages[@]}" ); then
      c_good "stowed: ${packages[*]}"
    else
      FAILED+=("stow (a file in the way? see the stow error above)")
    fi
  else
    FAILED+=("stow (run the packages phase first)"); c_err 'stow not installed'
  fi

  # oh-my-zsh plus the two plugins ~/.zshrc expects; without them zsh errors
  # on every start. Runs after stow on purpose: with no ~/.zshrc present the
  # installer writes its own template, which KEEP_ZSHRC does not prevent.
  if [ ! -d "$HOME/.oh-my-zsh" ]; then
    run sh -c 'RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"' \
      && c_good 'oh-my-zsh' || FAILED+=("oh-my-zsh")
    # If it replaced the stowed symlink anyway, put ours back.
    if [ -z "${DRY_RUN:-}" ] && [ -f "$HOME/.zshrc" ] && [ ! -L "$HOME/.zshrc" ]; then
      c_warn 'oh-my-zsh replaced ~/.zshrc -- restoring the stowed one'
      mv "$HOME/.zshrc" "$HOME/.zshrc.oh-my-zsh-template"
      ( cd "$DOTFILES_DIR" && stow -R zsh ) || FAILED+=("stow zsh")
    fi
  else
    c_info 'oh-my-zsh (already installed)'
  fi
  zsh_custom="$HOME/.oh-my-zsh/custom"
  for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
    if [ ! -d "$zsh_custom/plugins/$plugin" ]; then
      run git clone -q "https://github.com/zsh-users/$plugin" "$zsh_custom/plugins/$plugin" \
        && c_good "$plugin" || FAILED+=("$plugin")
    fi
  done

  # gh-dash (the `ghd` alias). `gh extension install` works before
  # `gh auth login`, but `gh extension list` doesn't, so check the directory.
  if have gh && [ ! -d "${XDG_DATA_HOME:-$HOME/.local/share}/gh/extensions/gh-dash" ]; then
    run gh extension install dlvhdr/gh-dash && c_good 'gh-dash' || FAILED+=("gh-dash")
  fi

  # Machine-local git settings. Identity is tracked in git/.gitconfig.
  if [ ! -f "$HOME/.gitconfig.local" ]; then
    if [ -n "${DRY_RUN:-}" ]; then
      c_info "DRY: write $HOME/.gitconfig.local"
    else
      cat > "$HOME/.gitconfig.local" <<'EOF'
[core]
	autocrlf = input
[credential]
	helper = osxkeychain
EOF
      c_good "created $HOME/.gitconfig.local"
    fi
  fi

  # tmux plugin manager plus the plugins .tmux.conf declares. install_plugins
  # asks a running server for the config, so start a throwaway detached one.
  tpm="$HOME/.tmux/plugins/tpm"
  [ -d "$tpm" ] || run git clone -q https://github.com/tmux-plugins/tpm "$tpm"
  if have tmux && [ -z "${DRY_RUN:-}" ]; then
    tmux new-session -d -s bootstrap-tpm 2>/dev/null || true
    if "$tpm/bin/install_plugins" >/dev/null 2>&1; then
      c_good 'tmux plugins'
    else
      FAILED+=("tmux plugins (inside tmux: prefix + I)")
    fi
    tmux kill-session -t bootstrap-tpm 2>/dev/null || true
  fi
fi

# ----------------------------------------------------------------------- node --

if phase node; then
  c_head 'Node + global CLIs'

  # PROFILE=/dev/null: the installer would append to the stowed ~/.zshrc,
  # which already loads ~/.nvm/nvm.sh.
  if [ ! -d "$HOME/.nvm" ]; then
    run bash -c 'curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | PROFILE=/dev/null bash' \
      || FAILED+=("nvm installer")
  fi
  load_nvm

  if type nvm >/dev/null 2>&1; then
    # nvm references unset variables, so it can't run under set -u.
    set +u
    if run nvm install --lts && run nvm alias default 'lts/*'; then
      set -u
      c_good "node $(node --version 2>/dev/null || echo '?')"
    else
      set -u
      FAILED+=("nvm install --lts")
    fi
  elif [ -n "${DRY_RUN:-}" ]; then
    c_info 'DRY: nvm install --lts'
  else
    FAILED+=("nvm"); c_err 'nvm not loaded -- open a new shell and re-run: ./bootstrap.sh node'
  fi

  # SHELL=/bin/sh stops the bun installer editing the stowed ~/.zshrc, which
  # already puts ~/.bun/bin on PATH.
  if ! have bun && [ ! -x "$HOME/.bun/bin/bun" ]; then
    run bash -c 'curl -fsSL https://bun.sh/install | SHELL=/bin/sh bash' \
      && c_good 'bun' || FAILED+=("bun")
  fi

  if have pnpm; then
    c_info 'pnpm (already installed)'
  elif have npm; then
    run npm install -g pnpm || FAILED+=("npm: pnpm")
  else
    c_warn 'npm unavailable -- skipping global installs'
  fi

  # agent-browser drives a real Chrome; fetch it once.
  if have agent-browser && [ -z "$(ls -A "$HOME/.agent-browser/browsers" 2>/dev/null)" ]; then
    run agent-browser install || FAILED+=("agent-browser install")
  fi

  # The native installer auto-updates, unlike the Homebrew cask.
  if ! have claude && [ ! -x "$HOME/.local/bin/claude" ]; then
    run bash -c 'curl -fsSL https://claude.ai/install.sh | bash' \
      && c_good 'claude' || FAILED+=("claude")
  fi
fi

# ----------------------------------------------------------------------- nvim --

if phase nvim; then
  c_head 'Neovim'

  # Mason builds some tools with npm (prettierd, sql-formatter); when this phase
  # runs alone, node is not on PATH yet.
  load_nvm

  if have nvim && [ -z "${DRY_RUN:-}" ]; then
    # Lazy! restore can rewrite lazy-lock.json; keep the tracked file clean if
    # it was clean before.
    lock=nvim/.config/nvim/lazy-lock.json
    lock_clean=0
    git -C "$DOTFILES_DIR" diff --quiet -- "$lock" && lock_clean=1
    nvim --headless '+Lazy! restore' +qa >/dev/null 2>&1 || true
    [ "$lock_clean" = 1 ] && git -C "$DOTFILES_DIR" checkout -q -- "$lock"
    c_good 'plugins restored from lazy-lock.json'

    # LSP servers install themselves on first open; formatters and linters don't.
    if nvim --headless '+Lazy! load mason.nvim' \
        "+luafile $DOTFILES_DIR/scripts/mason-install-tools.lua" +qa; then
      c_good 'mason formatters and linters'
    else
      FAILED+=("mason tools (re-run: ./bootstrap.sh nvim)")
    fi

    # conform.nvim formats Go with goimports, which Mason doesn't package.
    if ! have goimports && [ ! -x "$HOME/go/bin/goimports" ]; then
      go install golang.org/x/tools/cmd/goimports@latest \
        && c_good 'goimports' || FAILED+=("goimports")
    fi
  elif [ -n "${DRY_RUN:-}" ]; then
    c_info "DRY: nvim --headless '+Lazy! restore' +qa"
    c_info "DRY: install mason formatters and linters, goimports"
  else
    FAILED+=("neovim (run the packages phase first)"); c_err 'nvim not installed'
  fi
fi

# --------------------------------------------------------------------- agents --

if phase agents; then
  c_head 'Agent config (Claude Code + OpenCode)'

  if [ -x "$AGENT_DIR/install.sh" ]; then
    run "$AGENT_DIR/install.sh" || FAILED+=("$AGENT_DIR/install.sh")
  else
    c_warn "not found: $AGENT_DIR/install.sh"
  fi

  load_nvm
  plugins_dir="$DOTFILES_DIR/opencode/.config/opencode/v2-plugins"
  if have npm || [ -n "${DRY_RUN:-}" ]; then
    run bash -c "cd '$plugins_dir' && npm ci --ignore-scripts --no-audit --no-fund" \
      && c_good 'opencode v2-plugins deps' || FAILED+=("v2-plugins npm ci")
  else
    FAILED+=("v2-plugins npm ci"); c_err 'npm unavailable -- run the node phase first'
  fi

  run mkdir -p "$HOME/.opencode/plugins"
  run ln -sfn "$HOME/.config/opencode/v2-plugins/rtk.ts" "$HOME/.opencode/plugins/rtk.ts"
  c_good 'rtk opencode plugin'

  secrets="$HOME/.config/opencode/secrets.env"
  if [ ! -f "$secrets" ]; then
    if [ -n "${DRY_RUN:-}" ]; then
      c_info "DRY: write $secrets"
    else
      cat > "$secrets" <<'EOF'
# Secrets for OpenCode MCP servers. Untracked; sourced by ~/.zshenv.
export CONTEXT7_API_KEY=
export FIRECRAWL_API_KEY=
EOF
      chmod 600 "$secrets"
      c_warn "created $secrets -- fill in the API keys"
    fi
  fi
fi

# -------------------------------------------------------------------- summary --

c_head 'Summary'
if [ ${#FAILED[@]} -gt 0 ]; then
  c_warn "${#FAILED[@]} item(s) failed:"
  for f in "${FAILED[@]}"; do c_err "  $f"; done
else
  c_good 'all phases completed'
fi

cat <<'EOF'

Next:
  1. Open a new terminal (Ghostty) so zsh, nvm and Homebrew are on PATH
  2. Fill in API keys in ~/.config/opencode/secrets.env
  3. rtk init -g        (Claude Code hook; NOT --opencode)
  4. gh auth login
  5. claude   -> /login
  6. opencode -> /connect  (Anthropic, Google), /mcps for supabase + atlassian
  7. Sign in to the apps (see macos/README.md)

EOF
