.pragma library

// Rules behind Settings > Displays (services/Displays.qml, the projection
// popup and modules/settings/DisplaysPage.qml), free of QML so they can be
// tested. Outputs are objects as `hyprctl monitors all -j` reports them.
// A profile is { primary: <identity>, outputs: { <identity>: { enabled,
// mode, x, y, scale, transform, mirror, vrr, hdr } } }, where `mode` is
// "WxH@R" (R as Hyprland lists it, two decimals) or "preferred" and
// `mirror` is the identity of the source or "".
// hypr/.config/hypr/lua/lib/displays.lua repeats the guard rules.

// Scales offered; Hyprland only takes those that give a whole logical size.
const scales = [1, 1.25, 1.333333, 1.5, 1.666667, 1.75, 2, 2.5, 3];

// Distance (logical px) under which a dragged screen aligns with an edge
// or the centre of its neighbour, and the shared edge always kept.
const alignDistance = 32;
const minShared = 64;

// Hyprland adds a virtual "FALLBACK" output while no real one is enabled:
// it is never a screen of the set.
function realOutputs(list) {
    return (list ?? []).filter(o => o.name !== "FALLBACK");
}

// A screen that was off when the computer started answers with no video
// modes: Hyprland brings it up at 0x0 and nothing announces when it recovers.
function modeless(outputs) {
    return (outputs ?? []).some(o => !o.disabled && (o.width === 0 || o.height === 0));
}

function isInternal(port) {
    return port.startsWith("eDP") || port.startsWith("LVDS") || port.startsWith("DSI");
}

// Whether a set of screens is worth asking about (extend, mirror, external
// only): there must be an external screen and something to choose between.
// A desktop with one monitor, or a VM, has nothing to choose.
function asksForMode(outputs) {
    return outputs.length > 1 && outputs.some(o => !isInternal(o.name));
}

// { port: identity }. Identity = EDID description (stable across ports),
// the port when it is empty; identical descriptions get "@port".
function identities(outputs) {
    const count = {};
    for (const o of outputs)
        if (o.description)
            count[o.description] = (count[o.description] ?? 0) + 1;
    const ids = {};
    for (const o of outputs) {
        if (!o.description)
            ids[o.name] = o.name;
        else
            ids[o.name] = count[o.description] > 1 ? o.description + "@" + o.name : o.description;
    }
    return ids;
}

function setKey(outputs) {
    const ids = identities(outputs);
    return Object.values(ids).sort().join("|");
}

// ["1366x768@60.06Hz", ...] -> [{ w, h, rates: ["60.06"] }], largest first.
function parseModes(list) {
    const sizes = [];
    for (const m of list ?? []) {
        const r = /^(\d+)x(\d+)@([\d.]+)Hz$/.exec(m);
        if (!r)
            continue;
        const w = Number(r[1]), h = Number(r[2]), rate = Number(r[3]).toFixed(2);
        let s = sizes.find(x => x.w === w && x.h === h);
        if (!s) {
            s = {
                w: w,
                h: h,
                rates: []
            };
            sizes.push(s);
        }
        if (!s.rates.includes(rate))
            s.rates.push(rate);
    }
    for (const s of sizes)
        s.rates.sort((a, b) => Number(b) - Number(a));
    sizes.sort((a, b) => b.w * b.h - a.w * a.h);
    return sizes;
}

function validScales(w, h) {
    const whole = v => Math.abs(v - Math.round(v)) < 0.01;
    return scales.filter(s => whole(w / s) && whole(h / s));
}

function logicalSize(o) {
    const w = o.width / o.scale, h = o.height / o.scale;
    const turned = o.transform % 2 === 1;
    return {
        w: Math.round(turned ? h : w),
        h: Math.round(turned ? w : h)
    };
}

// Places rects[moved] against the nearest side of the nearest other rect
// (touching, no gap or overlap), aligned with its start, centre or end
// when close to one, keeping at least `minShared` px of shared edge; then
// shifts everything so the smallest x and y are 0. Rects: { x, y, w, h }.
function snap(rects, moved) {
    const out = rects.map(r => ({
                x: r.x,
                y: r.y
            }));
    const m = rects[moved];
    const cx = r => r.x + r.w / 2, cy = r => r.y + r.h / 2;
    let near = -1, best = Infinity;
    rects.forEach((r, i) => {
        if (i === moved)
            return;
        const d = Math.hypot(cx(r) - cx(m), cy(r) - cy(m));
        if (d < best) {
            best = d;
            near = i;
        }
    });
    if (near >= 0) {
        const n = rects[near];
        const dx = (cx(m) - cx(n)) / (m.w + n.w), dy = (cy(m) - cy(n)) / (m.h + n.h);
        // Aligns `pos` (start of the moved rect along the shared edge).
        const align = (pos, start, len, mlen) => {
            const stops = [start, start + (len - mlen) / 2, start + len - mlen];
            let pick = pos, gap = alignDistance;
            for (const s of stops) {
                if (Math.abs(pos - s) <= gap) {
                    gap = Math.abs(pos - s);
                    pick = s;
                }
            }
            const lo = start - mlen + Math.min(minShared, mlen, len);
            const hi = start + len - Math.min(minShared, mlen, len);
            return Math.round(Math.max(lo, Math.min(hi, pick)));
        };
        if (Math.abs(dx) >= Math.abs(dy)) {
            out[moved].x = dx >= 0 ? n.x + n.w : n.x - m.w;
            out[moved].y = align(m.y, n.y, n.h, m.h);
        } else {
            out[moved].y = dy >= 0 ? n.y + n.h : n.y - m.h;
            out[moved].x = align(m.x, n.x, n.w, m.w);
        }
    }
    const minX = Math.min(...out.map(p => p.x)), minY = Math.min(...out.map(p => p.y));
    return out.map(p => ({
                x: p.x - minX,
                y: p.y - minY
            }));
}

function _modeOf(o) {
    return o.width > 0 ? o.width + "x" + o.height + "@" + Number(o.refreshRate).toFixed(2) : "preferred";
}

function profileFromOutputs(outputs, primary) {
    const ids = identities(outputs);
    const byId = {};
    for (const o of outputs)
        byId[String(o.id)] = o;
    const profile = {
        primary: "",
        outputs: {}
    };
    for (const o of outputs) {
        const src = o.mirrorOf !== "none" && byId[String(o.mirrorOf)] ? ids[byId[String(o.mirrorOf)].name] : "";
        profile.outputs[ids[o.name]] = {
            enabled: !o.disabled,
            mode: o.disabled ? "preferred" : _modeOf(o),
            x: o.x,
            y: o.y,
            scale: o.scale,
            transform: o.transform,
            mirror: src,
            vrr: !!o.vrr,
            hdr: o.colorManagementPreset === "hdr" || o.colorManagementPreset === "hdredid"
        };
    }
    // A saved primary that is off or mirroring now falls back.
    profile.primary = defaultPrimary(Object.assign({}, profile, {
        primary: primary
    }), outputs);
    return profile;
}

function _entry(x, extra) {
    return Object.assign({
        enabled: true,
        mode: "preferred",
        x: x,
        y: 0,
        scale: 1,
        transform: 0,
        mirror: "",
        vrr: false,
        hdr: false
    }, extra ?? {});
}

// Profile for a projection popup tile: mirror | extend | external | internal.
// null when the choice needs a laptop panel and there is none.
function choice(name, outputs) {
    const ids = identities(outputs);
    const panel = outputs.find(o => isInternal(o.name));
    const externals = outputs.filter(o => !isInternal(o.name)).sort((a, b) => a.name < b.name ? -1 : 1);
    if (!panel && (name === "mirror" || name === "internal"))
        return null;
    const current = profileFromOutputs(outputs, "");
    const profile = {
        primary: "",
        outputs: {}
    };
    let x = 0;
    if (panel) {
        const keep = current.outputs[ids[panel.name]];
        const on = name !== "external";
        const was = keep.enabled && keep.mirror === "" ? keep : _entry(0);
        profile.outputs[ids[panel.name]] = Object.assign({}, was, {
            enabled: on,
            x: 0,
            y: 0,
            mirror: ""
        });
        if (on)
            x = logicalSize(was.mode === "preferred" ? _preferredSize(panel) : Object.assign({}, panel, {
                scale: was.scale,
                transform: was.transform
            })).w;
    }
    for (const o of externals) {
        const id = ids[o.name];
        if (name === "mirror") {
            profile.outputs[id] = _entry(0, {
                mirror: ids[panel.name]
            });
        } else if (name === "internal") {
            profile.outputs[id] = _entry(0, {
                enabled: false
            });
        } else {
            profile.outputs[id] = _entry(x);
            x += logicalSize(_preferredSize(o)).w;
        }
    }
    profile.primary = name === "external" && externals.length > 0 ? ids[externals[0].name] : (panel ? ids[panel.name] : "");
    return profile;
}

// The output with its first (preferred) mode, scale 1, no rotation.
function _preferredSize(o) {
    const m = parseModes(o.availableModes)[0];
    return {
        width: m ? m.w : o.width,
        height: m ? m.h : o.height,
        scale: 1,
        transform: 0
    };
}

const _risky = ["enabled", "mode", "scale", "transform", "mirror", "hdr"];

function needsConfirm(before, after) {
    for (const id of Object.keys(after.outputs)) {
        const a = after.outputs[id], b = before.outputs[id];
        if (!b)
            return true;
        for (const f of _risky)
            if (a[f] !== b[f])
                return true;
    }
    return false;
}

function _validMode(mode, o) {
    if (mode === "preferred")
        return true;
    const r = /^(\d+)x(\d+)@([\d.]+)$/.exec(mode);
    if (!r)
        return false;
    const rate = Number(r[3]).toFixed(2);
    return parseModes(o.availableModes).some(s => s.w === Number(r[1]) && s.h === Number(r[2]) && s.rates.includes(rate));
}

function _modeSize(mode, o) {
    const r = /^(\d+)x(\d+)@/.exec(mode);
    if (r)
        return {
            w: Number(r[1]),
            h: Number(r[2])
        };
    const p = _preferredSize(o);
    return {
        w: p.width,
        h: p.height
    };
}

// Copy of `profile` safe to apply on `outputs`: unknown modes -> preferred,
// invalid scales -> 1, mirrors of itself / a missing, disabled or mirroring
// output dropped, and never every output disabled.
function guard(profile, outputs) {
    const p = JSON.parse(JSON.stringify(profile));
    const ids = identities(outputs);
    const portOf = {};
    for (const port in ids)
        portOf[ids[port]] = port;
    const byPort = {};
    for (const o of outputs)
        byPort[o.name] = o;
    const keys = Object.keys(p.outputs).sort();
    for (const id of keys) {
        const e = p.outputs[id];
        const o = byPort[portOf[id]];
        if (!o)
            continue;
        if (!_validMode(e.mode, o))
            e.mode = "preferred";
        const size = _modeSize(e.mode, o);
        if (!validScales(size.w, size.h).some(s => Math.abs(s - e.scale) < 0.001))
            e.scale = 1;
    }
    for (const id of keys) {
        const e = p.outputs[id];
        if (e.mirror === "")
            continue;
        const src = p.outputs[e.mirror];
        if (e.mirror === id || !src || !portOf[e.mirror] || !src.enabled || src.mirror !== "")
            e.mirror = "";
    }
    const present = keys.filter(id => portOf[id]);
    if (present.length > 0 && !present.some(id => p.outputs[id].enabled)) {
        const panel = present.find(id => isInternal(portOf[id])) ?? present[0];
        p.outputs[panel].enabled = true;
        p.outputs[panel].mirror = "";
    }
    return p;
}

// The saved primary when it is enabled and not a mirror, else the laptop
// panel when enabled, else the first enabled output.
function defaultPrimary(profile, outputs) {
    const ids = identities(outputs);
    const usable = id => profile.outputs[id] && profile.outputs[id].enabled && profile.outputs[id].mirror === "";
    if (profile.primary && usable(profile.primary))
        return profile.primary;
    const panel = outputs.find(o => isInternal(o.name) && usable(ids[o.name]));
    if (panel)
        return ids[panel.name];
    const first = outputs.map(o => ids[o.name]).sort().find(usable);
    return first ?? "";
}

// `ddcutil detect --terse` -> { port: i2c bus } of the usable displays.
// Blocks start with "Display N" (usable) or "Invalid display" (laptop
// panels and screens without DDC/CI).
function parseDdcDetect(text) {
    const found = {};
    for (const block of (text ?? "").split(/\n(?=\S)/)) {
        if (!/^Display \d+/.test(block))
            continue;
        const bus = /I2C bus:\s*\/dev\/i2c-(\d+)/.exec(block);
        const conn = /DRM connector:\s*card\d+-(\S+)/.exec(block);
        if (bus && conn)
            found[conn[1]] = Number(bus[1]);
    }
    return found;
}

// `ddcutil --brief getvcp 10` ("VCP 10 C <current> <max>") -> 0..100, -1.
function parseVcp(text) {
    const m = /VCP 10 C (\d+) (\d+)/.exec(text ?? "");
    return m ? Math.round(Number(m[1]) * 100 / Math.max(1, Number(m[2]))) : -1;
}

// Projection tile matching a profile: mirror (an external mirrors),
// external (laptop panel off or absent), internal (every external off),
// else extend.
function currentChoice(profile, outputs) {
    const ids = identities(outputs);
    const panel = outputs.find(o => isInternal(o.name));
    const externals = outputs.filter(o => !isInternal(o.name)).map(o => profile.outputs[ids[o.name]]).filter(e => e);
    if (externals.some(e => e.enabled && e.mirror !== ""))
        return "mirror";
    if (!panel || !profile.outputs[ids[panel.name]]?.enabled)
        return "external";
    if (externals.length > 0 && externals.every(e => !e.enabled))
        return "internal";
    return "extend";
}

// True when no output shows its own picture (everything off or mirroring):
// the screens must be fixed at once (guard turns the panel back on).
function needsRescue(profile) {
    const outs = Object.values(profile?.outputs ?? {});
    return outs.length > 0 && !outs.some(e => e.enabled && e.mirror === "");
}

// Confirm state after applying `next` over `before` (what is on screen).
// A confirm already running keeps its last good state; any change during
// it stays unconfirmed. Returns { pending: { before, after } | null, save }.
function nextPending(pending, before, next, risky) {
    if (pending)
        return {
            pending: {
                before: pending.before,
                after: next
            },
            save: false
        };
    if (risky)
        return {
            pending: {
                before: before,
                after: next
            },
            save: false
        };
    return {
        pending: null,
        save: true
    };
}

// /proc/acpi/button/lid/*/state ("state:      closed") -> closed?
function parseLidState(text) {
    return /state:\s*closed/.test(text ?? "");
}

// State to come back to on Revert. Hyprland applies a mode, scale or
// rotation on a real screen a moment after `hyprctl eval` returns, so the
// screens read right after can still show the old layout: the last layout
// sent for this same set wins over what was read.
function beforeOf(sent, sentKey, key, seen) {
    return sent && sentKey === key ? sent : seen;
}
