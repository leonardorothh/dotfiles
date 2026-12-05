# Fish settings

# Add common user and toolchain binary directories if they exist
set -l custom_paths \
    $HOME/.local/bin \
    $HOME/.cargo/bin \
    $HOME/go/bin \
    $HOME/.npm-global/bin \
    $HOME/.local/share/pnpm \
    $HOME/.cabal/bin \
    $HOME/.ghcup/bin \

for dir in $custom_paths
    if test -d $dir
        fish_add_path -g $dir
    end
end

# FZF configuration
set -gx FZF_CTRL_T_OPTS "
    --style full
    --walker-skip .git,node_modules,target
    --preview '[ -d {} ] && eza --tree --level=2 --icons=always --color=always {} || bat -n --color=always {}'
    --bind 'ctrl-/:change-preview-window(down|hidden|)'
"

# Interactive Shell Configuration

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

    # Aliases & Abbreviations

    if type -q bat
        alias cat "bat"
    end

    if type -q eza
        alias ls "eza --color=auto --long --git --no-filesize --icons=auto --no-time --no-user --no-permissions"
        alias la "eza -a --color=auto --long --git --no-filesize --icons=auto --no-time --no-user --no-permissions"
    end

    if type -q zoxide
        alias cd "z"
    end

    # Expands 'ff' to 'fastfetch'
    abbr -a ff fastfetch
end

# sudo asks for the password in the Quickshell island (askpass helper).
# The helper falls back to a terminal prompt when the shell is not running.
set -l askpass $HOME/.config/quickshell/scripts/askpass.sh
if test -x $askpass
    set -gx SUDO_ASKPASS $askpass
end

function sudo --wraps sudo --description "sudo, asking for the password in the island"
    if set -q SUDO_ASKPASS; and set -q WAYLAND_DISPLAY
        command sudo -A $argv
    else
        command sudo $argv
    end
end

# Custom Functions

function fastfetch --description "Run fastfetch with a random GIF logo if available"
    set -l gifs $HOME/.config/fastfetch/gifs/*.gif

    if count $gifs > /dev/null; and not contains -- --logo $argv; and not contains -- -l $argv
        set -l chosen_gif (random choice $gifs)
        command fastfetch --logo "$chosen_gif" $argv
    else
        command fastfetch $argv
    end
end
set -q GHCUP_INSTALL_BASE_PREFIX[1]; or set GHCUP_INSTALL_BASE_PREFIX $HOME ; set -gx PATH $HOME/.cabal/bin /home/leonardoroth/.ghcup/bin $PATH # ghcup-env
