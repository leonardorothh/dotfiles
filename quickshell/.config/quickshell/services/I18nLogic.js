.pragma library

// Rules behind services/I18n.qml, free of QML so they can be tested.

// Languages the shell ships, in the order Settings lists them. `name` is the
// language in its own words.
const languages = [
    { code: "en", name: "English" },
    { code: "pt", name: "Português" },
    { code: "es", name: "Español" }
];

// The Qt locale name behind each language, for month and day names.
const localeNames = { en: "en_US", pt: "pt_BR", es: "es_ES" };

function localeName(code) {
    return localeNames[code] ?? "en_US";
}

function codes() {
    return languages.map(l => l.code);
}

// "pt_BR.UTF-8" or "es" -> "pt" / "es"; anything the shell lacks -> "en".
function fromSystem(lang) {
    const code = String(lang ?? "").slice(0, 2).toLowerCase();
    return codes().includes(code) ? code : "en";
}

// The language in use: the stored choice, else the system one. A stored
// code the shell does not ship counts as no choice.
function pick(stored, systemLang) {
    return codes().includes(stored) ? stored : fromSystem(systemLang);
}

// A language file as a map of text to translation. Anything that is not a
// flat object of strings gives an empty map.
function parse(text) {
    let data;
    try {
        data = JSON.parse(text);
    } catch (e) {
        return {};
    }
    if (data === null || typeof data !== "object" || Array.isArray(data))
        return {};
    const out = {};
    for (const k of Object.keys(data)) {
        if (typeof data[k] === "string" && data[k] !== "")
            out[k] = data[k];
    }
    return out;
}

function has(map, text) {
    return Object.prototype.hasOwnProperty.call(map, text);
}

// The text in the chosen language, else in English, else the text itself.
function translate(map, english, text) {
    if (has(map, text))
        return map[text];
    if (has(english, text))
        return english[text];
    return text;
}
