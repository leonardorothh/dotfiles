.pragma library

// The layout in use is the first of the list: switching moves it to the end.
function rotate(layouts) {
    return layouts.slice(1).concat(layouts.slice(0, 1));
}

// Name of {layout, variant} from the xkb list, else the codes.
function label(l, available) {
    const found = available.find(x => x.layout === l.layout && x.variant === (l.variant ?? ""));
    return found ? found.description : l.layout + (l.variant ? " (" + l.variant + ")" : "");
}
