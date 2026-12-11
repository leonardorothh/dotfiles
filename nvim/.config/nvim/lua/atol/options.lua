local o = vim.o

-- Only the 16 terminal colors, so the editor follows the kitty palette.
o.termguicolors = false

o.number = true
o.relativenumber = true
o.signcolumn = 'yes'
o.scrolloff = 5
o.winborder = 'rounded'
o.pumborder = 'rounded'

o.ignorecase = true
o.smartcase = true

o.splitright = true
o.splitbelow = true

o.expandtab = true
o.shiftwidth = 4
o.tabstop = 4
o.softtabstop = -1

o.undofile = true
o.clipboard = 'unnamedplus'

-- Built-in completion as you type; "o" is the language server.
o.autocomplete = true
o.complete = 'o,.,w,b,u'
o.completeopt = 'menuone,noselect,popup'

vim.diagnostic.config({
    virtual_text = { current_line = true },
    severity_sort = true,
})

vim.api.nvim_create_autocmd('FileType', {
    pattern = { 'lua', 'javascript', 'javascriptreact', 'typescript', 'typescriptreact', 'html', 'css' },
    callback = function()
        vim.bo.shiftwidth = 2
        vim.bo.tabstop = 2
    end,
})
