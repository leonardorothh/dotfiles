.pragma library

// Optional `tr` argument: the shell passes I18n.tr so messages come back translated.
const _id = s => s;

// Pure rules of the Wi-Fi QR code (modules/settings/WifiQr.qml) and of the
// connection quality card (services/NetQuality.qml).

// `nmcli -s -t -e no -f <fields> connection show` lines to the share fields.
function parseShare(text) {
    const f = {};
    for (const line of String(text).split("\n")) {
        const i = line.indexOf(":");
        if (i > 0)
            f[line.slice(0, i)] = line.slice(i + 1);
    }
    return {
        ssid: f["802-11-wireless.ssid"] ?? "",
        keyMgmt: f["802-11-wireless-security.key-mgmt"] ?? "",
        password: f["802-11-wireless-security.psk"] ?? "",
        hidden: f["802-11-wireless.hidden"] === "yes"
    };
}

// The text a phone camera reads to join a network.
function wifiPayload(n, tr = _id) {
    const types = { "wpa-psk": "WPA", "sae": "SAE", "owe": "nopass", "": "nopass" };
    const type = types[n.keyMgmt];
    if (!type)
        return { error: tr("This security type cannot be shared") };
    if (!n.ssid)
        return { error: tr("The network name could not be read") };
    if (type !== "nopass" && !n.password)
        return { error: tr("The saved password could not be read") };
    const esc = s => s.replace(/[\\;,:"]/g, "\\$&");
    const password = type === "nopass" ? "" : "P:" + esc(n.password) + ";";
    return { payload: "WIFI:T:" + type + ";S:" + esc(n.ssid) + ";" + password + "H:" + !!n.hidden + ";;" };
}

// `qrencode -t ASCII -m 0` output (two characters per module, '#' dark) to
// horizontal runs of dark modules.
function qrRuns(text) {
    const lines = String(text).split("\n").filter(l => l.length > 0);
    if (lines.length === 0)
        return null;
    const size = lines.length, runs = [];
    for (let y = 0; y < size; y++) {
        let start = -1;
        for (let x = 0; x <= size; x++) {
            const dark = x < size && lines[y][x * 2] === "#";
            if (dark && start < 0)
                start = x;
            if (!dark && start >= 0) {
                runs.push({ x: start, y: y, w: x - start });
                start = -1;
            }
        }
    }
    return { size: size, runs: runs };
}

// One line of `ping -O` to a sample, or null for other lines.
function parsePing(line) {
    const seq = /icmp_seq=(\d+)/.exec(line);
    if (!seq)
        return null;
    const time = / time=([\d.]+) ms/.exec(line);
    return { seq: Number(seq[1]), ms: time ? Number(time[1]) : null };
}

// Keeps the last `max` samples. A late reply replaces the lost sample of its
// sequence number; seq -1 marks a second of silence.
function addSample(samples, sample, max) {
    const out = samples.slice();
    const i = sample.seq < 0 ? -1 : out.findIndex(s => s.seq === sample.seq);
    if (i >= 0)
        out[i] = sample;
    else
        out.push(sample);
    return out.slice(-max);
}

// Latency of the newest sample and loss percentage over all of them.
function stats(samples) {
    if (samples.length === 0)
        return { ms: null, loss: null };
    const lost = samples.filter(s => s.ms === null).length;
    return { ms: samples[samples.length - 1].ms, loss: Math.round(lost * 100 / samples.length) };
}

function level(ms) {
    if (ms === null)
        return "none";
    return ms < 50 ? "good" : (ms < 150 ? "fair" : "bad");
}

// Bytes per second between two counter readings; null without a previous
// reading or when the counter went back.
function byteRate(prev, cur, seconds) {
    if (prev === null || cur < prev || !(seconds > 0))
        return null;
    return (cur - prev) / seconds;
}

function formatRate(bytes) {
    if (bytes === null)
        return "—";
    const mbit = bytes * 8 / 1000000;
    if (mbit < 1)
        return Math.round(mbit * 1000) + " kbps";
    return (mbit >= 100 ? Math.round(mbit) : mbit.toFixed(1)) + " Mbps";
}

// Gateway of the default route of `ifname` (`ip -j route show default`).
function gatewayOf(routes, ifname) {
    return routes.find(r => r.dev === ifname && r.gateway)?.gateway ?? "";
}
