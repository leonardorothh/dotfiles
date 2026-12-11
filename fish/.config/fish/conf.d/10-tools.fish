# FZF configuration
set -gx FZF_CTRL_T_OPTS "
    --style full
    --walker-skip .git,node_modules,target
    --preview '[ -d {} ] && eza --tree --level=2 --icons=always --color=always {} || bat -n --color=always {}'
    --bind 'ctrl-/:change-preview-window(down|hidden|)'
"

if status is-interactive
    # Disable default Fish welcome greeting
    set -g fish_greeting

    # Initialize CLI tools
    type -q fzf; and fzf --fish | source
    type -q starship; and starship init fish | source
    type -q zoxide; and zoxide init fish | source

    # Load fnm (Fast Node Manager) if installed
    if type -q fnm
        fnm env --use-on-cd --shell fish | source
    end
end
