.pragma library

// Optional `tr` argument: the shell passes I18n.tr so messages come back translated.
const _id = s => s;

// Parsing and rule logic for services/Firewall.qml. A spec is
// {proto: "tcp"|"udp", ports: "22" | "80,443" | "6000:6007"}; an exception is
// {id, name, title, description, specs}.

const MAX_PROFILE_CHARS = 65536;
const MAX_PORT_SLOTS = 15; // iptables multiport; a range counts twice
const MAX_SPECS = 20; // each one is a ufw call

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
    const specs = new Map();
    for (const group of String(text).trim().split("|")) {
        const m = group.trim().match(/^([0-9:,]+)(?:\/(tcp|udp))?$/);
        if (!m)
            return null;
        const ports = _canonical(m[1]);
        if (ports === null)
            return null;
        for (const proto of m[2] ? [m[2]] : ["tcp", "udp"])
            specs.set(proto + " " + ports, { proto: proto, ports: ports });
    }
    return specs.size > MAX_SPECS ? null : Array.from(specs.values());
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

// Accents are dropped; a name in another script gets its code points.
function _slug(name) {
    const slug = name.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "");
    if (slug !== "" || !/[^\x00-\x7f]/.test(name))
        return slug;
    return "u" + Array.from(name).slice(0, 8).map(c => c.codePointAt(0).toString(16)).join("-");
}

// `id`, or `id-2`, `id-3`...: the first one not in `taken`.
function _freeId(id, taken) {
    let free = id;
    for (let n = 2; taken[free]; n++)
        free = id + "-" + n;
    return free;
}

// ufw application profile format. One invalid block rejects the whole text.
function parseProfiles(text, tr = _id) {
    const fail = error => ({ error: error, profiles: [] });
    if (text.length > MAX_PROFILE_CHARS)
        return fail(tr("The file is too large"));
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
            return fail(tr("Not a ufw application profile: %1").replace("%1", line.slice(0, 40)));
        blocks[blocks.length - 1].keys[pair[1].toLowerCase()] = pair[2].trim();
    }
    if (blocks.length === 0)
        return fail(tr("No profiles in the file"));
    const profiles = [], seen = {}, taken = {};
    for (const block of blocks) {
        const slug = _slug(block.name);
        if (slug === "")
            return fail("[" + block.name + "]: the name needs letters or digits");
        const name = block.name.toLowerCase();
        if (seen[name])
            return fail("[" + block.name + "]: listed twice");
        seen[name] = true;
        const id = _freeId("imp-" + slug, taken);
        taken[id] = true;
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

function parseIpv6(defaultsText) {
    return _setting(defaultsText, "IPV6").toLowerCase() === "yes";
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

// user.rules + user6.rules; with IPv6 off ufw ignores the IPv6 rules, and so
// does this. mine: rules made by the screen, by exception id, with the
// families each one exists in. foreign: other incoming rules open to anywhere.
// other: how many rules are not ours.
function parseRules(rulesText, ipv6) {
    const mine = {}, families = {}, foreign = {}, others = {};
    for (const line of String(rulesText).split("\n")) {
        const m = line.match(/^### tuple ###\s+(.*?)\s*$/);
        if (!m)
            continue;
        const parts = m[1].split(" comment=");
        const comment = parts.length > 1 ? _unhex(parts[1].trim()) : "";
        const raw = parts[0].trim().split(/\s+/);
        // action proto dport dst sport src [dapp sapp] direction
        const v6 = (raw[3] ?? "").includes(":");
        if (v6 && !ipv6)
            continue;
        const f = raw.map(x => x === "0.0.0.0/0" || x === "::/0" ? "any" : x);
        const open = f.length === 7 && f[6] === "in" && f[3] === "any" && f[4] === "any" && f[5] === "any";
        const spec = open ? { proto: f[1], ports: _canonical(f[2]) ?? f[2] } : null;
        // "rice:" is the tag of rules made before 2026-12-11.
        const own = comment.match(/^(atol|rice):([a-z0-9-]+)$/);
        if (open && own && f[0] === "allow") {
            const tag = own[1], id = own[2], key = _key(spec);
            const list = mine[id] ?? (mine[id] = []);
            const seen = families[id] ?? (families[id] = {});
            if (!seen[key]) {
                seen[key] = { v4: false, v6: false, tag: tag };
                list.push(spec);
            }
            seen[key][v6 ? "v6" : "v4"] = true;
            continue;
        }
        others[f.join(" ")] = true;
        if (open) {
            const action = f[0].split("_")[0];
            foreign[action + " " + _key(spec)] = { proto: spec.proto, ports: spec.ports, action: action };
        }
    }
    return {
        mine: mine,
        families: families,
        foreign: Object.values(foreign),
        other: Object.keys(others).length,
        ipv6: !!ipv6
    };
}

function owned(id, rules) {
    return rules.mine[id] ?? [];
}

// What to delete to close these ids. `from` keeps ufw to the family that is
// ours when the other one is gone or belongs to another rule.
function deletions(ids, rules) {
    const result = [];
    for (const id of ids)
        for (const s of owned(id, rules)) {
            const has = rules.families[id][_key(s)];
            const from = !rules.ipv6 || (has.v4 && has.v6) ? "any" : (has.v4 ? "0.0.0.0/0" : "::/0");
            result.push({ id: id, tag: has.tag, proto: s.proto, ports: s.ports, from: from });
        }
    return result;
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
    const mine = owned(exception.id, rules);
    if (mine.length === 0)
        return _taken(exception, rules) ? "conflict" : "off";
    const whole = !rules.ipv6 || mine.every(s => rules.families[exception.id][_key(s)].v4 && rules.families[exception.id][_key(s)].v6);
    return whole && missing(exception, rules).length === 0 && mine.length === exception.specs.length ? "on" : "partial";
}

// What the row says about its state, "" when there is nothing to add.
function note(exception, rules) {
    const current = state(exception, rules);
    if (current === "partial")
        return "partly open";
    const blocks = r => r.action === "deny" || r.action === "reject";
    if (current === "conflict") {
        const keys = exception.specs.map(_key);
        const same = rules.foreign.filter(r => keys.includes(_key(r)));
        if (same.length === 0)
            return "used by another exception";
        return same.some(blocks) ? "blocked by another rule" : "already allowed by another rule";
    }
    // Rules without a protocol cover the same ports without being taken over.
    const wide = rules.foreign.filter(r => r.proto === "any" && exception.specs.some(s => s.ports === r.ports));
    if (wide.some(blocks))
        return "another rule blocks this port";
    return wide.length > 0 ? "also open through another rule" : "";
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

function policyText(policy, tr = _id) {
    const word = value => value === "ACCEPT" ? tr("allowed") : tr("blocked");
    return tr("Incoming connections %1, outgoing %2").replace("%1", word(policy.input)).replace("%2", word(policy.output));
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

// Ids for freshly parsed profiles: a name already stored keeps its id (and so
// replaces it), a different name never lands on somebody else's id.
function assignIds(stored, profiles) {
    const taken = {};
    for (const e of stored)
        taken[e.id] = true;
    return profiles.map(p => {
        const same = stored.find(e => String(e.name).toLowerCase() === String(p.name).toLowerCase());
        const id = same ? same.id : _freeId(p.id, taken);
        taken[id] = true;
        return Object.assign({}, p, { id: id });
    });
}

// Stored exceptions, without entries broken by hand edits.
function cleanStored(list) {
    if (!Array.isArray(list))
        return [];
    const result = [];
    for (const e of list) {
        if (!/^imp-[a-z0-9-]+$/.test(e?.id) || !Array.isArray(e.specs) || e.specs.length === 0)
            continue;
        const parsed = e.specs.map(s => (s?.proto === "tcp" || s?.proto === "udp") ? parsePorts(s.ports + "/" + s.proto) : null);
        if (parsed.some(p => p === null))
            continue;
        const specs = new Map(parsed.map(p => [_key(p[0]), p[0]]));
        result.push(Object.assign({}, e, { specs: Array.from(specs.values()) }));
    }
    return result;
}

function expandHome(path, home) {
    const text = String(path).trim();
    return text === "~" || text.startsWith("~/") ? home + text.slice(1) : text;
}

function _json(text) {
    try {
        const value = JSON.parse(text);
        return Array.isArray(value) ? value : [];
    } catch (e) {
        return [];
    }
}

// This machine's IPv4 on the local network (the default route with the lowest
// metric that is not a tunnel) and on Tailscale; "" when absent.
// Takes `ip -j -4 addr show` and `ip -j -4 route show default`.
function addresses(addrJson, routeJson) {
    const links = _json(addrJson);
    const ipOf = name => (links.find(l => l.ifname === name)?.addr_info ?? []).find(a => a.family === "inet" && a.scope === "global")?.local ?? "";
    const routes = _json(routeJson).filter(r => !/^(tailscale|wg|tun|tap)/.test(r.dev) && ipOf(r.dev) !== "");
    routes.sort((a, b) => (a.metric ?? 0) - (b.metric ?? 0));
    return {
        lan: routes.length > 0 ? ipOf(routes[0].dev) : "",
        tailscale: ipOf("tailscale0")
    };
}

function addressLines(found, tr = _id) {
    const none = tr("not connected");
    return tr("Local network: %1").replace("%1", found.lan || none) + "\n" + tr("Tailscale: %1").replace("%1", found.tailscale || none);
}
