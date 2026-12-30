# dotfiles

Personal configuration for macOS (arm64) and Linux (amd64, arm64), managed with [chezmoi](https://www.chezmoi.io).

This repository is public. It contains templates and structure only. Private values (work settings, credentials, machine-specific paths) are never committed: they live in a local `~/.extra` file or in a KeePassXC database.

## New machine

1. Install a git client and, on macOS, [Homebrew](https://brew.sh).
2. Copy the KeePassXC database to the machine, if you use private values (see below).
3. Install chezmoi into `~/.local/bin` (on the PATH set by the dotfiles):

   ```sh
   mkdir -p ~/.local/bin
   sh -c "$(curl -fsLS get.chezmoi.io)" -- -b ~/.local/bin
   ```

4. Clone the repository without applying yet:

   ```sh
   chezmoi init <your-github-user>
   ```

5. To skip packages on this machine (for example KeePassXC), add the exclusion described under "Private values" to `~/.config/chezmoi/chezmoi.toml`. `chezmoi init` keeps that file.

   
   ```sh
   mkdir -p ~/.config/chezmoi/
   vim ~/.config/chezmoi/chezmoi.toml
   ```

   ```
   [data]
    excludePackages = ["keepassxc"]
   ```

7. Apply:

   ```sh
   chezmoi apply
   ```

chezmoi clones this repository into `~/.local/share/chezmoi`, installs the packages listed in `home/.chezmoidata/packages.yaml` (minus any excluded ones), fetches Doom Emacs, oh-my-zsh and git-worktree-runner, and writes the dotfiles.

Then, for Doom Emacs:

```sh
~/.config/emacs/bin/doom install
```

8. Link ~/dotfiles/ to chezmoi's config dir:

```sh
ln -s $HOME/.local/share/chezmoi ~/dotfiles
```

allows you to cd to ~/dotfiles/ and see the chezmoi configuration directly. Also by `chezmoi cd`

## Layout

The chezmoi source lives in `home/` (see `.chezmoiroot`).

Note: you can `cd` to it by `chezmoi cd`, then `pwd`

| Path in `home/` | Goes to | Notes |
|---|---|---|
| `dot_zshrc.tmpl` | `~/.zshrc` | Templated per OS |
| `dot_bashrc` | `~/.bashrc` | |
| `dot_gitconfig`, `dot_gitignore` | `~/.gitconfig`, `~/.gitignore` | |
| `dot_vimrc` | `~/.vimrc` | |
| `dot_config/nvim/` | `~/.config/nvim` | NvChad-based config (see `third_party/`) |
| `dot_config/doom/` | `~/.config/doom` | Doom Emacs config; the framework is an external |
| `dot_config/sublime-text/` | Sublime Text `User` package | macOS gets a symlink into `~/Library` |
| `bin/` | `~/bin` | Helper scripts; `executable_` = executable |
| `.chezmoidata/packages.yaml` | package install script | Brew (macOS) and apt (Linux) |
| `dot_local/bin/symlink_git-gtr.tmpl` | `~/.local/bin/git-gtr` | Symlink into the git-worktree-runner external |
| `.chezmoiexternal.toml.tmpl` | Doom Emacs, oh-my-zsh, git-worktree-runner | Fetched, not stored here |

### Notes

- `dot_config/nvim/` is a customized [NvChad](https://github.com/NvChad/starter) starter. It is stored as files rather than fetched, because the customizations change the starter's files directly. The license is in `third_party/`.
- Sublime paths assume Sublime Text 4 on Linux (`~/.config/sublime-text`).
- Package lists are starting points. Curate them with `brew leaves` (macOS) or `apt-mark showmanual` (Linux).

## Private values

Nothing private is stored in this repository. Two places hold machine-local data:

- `~/.extra` (not managed): sourced by zsh and bash if present. Put work-only aliases, paths and environment variables here.
- Skip packages on one machine (not managed): add to `~/.config/chezmoi/chezmoi.toml`, then run `chezmoi apply`:
  ```toml
  [data]
      excludePackages = ["keepassxc"]
  ```
  Names must match `home/.chezmoidata/packages.yaml`. The shared lists stay unchanged.
- KeePassXC database (not managed): for values that must be templated into files, use chezmoi's `keepassxc` template functions, backed by `keepassxc-cli`. Keep the `.kdbx` file out of git.

## Tool versions

Node, Java and other runtimes are managed with [mise](https://mise.jdx.dev).

## Day to day

```sh
chezmoi diff          # what would change
chezmoi apply         # apply the repository to this machine
chezmoi update        # pull the repository and apply
chezmoi add ~/.file   # start managing a new file
```

### Editing a managed file

Edits made directly in `~/bin` or another applied file are overwritten by the next `chezmoi apply`. To keep them, copy them back into the source and commit:

```sh
chezmoi diff ~/bin/myscript                                 # review the change
chezmoi re-add ~/bin/myscript                               # copy it into home/bin/executable_myscript
git -C ~/.local/share/chezmoi add -A
git -C ~/.local/share/chezmoi commit -m "bin: update myscript"
```

- `re-add` only updates files chezmoi already manages. For a new script, use `chezmoi add ~/bin/newscript`.
- Run `chezmoi status` before `chezmoi re-add` with no arguments, since that updates every managed file.
- The executable bit is kept by the `executable_` prefix in the source name.
- The commit is local. Push it when you're ready.

## Checks

`test/` holds tests for the git helper scripts:

```sh
bash test/git-ps.test.sh
python3 test/test_rewrite_history.py
```
