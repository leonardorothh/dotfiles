.pragma library

// Whether the password field takes a key event. A key held while the screens
// wake delivers its release late and repeats into the field; only clearing
// may be held.
function acceptsKey(isAutoRepeat, key) {
    return !isAutoRepeat || key === 0x01000003 /* Backspace */ || key === 0x01000007 /* Delete */;
}

// What the lock island shows: "rest", "password", "osd" or "alert".
// `latest` is the last thing that happened: a key press ("password"), a
// volume / brightness change ("osd") or a new alert ("alert"). A countdown or
// critical alert (`preempts`) beats the OSD, but not a key press made after it.
function view(s) {
    if (s.unlocking)
        return "rest";
    if (s.revealed && s.latest === "password")
        return "password";
    const osd = s.latest === "osd" && s.osdActive;
    if (s.alert && (s.preempts || !osd))
        return "alert";
    if (osd)
        return "osd";
    return s.revealed ? "password" : "rest";
}
