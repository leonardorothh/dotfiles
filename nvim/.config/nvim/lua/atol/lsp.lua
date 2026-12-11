-- A server is enabled only when its program is installed. See packages/optional.txt.
local qmlls = '/usr/lib/qt6/bin/qmlls' -- shipped with Qt, outside PATH

local servers = {
    lua_ls = 'lua-language-server',
    bashls = 'bash-language-server',
    qmlls = qmlls,
    pyright = 'pyright-langserver',
    ts_ls = 'typescript-language-server',
    html = 'vscode-html-language-server',
    cssls = 'vscode-css-language-server',
    clangd = 'clangd',
}

vim.lsp.config('qmlls', { cmd = { qmlls } })
-- "vim" is Neovim's API and "hl" is Hyprland's
vim.lsp.config('lua_ls', { settings = { Lua = { diagnostics = { globals = { 'vim', 'hl' } } } } })

-- The definitions come from nvim-lspconfig; without it there is nothing to enable
if #vim.api.nvim_get_runtime_file('lsp/lua_ls.lua', false) == 0 then
    return
end

for name, program in pairs(servers) do
    if vim.fn.executable(program) == 1 then
        vim.lsp.enable(name)
    end
end
