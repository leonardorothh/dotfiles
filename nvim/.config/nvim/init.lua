-- Atol Shell defaults for Neovim 0.13 or newer.
vim.loader.enable()

require('atol.options')
require('atol.keymaps')
vim.cmd.colorscheme('atol')
require('atol.plugins')
require('atol.lsp')
