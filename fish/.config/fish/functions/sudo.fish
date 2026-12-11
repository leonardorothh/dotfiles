function sudo --wraps sudo --description "sudo, asking for the password in the island"
    if set -q SUDO_ASKPASS; and set -q WAYLAND_DISPLAY
        command sudo -A $argv
    else
        command sudo $argv
    end
end
