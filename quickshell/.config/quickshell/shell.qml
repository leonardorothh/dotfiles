//@ pragma UseQApplication
import QtQuick
import Quickshell
import qs.services
import qs.config
import qs.modules.bar
import qs.modules.capture
import qs.modules.dock
import qs.modules.keys
import qs.modules.lock
import qs.modules.screensaver
import qs.modules.settings

// Entry point: instantiates modules only. Modules are added here as they
// are built (bar, osd, notifications, launcher, ...).
ShellRoot {
    Bar {}
    Dock {}
    CaptureWindows {}
    LockScreen {}
    ScreensaverWindows {}
    SettingsWindow {}
    KeysWindow {}

    Component.onCompleted: {
        // Touch Colors so the singleton starts loading at startup.
        console.info("atol: shell loaded, ui font", Appearance.font.text, "- colors from", Colors.generatedPath);
        // Start the idle timers (lock, screen off, suspend).
        Idle.idle;
        // Register the polkit agent and the askpass IPC.
        Auth.active;
        // Take over the lid switch and the power button.
        PowerButtons.button;
        // Start the Bluetooth pairing agent.
        BluetoothAgent.running;
        // Register the proxy IPC (Settings > Network > Proxy).
        Proxy.busy;
        // Register the firewall IPC (Settings > Network > Firewall).
        Firewall.busy;
        // Register the SSH server IPC (Settings > Network).
        Ssh.busy;
        // Input settings and shortcuts IPC; leaves a stale capture submap.
        Input.capturing;
        // System info IPC (idle until a page or `system monitor true` asks).
        SystemInfo.active;
        // Dock items and the dock IPC.
        DockApps.items;
        // Charger, battery and idle warnings.
        Alerts.kind;
        // Crashed programs and out of memory kills.
        CrashWatch.enabled;
        // Screens: profiles on hotplug, projection popup, clamshell, IPC.
        Displays.outputs;
        // Update checks IPC (idle until the System page or `updates check`).
        Updates.checking;
        // Disk speed test IPC (idle until a page or IPC starts it).
        DiskSpeed.running;
        // Screenshot and recording IPC.
        Capture.active;
        // Night light IPC (SUPER+SHIFT+N) and the hyprsunset check.
        NightLight.available;
        // Copy the look to the login screen (nothing without it).
        GreeterSync.key;
    }
}
