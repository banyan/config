# banyan's dotfiles

## Setup

Requires [mise](https://mise.jdx.dev/), [Rust](https://rustup.rs/) (`cargo`),
an authenticated `gh` (`gh auth login`) and [Rex](https://www.superlogical.com/rex)
(`brew install --cask rex-app`, also in the `Brewfile`).

```zsh
mkdir -p ~/git
git clone https://github.com/banyan/config ~/git/config
cd ~/git/config

# Run all setup tasks (dotfiles, nvim, ghostty, rex, deno, tools, bin)
mise run setup
```

### Individual tasks

| Task | Description |
|------|-------------|
| `mise run install:dotfiles` | Symlink dotfiles into `$HOME` |
| `mise run install:nvim` | Install neovim and symlink `~/.config/nvim` |
| `mise run install:ghostty` | Symlink `~/.config/ghostty` |
| `mise run install:rex` | Symlink `~/.config/rex/init.lua`, reload it and install Rex's agent skill |
| `mise run install:rex-settings` | Apply Rex.app's font, cursor and theme settings (not part of `setup`: needs Ghostty installed, Rex.app open with Settings > General > Remote Control on, and `jq`) |
| `mise run install:deno` | Install deno (still needed by `bin/aicommit`, `bin/claude-quota`) |
| `mise run install:tools` | Install `git modified_files` (cargo) and `gh contrib` (gh extension) |
| `mise run install:bin` | Symlink `bin/` commands into `~/bin` |
| `mise run cleanup` | Remove orphaned symlinks |

## Notes

- This repo is zsh-first (`.zshenv`, `.zshrc`).
