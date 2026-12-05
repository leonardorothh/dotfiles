.pragma library

// Rules behind services/TrayIcons.qml, free of QML so they can be tested.

// Theme icon name of a tray icon source, or "" for pictures the app sends
// itself (and for names that are not safe to search for).
function iconName(source) {
    const m = /^image:\/\/icon\/([A-Za-z0-9._-]+)(\?.*)?$/.exec(String(source));
    return m ? m[1] : "";
}

// Icon theme folders to search, light-colored icons first: the dark variant
// of the family, then the family itself.
function themeNames(theme) {
    const lower = /-dark$/.test(theme);
    const family = String(theme).replace(/-(dark|light)$/i, "");
    return [family + (lower ? "-dark" : "-Dark"), family];
}
