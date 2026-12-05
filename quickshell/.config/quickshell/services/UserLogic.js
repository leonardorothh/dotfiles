.pragma library

// Rules of Settings > User.

// Real name of `user` in the text of /etc/passwd (first GECOS field).
function realName(passwd, user) {
    for (const line of passwd.split("\n")) {
        const f = line.split(":");
        if (f[0] === user)
            return (f[4] ?? "").split(",")[0];
    }
    return "";
}

// GECOS cannot hold separators or control characters. Empty clears the name.
function validName(name) {
    return !/[:,=\x00-\x1f\x7f]/.test(name);
}

// One RFC 1123 label.
function validHost(host) {
    return /^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$/.test(host);
}
