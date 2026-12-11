.pragma library

// Optional `tr` argument: the shell passes I18n.tr so messages come back translated.
const _id = s => s;

// Pure rules of wired networking (services/Network.qml).

// Interface of the default route with the lowest metric among the physical
// ones; VPN and other virtual devices are ignored.
function primaryIfname(routes, physical) {
    let best = "", metric = Infinity;
    for (const r of routes) {
        const m = r.metric ?? 0;
        if (physical.includes(r.dev) && m < metric) {
            best = r.dev;
            metric = m;
        }
    }
    return best;
}

// Title and status line of the control center's network tile.
function tile(s, tr = _id) {
    let status;
    if (s.wiredRoute)
        status = tr("Connected") + (s.wifiEnabled ? "" : " · " + tr("Wi-Fi off"));
    else
        status = !s.wifiEnabled ? tr("Off") : (s.ssid || tr("Not connected"));
    return {
        wired: s.wiredRoute,
        title: s.wiredRoute ? "Ethernet" : "Wi-Fi",
        status: status + (s.vpn ? " · VPN" : "")
    };
}

// The rows of "Available networks": the connected one left out, strongest
// first, cut to `limit` unless `all`. `total` counts before the cut.
function listedNetworks(list, connected, all, limit) {
    const others = list.filter(n => n.name !== connected).sort((a, b) => b.signalStrength - a.signalStrength);
    return {
        rows: all ? others : others.slice(0, limit),
        total: others.length
    };
}

function connectedFirst(devices) {
    return devices.filter(d => d.connected).concat(devices.filter(d => !d.connected));
}

// Fields of one `nmcli -t` line; ":" and "\\" come escaped with "\\". The
// QML engine has no regex lookbehind.
function splitTerse(line) {
    return (line.match(/(?:\\.|[^:\\])*(?::|$)/g) ?? []).map(s => s.replace(/:$/, "").replace(/\\(.)/g, "$1"));
}

// {ifname: {name, uuid}} of the wired profiles in
// `nmcli -t -f NAME,UUID,TYPE,DEVICE connection show --active`.
function wiredProfiles(text) {
    const out = {};
    for (const line of text.split("\n")) {
        const f = splitTerse(line);
        if (f[2] === "802-3-ethernet" && f[3])
            out[f[3]] = { name: f[0], uuid: f[1] };
    }
    return out;
}

// True while some wired row has a cable and an active or activating profile:
// a reactivation (IP change, revert) must not count as unplugged.
function wiredUp(rows) {
    return rows.some(d => d.hasLink && d.uuid !== "");
}

// The prompt ends with its countdown.
function revertExpired(deadline, now) {
    return now >= deadline;
}

// {ifname: first address} of `ip -j -4 address`.
function firstAddresses(links) {
    const out = {};
    for (const l of links)
        if (l.addr_info?.length)
            out[l.ifname] = l.addr_info[0].local;
    return out;
}

function parseJson(text) {
    try {
        return JSON.parse(text);
    } catch (e) {
        return [];
    }
}

// A WPA passphrase (8 to 63 characters) or a raw 64 digit hex key.
function validPsk(psk) {
    const s = String(psk ?? "");
    return (s.length >= 8 && s.length <= 63) || /^[0-9a-fA-F]{64}$/.test(s);
}

// key-mgmt for a new profile, from `nmcli -f SSID,SECURITY` rows. "sae" only
// when every access point of the network is WPA3-only: a WPA2/WPA3 mix works
// with wpa-psk on any adapter.
function pskKeyMgmt(rows, ssid) {
    let sae = false;
    for (const row of rows) {
        if (row[0] !== ssid)
            continue;
        const tokens = String(row[1] ?? "").toUpperCase().split(" ");
        if (tokens.includes("WPA1") || tokens.includes("WPA2"))
            return "wpa-psk";
        if (tokens.includes("WPA3") || tokens.includes("SAE"))
            sae = true;
    }
    return sae ? "sae" : "wpa-psk";
}

// nmcli's way of saying that no access point matched the profile.
function notFound(errorText) {
    return /No network with SSID|network could not be found/i.test(String(errorText ?? ""));
}
