# FZF: options live in ~/.config/fzf/fzfrc. No "#" comments in that file: the
# key bindings join its lines, so one comment hides every option after it.
set -gx FZF_DEFAULT_OPTS_FILE $HOME/.config/fzf/fzfrc

# List with fd when it is installed; otherwise fzf walks the tree itself
if type -q fd
    set -gx FZF_DEFAULT_COMMAND 'fd --type f --hidden --follow'
    set -gx FZF_CTRL_T_COMMAND 'fd --hidden --follow'
    set -gx FZF_ALT_C_COMMAND 'fd --type d --hidden'
end

set -gx FZF_CTRL_T_OPTS "
    --preview '[ -d {} ] && eza --tree --level=2 --icons=always --color=always {} || bat -n --color=always {}'
    --bind 'ctrl-/:change-preview-window(down|hidden|)'
"
set -gx FZF_ALT_C_OPTS "--preview 'eza --tree --level=2 --icons=always --color=always {}'"

set -gx RIPGREP_CONFIG_PATH $HOME/.config/ripgrep/config

if status is-interactive
    # Disable default Fish welcome greeting
    set -g fish_greeting

    # Initialize CLI tools
    type -q fzf; and fzf --fish | source
    type -q starship; and starship init fish | source
    type -q zoxide; and zoxide init fish --cmd cd | source

    # Load fnm (Fast Node Manager) if installed
    if type -q fnm
        fnm env --use-on-cd --shell fish | source
    end
end
