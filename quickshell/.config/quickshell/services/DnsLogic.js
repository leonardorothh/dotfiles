.pragma library

// Optional `tr` argument: the shell passes I18n.tr so messages come back translated.
const _id = s => s;

// Pure rules of global DNS (services/Dns.qml, scripts/global-dns.sh).

const presets = {
    cloudflare: { name: "cloudflare-dns.com", servers: ["1.1.1.1", "1.0.0.1"] },
    google: { name: "dns.google", servers: ["8.8.8.8", "8.8.4.4"] },
    quad9: { name: "dns.quad9.net", servers: ["9.9.9.9", "149.112.112.112"] }
};

// `global-dns.sh status` output.
function parseStatus(text) {
    const value = key => new RegExp("^" + key + "=(.*)$", "m").exec(text)?.[1] ?? "";
    return {
        setup: value("setup") === "yes",
        servers: value("dns").split(" ").filter(s => s)
    };
}

// The mode a status shows, with the custom fields filled when it is custom.
function current(status) {
    if (status.servers.length === 0)
        return { mode: "auto", servers: "", name: "" };
    const written = status.servers.join(" ");
    for (const mode in presets) {
        const p = presets[mode];
        if (written === p.servers.map(s => s + "#" + p.name).join(" "))
            return { mode: mode, servers: "", name: "" };
    }
    return {
        mode: "custom",
        servers: status.servers.map(s => s.split("#")[0]).join(", "),
        name: status.servers[0].split("#")[1] ?? ""
    };
}

// Same rules as valid_ip in global-dns.sh.
function validIpv6(s) {
    if (!/^[0-9a-fA-F:]+$/.test(s) || s.includes(":::") || s.split("::").length > 2 || /^:[^:]|[^:]:$/.test(s))
        return false;
    const groups = s.split(":").filter(g => g);
    return groups.every(g => g.length <= 4) && (s.includes("::") ? groups.length <= 7 : groups.length === 8);
}

function validIp(s) {
    if (s.includes(":"))
        return validIpv6(s);
    return /^((25[0-5]|2[0-4]\d|1?\d?\d)\.){3}(25[0-5]|2[0-4]\d|1?\d?\d)$/.test(s);
}

// One or two addresses separated by commas or spaces, or null.
function parseServers(text) {
    const list = String(text).split(/[,\s]+/).filter(s => s);
    return list.length >= 1 && list.length <= 2 && list.every(validIp) ? list : null;
}

// TLS server name; empty means none.
function validName(s) {
    return s === "" || /^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$/.test(s);
}

// Arguments of global-dns.sh for a choice, or null when it is not valid.
function scriptArgs(mode, serversText, name) {
    if (mode === "auto")
        return ["auto"];
    const preset = presets[mode];
    if (preset)
        return ["set", preset.name].concat(preset.servers);
    const servers = parseServers(serversText);
    const tls = String(name).trim();
    return servers && validName(tls) ? ["set", tls || "-"].concat(servers) : null;
}

function errorText(code, tr = _id) {
    switch (code) {
    case 0:
        return "";
    case 3:
        return tr("Names stopped resolving: the previous setup is back");
    case 4:
        return tr("No network connection: nothing was changed");
    case 5:
        return tr("The change failed and names still do not resolve");
    case 6:
        return tr("Another DNS change is still running");
    case 126:
        return tr("Cancelled");
    case 127:
        return tr("Not authorized");
    }
    return tr("The change failed");
}
