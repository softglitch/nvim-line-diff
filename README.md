# nvim-line-diff

A Neovim plugin that shows the previous git version of code at your cursor line in a floating popup, so you can quickly see what changed without leaving your editor.

## Features

- Shows removed/replaced lines from git diff in a floating window below your cursor
- Checks unstaged changes first, falls back to staged changes
- Auto-closes popup on cursor move, insert mode, or buffer leave
- Fully configurable popup styling and dimensions

## Installation

### Using [lazy.nvim](https://github.com/folke/lazy.nvim)

```lua
{
  'softglitch/nvim-line-diff',
  config = true, -- Runs setup() with default options
}
```

### Using [packer.nvim](https://github.com/wbthomason/packer.nvim)

```lua
use {
  'softglitch/nvim-line-diff',
  config = function()
    require('nvim-line-diff').setup()
  end
}
```

### Using [vim-plug](https://github.com/junegunn/vim-plug)

```vim
Plug 'softglitch/nvim-line-diff'
```

Then in your `init.lua`:
```lua
require('nvim-line-diff').setup()
```

## Usage

Use the provided commands to show the previous version of code at your cursor:

- `:LineDiffShow` - Show the diff popup for the current line
- `:LineDiffClose` - Close the diff popup
- `:LineDiffToggle` - Toggle the diff popup

### Keybinding Example

```lua
vim.keymap.set('n', '<leader>ld', function()
  require('nvim-line-diff').toggle()
end, { desc = 'Toggle line diff popup' })
```

## Configuration

You can customize the behavior by passing options to the `setup` function.

```lua
require('nvim-line-diff').setup({
  -- Maximum width of the popup window
  max_width = 80,

  -- Border style for the floating window
  -- Options: "none", "single", "double", "rounded", "solid", "shadow"
  border = "rounded",

  -- Highlight group used for removed lines
  hl_group = "DiffDelete",
})
```

## Requirements

- Neovim >= 0.7.0
- Git

## License

[GLWTS](LICENSE)
