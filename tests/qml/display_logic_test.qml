import QtQuick
import "../../quickshell/.config/quickshell/services/DisplayLogic.js" as D

// Run: QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 qml6 tests/qml/display_logic_test.qml
Item {
    property int failures: 0

    function check(name, got, want) {
        const g = JSON.stringify(got), w = JSON.stringify(want);
        if (g === w) {
            console.log("PASS " + name);
        } else {
            failures++;
            console.log("FAIL " + name + ": got " + g + " want " + w);
        }
    }

    // An output as `hyprctl monitors all -j` reports it (only the fields
    // the rules read).
    function out(id, name, description, extra) {
        return Object.assign({
            id: id,
            name: name,
            description: description,
            width: 1920,
            height: 1080,
            refreshRate: 60,
            x: 0,
            y: 0,
            scale: 1,
            transform: 0,
            disabled: false,
            mirrorOf: "none",
            vrr: false,
            colorManagementPreset: "srgb",
            availableModes: ["1920x1080@60.00Hz", "1280x720@60.00Hz"]
        }, extra ?? {});
    }

    Component.onCompleted: {
        const laptop = out(0, "eDP-1", "Lenovo 0x9050", {
            width: 1366,
            height: 768,
            refreshRate: 60.059,
            availableModes: ["1366x768@60.06Hz", "1280x720@60.06Hz"]
        });
        const projector = out(1, "HDMI-A-1", "", {
            x: 1366
        });

        check("identity falls back to the port", D.identities([laptop, projector]), {
            "eDP-1": "Lenovo 0x9050",
            "HDMI-A-1": "HDMI-A-1"
        });
        check("identical outputs get their port", D.identities([out(0, "DP-1", "Acme TV"), out(1, "HDMI-A-1", "Acme TV")]), {
            "DP-1": "Acme TV@DP-1",
            "HDMI-A-1": "Acme TV@HDMI-A-1"
        });
        check("set key ignores order", [D.setKey([laptop, projector]), D.setKey([projector, laptop])], ["HDMI-A-1|Lenovo 0x9050", "HDMI-A-1|Lenovo 0x9050"]);
        check("Hyprland fallback output is not a screen", D.realOutputs([laptop, out(9, "FALLBACK", "")]).map(o => o.name), ["eDP-1"]);
        check("internal ports", ["eDP-1", "LVDS-1", "DSI-1", "HDMI-A-1", "DP-2"].map(D.isInternal), [true, true, true, false, false]);
        check("mode question: a single monitor has nothing to choose", D.asksForMode([{ name: "Virtual-1" }]), false);
        check("mode question: a laptop alone", D.asksForMode([{ name: "eDP-1" }]), false);
        check("mode question: laptop and external", D.asksForMode([{ name: "eDP-1" }, { name: "HDMI-A-1" }]), true);
        check("mode question: two external monitors", D.asksForMode([{ name: "DP-1" }, { name: "HDMI-A-1" }]), true);

        check("valid scales of the laptop", D.validScales(1366, 768), [1, 2]);
        const fhd = D.validScales(1920, 1080);
        check("valid scales of 1080p", [fhd.includes(1), fhd.includes(1.25), fhd.includes(1.5), fhd.includes(2), fhd.includes(1.75)], [true, true, true, true, false]);
        check("modes grouped by size", D.parseModes(["1366x768@60.06Hz", "1280x720@60.06Hz", "1280x720@50.00Hz"]), [
            {
                w: 1366,
                h: 768,
                rates: ["60.06"]
            },
            {
                w: 1280,
                h: 720,
                rates: ["60.06", "50.00"]
            }
        ]);
        check("logical size rotated and scaled", D.logicalSize({
            width: 1920,
            height: 1080,
            scale: 1.5,
            transform: 1
        }), {
            w: 720,
            h: 1280
        });

        const a = {
            x: 0,
            y: 0,
            w: 1366,
            h: 768
        };
        const b = (x, y) => ({
                    x: x,
                    y: y,
                    w: 1280,
                    h: 720
                });
        check("snap right, centre alignment is near", D.snap([a, b(1300, 30)], 1), [
            {
                x: 0,
                y: 0
            },
            {
                x: 1366,
                y: 24
            }
        ]);
        check("snap right keeps a free height", D.snap([a, b(1300, 500)], 1)[1], {
            x: 1366,
            y: 500
        });
        check("snap right keeps some shared edge", D.snap([a, b(1800, 820)], 1)[1], {
            x: 1366,
            y: 704
        });
        check("snap below, right aligned", D.snap([a, b(100, 800)], 1)[1], {
            x: 86,
            y: 768
        });
        check("snap left, then shifted to 0", D.snap([a, b(-900, 10)], 1), [
            {
                x: 1280,
                y: 0
            },
            {
                x: 0,
                y: 0
            }
        ]);

        const current = D.profileFromOutputs([laptop, projector], "");
        check("profile from outputs", current, {
            primary: "Lenovo 0x9050",
            outputs: {
                "Lenovo 0x9050": {
                    enabled: true,
                    mode: "1366x768@60.06",
                    x: 0,
                    y: 0,
                    scale: 1,
                    transform: 0,
                    mirror: "",
                    vrr: false,
                    hdr: false
                },
                "HDMI-A-1": {
                    enabled: true,
                    mode: "1920x1080@60.00",
                    x: 1366,
                    y: 0,
                    scale: 1,
                    transform: 0,
                    mirror: "",
                    vrr: false,
                    hdr: false
                }
            }
        });
        check("mirror read back as identity", D.profileFromOutputs([laptop, out(1, "HDMI-A-1", "", {
                mirrorOf: "0"
            })], "").outputs["HDMI-A-1"].mirror, "Lenovo 0x9050");

        const mirror = D.choice("mirror", [laptop, projector]);
        check("mirror choice", [mirror.outputs["HDMI-A-1"].mirror, mirror.outputs["Lenovo 0x9050"].enabled, mirror.primary], ["Lenovo 0x9050", true, "Lenovo 0x9050"]);
        const extend = D.choice("extend", [laptop, projector]);
        check("extend choice", [extend.outputs["HDMI-A-1"].x, extend.outputs["HDMI-A-1"].mirror, extend.outputs["HDMI-A-1"].mode], [1366, "", "preferred"]);
        const external = D.choice("external", [laptop, projector]);
        check("external only", [external.outputs["Lenovo 0x9050"].enabled, external.outputs["HDMI-A-1"].x, external.primary], [false, 0, "HDMI-A-1"]);
        const internal = D.choice("internal", [laptop, projector]);
        check("laptop only", [internal.outputs["HDMI-A-1"].enabled, internal.outputs["Lenovo 0x9050"].enabled], [false, true]);
        check("no laptop panel: mirror and laptop only impossible", [D.choice("mirror", [projector]), D.choice("internal", [projector])], [null, null]);

        const changed = (field, value) => {
            const p = JSON.parse(JSON.stringify(current));
            p.outputs["HDMI-A-1"][field] = value;
            return D.needsConfirm(current, p);
        };
        check("confirm for risky changes", ["scale", "mode", "enabled", "mirror", "hdr", "transform"].map(f => changed(f, ({
                        scale: 1.5,
                        mode: "1280x720@60.00",
                        enabled: false,
                        mirror: "Lenovo 0x9050",
                        hdr: true,
                        transform: 1
                    })[f])), [true, true, true, true, true, true]);
        check("no confirm for position and VRR", [changed("x", 0), changed("y", 40), changed("vrr", true)], [false, false, false]);
        const primaryOnly = JSON.parse(JSON.stringify(current));
        primaryOnly.primary = "HDMI-A-1";
        check("no confirm for primary", D.needsConfirm(current, primaryOnly), false);

        const broken = JSON.parse(JSON.stringify(current));
        broken.outputs["Lenovo 0x9050"].enabled = false;
        broken.outputs["HDMI-A-1"].enabled = false;
        check("never everything off", D.guard(broken, [laptop, projector]).outputs["Lenovo 0x9050"].enabled, true);
        const selfMirror = JSON.parse(JSON.stringify(current));
        selfMirror.outputs["HDMI-A-1"].mirror = "HDMI-A-1";
        check("no mirror of itself", D.guard(selfMirror, [laptop, projector]).outputs["HDMI-A-1"].mirror, "");
        const loop = JSON.parse(JSON.stringify(current));
        loop.outputs["HDMI-A-1"].mirror = "Lenovo 0x9050";
        loop.outputs["Lenovo 0x9050"].mirror = "HDMI-A-1";
        const unlooped = D.guard(loop, [laptop, projector]);
        check("mirror loop broken once", [unlooped.outputs["HDMI-A-1"].mirror, unlooped.outputs["Lenovo 0x9050"].mirror], ["", "HDMI-A-1"]);
        const gone = JSON.parse(JSON.stringify(current));
        gone.outputs["HDMI-A-1"].mirror = "Missing TV";
        check("no mirror of a missing output", D.guard(gone, [laptop, projector]).outputs["HDMI-A-1"].mirror, "");
        const offSource = JSON.parse(JSON.stringify(current));
        offSource.outputs["HDMI-A-1"].mirror = "Lenovo 0x9050";
        offSource.outputs["Lenovo 0x9050"].enabled = false;
        check("no mirror of a disabled output", D.guard(offSource, [laptop, projector]).outputs["HDMI-A-1"].mirror, "");
        const badMode = JSON.parse(JSON.stringify(current));
        badMode.outputs["HDMI-A-1"].mode = "9999x9999@60.00";
        badMode.outputs["Lenovo 0x9050"].scale = 1.75;
        const fixed = D.guard(badMode, [laptop, projector]);
        check("unknown mode and invalid scale", [fixed.outputs["HDMI-A-1"].mode, fixed.outputs["Lenovo 0x9050"].scale], ["preferred", 1]);
        check("guard keeps a valid profile", D.guard(current, [laptop, projector]), current);

        const detect = "Invalid display\n   I2C bus:          /dev/i2c-2\n   DRM connector:    card1-eDP-1\n   drm_connector_id: 401\n   Monitor:          LEN::\n\nDisplay 1\n   I2C bus:          /dev/i2c-5\n   DRM connector:    card1-HDMI-A-1\n   drm_connector_id: 402\n   Monitor:          SAM:TV:\n";
        check("ddc detection keeps usable displays", D.parseDdcDetect(detect), {
            "HDMI-A-1": 5
        });
        check("ddc level", [D.parseVcp("VCP 10 C 40 80"), D.parseVcp("garbage")], [50, -1]);
        check("current tile", [D.currentChoice(mirror, [laptop, projector]), D.currentChoice(extend, [laptop, projector]), D.currentChoice(external, [laptop, projector]), D.currentChoice(internal, [laptop, projector]), D.currentChoice(D.profileFromOutputs([projector], ""), [projector])], ["mirror", "extend", "external", "internal", "external"]);
        // Final review fixes.
        check("saved primary that is off is not used", D.profileFromOutputs([Object.assign({}, laptop, {
                disabled: true
            }), projector], "Lenovo 0x9050").primary, "HDMI-A-1");
        check("nothing usable on screen needs a rescue", [D.needsRescue(current), D.needsRescue(D.profileFromOutputs([Object.assign({}, laptop, {
                    disabled: true
                })], ""))], [false, true]);
        const before0 = {
            tag: "good"
        }, risky1 = {
            tag: "risky1"
        }, risky2 = {
            tag: "risky2"
        }, calm = {
            tag: "calm"
        };
        check("first risky change starts a confirm", D.nextPending(null, before0, risky1, true), {
            pending: {
                before: before0,
                after: risky1
            },
            save: false
        });
        check("second risky change keeps the last good state", D.nextPending({
            before: before0,
            after: risky1
        }, risky1, risky2, true), {
            pending: {
                before: before0,
                after: risky2
            },
            save: false
        });
        check("calm change during a confirm stays unconfirmed", D.nextPending({
            before: before0,
            after: risky1
        }, risky1, calm, false), {
            pending: {
                before: before0,
                after: calm
            },
            save: false
        });
        check("calm change with no confirm saves", D.nextPending(null, before0, calm, false), {
            pending: null,
            save: true
        });
        check("lid state", [D.parseLidState("state:      closed\n"), D.parseLidState("state:      open\n"), D.parseLidState("")], [true, false, false]);
        const seenOld = {
            tag: "screen read too early"
        }, sentLast = {
            tag: "last sent"
        };
        check("good state is the last layout sent for this set", [D.beforeOf(sentLast, "k", "k", seenOld), D.beforeOf(sentLast, "old", "k", seenOld), D.beforeOf(null, "", "k", seenOld)], [sentLast, seenOld, seenOld]);
        check("primary defaults", [D.defaultPrimary(current, [laptop, projector]), D.defaultPrimary(external, [laptop, projector]), D.defaultPrimary({
                primary: "HDMI-A-1",
                outputs: current.outputs
            }, [laptop, projector])], ["Lenovo 0x9050", "HDMI-A-1", "HDMI-A-1"]);

        check("screen with no mode", [D.modeless([{ width: 0, height: 0, disabled: false }]), D.modeless([{ width: 0, height: 0, disabled: true }]), D.modeless([{ width: 1920, height: 1080 }]), D.modeless([])], [true, false, false, false]);

        console.log(failures === 0 ? "ALL PASS" : failures + " FAILED");
        Qt.exit(failures === 0 ? 0 : 1);
    }
}
