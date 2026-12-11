-- Plugin keys are in plugins.lua. Neovim's own LSP keys (grn, gra, grr, gri, gO, K) stay.
vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

local function map(keys, action, desc)
    vim.keymap.set('n', keys, action, { desc = desc })
end

-- Same keys as the tmux splits
map('<leader><CR>', '<Cmd>vsplit<CR>', 'Split right')
map('<leader><M-CR>', '<Cmd>split<CR>', 'Split below')

map('<C-h>', '<C-w>h', 'Window left')
map('<C-j>', '<C-w>j', 'Window below')
map('<C-k>', '<C-w>k', 'Window above')
map('<C-l>', '<C-w>l', 'Window right')

map('<leader>d', vim.diagnostic.open_float, 'Diagnostic under cursor')
map('<leader>w', '<Cmd>write<CR>', 'Save')
map('<leader>q', '<Cmd>quit<CR>', 'Close window')
map('<Esc>', '<Cmd>nohlsearch<CR>', 'Clear search highlight')
