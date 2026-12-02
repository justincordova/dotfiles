# dotfiles

Personal dotfiles for macOS, Windows, and Linux.

- **macOS** — [`macos/bootstrap.sh`](macos/README.md) provisions a new Mac (Homebrew
  + [`Brewfile`](macos/Brewfile)) and [GNU Stow](https://www.gnu.org/software/stow/)
  symlinks each package into `$HOME`.
- **Windows** — [`windows/bootstrap.ps1`](windows/README.md) provisions the machine
  (winget + upstream installers) and symlinks the shared configs (`nvim/`, `starship/`,
  `git/`, `opencode/`, `gh-dash/`, `lazygit/`) into their Windows locations.
- **Linux** — [`linux/bootstrap.sh`](linux/README.md) provisions an Ubuntu, Debian
  or Fedora box (apt/dnf + upstream installers) and stows the same packages macOS uses.

`nvim/`, `starship/`, and `git/` are shared by both platforms. Anything
platform-specific (credential helper, line endings, identity) lives in the
untracked `~/.gitconfig.local`.

## Layout

Each top-level directory is a Stow package whose internal structure mirrors `$HOME`.
Stowing a package symlinks its contents into the right place.

| Package     | Symlinks to                  | Notes                                  |
| ----------- | ---------------------------- | -------------------------------------- |
| `bash/`     | `~/.bashrc`                  | Bash shell config (Starship prompt)    |
| `git/`      | `~/.gitconfig`, global ignore | Identity lives in `~/.gitconfig.local` |
| `nvim/`     | `~/.config/nvim/`            | lazy.nvim-based Neovim config          |
| `opencode/` | `~/.config/opencode/`        | Config, theme, v2 plugins              |
| `starship/` | `~/.config/starship.toml`    | Cross-shell prompt                     |
| `tmux/`     | `~/.tmux.conf`, theme        | TPM + theme switcher                   |
| `gh-dash/`  | `~/.config/gh-dash/`         | `gh dash` (`ghd`) sections + diffnav   |
| `lazygit/`  | `~/.config/lazygit/`         | delta diffs; `LG_CONFIG_FILE` on macOS |
| `ghostty/`  | `~/.config/ghostty/`         | Terminal config + themes (macOS only)  |
| `vim/`      | `~/.vimrc`                   | Minimal Vim fallback                   |
| `zsh/`      | `~/.zshrc`, `~/.zshenv`      | Primary shell (Starship prompt)        |
| `shell/`    | `~/.shell_aliases`           | Aliases shared by bash + zsh           |

`scripts/`, `windows/`, `linux/`, and `macos/` are **not** Stow packages. `scripts/` is
invoked by absolute path at runtime; the others hold per-platform bootstrap
scripts. Do not run `stow */` — it selects every directory regardless of
`.stow-local-ignore`, which only filters *within* a package. Name the packages
explicitly.

## Setup (macOS)

On a new Mac, run the bootstrap. It installs everything and does the stow
step below. [`macos/README.md`](macos/README.md) has the prerequisites (an SSH
key on GitHub, the Xcode Command Line Tools).

```sh
git clone git@github.com:justincordova/dotfiles.git ~/dotfiles
cd ~/dotfiles/macos && ./bootstrap.sh
```

To only link the dotfiles on a Mac that already has the tools:

```sh
git clone git@github.com:justincordova/dotfiles.git ~/dotfiles
cd ~/dotfiles
mkdir -p ~/.config/lazygit ~/.config/ghostty   # so stow links files, not whole directories
stow zsh bash git nvim opencode starship tmux vim shell gh-dash lazygit ghostty
```

To remove a package's symlinks: `stow -D <package>`.

API keys are **not** tracked. They live in `~/.config/opencode/secrets.env`
(untracked, sourced by `~/.zshenv`) and the tracked `opencode.json` references
them as `{env:NAME}`.

The OpenCode plugins in `opencode/.config/opencode/v2-plugins/` need their
dependencies installed once per machine:

```sh
cd ~/.config/opencode/v2-plugins && npm ci --ignore-scripts
```

## Setup (Linux)

See [`linux/README.md`](linux/README.md).

```sh
git clone git@github.com:justincordova/dotfiles.git ~/dotfiles
cd ~/dotfiles/linux && ./bootstrap.sh
```

## Setup (Windows)

See [`windows/README.md`](windows/README.md).

```powershell
irm https://raw.githubusercontent.com/justincordova/dotfiles/main/windows/bootstrap.ps1 | iex
```

## Machine-local config

Machine-specific git config is **not** tracked — identity *and* anything
platform-dependent. Create `~/.gitconfig.local`:

```ini
[user]
	name = Your Name
	email = you@example.com
[core]
	autocrlf = input      ; macOS/Linux — use `true` on Windows
[credential]
	helper = osxkeychain  ; macOS — use `manager` on Windows
```

The tracked `~/.gitconfig` pulls it in via `[include]` at the top of the file,
so **do not** re-declare these keys in the tracked config: later values win and
would clobber the per-machine ones.
