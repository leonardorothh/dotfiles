.pragma library
.import "NetworkLogic.js" as Net

// Optional `tr` argument: the shell passes I18n.tr so messages come back translated.
const _id = s => s;

// Pure rules of the Wi-Fi band lock (services/WifiBand.qml). Bands are the
// values of 802-11-wireless.band: "bg", "a", "6GHz"; "" is automatic.

const order = ["bg", "a", "6GHz"];

function bandOf(mhz) {
    if (mhz >= 2400 && mhz < 2500)
        return "bg";
    if (mhz >= 4900 && mhz < 5925)
        return "a";
    if (mhz >= 5925 && mhz < 7125)
        return "6GHz";
    return "";
}

function label(band) {
    return { bg: "2.4 GHz", a: "5 GHz", "6GHz": "6 GHz" }[band] ?? "";
}

// `nmcli -t -f IN-USE,FREQ,SSID device wifi list` to the band in use and
// the bands the network name answers on.
function parseScan(text, ssid) {
    let current = "";
    const found = {};
    for (const line of String(text).split("\n")) {
        const f = Net.splitTerse(line);
        if (f[2] !== ssid)
            continue;
        const band = bandOf(parseInt(f[1]));
        if (!band)
            continue;
        found[band] = true;
        if (f[0] === "*")
            current = band;
    }
    return { current: current, available: order.filter(b => found[b]) };
}

// Selector entries; empty when there is nothing to choose.
function choices(scan, selected, tr = _id) {
    const bands = order.filter(b => scan.available.includes(b) || b === scan.current || b === selected);
    if (bands.length < 2 && !selected)
        return [];
    return [{ value: "auto", label: tr("Automatic") }].concat(bands.map(b => ({ value: b, label: label(b) })));
}

// "uuid band" lines to {uuid: band} of the locked profiles.
function parseLocks(text) {
    const out = {};
    for (const line of String(text).split("\n")) {
        const f = line.split(" ");
        if (f[1])
            out[f[0]] = f[1];
    }
    return out;
}

function errorText(code, tr = _id) {
    switch (code) {
    case 0:
        return "";
    case 3:
        return tr("That band did not work: the previous setting is back");
    case 5:
        return tr("The change failed and the network did not reconnect");
    case 7:
        return tr("The band lock could not be removed: set it back to Automatic");
    case 6:
        return tr("Another band change is still running");
    }
    return tr("The change failed");
}
