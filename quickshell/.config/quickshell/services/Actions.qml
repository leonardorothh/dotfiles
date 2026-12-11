pragma Singleton

import QtQuick
import Quickshell

// What the launcher can do besides opening apps. A `command` runs shortly after
// the launcher closes (so that a capture does not show it); `call` runs at once
// in the shell.
Singleton {
    id: root

    readonly property string _scripts: Quickshell.shellDir + "/scripts/"
    function _ipc(...args) {
        return ["qs", "ipc", "call"].concat(args);
    }
    function _script(name, ...args) {
        return ["bash", _scripts + name].concat(args);
    }
    function _row(id, name, keywords, icon, command, extra) {
        return Object.assign({
            id: id,
            name: name,
            keywords: keywords,
            icon: icon,
            command: command
        }, extra ?? {});
    }

    readonly property var all: [
        _row("shot", I18n.tr("Screenshot"), "print capture captura tela", "\u{f0100}", _ipc("capture", "open", "shot", "region")),
        _row("record", I18n.tr("Record the screen"), "gravar video record", "\u{f0567}", _ipc("capture", "record")),
        _row("ocr", I18n.tr("Copy text from the screen"), "ocr texto extrair", "\u{f0219}", _script("capture-extract.sh", "text")),
        _row("qr", I18n.tr("Read a QR code on the screen"), "qrcode codigo", "\u{f0432}", _script("capture-extract.sh", "qr")),
        _row("color", I18n.tr("Pick a color"), "color picker cor conta-gotas", "\u{f020a}", ["hyprpicker", "-a"]),
        _row("nightlight", I18n.tr("Toggle night light"), "luz noturna night", "\u{f0594}", _ipc("nightlight", "toggle")),
        _row("dnd", I18n.tr("Toggle do not disturb"), "nao perturbe dnd silencio", "\u{f009b}", _ipc("notifs", "dnd")),
        _row("caffeine", I18n.tr("Toggle caffeine"), "cafeina acordado sleep", "\u{f0176}", _ipc("caffeine", "toggle")),
        _row("gamemode", I18n.tr("Toggle game mode"), "jogo game fps", "\u{f0297}", _ipc("gamemode", "toggle")),
        _row("mode", I18n.tr("Switch dark and light"), "tema claro escuro theme dark light", "\u{f03d8}", _ipc("theme", "toggleMode")),
        _row("wallpaper", I18n.tr("Wallpaper switcher"), "papel de parede fundo", "\u{f02e9}", _ipc("switcher", "open", "wallpaper")),
        _row("theme", I18n.tr("Theme switcher"), "tema cores", "\u{f03d8}", _ipc("switcher", "open", "theme")),
        _row("wifi", I18n.tr("Turn Wi-Fi on or off"), "wifi rede internet", "\u{f05a9}", [], {
            call: () => Network.toggleWifi()
        }),
        _row("bluetooth", I18n.tr("Turn Bluetooth on or off"), "bluetooth fone", "\u{f00af}", [], {
            call: () => BluetoothStatus.toggle()
        }),
        _row("displays", I18n.tr("Display mode"), "projetor monitor espelhar estender mirror", "\u{f0379}", _ipc("displays", "popup")),
        _row("pop", I18n.tr("Pop window out (floating, pinned)"), "janela flutuar fixar pin float", "\u{f05b2}", ["hyprctl", "eval", "atol_pop_window()"]),
        _row("convert-picture", I18n.tr("Convert the latest screenshot to JPG"), "converter imagem transcode compartilhar", "\u{f04e6}", _script("transcode.sh", "--latest", "picture", "jpg", "medium")),
        _row("convert-gif", I18n.tr("Convert the latest recording to GIF"), "converter video transcode", "\u{f04e6}", _script("transcode.sh", "--latest", "video", "gif", "720p")),
        _row("convert-mp4", I18n.tr("Shrink the latest recording (MP4 720p)"), "converter video comprimir transcode", "\u{f04e6}", _script("transcode.sh", "--latest", "video", "mp4", "720p")),
        _row("reminders", I18n.tr("Show reminders"), "lembretes alarmes", "\u{f0020}", _script("reminder.sh", "show")),
        _row("reminders-clear", I18n.tr("Clear reminders"), "lembretes apagar", "\u{f0156}", _script("reminder.sh", "clear")),
        _row("speed", I18n.tr("Network speed test"), "velocidade internet speedtest", "\u{f04c5}", _ipc("settings", "open", "network")),
        _row("disk", I18n.tr("Disk speed test"), "velocidade disco ssd", "\u{f02ca}", _ipc("settings", "open", "system")),
        _row("keys", I18n.tr("Keyboard shortcuts"), "atalhos teclas keybinds cheatsheet", "\u{f030c}", _ipc("keys", "toggle")),
        _row("settings", I18n.tr("Settings"), "configuracoes ajustes preferencias", "\u{f0493}", _ipc("settings", "toggle")),
        _row("webapp", I18n.tr("Add a web app"), "webapp site aplicativo web", "\u{f059f}", _ipc("settings", "open", "apps")),
        _row("screensaver", I18n.tr("Start the screensaver"), "protetor de tela", "\u{f0379}", _ipc("screensaver", "start")),
        _row("lock", I18n.tr("Lock screen"), "bloquear tela lock", "\u{f033e}", [], {
            call: () => Session.lock()
        }),
        _row("suspend", I18n.tr("Suspend"), "suspender dormir sleep", "\u{f0904}", [], {
            call: () => Session.suspend()
        }),
        _row("logout", I18n.tr("Log out"), "sair encerrar sessao logout", "\u{f0343}", [], {
            call: () => Session.logout(),
            confirm: true
        }),
        _row("reboot", I18n.tr("Restart the computer"), "reiniciar reboot", "\u{f0709}", [], {
            call: () => Session.reboot(),
            confirm: true
        }),
        _row("poweroff", I18n.tr("Shut down"), "desligar poweroff shutdown", "\u{f0425}", [], {
            call: () => Session.poweroff(),
            confirm: true
        })
    ]

    // Ready-made reminders, offered when the tab opens to set one.
    readonly property var reminderRows: [5, 15, 30, 60].map(m => _reminder(m, ""))

    function _reminder(minutes, message) {
        const args = ["reminder.sh", String(minutes)].concat(message ? [message] : []);
        return _row("reminder-" + minutes, I18n.tr("Remind me in %1 minutes").arg(minutes), "", "\u{f0020}", _script(...args), {
            subtitle: message
        });
    }

    // "15 tea is ready", "15m", "15 min tea" -> a reminder row, else null.
    function reminderFrom(text) {
        const m = text.trim().match(/^(\d{1,5})\s*(?:minutes|minutos|min|m)?(?:\s+(.*))?$/i);
        if (!m)
            return null;
        const minutes = parseInt(m[1]);
        return minutes >= 1 && minutes <= 10080 ? _reminder(minutes, (m[2] ?? "").trim()) : null;
    }

    function _plain(t) {
        return t.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
    }
    // Actions whose name or keywords hold every word of the query.
    function query(text) {
        const words = _plain(text.trim()).split(/\s+/).filter(w => w);
        if (words.length === 0)
            return all;
        return all.filter(a => {
            const hay = _plain(a.name + " " + a.keywords);
            return words.every(w => hay.includes(w));
        });
    }

    function run(action) {
        if (action.call) {
            action.call();
            return;
        }
        Quickshell.execDetached(["sh", "-c", "sleep 0.35; exec \"$@\"", "sh"].concat(action.command));
    }
}
