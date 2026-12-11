# Add common user and toolchain binary directories if they exist
set -l custom_paths \
    $HOME/.local/bin \
    $HOME/.cargo/bin \
    $HOME/go/bin \
    $HOME/.npm-global/bin \
    $HOME/.local/share/pnpm \
    $HOME/.cabal/bin \
    $HOME/.ghcup/bin

for dir in $custom_paths
    if test -d $dir
        fish_add_path -g $dir
    end
end
