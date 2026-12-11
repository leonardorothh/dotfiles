# sudo asks for the password in the Quickshell island (askpass helper).
# The helper falls back to a terminal prompt when the shell is not running.
set -l askpass $HOME/.config/quickshell/scripts/askpass.sh
if test -x $askpass
    set -gx SUDO_ASKPASS $askpass
end
