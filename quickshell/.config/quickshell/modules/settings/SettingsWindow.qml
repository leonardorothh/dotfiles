import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.config
import qs.services

// Settings center: a real floating window (title "Atol Settings"; the
// Hyprland window rule `atol-settings` floats and centers it at the size
// from Appearance.settings, and blurs behind the translucent fill). Loaded
// only while open.
//
// qs ipc call settings toggle | open <section> | close   (SUPER+I toggles)
Scope {
    id: root

    // Sidebar order. `ready: false` sections are dimmed until their phase is
    // built (design/references/settings/brief.md). `keywords` feed search.
    readonly property var sections: [
        {
            id: "appearance",
            name: I18n.tr("Appearance"),
            icon: "\u{f03d8}", // palette
            ready: true,
            keywords: ["Theme", "Color palette", "Dark mode", "Light mode", "Theme preview", "Accent from the wallpaper", "Panel opacity", "Transparency", "Blur", "Window shadows", "Corner radius", "Font size", "Body font", "Display font", "Text weight", "Icon theme", "Folder color", "Cursor theme", "Cursor size", "Animations", "Animation speed", "Interface scale"],
            aliases: ["aparencia", "tema", "cores", "modo escuro", "modo claro", "fonte", "transparencia", "sombra", "cantos", "icones", "cor das pastas", "pastas", "cursor", "animacao", "escala"]
        },
        {
            id: "bar",
            name: I18n.tr("Bar & Dock"),
            icon: "\u{f0570}", // view-day
            ready: true,
            keywords: ["Island size", "Margins", "Bar transparency", "Bar modules", "Temperature", "Date", "Clock", "24-hour clock", "Battery in the bar", "Bar height", "Notch", "Dock", "Dock position", "Dock mode", "Dock icon size", "Dock distance from the edge", "Dock full width", "Dock opacity", "Magnification", "Pinned apps", "Workspaces", "Workspace dots"],
            aliases: ["barra", "dock", "magnificacao", "fixar", "altura da dock", "largura da dock", "opacidade da dock", "ilha", "notch", "relogio", "workspace", "bateria na barra", "temperatura"]
        },
        {
            id: "wallpaper",
            name: I18n.tr("Wallpaper"),
            icon: "\u{f02e9}", // image
            ready: true,
            keywords: ["Wallpaper per monitor", "Showcase", "Wallpaper transition", "Add wallpapers", "Matugen", "Fit", "Fill color", "Transition duration", "Random wallpaper"],
            aliases: ["papel de parede", "fundo"]
        },
        {
            id: "network",
            name: I18n.tr("Network"),
            icon: "\u{f05a9}", // wifi
            ready: true,
            keywords: ["Wi-Fi", "Available networks", "Saved networks", "Signal strength", "Ethernet", "VPN", "Proxy", "IP address", "DNS", "eduroam", "Hidden network", "Enterprise", "Forget network", "Auto-connect", "Gateway", "Captive portal", "WireGuard", "OpenVPN", "Import VPN", "Speed test", "PAC", "Firewall", "Ports", "SSH", "LocalSend", "Spotify Connect", "Tailscale", "Remote access", "SSH server", "sshd"],
            aliases: ["rede", "internet", "wifi", "portas"]
        },
        {
            id: "bluetooth",
            name: I18n.tr("Bluetooth"),
            icon: "\u{f00af}", // bluetooth
            ready: true,
            keywords: ["Pair device", "Connected devices", "Remove device", "Device battery", "Rename device", "Trusted device", "Block device", "Visible", "PIN", "Computer name"],
            aliases: ["dispositivos", "parear", "fone bluetooth", "teclado", "celular"]
        },
        {
            id: "sound",
            name: I18n.tr("Sound"),
            icon: "\u{f057e}", // volume-high
            ready: true,
            keywords: ["Volume", "Output device", "Balance", "Mute", "Microphone", "Input volume", "Microphone test", "Input level"],
            aliases: ["som", "audio", "microfone", "alto-falante", "fone"]
        },
        {
            id: "displays",
            name: I18n.tr("Displays"),
            icon: "\u{f0379}", // monitor
            ready: true,
            keywords: ["Display", "Monitor", "Screen", "Resolution", "Refresh rate", "Scale", "Rotation", "Projector", "Mirror", "Extend", "Primary display", "Main display", "Arrangement", "Identify", "Brightness", "HDR", "VRR", "Display profiles", "Ask when a display is connected"],
            aliases: ["tela", "monitor", "resolucao", "brilho", "projetor"]
        },
        {
            id: "input",
            name: I18n.tr("Keyboard & Mouse"),
            icon: "\u{f030c}", // keyboard
            ready: true,
            keywords: ["Keyboard layout", "Key repeat rate", "Repeat delay", "Modifier keys", "Pointer speed", "Acceleration", "Scroll speed", "Primary button", "Touchpad", "Keyboard shortcuts"],
            aliases: ["teclado", "mouse", "atalhos", "touchpad"]
        },
        {
            id: "windows",
            name: I18n.tr("Windows"),
            icon: "\u{f05b2}", // window-restore
            ready: true,
            keywords: ["Gaps", "Window rounding", "Border width", "Window opacity", "Window blur", "Window shadows", "Window animations", "Window rules", "Floating", "Tiling", "Focus behavior"],
            aliases: ["janelas", "hyprland", "bordas", "gaps"]
        },
        {
            id: "notifications",
            name: I18n.tr("Notifications"),
            icon: "\u{f009a}", // bell
            ready: true,
            keywords: ["Do Not Disturb", "Notification popups", "Track change popup", "Allowed apps", "Notification priority", "Hide during games", "Games", "Fullscreen notifications", "Do Not Disturb schedule", "Low battery alert", "Crashes and out of memory"],
            aliases: ["notificacoes", "nao perturbe", "dnd"]
        },
        {
            id: "power",
            name: I18n.tr("Power & Battery"),
            icon: "\u{f0079}", // battery
            ready: true,
            keywords: ["Battery percentage", "Charging", "Time remaining", "Power profile", "Power saver", "Auto brightness", "Automatic suspend", "Screen off", "Screensaver", "Lid close", "Power button"],
            aliases: ["energia", "bateria", "suspender", "tampa"]
        },
        {
            id: "user",
            name: I18n.tr("User"),
            icon: "\u{f0004}", // account
            ready: true,
            keywords: ["Profile photo", "Real name", "Username", "Computer name", "Hostname", "Avatar", "Language", "Interface language", "Idioma", "Português", "Español", "English"],
            aliases: ["usuario", "perfil", "foto", "nome", "conta"]
        },
        {
            id: "datetime",
            name: I18n.tr("Date & Time"),
            icon: "\u{f0150}", // clock-outline
            ready: true,
            keywords: ["Time zone", "Set time automatically", "NTP", "24-hour clock", "Date in the bar", "Region", "Regional formats", "Currency", "Number format", "Locale"],
            aliases: ["data", "hora", "fuso horario", "relogio", "regiao", "moeda", "formato"]
        },
        {
            id: "system",
            name: I18n.tr("System"),
            icon: "\u{f02fd}", // information-outline
            ready: true,
            keywords: ["Kernel", "Quickshell version", "Processor", "Graphics card", "Memory", "Storage", "Uptime", "CPU usage", "Temperature", "Network speed", "Disk usage", "Updates", "Installed packages", "Startup apps", "User services", "Restart Quickshell", "Reload compositor"],
            aliases: ["sistema", "informacoes", "atualizacoes", "pacotes", "servicos"]
        }
    ]

    // Drafts with unsaved changes (shared save bar).
    readonly property bool draftDirty: Look.dirty || Input.dirty || WindowSettings.dirty || BarSettings.dirty || DockSettings.dirty

    function sectionInfo(id) {
        return sections.find(s => s.id === id) ?? null;
    }

    function open(id) {
        if (sectionInfo(id))
            ShellState.navigateSettings(id);
        ShellState.settingsOpen = true;
    }

    IpcHandler {
        target: "settings"
        function toggle(): void {
            ShellState.settingsOpen = !ShellState.settingsOpen;
        }
        function open(section: string): void {
            root.open(section.toLowerCase());
        }
        function close(): void {
            ShellState.settingsOpen = false;
        }
    }

    LazyLoader {
        active: ShellState.settingsOpen

        FloatingWindow {
            id: window

            title: "Atol Settings"
            implicitWidth: Appearance.settings.width
            implicitHeight: Appearance.settings.height
            minimumSize: Qt.size(720, 480)
            color: "transparent"

            // qs ipc call settingsView scroll <y>  (tests, screenshots)
            IpcHandler {
                target: "settingsView"
                function scroll(y: int): void {
                    scroller.contentY = Math.max(0, Math.min(y, scroller.contentHeight - scroller.height));
                }
            }

            // Closed by the compositor (SUPER+Q, close button).
            onVisibleChanged: if (!visible)
                ShellState.settingsOpen = false

            // Square fill: Hyprland draws the window's rounding and border
            // (an own radius/border here left a gap inside Hyprland's).
            Rectangle {
                id: frame
                anchors.fill: parent
                color: Colors.alpha(Colors.background, Appearance.settings.backgroundOpacity)
                focus: true

                Keys.onEscapePressed: ShellState.settingsOpen = false
                Keys.onPressed: event => {
                    // Ctrl+F or "/" jumps to search.
                    if ((event.key === Qt.Key_F && event.modifiers & Qt.ControlModifier) || event.key === Qt.Key_Slash) {
                        sidebar.focusSearch();
                        event.accepted = true;
                    }
                }

                Sidebar {
                    id: sidebar
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.margins: Appearance.spacing.md
                    width: Appearance.settings.sidebarWidth
                    sections: root.sections
                    current: ShellState.settingsSection
                    onOpened: id => {
                        ShellState.navigateSettings(id);
                        frame.forceActiveFocus();
                    }
                }

                Rectangle {
                    id: divider
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.left: sidebar.right
                    anchors.leftMargin: Appearance.spacing.md
                    width: 1
                    color: Colors.alpha(Colors.border, 0.35)
                }

                // Header: back / forward and the section title.
                Item {
                    id: header
                    anchors.top: parent.top
                    anchors.left: divider.right
                    anchors.right: parent.right
                    height: Appearance.settings.headerHeight

                    Row {
                        id: nav
                        anchors.left: parent.left
                        anchors.leftMargin: Appearance.spacing.lg
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Appearance.spacing.xs

                        IconButton {
                            icon: "\u{f004d}" // arrow-left
                            size: 28
                            enabled: ShellState.settingsBack.length > 0
                            onClicked: ShellState.settingsGoBack()
                        }
                        IconButton {
                            icon: "\u{f0054}" // arrow-right
                            size: 28
                            enabled: ShellState.settingsForward.length > 0
                            onClicked: ShellState.settingsGoForward()
                        }
                    }

                    StyledText {
                        anchors.left: nav.right
                        anchors.leftMargin: Appearance.spacing.md
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.sectionInfo(ShellState.settingsSection)?.name ?? ""
                        font.family: Appearance.font.display
                        font.pixelSize: Appearance.font.size.large
                        font.weight: Appearance.font.weight.semibold
                    }
                }

                Flickable {
                    id: scroller
                    anchors.top: header.bottom
                    anchors.bottom: parent.bottom
                    anchors.left: divider.right
                    anchors.right: parent.right
                    clip: true
                    contentWidth: width
                    // Extra room at the bottom for the save bar.
                    contentHeight: page.implicitHeight + Appearance.spacing.xl * 2 + 64
                    boundsBehavior: Flickable.StopAtBounds
                    // No click-drag of the content with the mouse (it moves
                    // opposite to a scroll bar); wheel and touchpad still scroll.
                    acceptedButtons: Qt.NoButton

                    // Back to the top when the section changes.
                    Connections {
                        target: ShellState
                        function onSettingsSectionChanged() {
                            scroller.contentY = 0;
                        }
                    }

                    Loader {
                        id: page
                        x: Math.max(Appearance.spacing.xl, (scroller.width - width) / 2)
                        y: Appearance.spacing.sm
                        width: Math.min(Appearance.settings.contentMaxWidth, scroller.width - Appearance.spacing.xl * 2)
                        sourceComponent: ({
                                appearance: appearancePage,
                                wallpaper: wallpaperPage,
                                sound: soundPage,
                                power: powerPage,
                                displays: displaysPage,
                                notifications: notificationsPage,
                                bluetooth: bluetoothPage,
                                network: networkPage,
                                input: inputPage,
                                windows: windowsPage,
                                bar: barPage,
                                user: userPage,
                                datetime: datetimePage,
                                system: systemPage
                            })[ShellState.settingsSection] ?? soonPage
                        opacity: status === Loader.Ready ? 1 : 0

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Appearance.anim.normal
                            }
                        }
                    }

                    // Sections not built yet: what they will hold (keywords).
                    Component {
                        id: soonPage
                        Column {
                            readonly property var info: root.sectionInfo(ShellState.settingsSection)
                            width: page.width
                            topPadding: Appearance.spacing.xl * 2
                            spacing: Appearance.spacing.sm

                            Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                icon: parent.info?.icon ?? ""
                                color: Colors.foregroundMuted
                                font.pixelSize: 40
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: I18n.tr("Coming soon")
                                font.pixelSize: Appearance.font.size.large
                                font.weight: Appearance.font.weight.semibold
                            }
                            StyledText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                text: (parent.info?.keywords ?? []).map(k => I18n.tr(k)).join(" · ") // i18n-dynamic: keywords
                                color: Colors.foregroundMuted
                                font.pixelSize: Appearance.font.size.small
                            }
                        }
                    }

                    Component {
                        id: notificationsPage
                        NotificationsPage {
                            width: page.width
                        }
                    }
                    Component {
                        id: displaysPage
                        DisplaysPage {
                            width: page.width
                        }
                    }
                    Component {
                        id: powerPage
                        PowerPage {
                            width: page.width
                        }
                    }

                    Component {
                        id: networkPage
                        NetworkPage {
                            width: page.width
                        }
                    }
                    Component {
                        id: bluetoothPage
                        BluetoothPage {
                            width: page.width
                        }
                    }

                    Component {
                        id: soundPage
                        SoundPage {
                            width: page.width
                        }
                    }

                    Component {
                        id: wallpaperPage
                        WallpaperPage {
                            width: page.width
                        }
                    }

                    Component {
                        id: barPage
                        BarPage {
                            width: page.width
                        }
                    }
                    Component {
                        id: windowsPage
                        WindowsPage {
                            width: page.width
                        }
                    }
                    Component {
                        id: userPage
                        UserPage {
                            width: page.width
                        }
                    }
                    Component {
                        id: datetimePage
                        DateTimePage {
                            width: page.width
                        }
                    }
                    Component {
                        id: systemPage
                        SystemPage {
                            width: page.width
                        }
                    }
                    Component {
                        id: inputPage
                        InputPage {
                            width: page.width
                        }
                    }

                    Component {
                        id: appearancePage
                        AppearancePage {
                            width: page.width
                        }
                    }
                }

                // Unsaved appearance, bar, dock, input and window changes (Look,
                // BarSettings, DockSettings, Input and WindowSettings drafts): previewed live, kept only on
                // Save. Closing the window reverts them.
                Rectangle {
                    id: saveBar
                    anchors.horizontalCenter: scroller.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: root.draftDirty ? Appearance.spacing.lg : -height - Appearance.spacing.lg
                    width: saveRow.implicitWidth + Appearance.spacing.lg * 2
                    height: 48
                    radius: height / 2
                    color: Colors.surface
                    border.width: 1
                    border.color: Colors.alpha(Colors.border, 0.6)
                    opacity: root.draftDirty ? 1 : 0

                    Behavior on anchors.bottomMargin {
                        NumberAnimation {
                            duration: Appearance.anim.normal
                            easing.type: Appearance.anim.curve
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Appearance.anim.normal
                        }
                    }

                    Row {
                        id: saveRow
                        anchors.centerIn: parent
                        spacing: Appearance.spacing.sm

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            rightPadding: Appearance.spacing.sm
                            text: Input.dirty && Input.needsReload ? I18n.tr("Saving reloads Hyprland") : I18n.tr("Previewing unsaved changes")
                            color: Colors.foregroundMuted
                        }
                        PillButton {
                            text: I18n.tr("Revert")
                            onClicked: {
                                if (Look.dirty)
                                    Look.revert();
                                if (Input.dirty)
                                    Input.revert();
                                if (WindowSettings.dirty)
                                    WindowSettings.revert();
                                if (BarSettings.dirty)
                                    BarSettings.revert();
                                if (DockSettings.dirty)
                                    DockSettings.revert();
                            }
                        }
                        PillButton {
                            text: I18n.tr("Save")
                            icon: "\u{f012c}" // check
                            highlighted: true
                            onClicked: {
                                if (Look.dirty)
                                    Look.save();
                                if (Input.dirty)
                                    Input.save();
                                if (WindowSettings.dirty)
                                    WindowSettings.save();
                                if (BarSettings.dirty)
                                    BarSettings.save();
                                if (DockSettings.dirty)
                                    DockSettings.save();
                            }
                        }
                    }
                }

                // Draggable scroll bar (dragging the content itself moves it
                // the other way, like a touch screen).
                ScrollBar {
                    anchors.top: scroller.top
                    anchors.bottom: scroller.bottom
                    anchors.right: parent.right
                    flickable: scroller
                }

                // Bluetooth pairing request while this window has the focus
                // (else the island shows it). Blocks the page behind it.
                Rectangle {
                    anchors.fill: parent
                    visible: opacity > 0
                    opacity: BluetoothAgent.showInSettings ? 1 : 0
                    color: Colors.alpha(Colors.shadow, 0.45)

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Appearance.anim.fast
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: pairing.implicitWidth
                        height: pairing.implicitHeight
                        radius: Appearance.island.expandedRadius
                        color: Colors.surface
                        border.width: 1
                        border.color: Colors.alpha(Colors.border, 0.6)

                        PairingView {
                            id: pairing
                            anchors.fill: parent
                            shown: BluetoothAgent.showInSettings
                        }
                    }

                    // Esc on the page goes back to the window once it closes.
                    onVisibleChanged: if (!visible)
                        frame.forceActiveFocus()
                }
            }
        }
    }
}
