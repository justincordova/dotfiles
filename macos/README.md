# macOS setup

Rebuilds a new Mac to match this one: Homebrew CLI tools and apps, the stowed
dotfiles, Node, Neovim plugins and the agent config. `bootstrap.sh` is the
macOS counterpart to `linux/bootstrap.sh` and `windows/bootstrap.ps1`.

It installs software and links config. It does not copy app settings, macOS
preferences, sign-ins or licenses.

## Prerequisites

**An SSH key on GitHub**, since the repos clone over SSH:

```sh
ssh-keygen -t ed25519 -C "you@example.com"
pbcopy < ~/.ssh/id_ed25519.pub    # add at github.com/settings/keys
```

## Run

A new Mac has no `git` until the Xcode Command Line Tools are installed, so
install those first. `xcode-select` opens a dialog; wait for it to finish.

```sh
xcode-select --install

git clone git@github.com:justincordova/dotfiles.git ~/dotfiles
cd ~/dotfiles/macos

DRY_RUN=1 ./bootstrap.sh    # see what it would do
./bootstrap.sh
```

Sign in to the App Store before the `packages` phase, or the App Store entries
in the Brewfile fail. Everything else still installs; re-run the phase after
signing in.

Phases run in order and each can be run alone. Re-running only fills in what
is missing.

| Phase | What it does |
| --- | --- |
| *(preflight)* | Always runs. Installs Homebrew, which also installs the Command Line Tools. |
| `packages` | `brew bundle` with [`Brewfile`](Brewfile): CLI tools, languages, apps, fonts, App Store apps. `INSTALL_XCODE=1` adds Xcode (~15 GB). |
| `link` | Clones the `agents` repo, stows every package (including `ghostty`), installs oh-my-zsh and its two plugins, the `gh dash` extension, writes `~/.gitconfig.local`, installs tmux plugins. |
| `node` | nvm + Node LTS, bun, pnpm, agent-browser's Chrome, Claude Code. |
| `nvim` | Restores plugins from `lazy-lock.json`, installs the Mason formatters and linters, and `goimports`. |
| `agents` | Runs `agents/install.sh`, installs the OpenCode v2-plugin dependencies, seeds `secrets.env`. |

```sh
./bootstrap.sh packages node      # only these phases
```

## Keeping the Brewfile current

The Brewfile is curated by hand, grouped and commented. When you install
something you want on every Mac, add it there. `brewcheck` shows the drift in
both directions without changing anything:

```sh
brewcheck
```

It lists Brewfile entries that are missing here, then installed packages the
Brewfile doesn't list. Add the ones you want to keep; uninstall the rest.

On a Mac whose apps were installed by hand rather than with Homebrew (like the
one this Brewfile was written from), `brewcheck` lists those apps as missing.
Running `packages` there would try to install them over the existing copies;
`brew install --cask --adopt <name>` takes over an existing app instead.

## Left out on purpose

Games, emulators and one-off utilities are not in the Brewfile. Most have a
cask if you want one back (`brew search <name>`).

## After the run

The script prints the remaining manual steps: API keys in `secrets.env`,
`gh auth login`, signing in to Claude Code and OpenCode, and app sign-ins.
