# User binary directories, highest priority first.
# fish_add_path skips the ones that do not exist; -m moves entries that are
# already listed, so a saved universal path cannot change the order.
fish_add_path -g -m \
    $HOME/.local/bin \
    $HOME/.cargo/bin \
    $HOME/go/bin
