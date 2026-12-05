.pragma library

// Parsing and rule logic for services/Firewall.qml. A spec is
// {proto: "tcp"|"udp", ports: "22" | "80,443" | "6000:6007"}; an exception is
// {id, name, title, description, specs}.

const MAX_PROFILE_CHARS = 65536;
const MAX_PORT_SLOTS = 15; // iptables multiport; a range counts twice

function builtins() {
    return [
        _exception("spotify", "Spotify Connect", "57621/tcp|57621/udp"),
        _exception("localsend", "LocalSend", "53317/tcp|53317/udp"),
        _exception("ssh", "SSH", "22/tcp")
    ];
}

function _exception(id, title, ports) {
    return { id: id, name: title, title: title, description: "", specs: parsePorts(ports) };
}

// "list[/tcp|/udp]" groups split by "|"; null when anything is off.
function parsePorts(text) {
    const specs = [];
    for (const group of String(text).trim().split("|")) {
        const m = group.trim().match(/^([0-9:,]+)(?:\/(tcp|udp))?$/);
        if (!m)
            return null;
        const ports = _canonical(m[1]);
        if (ports === null)
            return null;
        for (const proto of m[2] ? [m[2]] : ["tcp", "udp"])
            specs.push({ proto: proto, ports: ports });
    }
    return specs;
}

// Sorted, without duplicates, so equal rules compare equal; null when invalid.
function _canonical(list) {
    const items = new Map();
    for (const item of list.split(",")) {
        const m = item.match(/^(\d{1,5})(?::(\d{1,5}))?$/);
        if (!m)
            return null;
        const from = Number(m[1]), to = m[2] === undefined ? from : Number(m[2]);
        if (from < 1 || to > 65535 || (m[2] !== undefined && from >= to))
            return null;
        items.set(from === to ? String(from) : from + ":" + to, [from, to]);
    }
    const slots = Array.from(items.keys()).reduce((n, k) => n + (k.includes(":") ? 2 : 1), 0);
    if (slots > MAX_PORT_SLOTS)
        return null;
    return Array.from(items.keys()).sort((a, b) => items.get(a)[0] - items.get(b)[0] || items.get(a)[1] - items.get(b)[1]).join(",");
}

// ufw application profile format. One invalid block rejects the whole text.
function parseProfiles(text) {
    const fail = error => ({ error: error, profiles: [] });
    if (text.length > MAX_PROFILE_CHARS)
        return fail("The file is too large");
    const blocks = [];
    for (const raw of text.split("\n")) {
        const line = raw.trim();
        if (line === "" || line.startsWith("#") || line.startsWith(";"))
            continue;
        const section = line.match(/^\[(.+)\]$/);
        if (section) {
            blocks.push({ name: section[1].trim(), keys: {} });
            continue;
        }
        const pair = line.match(/^([A-Za-z]+)\s*=\s*(.*)$/);
        if (!pair || blocks.length === 0)
            return fail("Not a ufw application profile: " + line.slice(0, 40));
        blocks[blocks.length - 1].keys[pair[1].toLowerCase()] = pair[2].trim();
    }
    if (blocks.length === 0)
        return fail("No profiles in the file");
    const profiles = [], seen = {};
    for (const block of blocks) {
        const slug = block.name.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "");
        if (slug === "")
            return fail("[" + block.name + "]: the name needs letters or digits");
        const id = "imp-" + slug;
        if (seen[id])
            return fail("[" + block.name + "]: listed twice");
        seen[id] = true;
        if (block.keys.ports === undefined)
            return fail("[" + block.name + "]: no ports");
        const specs = parsePorts(block.keys.ports);
        if (specs === null)
            return fail("[" + block.name + "]: invalid ports");
        profiles.push({
            id: id,
            name: block.name,
            title: block.keys.title || block.name,
            description: block.keys.description || "",
            specs: specs
        });
    }
    return { error: "", profiles: profiles };
}

function _setting(text, key) {
    const m = String(text).match(new RegExp("^\\s*" + key + "\\s*=\\s*\"?([A-Za-z]*)\"?", "m"));
    return m ? m[1] : "";
}

function parseEnabled(confText) {
    return _setting(confText, "ENABLED").toLowerCase() === "yes";
}

function parsePolicy(defaultsText) {
    return {
        input: _setting(defaultsText, "DEFAULT_INPUT_POLICY").toUpperCase(),
        output: _setting(defaultsText, "DEFAULT_OUTPUT_POLICY").toUpperCase()
    };
}

// How ufw stores a rule comment (ids and prefix are ASCII).
function hex(text) {
    return Array.from(text).map(c => c.charCodeAt(0).toString(16).padStart(2, "0")).join("");
}

function _unhex(hex) {
    return hex.replace(/../g, pair => String.fromCharCode(parseInt(pair, 16)));
}

function _key(spec) {
    return spec.proto + " " + spec.ports;
}

// user.rules + user6.rules. mine: rules made by the screen, by exception id.
// foreign: other incoming rules open to anywhere, which ufw would take over if
// the screen added the same ports. other: how many rules are not ours.
function parseRules(rulesText) {
    const mine = {}, foreign = [], others = {}, seen = {};
    for (const line of String(rulesText).split("\n")) {
        const m = line.match(/^### tuple ###\s+(.*?)\s*$/);
        if (!m)
            continue;
        const parts = m[1].split(" comment=");
        const comment = parts.length > 1 ? _unhex(parts[1].trim()) : "";
        const f = parts[0].trim().split(/\s+/).map(x => x === "0.0.0.0/0" || x === "::/0" ? "any" : x);
        // action proto dport dst sport src [dapp sapp] direction
        const open = f.length === 7 && f[6] === "in" && f[3] === "any" && f[4] === "any" && f[5] === "any";
        const spec = open ? { proto: f[1], ports: _canonical(f[2]) ?? f[2] } : null;
        const own = comment.match(/^rice:([a-z0-9-]+)$/);
        if (open && own && f[0] === "allow") {
            const list = mine[own[1]] ?? (mine[own[1]] = []);
            if (!list.some(s => _key(s) === _key(spec)))
                list.push(spec);
            continue;
        }
        others[f.join(" ")] = true;
        if (open && !seen[_key(spec)]) {
            seen[_key(spec)] = true;
            foreign.push(spec);
        }
    }
    return { mine: mine, foreign: foreign, other: Object.keys(others).length };
}

function owned(id, rules) {
    return rules.mine[id] ?? [];
}

function missing(exception, rules) {
    const have = owned(exception.id, rules).map(_key);
    return exception.specs.filter(s => !have.includes(_key(s)));
}

function _taken(exception, rules) {
    const keys = rules.foreign.map(_key);
    for (const id in rules.mine)
        if (id !== exception.id)
            keys.push(...rules.mine[id].map(_key));
    return exception.specs.some(s => keys.includes(_key(s)));
}

// "on" | "off" | "partial" (some rules of ours exist) | "conflict" (the same
// ports belong to another rule: adding ours would take it over).
function state(exception, rules) {
    const mine = owned(exception.id, rules).length;
    const left = missing(exception, rules).length;
    if (mine > 0)
        return left === 0 && mine === exception.specs.length ? "on" : "partial";
    return _taken(exception, rules) ? "conflict" : "off";
}

function summary(specs) {
    return specs.map(s => s.ports + "/" + s.proto).join(", ");
}

// Rules without a row on the screen: not ours, or ours for an exception that
// is no longer listed (settings reset, entry edited away).
function otherCount(rules, exceptions) {
    const ids = exceptions.map(e => e.id);
    return Object.keys(rules.mine).filter(id => !ids.includes(id)).reduce((n, id) => n + rules.mine[id].length, rules.other);
}

function policyText(policy) {
    const word = value => value === "ACCEPT" ? "allowed" : "blocked";
    return "Incoming connections " + word(policy.input) + ", outgoing " + word(policy.output);
}

// Imported exceptions replace the stored one with the same id, in place.
function merge(stored, imported) {
    const result = stored.slice();
    for (const item of imported) {
        const i = result.findIndex(e => e.id === item.id);
        if (i < 0)
            result.push(item);
        else
            result[i] = item;
    }
    return result;
}
