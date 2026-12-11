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

    // Sidebar order, in groups: connections, look, hardware, the rest.
    // `keywords` feed the search; `at` names the label on the page a keyword
    // leads to when it is not the keyword itself (a list: the first one on
    // screen, for options some machines do not show). `ready: false` sections
    // are dimmed until built (design/references/settings/brief.md).
    readonly property var sections: [
        {
            id: "network",
            name: I18n.tr("Network"),
            icon: "\u{f05a9}",
            group: 0,
            ready: true,
            keywords: ["Wi-Fi", "Available networks", "Saved networks", "Signal strength", "Ethernet", "IP address", "Gateway", "Captive portal", "Hidden network", "eduroam", "Enterprise", "Forget network", "Auto-connect", "Connection quality", "Speed test", "DNS", "VPN", "WireGuard", "OpenVPN", "Import VPN", "Proxy", "PAC", "Firewall", "Ports", "LocalSend", "Spotify Connect", "Remote access", "SSH", "SSH server", "sshd", "Tailscale"],
            aliases: ["rede", "internet", "wifi", "portas"],
            at: ({"Signal strength": "Available networks", "IP address": "Wi-Fi", "Gateway": "Wi-Fi", "Captive portal": "Wi-Fi", "Hidden network": "Join other network…", "eduroam": "Available networks", "Enterprise": "Available networks", "Forget network": "Saved networks", "Auto-connect": "Saved networks", "WireGuard": "VPN", "OpenVPN": "VPN", "Import VPN": "VPN", "PAC": "Proxy", "Ports": "Firewall", "SSH": "Firewall", "sshd": "SSH server", "Ethernet": ["Ethernet", "Wi-Fi"]})
        },
        {
            id: "bluetooth",
            name: I18n.tr("Bluetooth"),
            icon: "\u{f00af}",
            group: 0,
            ready: true,
            keywords: ["Bluetooth", "Pair device", "Connected devices", "Remove device", "Device battery", "Rename device", "Trusted device", "Block device", "Visible", "PIN", "Computer name"],
            aliases: ["dispositivos", "parear", "fone bluetooth", "teclado", "celular"],
            at: ({"Pair device": ["Other devices", "Bluetooth"], "Connected devices": "My devices", "Remove device": "My devices", "Device battery": "My devices", "Rename device": "My devices", "Trusted device": "My devices", "Block device": "My devices", "Visible": "Bluetooth", "PIN": ["Other devices", "Bluetooth"]})
        },
        {
            id: "appearance",
            name: I18n.tr("Appearance"),
            icon: "\u{f03d8}",
            group: 1,
            ready: true,
            keywords: ["Theme", "Color palette", "Dark mode", "Light mode", "Accent from the wallpaper", "Interface scale", "Font size", "Body font", "Display font", "Text weight", "Corner radius", "Panel opacity", "Transparency", "Blur", "Window shadows", "Icon theme", "Folder color", "Cursor theme", "Cursor size", "Animations", "Animation speed"],
            aliases: ["aparencia", "tema", "cores", "modo escuro", "modo claro", "fonte", "transparencia", "sombra", "cantos", "icones", "cor das pastas", "pastas", "cursor", "animacao", "escala", "texto"],
            at: ({"Color palette": "Theme", "Dark mode": "Appearance", "Light mode": "Appearance", "Transparency": "Panel opacity", "Folder color": "Folder color, dark mode"})
        },
        {
            id: "wallpaper",
            name: I18n.tr("Wallpaper"),
            icon: "\u{f02e9}",
            group: 1,
            ready: true,
            keywords: ["Wallpapers", "Add images", "Random wallpaper", "Wallpaper per monitor", "Image fit", "Fill color", "Crop anchor", "Scaling filter", "Wallpaper transition", "Transition duration", "Frame rate", "Matugen"],
            aliases: ["papel de parede", "fundo"],
            at: ({"Random wallpaper": "Random", "Wallpaper per monitor": ["Monitors", "Wallpapers"], "Wallpaper transition": "Transition", "Transition duration": "Duration", "Matugen": "Wallpapers", "Fill color": ["Fill color", "Image fit"]})
        },
        {
            id: "bar",
            name: I18n.tr("Bar & Dock"),
            icon: "\u{f0570}",
            group: 1,
            ready: true,
            keywords: ["Notch mode", "Bar height", "Margins", "Bar opacity", "Bar modules", "Workspace dots", "Temperature", "Date", "Time", "Battery in the bar", "Tailscale icon", "Audio visualizer", "Order", "Weather city", "Show dock", "Dock position", "Dock icon size", "Dock distance from the edge", "Dock full width", "Magnification", "Dock opacity", "All applications button", "Pinned apps"],
            aliases: ["barra", "dock", "magnificacao", "fixar", "altura da dock", "largura da dock", "opacidade da dock", "ilha", "notch", "relogio", "workspace", "bateria na barra", "temperatura", "clima"],
            at: ({"Bar height": "Height", "Margins": "Side padding", "Bar modules": "Content", "Workspace dots": "Workspaces", "Battery in the bar": "Battery", "Tailscale icon": "Tailscale", "Weather city": "City", "Dock position": "Position", "Dock icon size": "Icon size", "Dock distance from the edge": "Distance from the edge", "Dock full width": "Full width", "Pinned apps": "Show dock"})
        },
        {
            id: "windows",
            name: I18n.tr("Windows"),
            icon: "\u{f05b2}",
            group: 1,
            ready: true,
            keywords: ["Tiling layout", "Gaps between windows", "Gaps at screen edges", "Border width", "Corner rounding", "Window opacity", "Dim other windows", "Window blur", "Shadow size", "Apps can take focus", "Window animations", "Window rules", "Floating", "Focus behavior"],
            aliases: ["janelas", "hyprland", "bordas", "gaps", "mosaico"],
            at: ({"Window opacity": "Focused window", "Window blur": "Blur passes", "Window rules": "Layout", "Floating": "Layout", "Focus behavior": "Focus"})
        },
        {
            id: "displays",
            name: I18n.tr("Displays"),
            icon: "\u{f0379}",
            group: 2,
            ready: true,
            keywords: ["Arrangement", "Identify displays", "Resolution", "Refresh rate", "Scale", "Rotation", "Brightness", "Variable refresh rate", "HDR", "Mirror", "Extend", "Projector", "Primary display", "Night light", "Color temperature", "Workspaces per display", "Display profiles", "Ask when a new display is connected"],
            aliases: ["tela", "monitor", "resolucao", "brilho", "projetor", "luz noturna"],
            at: ({"Extend": "Arrangement", "Projector": "Arrangement", "Mirror": ["Mirror", "Arrangement"], "Display profiles": "Profiles", "Refresh rate": ["Refresh rate", "Resolution"], "HDR": ["HDR", "Variable refresh rate", "Resolution"], "Primary display": ["Primary display", "Arrangement"]})
        },
        {
            id: "sound",
            name: I18n.tr("Sound"),
            icon: "\u{f057e}",
            group: 2,
            ready: true,
            keywords: ["Volume", "Output device", "Balance", "Mute", "Microphone", "Input volume", "Microphone test", "Input level", "Applications"],
            aliases: ["som", "audio", "microfone", "alto-falante", "fone"],
            at: ({"Volume": "Output", "Output device": "Output", "Mute": "Output", "Microphone": "Input", "Input volume": "Input", "Microphone test": "Level", "Input level": "Level"})
        },
        {
            id: "input",
            name: I18n.tr("Keyboard & Mouse"),
            icon: "\u{f030c}",
            group: 2,
            ready: true,
            keywords: ["Keyboard layout", "Repeat delay", "Repeat rate", "Caps Lock key acts as", "Pointer speed", "Acceleration", "Scroll speed", "Natural scrolling", "Left-handed", "Focus follows mouse", "Touchpad", "Tap to click", "Swipe with three fingers to change workspace"],
            aliases: ["teclado", "mouse", "touchpad", "layout"],
            at: ({"Keyboard layout": "Layouts"})
        },
        {
            id: "shortcuts",
            name: I18n.tr("Shortcuts"),
            icon: "\u{f0313}",
            group: 2,
            ready: true,
            keywords: ["Keyboard shortcuts", "Add shortcut", "Keybinds"],
            aliases: ["atalhos", "teclas", "binds"],
            at: ({"Keyboard shortcuts": "Shortcuts", "Keybinds": "Shortcuts"})
        },
        {
            id: "power",
            name: I18n.tr("Power & Battery"),
            icon: "\u{f0079}",
            group: 2,
            ready: true,
            keywords: ["Battery percentage", "Charging", "Time remaining", "Battery health", "Power profile", "Power saver", "Dim before screen off", "Screensaver", "Lock screen", "Screen off", "Automatic suspend", "Lid close", "Power button", "Auto brightness"],
            aliases: ["energia", "bateria", "suspender", "tampa", "protetor de tela"],
            at: ({"Battery percentage": "Battery", "Charging": "Battery", "Time remaining": "Battery", "Battery health": "Health", "Power saver": "Power profile", "Screen off": "Turn off screen", "Automatic suspend": "Suspend", "Lid close": "Close the lid on battery", "Power button": "Press the power button", "Auto brightness": ["Automatic brightness", "Dim before screen off"]})
        },
        {
            id: "notifications",
            name: I18n.tr("Notifications"),
            icon: "\u{f009a}",
            group: 3,
            ready: true,
            keywords: ["Do Not Disturb", "Do Not Disturb schedule", "Notification popups", "Track change popup", "Hide popups during games", "Fullscreen notifications", "Allowed apps", "Notification priority", "Charger plugged or unplugged", "Low battery alert", "Crashes and out of memory"],
            aliases: ["notificacoes", "nao perturbe", "dnd"],
            at: ({"Do Not Disturb schedule": "Schedule", "Notification popups": "Show notification popups", "Track change popup": "Popup when the track changes", "Fullscreen notifications": "Show popups over fullscreen windows", "Allowed apps": "Apps", "Notification priority": "Apps", "Low battery alert": "Low battery at"})
        },
        {
            id: "apps",
            name: I18n.tr("Apps"),
            icon: "\u{f003b}",
            group: 3,
            ready: true,
            keywords: ["Default apps", "Web browser", "Terminal", "File manager", "Text editor", "Image viewer", "PDF viewer", "Video player", "Web apps"],
            aliases: ["aplicativos", "programas", "navegador", "padrao"]
        },
        {
            id: "user",
            name: I18n.tr("User"),
            icon: "\u{f0004}",
            group: 3,
            ready: true,
            keywords: ["Profile photo", "Real name", "Username", "Computer name", "Hostname", "Avatar", "Language", "Interface language", "Idioma", "Português", "Español", "English"],
            aliases: ["usuario", "perfil", "foto", "nome", "conta"],
            at: ({"Profile photo": "Change photo", "Hostname": "Computer name", "Avatar": "Change photo", "Language": "Interface language", "Idioma": "Interface language", "Português": "Interface language", "Español": "Interface language", "English": "Interface language"})
        },
        {
            id: "datetime",
            name: I18n.tr("Date & Time"),
            icon: "\u{f0150}",
            group: 3,
            ready: true,
            keywords: ["Time zone", "Set time automatically", "NTP", "24-hour clock", "Date in the bar", "World clock", "Region", "Regional formats", "Currency", "Number format", "Locale"],
            aliases: ["data", "hora", "fuso horario", "relogio", "regiao", "moeda", "formato"],
            at: ({"NTP": "Set time automatically", "Currency": "Region", "Number format": "Region", "Locale": "Region"})
        },
        {
            id: "system",
            name: I18n.tr("System"),
            icon: "\u{f02fd}",
            group: 3,
            ready: true,
            keywords: ["Updates", "Overview", "Kernel", "Processor", "Graphics card", "Memory", "Storage", "Disk usage", "Disk speed", "Uptime", "CPU usage", "Temperature", "Network speed", "Quickshell version", "Restart Quickshell", "Reload compositor", "Restore defaults"],
            aliases: ["sistema", "informacoes", "atualizacoes", "disco", "restaurar", "padrao"],
            at: ({"Graphics card": "Graphics", "Disk usage": "Storage", "CPU usage": "Live", "Temperature": "Live", "Network speed": "Live", "Quickshell version": "Quickshell"})
        }
    ]

    // Drafts with unsaved changes (shared save bar).
    readonly property bool draftDirty: Look.dirty || Input.dirty || WindowSettings.dirty || BarSettings.dirty || DockSettings.dirty

    // The page labels a keyword leads to, translated, best first ("A|B").
    function targetOf(section, keyword) {
        return [].concat(section.at?.[keyword] ?? keyword).map(l => I18n.tr(l)).join("|"); // i18n-dynamic: keywords
    }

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
                // "Type|row label|own text|where|visible" of what has the
                // keyboard (Tab tests).
                function focused(): string {
                    const item = frame.focused;
                    if (!item)
                        return "none";
                    let row = "", where = "window";
                    for (let a = item; a; a = a.parent) {
                        if (!row && (a.label || a.title))
                            row = a.label || a.title;
                        if (a === page.item)
                            where = "page";
                        if (a === sidebar)
                            where = "sidebar";
                    }
                    const type = String(item).split("(")[0].replace(/_QMLTYPE_\d+|_QML_\d+|QQuick/g, "");
                    const text = item.text ?? item.current ?? item.placeholder ?? item.icon ?? "";
                    const at = item.mapToItem(where === "page" ? scroller.contentItem : null, 0, 0);
                    return [type, row, String(text), where, item.visible && item.width > 0, Math.round(at.x) + "," + Math.round(at.y)].join("|");
                }
                // Things on the page a click works on but Tab does not reach.
                function unreachable(): string {
                    const out = [];
                    const stop = i => i.activeFocusOnTab === true;
                    const walk = item => {
                        if (!item || !item.visible || item.height <= 0 || item.enabled === false)
                            return;
                        const type = String(item).split("(")[0];
                        if (type.includes("MouseArea") || type.includes("TextInput")) {
                            const parent = item.parent;
                            const reached = stop(item) || stop(parent) || (parent.parent && stop(parent.parent)) || Array.from(parent.children).some(stop);
                            if (!reached) {
                                let row = "";
                                for (let a = parent; a && !row; a = a.parent)
                                    row = a.label || a.title || "";
                                out.push(type.replace("QQuick", "") + "|" + row + "|" + String(parent).split("(")[0].replace(/_QMLTYPE_\d+|_QML_\d+|QQuick/g, "") + "|" + Math.round(item.width) + "x" + Math.round(item.height));
                            }
                        }
                        for (const child of item.children)
                            walk(child);
                    };
                    walk(page.item);
                    return out.join("\n");
                }
                // Where a label is on the current page, or -1 (search tests).
                function find(label: string): int {
                    const item = locator.find(label);
                    return item ? Math.round(item.mapToItem(scroller.contentItem, 0, 0).y) : -1;
                }
                // Same as clicking the search result.
                function seek(label: string): void {
                    locator.seek(label);
                }
                // [[section, keyword, label on the page]] of the search index.
                function index(): string {
                    const out = [];
                    for (const s of root.sections)
                        for (const k of s.keywords)
                            out.push([s.id, k, root.targetOf(s, k)]);
                    return JSON.stringify(out);
                }
                // "contentHeight viewHeight contentY"
                function extent(): string {
                    return Math.round(scroller.contentHeight) + " " + Math.round(scroller.height) + " " + Math.round(scroller.contentY);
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
                // Controls in here take the keyboard (services/TabNav.qml).
                readonly property bool keyboardNav: true

                // The keyboard is never left on nothing: a field or button that
                // closes or hides with the focus hands it back to the window,
                // so Esc, "/" and Tab keep working. Not while the window is in
                // the background, where the field must keep its focus.
                function keepFocus() {
                    if (!Window.active)
                        return;
                    // On nothing, on something hidden, or fallen back to the
                    // window's own root (a hidden field loses it by itself).
                    let lost = !focused || !focused.visible;
                    for (let a = frame.parent; a && !lost; a = a.parent)
                        lost = a === focused;
                    if (!lost)
                        return;
                    // A form that closed: back to what opened it.
                    if (cameFrom && cameFrom !== focused && cameFrom.visible && cameFrom.enabled)
                        cameFrom.forceActiveFocus(Qt.TabFocusReason);
                    else
                        forceActiveFocus();
                }
                Connections {
                    target: frame.focused
                    function onVisibleChanged() {
                        Qt.callLater(frame.keepFocus);
                    }
                }

                // Under everything: a click on nothing leaves a text field.
                MouseArea {
                    anchors.fill: parent
                    onPressed: frame.forceActiveFocus()
                }

                // What has the keyboard is kept on screen (Tab).
                readonly property Item focused: Window.activeFocusItem
                // The last two places the keyboard was on the page.
                property Item stop: null
                property Item cameFrom: null
                onFocusedChanged: {
                    if (focused && focused !== stop && focused !== frame && focused.visible && focused.activeFocusOnTab) {
                        cameFrom = stop;
                        stop = focused;
                    }
                    Qt.callLater(keepFocus);
                    Qt.callLater(revealFocused);
                }
                function revealFocused() {
                    let item = focused;
                    while (item && item !== page.item)
                        item = item.parent;
                    if (!item || focused === page.item)
                        return;
                    const y = focused.mapToItem(scroller.contentItem, 0, 0).y;
                    const margin = Appearance.spacing.xl * 2;
                    if (y - margin < scroller.contentY)
                        scroller.contentY = Math.max(0, y - margin);
                    else if (y + focused.height + margin > scroller.contentY + scroller.height)
                        scroller.contentY = Math.min(scroller.contentHeight - scroller.height, y + focused.height + margin - scroller.height);
                }

                // Tab from something that is no Tab stop (nothing yet, a field
                // left with Esc): on from there if it is on the page, else the
                // page's first control.
                function tabOn(forward) {
                    let from = focused;
                    while (from && from !== page.item)
                        from = from.parent;
                    const start = from ? focused : page.item;
                    let next = start?.nextItemInFocusChain(forward);
                    // Past what is inside the start: leaving a field with Esc
                    // keeps the keyboard on its frame, and Tab must not go
                    // straight back into it.
                    for (let n = 0; from && n < 4 && next; n++) {
                        let inside = next;
                        while (inside && inside !== start)
                            inside = inside.parent;
                        if (!inside)
                            break;
                        next = next.nextItemInFocusChain(forward);
                    }
                    if (next)
                        next.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason);
                }
                Keys.onTabPressed: event => (focused?.activeFocusOnTab ?? false) ? event.accepted = false : tabOn(true)
                Keys.onBacktabPressed: event => (focused?.activeFocusOnTab ?? false) ? event.accepted = false : tabOn(false)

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
                    targetOf: root.targetOf
                    current: ShellState.settingsSection
                    enabled: !BluetoothAgent.showInSettings
                    onOpened: (id, label) => {
                        ShellState.navigateSettings(id);
                        // A search keeps the keyboard, for the next result.
                        if (sidebar.query === "" && !sidebar.listFocused)
                            frame.forceActiveFocus();
                        locator.seek(label);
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
                    enabled: !BluetoothAgent.showInSettings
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
                            locator.clear();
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
                                shortcuts: shortcutsPage,
                                apps: appsPage,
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
                        id: shortcutsPage
                        ShortcutsPage {
                            width: page.width
                        }
                    }
                    Component {
                        id: appsPage
                        ApplicationsPage {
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

                // Takes a search result to its place: finds the card or row
                // with that label, scrolls to it and flashes it. Pages fill
                // in over time (scans, lists), so it keeps looking and
                // correcting for a moment.
                QtObject {
                    id: locator

                    property string label: ""
                    property int tries: 0
                    property Item target: null

                    function clear() {
                        label = "";
                        target = null;
                        again.stop();
                    }
                    function seek(text) {
                        clear();
                        flash.stop();
                        highlight.opacity = 0;
                        if (!text)
                            return;
                        label = text;
                        tries = 0;
                        again.restart();
                    }

                    // The first visible item that `test` accepts, depth first.
                    function _walk(item, test) {
                        if (!item || !item.visible || item.opacity === 0 || item.height <= 0)
                            return null;
                        if (test(item))
                            return item;
                        for (const child of item.children) {
                            const found = _walk(child, test);
                            if (found)
                                return found;
                        }
                        return null;
                    }
                    // Card title first, then row label, then any text that
                    // says it, then a label that starts with it.
                    function find(labels) {
                        for (const label of labels.split("|")) {
                            const found = _findOne(label);
                            if (found)
                                return found;
                        }
                        return null;
                    }
                    function _findOne(text) {
                        const want = text.toLowerCase();
                        const is = v => typeof v === "string" && v.toLowerCase() === want;
                        const starts = v => typeof v === "string" && v.toLowerCase().startsWith(want);
                        const passes = [i => is(i.title), i => is(i.label), i => is(i.text), i => starts(i.title) || starts(i.label)];
                        for (const test of passes) {
                            const found = _walk(page.item, test);
                            if (found)
                                return found;
                        }
                        return null;
                    }

                    function show(item) {
                        const y = item.mapToItem(scroller.contentItem, 0, 0).y;
                        scroller.contentY = Math.max(0, Math.min(y - Appearance.spacing.xl * 2, scroller.contentHeight - scroller.height));
                    }
                }

                Timer {
                    id: again
                    interval: 130
                    repeat: true
                    onTriggered: {
                        locator.tries++;
                        const item = locator.find(locator.label);
                        if (item) {
                            if (item !== locator.target) {
                                locator.target = item;
                                flash.restart();
                            }
                            locator.show(item);
                        }
                        // Found and settled, or never there.
                        if (locator.tries >= (item ? 7 : 20))
                            stop();
                    }
                }

                Rectangle {
                    id: highlight

                    // A text inside a row or card flashes the row or card.
                    readonly property Item around: {
                        let item = locator.target;
                        while (item && item.width < 200 && item.parent)
                            item = item.parent;
                        return item;
                    }
                    parent: scroller.contentItem
                    z: 10
                    opacity: 0
                    visible: opacity > 0 && around !== null
                    radius: Appearance.settings.cardRadius
                    color: Colors.alpha(Colors.primary, 0.14)
                    border.width: 2
                    border.color: Colors.primary

                    // Its place, read again while the page settles.
                    function place() {
                        if (!around)
                            return;
                        const at = around.mapToItem(scroller.contentItem, 0, 0);
                        x = at.x;
                        y = at.y;
                        width = around.width;
                        height = Math.min(around.height, scroller.height - Appearance.spacing.xl * 2);
                    }

                    SequentialAnimation {
                        id: flash
                        ScriptAction {
                            script: highlight.place()
                        }
                        NumberAnimation {
                            target: highlight
                            property: "opacity"
                            to: 1
                            duration: 180
                        }
                        PauseAnimation {
                            duration: 650
                        }
                        ScriptAction {
                            script: highlight.place()
                        }
                        PauseAnimation {
                            duration: 650
                        }
                        NumberAnimation {
                            target: highlight
                            property: "opacity"
                            to: 0
                            duration: 400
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
                    // Gone, not only see-through: Tab must not reach it.
                    visible: opacity > 0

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
