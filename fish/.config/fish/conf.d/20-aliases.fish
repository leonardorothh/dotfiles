# Aliases and abbreviations for interactive shells
status is-interactive; or exit

if type -q bat
    # No pager, so a long file behaves like plain cat
    alias cat "bat --paging=never"
end

if type -q eza
    alias ls "eza --color=auto --long --git --no-filesize --icons=auto --no-time --no-user --no-permissions"
    alias la "eza -a --color=auto --long --git --no-filesize --icons=auto --no-time --no-user --no-permissions"
    alias ll "eza --color=auto --long --git --icons=auto"
    alias lt "eza --color=auto --tree --level=2 --icons=auto"
end

abbr -a ff fastfetch
abbr -a ... 'cd ../..'

abbr -a g git
abbr -a gs 'git status'
abbr -a ga 'git add'
abbr -a gc 'git commit'
abbr -a gd 'git diff'
abbr -a gp 'git push'
abbr -a gl 'git log --oneline --graph'
abbr -a lg lazygit

# Attach to the "main" tmux session, or create it
abbr -a t 'tmux new -A -s main'

abbr -a h 'cd ~'
abbr -a s 'sudo pacman -S'

# System update: yay also covers the AUR; plain pacman when it is not installed
if type -q yay
    abbr -a up 'yay -Syu'
else
    abbr -a up 'sudo pacman -Syu'
end
