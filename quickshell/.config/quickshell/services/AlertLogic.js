.pragma library

// Pure decisions behind services/Alerts.qml (tests/qml/alert_logic_test.qml).

const LEVELS = ["none", "low", "critical"];

// Battery level alerts: each level fires once per discharge. `percent` is
// 0..100, thresholds are inclusive and 0 disables a level. 0 percent means
// the battery is not ready yet.
function batteryStep(fired, percent, onBattery, low, critical) {
    if (percent <= 0)
        return { fired: fired, alert: "" };
    if (!onBattery)
        return { fired: "none", alert: "" };
    let level = 0;
    if (critical > 0 && percent <= critical)
        level = 2;
    else if (low > 0 && percent <= low)
        level = 1;
    return { fired: LEVELS[level], alert: level > LEVELS.indexOf(fired) ? LEVELS[level] : "" };
}

// Idle seconds after which each countdown starts (0 = no countdown). With
// equal timeouts only the lock countdown shows.
function warnTimeouts(lockMinutes, screenMinutes, leadSeconds) {
    const at = minutes => leadSeconds > 0 && minutes * 60 > leadSeconds ? minutes * 60 - leadSeconds : 0;
    return { lock: at(lockMinutes), screen: screenMinutes === lockMinutes ? 0 : at(screenMinutes) };
}

// Compare the power source with the last announced one.
function plugEvent(announcedOnBattery, onBattery) {
    if (announcedOnBattery === onBattery)
        return "";
    return onBattery ? "unplug" : "plug";
}
