.pragma library

// Pure rules of the island theme and wallpaper switcher (modules/switcher).

// Move in a list without wrapping around.
function step(index, delta, count) {
    return Math.max(0, Math.min(count - 1, index + delta));
}

// Variant a theme card starts on: the active one (when the theme is the
// applied one), else the main variant of the current mode (the one the other
// mode pairs with, as services/Theme.qml does), else the first.
function variantFor(variants, mode, active) {
    if (variants.some(v => v.variant === active))
        return active;
    const inMode = variants.filter(v => v.mode === mode);
    const main = inMode.find(c => variants.some(o => o.mode !== mode && o.pair === c.variant));
    return (main ?? inMode[0] ?? variants[0])?.variant ?? "";
}

function stepVariant(variants, current, delta) {
    const i = Math.max(0, variants.findIndex(v => v.variant === current));
    return variants[step(i, delta, variants.length)]?.variant ?? "";
}

// Chip text, as in modules/settings/ThemeCard.qml:
// "Catppuccin Mocha" -> "Mocha"; a label equal to the family shows the file.
function shortLabel(family, label, variant) {
    if (label.startsWith(family + " "))
        return label.slice(family.length + 1);
    return label === family ? variant : label;
}

// Wheel deltas to list steps (120 per notch; touchpads send small ones).
// Scrolling down moves forward. `rest` is carried to the next event.
function wheelSteps(acc, delta) {
    const total = acc + delta;
    const notches = Math.trunc(total / 120);
    return {
        steps: notches === 0 ? 0 : -notches,
        rest: total - notches * 120
    };
}
