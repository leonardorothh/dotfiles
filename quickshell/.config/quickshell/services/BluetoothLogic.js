.pragma library

// Rules behind services/BluetoothStatus.qml, free of QML so they can be
// tested.

function _hex(value) {
    return String(value ?? "").toLowerCase().replace(/[^0-9a-f]/g, "");
}

// A scan also reports beacons and other devices that announce nothing but an
// address or a service id: nothing a person could pick from a list.
function hasHumanName(device) {
    const name = String(device?.name || device?.deviceName || "").trim();
    if (name === "")
        return false;
    if (/^([0-9a-f]{2}[:-]){5}[0-9a-f]{2}$/i.test(name))
        return false;
    return !/^([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}|[0-9a-f]{32}|0x[0-9a-f]{4,32})$/i.test(name);
}

function isAudio(device) {
    return String(device?.icon ?? "").startsWith("audio-");
}

// The output node of a Bluetooth device: PipeWire names it after the address
// (bluez_output.AA_BB_CC_DD_EE_FF.1). `nodes` are PipeWire nodes.
function sinkFor(nodes, address) {
    const wanted = _hex(address);
    if (wanted === "")
        return null;
    return (nodes ?? []).find(n => n && n.isSink && !n.isStream && String(n.name ?? "").startsWith("bluez_output") && _hex(n.name).includes(wanted)) ?? null;
}

// Audio devices in `now` (addresses) that were not in `before`.
function arrived(before, now) {
    return now.filter(address => !before.includes(address));
}
