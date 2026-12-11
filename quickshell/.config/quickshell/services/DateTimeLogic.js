.pragma library

// Rules behind services/DateTime.qml and Settings > Date & Time, free of QML
// so they can be tested.

// Presets for the date in the bar pill: Qt date formats, first is the default.
const shortDates = ["ddd d", "d MMM", "MMM d", "dd/MM", "MM/dd"];

function validShortDate(format) {
    return shortDates.includes(format) ? format : shortDates[0];
}

// `timedatectl show` (KEY=value lines) plus the `Offset=+0530` line the
// reader appends from `date +%z`.
function parseShow(text) {
    const kv = {};
    for (const line of String(text).split("\n")) {
        const i = line.indexOf("=");
        if (i > 0)
            kv[line.slice(0, i)] = line.slice(i + 1).trim();
    }
    return {
        zone: kv.Timezone ?? "",
        ntp: kv.NTP === "yes",
        // NTP service present on the machine at all.
        ntpAvailable: kv.CanNTP !== "no",
        synced: kv.NTPSynchronized === "yes",
        offset: offsetText(kv.Offset ?? "")
    };
}

// "+0530" -> "UTC+05:30"; anything else -> "".
function offsetText(z) {
    const m = /^([+-])(\d\d)(\d\d)$/.exec(z);
    return m ? "UTC" + m[1] + m[2] + ":" + m[3] : "";
}

// A zone name as shown ("America/Sao_Paulo" -> "America/Sao Paulo", so a
// search for "sao paulo" matches) and back.
function zoneLabel(zone) {
    return zone.replace(/_/g, " ");
}
function zoneName(label) {
    return label.replace(/ /g, "_");
}

// A zone the machine knows (one line per zone from `timedatectl list-timezones`).
function validZone(zone, zones) {
    return /^[A-Za-z0-9_+\-\/]+$/.test(zone) && zones.includes(zone);
}

function parseList(text) {
    return String(text).split("\n").map(l => l.trim()).filter(l => l !== "");
}

// "2026-12-06" and "23:08" or "23:08:30" -> "2026-12-06 23:08:30", or "" when
// either part is not a real date or time.
function dateTimeText(dateText, timeText) {
    const d = /^(\d{4})-(\d\d)-(\d\d)$/.exec(dateText.trim());
    const t = /^(\d\d):(\d\d)(?::(\d\d))?$/.exec(timeText.trim());
    if (!d || !t)
        return "";
    const [y, mo, da] = [Number(d[1]), Number(d[2]), Number(d[3])];
    const [h, mi, s] = [Number(t[1]), Number(t[2]), Number(t[3] ?? 0)];
    const probe = new Date(Date.UTC(y, mo - 1, da));
    if (y < 1970 || probe.getUTCMonth() !== mo - 1 || probe.getUTCDate() !== da)
        return "";
    if (h > 23 || mi > 59 || s > 59)
        return "";
    const two = n => String(n).padStart(2, "0");
    return d[1] + "-" + d[2] + "-" + d[3] + " " + two(h) + ":" + two(mi) + ":" + two(s);
}

// ---- Regional formats -----------------------------------------------------

// The keys the Region setting owns in ~/.config/locale.conf.
const regionKeys = ["LC_TIME", "LC_NUMERIC", "LC_MONETARY", "LC_MEASUREMENT", "LC_PAPER"];

// The region in a locale.conf: its LC_TIME, or "" (same as the language).
function regionOf(confText) {
    const m = /^LC_TIME=(.*)$/m.exec(String(confText));
    return m ? m[1].trim().replace(/^["']|["']$/g, "") : "";
}

// The file with the region keys set to `locale`, or removed when it is "".
// Every other line stays, in place; the region keys go at the end.
function rewriteConf(confText, locale) {
    const kept = String(confText).split("\n").filter(l => !regionKeys.some(k => new RegExp("^\\s*" + k + "\\s*=").test(l)));
    while (kept.length > 0 && kept[kept.length - 1].trim() === "")
        kept.pop();
    const lines = locale === "" ? kept : kept.concat(regionKeys.map(k => k + "=" + locale));
    return lines.length > 0 ? lines.join("\n") + "\n" : "";
}

// "pt_BR.UTF-8" style names that /usr/share/i18n/SUPPORTED lists, UTF-8 only,
// without the "@modifier" variants.
function supportedLocales(text) {
    const out = [];
    for (const line of String(text).split("\n")) {
        const m = /^([a-z]{2,3}_[A-Z]{2})\.UTF-8 UTF-8$/.exec(line.trim());
        if (m && !out.includes(m[1] + ".UTF-8"))
            out.push(m[1] + ".UTF-8");
    }
    return out.sort();
}

// `locale -a` writes "pt_BR.utf8"; compare in that form.
function normalizeLocale(name) {
    return name.replace(/\.UTF-8$/i, ".utf8").toLowerCase();
}
function isGenerated(name, generated) {
    const n = normalizeLocale(name);
    return generated.some(g => normalizeLocale(g) === n);
}

// A locale name the generate script accepts.
function validLocale(name) {
    return /^[a-z]{2,3}_[A-Z]{2}\.UTF-8$/.test(name);
}

// ---- World clock --------------------------------------------------------

// "+0530" / "-0300" (date +%z) -> minutes east of UTC, or null.
function offsetMinutes(text) {
    const m = String(text ?? "").trim().match(/^([+-])(\d\d)(\d\d)$/);
    return m ? (m[1] === "-" ? -1 : 1) * (parseInt(m[2]) * 60 + parseInt(m[3])) : null;
}

// A Date whose local fields are the wall clock `offset` minutes east of UTC.
function shifted(now, offset) {
    return new Date(now.getTime() + (offset + now.getTimezoneOffset()) * 60000);
}

// +1 / -1 when that clock is already on another day than here, else 0.
function dayShift(now, there) {
    const day = d => Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / 86400000;
    return day(there) - day(now);
}

// "America/Sao_Paulo" -> "Sao Paulo".
function cityName(zone) {
    const parts = String(zone).split("/");
    return parts[parts.length - 1].replace(/_/g, " ");
}
