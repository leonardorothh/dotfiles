.pragma library

// Rules of the settings store layers (services/SettingsDomain.qml), free of
// QML so they can be tested. A domain's value is its defaults file merged
// with the user's file; the user's file holds only what differs from the
// defaults.
//
// `groups` describes the nested groups of a domain (QtObject properties,
// merged key by key): { proxy: {} } means `proxy` is a group with no nested
// group of its own. Any other value, lists and free maps included, is taken
// or written whole.

function isObject(v) {
    return typeof v === "object" && v !== null && !Array.isArray(v);
}

// "list", "object", "null" or the JS type.
function kind(v) {
    if (v === null)
        return "null";
    if (Array.isArray(v))
        return "list";
    return typeof v;
}

function equal(a, b) {
    if (Array.isArray(a) || Array.isArray(b))
        return Array.isArray(a) && Array.isArray(b) && a.length === b.length && a.every((x, i) => equal(x, b[i]));
    if (isObject(a) && isObject(b)) {
        const ka = Object.keys(a);
        return ka.length === Object.keys(b).length && ka.every(k => Object.prototype.hasOwnProperty.call(b, k) && equal(a[k], b[k]));
    }
    return a === b;
}

function _has(o, k) {
    return isObject(o) && Object.prototype.hasOwnProperty.call(o, k);
}

// The values to use: every key of `defaults`, taken from `user` when it has
// one of the same kind. A value of another kind is reported through
// `warn(path, message)` and the default is used. Keys only in `user` are
// left out (no property to hold them).
function effective(defaults, user, groups, warn, prefix) {
    const out = {};
    for (const k of Object.keys(defaults)) {
        const d = defaults[k];
        const path = prefix ? prefix + "." + k : k;
        if (!_has(user, k)) {
            out[k] = d;
            continue;
        }
        const u = user[k];
        if (kind(u) !== kind(d)) {
            if (warn)
                warn(path, "expected " + kind(d) + ", got " + kind(u) + ", default used");
            out[k] = d;
        } else if (_has(groups, k) && isObject(d)) {
            out[k] = effective(d, u, groups[k], warn, path);
        } else {
            out[k] = u;
        }
    }
    return out;
}

// What the user file should hold: the keys of `values` that differ from
// `defaults`, plus the keys of the old user file the defaults do not know.
function sparse(values, defaults, user, groups) {
    const out = {};
    for (const k of Object.keys(defaults)) {
        if (!_has(values, k)) {
            if (_has(user, k))
                out[k] = user[k];
            continue;
        }
        if (_has(groups, k) && isObject(defaults[k])) {
            const s = sparse(values[k], defaults[k], _has(user, k) ? user[k] : {}, groups[k]);
            if (Object.keys(s).length > 0)
                out[k] = s;
        } else if (!equal(values[k], defaults[k])) {
            out[k] = values[k];
        }
    }
    if (isObject(user))
        for (const k of Object.keys(user))
            if (!Object.prototype.hasOwnProperty.call(defaults, k))
                out[k] = user[k];
    return out;
}

// File text for a user object (the form the shell writes and compares).
function text(value) {
    return JSON.stringify(value, null, 4) + "\n";
}

// A draft follows the saved values wherever it was not edited. `seen` is what
// was saved when the draft last looked, `draft` what it holds, `saved` what is
// saved now. Objects are followed key by key, so one edited option does not
// freeze its neighbours.
function follow(seen, draft, saved) {
    const copy = v => v === undefined ? undefined : JSON.parse(JSON.stringify(v));
    if (equal(draft, seen))
        return copy(saved);
    if (isObject(seen) && isObject(draft) && isObject(saved)) {
        const out = {};
        for (const k of Object.keys(Object.assign({}, draft, saved))) {
            const v = follow(seen[k], draft[k], saved[k]);
            if (v !== undefined)
                out[k] = v;
        }
        return out;
    }
    return draft;
}
