-- The first start clones the plugins. Without network the editor still opens;
-- the features below are skipped.
pcall(vim.pack.add, {
    { src = 'https://github.com/nvim-mini/mini.nvim', version = 'stable' },
    'https://github.com/neovim/nvim-lspconfig',
}, { confirm = false })

local ok, pick = pcall(require, 'mini.pick')
if not ok then
    return
end

local files = require('mini.files')
local clue = require('mini.clue')

pick.setup()
files.setup()
require('mini.diff').setup({
    view = { style = 'sign', signs = { add = '▎', change = '▎', delete = '▁' } },
})
clue.setup({
    triggers = {
        { mode = { 'n', 'x' }, keys = '<Leader>' },
        { mode = { 'n', 'x' }, keys = 'g' },
        { mode = { 'n', 'x' }, keys = 'z' },
        { mode = 'n', keys = '<C-w>' },
    },
    clues = { clue.gen_clues.g(), clue.gen_clues.z(), clue.gen_clues.windows() },
    window = { delay = 300 },
})

local function map(keys, action, desc)
    vim.keymap.set('n', keys, action, { desc = desc })
end

map('<leader>f', pick.builtin.files, 'Find files')
map('<leader>g', pick.builtin.grep_live, 'Grep')
map('<leader>b', pick.builtin.buffers, 'Buffers')
map('<leader>h', pick.builtin.help, 'Help')
map('<leader>e', function()
    -- Buffers without a file on disk open the working directory
    local path = vim.api.nvim_buf_get_name(0)
    files.open(vim.uv.fs_stat(path) and path or nil)
end, 'Explorer')
