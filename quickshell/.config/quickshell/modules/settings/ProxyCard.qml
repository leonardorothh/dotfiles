import QtQuick
import qs.components
import qs.config
import qs.services

// Settings > Network > Proxy: None / Manual (HTTP, HTTPS, SOCKS, ignored
// hosts) / Automatic (PAC URL). Edits a draft; Apply saves and applies it
// through services/Proxy.qml, Revert drops it.
SettingsCard {
    id: root

    title: I18n.tr("Proxy")

    property string mode: "none"
    property string http: ""
    property string https: ""
    property string socks: ""
    property string ignore: ""
    property string pacUrl: ""

    function load() {
        const p = Settings.network.proxy;
        mode = p.mode;
        http = p.http;
        https = p.https;
        socks = p.socks;
        ignore = (p.ignore ?? []).join(", ");
        pacUrl = p.pacUrl;
    }
    Component.onCompleted: load()

    readonly property var draft: ({
            mode: mode,
            http: http.trim(),
            https: https.trim(),
            socks: socks.trim(),
            ignore: ignore,
            pacUrl: pacUrl.trim()
        })
    readonly property bool dirty: {
        const p = Settings.network.proxy;
        return mode !== p.mode || draft.http !== p.http || draft.https !== p.https || draft.socks !== p.socks || draft.pacUrl !== p.pacUrl || Proxy._list(ignore).join(",") !== (p.ignore ?? []).join(",");
    }
    readonly property string problem: Proxy.error(draft)

    SettingRow {
        label: I18n.tr("Proxy")
        description: I18n.tr("Used by apps that follow the system proxy")
        control: Segmented {
            options: [
                {
                    value: "none",
                    label: I18n.tr("None")
                },
                {
                    value: "manual",
                    label: I18n.tr("Manual")
                },
                {
                    value: "auto",
                    label: I18n.tr("Automatic")
                }
            ]
            current: root.mode
            onSelected: v => root.mode = v
        }
    }

    component HostRow: SettingRow {
        id: hostRow
        property alias value: field.text
        visible: root.mode === "manual"
        control: TextField {
            id: field
            width: 220
            placeholder: "host:port"
            valid: text.trim() === "" || Proxy.validHostPort(text.trim())
        }
    }

    HostRow {
        label: I18n.tr("HTTP")
        value: root.http
        onValueChanged: root.http = value
    }
    HostRow {
        label: I18n.tr("HTTPS")
        value: root.https
        onValueChanged: root.https = value
    }
    HostRow {
        label: I18n.tr("SOCKS")
        value: root.socks
        onValueChanged: root.socks = value
    }
    SettingRow {
        visible: root.mode === "manual"
        label: I18n.tr("Ignored hosts")
        description: I18n.tr("Comma separated")
        control: TextField {
            width: 220
            placeholder: "localhost, 127.0.0.0/8"
            text: root.ignore
            onTextChanged: root.ignore = text
        }
    }
    SettingRow {
        visible: root.mode === "auto"
        label: I18n.tr("Configuration URL")
        description: I18n.tr("PAC file")
        control: TextField {
            width: 260
            placeholder: "http://example.com/proxy.pac"
            text: root.pacUrl
            valid: text.trim() === "" || Proxy.validPac(text.trim())
            onTextChanged: root.pacUrl = text
        }
    }
    SettingRow {
        label: root.dirty ? I18n.tr("Unsaved changes") : I18n.tr("Applied")
        description: I18n.tr("Terminals and apps already open keep the old proxy until restarted.")
        control: Row {
            spacing: Appearance.spacing.sm
            PillButton {
                text: I18n.tr("Revert")
                enabled: root.dirty
                onClicked: root.load()
            }
            PillButton {
                text: Proxy.busy ? I18n.tr("Applying…") : I18n.tr("Apply")
                highlighted: true
                enabled: root.dirty && root.problem === "" && !Proxy.busy
                onClicked: Proxy.apply(root.draft)
            }
        }
        // In a Column: a fixed height on the (eliding) Text itself loops.
        below: Column {
            width: parent.width
            height: visible ? implicitHeight : 0
            visible: error.text !== ""
            StyledText {
                id: error
                width: parent.width
                text: Proxy.lastError !== "" ? Proxy.lastError : (root.dirty ? root.problem : "")
                color: Colors.red
                font.pixelSize: Appearance.font.size.small
            }
        }
    }
}
