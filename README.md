# dotfiles-nvim

My personal Neovim configuration. All my other dotfiles can be found in
[dotfiles](https://github.com/tigion/dotfiles).

## Features

- Uses `vim.pack` for plugin management (plugins are under `nvim/plugin/`
  configured)
- Install script links `nvim` to config directory, backs up existing config
  and installs dependencies (spell files)

## Usage

Clone the repo and run the script from its root:

```bash
git clone https://github.com/tigion/dotfiles-nvim
cd dotfiles-nvim
./install.sh
```

This symlinks `nvim` to `~/.config/nvim` (or `$XDG_CONFIG_HOME/nvim` if set).

- An existing config is renamed to `nvim.bak.<YYYYMMDD-HHMMSS>`.
- If `~/.config/nvim` already points to the repo config, nothing happens.

## Good to know

I use a German keyboard layout (qwertz), so I have adjusted some key mappings.

> [!NOTE]
> With `opt.langmap = 'ü[+]Ü{Ä}'` I exchanged the meaning of the characters
> `ü+ÜÄ` to `[]{}` in Normal mode.
>
> - `ü`, `+` -> `[`, `]`
> - `Ü`, `Ä` -> `{`, `}` (for `*` the default behaviour is used)

- [My Neovim keymaps](config/docs/keymaps.md) (outdated)
