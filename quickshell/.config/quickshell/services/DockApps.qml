pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import "DockLogic.js" as Logic

// What the dock shows and what its icons do: pinned apps and open windows,
// grouped by app. Windows of every workspace count.
//
// IPC: `qs ipc call dock list | activate <key> | menu <key> | pin <id> |
// unpin <id> | reveal | conceal | toggle | get <key> | set <key> <value> | save | revert`.
Singleton {
    id: root

    readonly property var windows: ToplevelManager.toplevels.values

    function _resolve(appId) {
        return appId ? (DesktopEntries.heuristicLookup(appId)?.id ?? "") : "";
    }
    function _exists(id) {
        return DesktopEntries.byId(id) !== null;
    }
    function _windowList() {
        return windows.map(w => ({
                    ref: w,
                    appId: w.appId ?? ""
                }));
    }

    // Running apps keep the place they appeared in, even when their first
    // window closes.
    property var _order: []
    readonly property string _present: JSON.stringify(Logic.windowKeys(_windowList(), _resolve))
    on_PresentChanged: Qt.callLater(_reorder)
    function _reorder() {
        _order = Logic.mergeOrder(_order, JSON.parse(_present));
    }

    // [{ key, id, pinned, windows }], see DockLogic.buildItems.
    readonly property var items: {
        // Re-run when desktop entries are (re)loaded.
        Apps.entries;
        return Logic.buildItems(Settings.dock.pinned, _windowList(), _resolve, _exists, _order);
    }
    readonly property var keys: items.map(i => i.key)

    // Show state asked over IPC for the dynamic dock: "" | "shown" | "hidden".
    property string forced: ""

    // `qs ipc call dock menu <key>`: the panels open that icon's menu.
    signal menuAsked(string key)

    function item(key) {
        return items.find(i => i.key === key) ?? null;
    }
    function entry(item) {
        return item && item.id ? DesktopEntries.byId(item.id) : null;
    }
    function _appId(item) {
        return item?.windows[0]?.appId ?? "";
    }
    function icon(item) {
        return entry(item)?.icon || _appId(item);
    }
    function name(item) {
        return entry(item)?.name || _appId(item) || I18n.tr("Window");
    }
    function focused(item) {
        return item ? item.windows.includes(ToplevelManager.activeToplevel) : false;
    }

    // Last focused window of each app.
    property var _last: ({})
    Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() {
            const w = ToplevelManager.activeToplevel;
            if (w)
                root._last[Logic.windowKey(w.appId ?? "", root._resolve)] = w;
        }
    }

    // Toplevel.activate() is only a request, which Hyprland does not follow
    // to another workspace: focus the window by its address.
    function _focus(w) {
        const h = Hyprland.toplevels.values.find(t => t.wayland === w);
        if (h)
            Hyprland.dispatch('hl.dsp.focus({ window = "address:0x' + h.address + '" })');
        else
            w.activate();
    }

    function activate(item) {
        if (!item)
            return;
        const next = Logic.nextWindow(item.windows, ToplevelManager.activeToplevel, _last[item.key] ?? null);
        if (next)
            _focus(next);
        else
            launchNew(item);
    }
    function launchNew(item) {
        const e = entry(item);
        if (e)
            Apps.launch(e);
    }
    function closeAll(item) {
        for (const w of (item?.windows ?? []).slice())
            w.close();
    }

    // Pins are saved at once. `index` counts the pins on screen.
    function pin(id, index) {
        if (!_exists(id))
            return false;
        Settings.dock.pinned = Logic.pinVisible(Logic.cleanPinned(Settings.dock.pinned), id, index ?? Number.MAX_SAFE_INTEGER, _exists);
        return true;
    }
    function unpin(id) {
        Settings.dock.pinned = Logic.unpin(Logic.cleanPinned(Settings.dock.pinned), id);
    }

    IpcHandler {
        target: "dock"
        function list(): string {
            return root.items.map(i => i.key + ":" + i.windows.length + (i.pinned ? ":pinned" : "")).join(" ");
        }
        function activate(key: string): string {
            const item = root.item(key);
            if (!item)
                return "no item " + key;
            root.activate(item);
            return "ok";
        }
        function menu(key: string): string {
            if (!root.item(key))
                return "no item " + key;
            root.menuAsked(key);
            return "ok";
        }
        function pin(id: string): string {
            return root.pin(id) ? "ok" : "no desktop entry " + id;
        }
        function unpin(id: string): void {
            root.unpin(id);
        }
        function reveal(): void {
            root.forced = "shown";
        }
        function conceal(): void {
            root.forced = "hidden";
        }
        function toggle(): void {
            root.forced = root.forced === "shown" ? "hidden" : "shown";
        }
        function get(key: string): string {
            return DockSettings.keys.includes(key) ? String(DockSettings[key]) : "unknown key " + key + " (" + DockSettings.keys.join(", ") + ")";
        }
        function set(key: string, value: string): string {
            if (!DockSettings.keys.includes(key))
                return "unknown key " + key + " (" + DockSettings.keys.join(", ") + ")";
            DockSettings.set(key, Logic.parse(key, value, Settings.dock.defaults));
            return String(DockSettings[key]);
        }
        function save(): void {
            DockSettings.save();
        }
        function revert(): void {
            DockSettings.revert();
        }
    }
}
