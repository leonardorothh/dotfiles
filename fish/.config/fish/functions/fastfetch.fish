function fastfetch --description "Atol system summary; plain fastfetch when given arguments"
    if test (count $argv) -eq 0
        $HOME/.config/fastfetch/atol-fetch.py
    else
        command fastfetch $argv
    end
end
