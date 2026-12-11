-- Atol: only the 16 terminal colors, so it follows the kitty theme.
-- Grays are unsafe across themes: 8 is only for line numbers and separators,
-- no background uses 0 or 8, and filled areas use reverse.
vim.cmd.highlight('clear')
vim.g.colors_name = 'atol'

local red, green, yellow, blue, magenta, cyan, gray = 1, 2, 3, 4, 5, 6, 8

local function hl(groups, fg, ...)
    local attrs = {}
    for _, attr in ipairs({ ... }) do
        attrs[attr] = true
    end
    for _, group in ipairs(vim.split(groups, ' ')) do
        vim.api.nvim_set_hl(0, group, { ctermfg = fg, cterm = attrs })
    end
end

-- Editor
hl('Normal NormalFloat Pmenu PmenuSbar SignColumn FoldColumn', nil)
hl('LineNr NonText Whitespace EndOfBuffer SpecialKey WinSeparator PmenuKind PmenuExtra', gray)
hl('CursorLineNr', nil, 'bold')
hl('CursorLine PmenuSel PmenuThumb Visual', nil, 'reverse')
hl('ColorColumn CursorColumn StatusLineNC TabLine TabLineFill', nil, 'underline')
hl('StatusLine TabLineSel', nil, 'reverse', 'bold')
hl('Search', yellow, 'reverse')
hl('CurSearch IncSearch', red, 'reverse', 'bold')
hl('MatchParen', yellow, 'bold', 'underline')
hl('Folded', blue, 'italic')
hl('FloatBorder PmenuBorder', blue)
hl('Title FloatTitle Directory Question MoreMsg ModeMsg', blue, 'bold')
hl('PmenuMatch PmenuMatchSel', nil, 'bold')
hl('ErrorMsg', red, 'bold')
hl('WarningMsg', yellow, 'bold')

-- Syntax
hl('Comment', cyan, 'italic')
hl('String Character', green)
hl('Number Boolean Float Constant', magenta)
hl('Identifier Variable @variable Operator Delimiter', nil)
hl('Function @function.builtin', blue)
hl('Statement Keyword Conditional Repeat Exception', magenta, 'bold')
hl('Type Structure StorageClass @type.builtin', yellow)
hl('PreProc Include Define Macro Special @constructor @tag', red)
hl('Todo', yellow, 'reverse', 'bold')
hl('Error', red, 'reverse')
hl('Underlined @markup.link', blue, 'underline')

-- Diagnostics
for severity, color in pairs({ Error = red, Warn = yellow, Info = blue, Hint = cyan, Ok = green }) do
    hl('Diagnostic' .. severity, color)
    hl('DiagnosticUnderline' .. severity, color, 'underline')
end
hl('DiagnosticUnnecessary', nil, 'italic')

-- Diff
hl('Added diffAdded MiniDiffSignAdd', green)
hl('Changed diffChanged MiniDiffSignChange', yellow)
hl('Removed diffRemoved MiniDiffSignDelete', red)
hl('DiffAdd', green, 'reverse')
hl('DiffDelete', red, 'reverse')
hl('DiffChange', yellow, 'underline')
hl('DiffText', yellow, 'reverse')

-- Pickers, explorer and key hints
hl('MiniPickNormal MiniFilesNormal MiniClueDescSingle', nil)
hl('MiniPickBorder MiniFilesBorder MiniClueBorder MiniClueSeparator', blue)
hl('MiniPickMatchCurrent', nil, 'reverse')
hl('MiniPickMatchRanges MiniClueNextKey', yellow, 'bold')
hl('MiniPickPrompt MiniPickBorderText MiniFilesTitleFocused MiniClueTitle', blue, 'bold')
hl('MiniClueDescGroup', magenta)
