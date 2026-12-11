import QtQuick
import qs.components
import qs.config
import qs.services
import "../../services/DisplayLogic.js" as L

// Settings > Displays: the settings of one screen. Mode, scale, rotation,
// enabling and mirroring go through the keep/revert confirm in the island
// (services/Displays.qml); position, primary, VRR, HDR... apply at once.
SettingsCard {
    id: root

    required property string identity

    readonly property var info: Displays.output(identity)
    readonly property var entry: Displays.profile?.outputs?.[identity] ?? null
    readonly property bool on: entry?.enabled ?? false
    readonly property var modes: L.parseModes(info?.availableModes ?? [])
    readonly property var size: {
        const m = /^(\d+)x(\d+)@/.exec(entry?.mode ?? "");
        if (m)
            return {
                w: Number(m[1]),
                h: Number(m[2])
            };
        return modes.length ? {
            w: modes[0].w,
            h: modes[0].h
        } : {
            w: info?.width ?? 0,
            h: info?.height ?? 0
        };
    }
    readonly property var rates: modes.find(m => m.w === size.w && m.h === size.h)?.rates ?? []
    readonly property string rate: Number(info?.refreshRate ?? 0).toFixed(2)
    // Other screens this one can mirror.
    readonly property var sources: Object.keys(Displays.profile?.outputs ?? {}).filter(id => id !== identity && Displays.profile.outputs[id].enabled && Displays.profile.outputs[id].mirror === "")
    // With one screen there is nothing to choose: those rows stay away.
    readonly property bool several: Object.keys(Displays.profile?.outputs ?? {}).length > 1
    readonly property bool lastOn: on && Object.keys(Displays.profile?.outputs ?? {}).filter(id => Displays.profile.outputs[id].enabled && Displays.profile.outputs[id].mirror === "").length <= 1 && (entry?.mirror ?? "") === ""

    function sizeLabel(m) {
        return m.w + " x " + m.h;
    }
    function set(changes) {
        Displays.setOutput(identity, changes);
    }

    title: Displays.label(identity) + (info ? "  ·  " + info.name : "")

    SettingRow {
        visible: root.several
        height: visible ? implicitHeight : 0
        label: I18n.tr("Use this display")
        description: root.lastOn ? I18n.tr("The only display on, it cannot be turned off") : ""
        control: Toggle {
            checked: root.on
            enabled: !root.lastOn
            onToggled: root.set({
                enabled: !root.on
            })
        }
    }
    SettingRow {
        visible: root.several && root.on && root.entry.mirror === ""
        height: visible ? implicitHeight : 0
        label: I18n.tr("Primary display")
        description: Workspaces.perMonitor ? I18n.tr("Notifications and display prompts") : I18n.tr("Workspace 1, notifications and display prompts")
        control: Toggle {
            checked: Displays.primary === root.identity
            enabled: !checked
            onToggled: Displays.setPrimary(root.identity)
        }
    }
    SettingRow {
        visible: root.on && root.sources.length > 0
        label: I18n.tr("Mirror")
        description: I18n.tr("Show the same image as another display")
        control: Dropdown {
            width: 200
            model: [I18n.tr("Off")].concat(root.sources.map(id => Displays.label(id)))
            current: root.entry?.mirror ? Displays.label(root.entry.mirror) : I18n.tr("Off")
            onSelected: v => root.set({
                    mirror: v === I18n.tr("Off") ? "" : (root.sources.find(id => Displays.label(id) === v) ?? "")
                })
        }
    }
    SettingRow {
        id: brightRow
        readonly property real level: Displays.brightnessOf(root.identity)
        visible: root.on && Displays.canSetBrightness(root.identity)
        label: I18n.tr("Brightness")
        valueText: level >= 0 ? Math.round(slider.shown) + " %" : I18n.tr("Reading...")
        below: StepSlider {
            id: slider
            width: parent.width
            from: 1
            to: 100
            stepSize: 5
            value: Math.max(1, Math.round(brightRow.level * 100))
            onCommitted: v => Displays.setBrightness(root.identity, Math.round(v), false)
        }
    }
    SettingRow {
        visible: root.on && root.modes.length > 0
        label: I18n.tr("Resolution")
        control: Dropdown {
            width: 160
            model: root.modes.map(root.sizeLabel)
            current: root.sizeLabel(root.size)
            onSelected: v => {
                const m = root.modes.find(x => root.sizeLabel(x) === v);
                if (!m)
                    return;
                const r = m.rates.includes(root.rate) ? root.rate : m.rates[0];
                root.set({
                    mode: m.w + "x" + m.h + "@" + r,
                    scale: L.validScales(m.w, m.h).some(s => Math.abs(s - root.entry.scale) < 0.001) ? root.entry.scale : 1
                });
            }
        }
    }
    SettingRow {
        visible: root.on && root.rates.length > 1
        label: I18n.tr("Refresh rate")
        control: Dropdown {
            width: 160
            model: root.rates.map(r => r + " Hz")
            current: root.rate + " Hz"
            onSelected: v => root.set({
                    mode: root.size.w + "x" + root.size.h + "@" + v.replace(" Hz", "")
                })
        }
    }
    SettingRow {
        visible: root.on && (root.entry?.mirror ?? "") === ""
        label: I18n.tr("Scale")
        description: I18n.tr("Bigger text and controls")
        control: Segmented {
            options: L.validScales(root.size.w, root.size.h).map(s => ({
                        value: String(s),
                        label: Math.round(s * 100) + "%"
                    }))
            current: String(L.validScales(root.size.w, root.size.h).find(s => Math.abs(s - (root.entry?.scale ?? 1)) < 0.001) ?? 1)
            onSelected: v => root.set({
                    scale: Number(v)
                })
        }
    }
    SettingRow {
        visible: root.on && (root.entry?.mirror ?? "") === ""
        label: I18n.tr("Rotation")
        control: Segmented {
            options: [0, 1, 2, 3].map(t => ({
                        value: String(t),
                        label: (t * 90) + "°"
                    }))
            current: String((root.entry?.transform ?? 0) % 4)
            onSelected: v => root.set({
                    transform: Number(v) + ((root.entry?.transform ?? 0) >= 4 ? 4 : 0)
                })
        }
    }
    SettingRow {
        visible: root.on && (root.entry?.mirror ?? "") === ""
        label: I18n.tr("Flipped")
        description: I18n.tr("Mirror the picture horizontally")
        control: Toggle {
            checked: (root.entry?.transform ?? 0) >= 4
            onToggled: root.set({
                transform: (root.entry.transform % 4) + (checked ? 0 : 4)
            })
        }
    }
    SettingRow {
        visible: root.on && (root.info?.hardwareDetails?.vrrCapable ?? false)
        label: I18n.tr("Variable refresh rate")
        description: I18n.tr("Smoother games and video (VRR / FreeSync)")
        control: Toggle {
            checked: root.entry?.vrr ?? false
            onToggled: root.set({
                vrr: !checked
            })
        }
    }
    SettingRow {
        visible: root.on && (root.info?.hardwareDetails?.hdr ?? false)
        label: I18n.tr("HDR")
        description: I18n.tr("High dynamic range, 10-bit color")
        control: Toggle {
            checked: root.entry?.hdr ?? false
            onToggled: root.set({
                hdr: !checked
            })
        }
    }
}
