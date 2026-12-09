.pragma library

// Colors for the command shown in the sudo prompt (modules/auth/AuthView.qml).
// The person authorizes exactly this text, so every character of it must
// reach the screen and none of it may be read as markup.

const _token = /(\s+)|([|&;<>()]+)|("(?:[^"\\]|\\.)*(?:"|$)|'[^']*(?:'|$))|([^\s|&;<>()"']+)/g;

// Words that run the command that follows them.
const _prefixes = ["sudo", "env", "nice", "nohup", "time", "exec", "setsid"];

// [{ kind: "space" | "operator" | "string" | "command" | "option" |
//    "path" | "word", text }]. Joined, the texts are the input.
function tokens(command) {
    const out = [];
    let expectCommand = true;
    let match;
    _token.lastIndex = 0;
    const text = String(command ?? "");
    while ((match = _token.exec(text)) !== null) {
        let kind = "word";
        if (match[1] !== undefined) {
            kind = "space";
        } else if (match[2] !== undefined) {
            kind = "operator";
            if (!/^[<>]/.test(match[2]))
                expectCommand = true;
        } else if (match[3] !== undefined) {
            kind = "string";
            expectCommand = false;
        } else {
            const word = match[4];
            if (word.startsWith("-")) {
                kind = "option";
            } else if (expectCommand && !/^\w+=/.test(word)) {
                kind = "command";
                expectCommand = _prefixes.includes(word.slice(word.lastIndexOf("/") + 1));
            } else if (word.includes("/")) {
                kind = "path";
            }
        }
        out.push({ kind: kind, text: match[0] });
    }
    return out;
}

function _escape(text) {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;")
        // A line break is shown, not obeyed: many of them would push the end
        // of the command out of the box.
        .replace(/\r/g, "").replace(/\n/g, " ⏎ ").replace(/\t/g, "    ")
        // Runs of spaces would collapse into one.
        .replace(/ {2}/g, " &nbsp;");
}

// Markup for Text.StyledText. `colors`: { command, option, string, operator,
// path } as "#rrggbb"; kinds without a color keep the text's own. Longer
// commands are cut at `limit` characters, and say so.
function markup(command, colors, limit) {
    const text = String(command ?? "");
    const max = limit ?? 400;
    const shown = text.length > max ? text.slice(0, max) : text;
    const body = tokens(shown).map(t => {
        const color = colors[t.kind];
        return color ? "<font color=\"" + color + "\">" + _escape(t.text) + "</font>" : _escape(t.text);
    }).join("");
    return text.length > max ? body + " … (+" + (text.length - max) + ")" : body;
}
