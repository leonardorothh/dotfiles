#!/usr/bin/env python3
"""BlueZ pairing agent for the rice shell (services/BluetoothAgent.qml).

Implements org.bluez.Agent1 on the system bus and registers itself as the
default agent with capability KeyboardDisplay. Every agent call that needs
the user becomes one JSON line on stdout:

    {"id": 1, "type": "confirm", "device": "/org/bluez/hci0/dev_..", "passkey": 123456}

types: confirm, pin, passkey, displayPasskey, displayPin, authorize,
authorizeService, cancel, release. The D-Bus reply is held until the shell
answers on stdin with one JSON line:

    {"id": 1, "accept": true, "value": "0000"}

displayPasskey / displayPin / cancel / release expect no answer. Only calls
from the current owner of org.bluez are honoured (RICE_BT_AGENT_TEST=1
accepts any caller, and RICE_BT_AGENT_BUS=session uses the session bus:
both only for tests, since the system bus policy blocks test callers).
Diagnostics go to stderr. Exits when stdin
closes.
"""

import json
import os
import sys

from gi.repository import Gio, GLib

AGENT_PATH = "/rice/bt_agent"
CAPABILITY = "KeyboardDisplay"
TEST_MODE = os.environ.get("RICE_BT_AGENT_TEST") == "1"
BUS_TYPE = Gio.BusType.SESSION if os.environ.get("RICE_BT_AGENT_BUS") == "session" else Gio.BusType.SYSTEM

INTROSPECTION = """
<node>
  <interface name="org.bluez.Agent1">
    <method name="Release"/>
    <method name="RequestPinCode">
      <arg type="o" name="device" direction="in"/>
      <arg type="s" name="pincode" direction="out"/>
    </method>
    <method name="DisplayPinCode">
      <arg type="o" name="device" direction="in"/>
      <arg type="s" name="pincode" direction="in"/>
    </method>
    <method name="RequestPasskey">
      <arg type="o" name="device" direction="in"/>
      <arg type="u" name="passkey" direction="out"/>
    </method>
    <method name="DisplayPasskey">
      <arg type="o" name="device" direction="in"/>
      <arg type="u" name="passkey" direction="in"/>
      <arg type="q" name="entered" direction="in"/>
    </method>
    <method name="RequestConfirmation">
      <arg type="o" name="device" direction="in"/>
      <arg type="u" name="passkey" direction="in"/>
    </method>
    <method name="RequestAuthorization">
      <arg type="o" name="device" direction="in"/>
    </method>
    <method name="AuthorizeService">
      <arg type="o" name="device" direction="in"/>
      <arg type="s" name="uuid" direction="in"/>
    </method>
    <method name="Cancel"/>
  </interface>
</node>
"""


def log(msg):
    print("rice-bt-agent: " + msg, file=sys.stderr, flush=True)


def emit(obj):
    sys.stdout.write(json.dumps(obj) + "\n")
    sys.stdout.flush()


class Agent:
    def __init__(self, loop):
        self.loop = loop
        self.bus = Gio.bus_get_sync(BUS_TYPE, None)
        self.bluez_owner = None
        self.registered = False
        self.next_id = 1
        # id -> (invocation, method name)
        self.pending = {}
        self.stdin_buf = b""

        node = Gio.DBusNodeInfo.new_for_xml(INTROSPECTION)
        self.bus.register_object(AGENT_PATH, node.interfaces[0], self.on_call, None, None)
        log("unique=" + self.bus.get_unique_name())

        Gio.bus_watch_name_on_connection(
            self.bus, "org.bluez", Gio.BusNameWatcherFlags.NONE,
            self.on_bluez_appeared, self.on_bluez_vanished)
        GLib.io_add_watch(sys.stdin.fileno(), GLib.PRIORITY_DEFAULT,
                          GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR, self.on_stdin)

    # --- registration -------------------------------------------------

    def call_manager(self, method, params):
        return self.bus.call_sync(
            "org.bluez", "/org/bluez", "org.bluez.AgentManager1", method,
            params, None, Gio.DBusCallFlags.NONE, -1, None)

    def on_bluez_appeared(self, _conn, _name, owner):
        self.bluez_owner = owner
        try:
            self.call_manager("RegisterAgent", GLib.Variant("(os)", (AGENT_PATH, CAPABILITY)))
            self.registered = True
            self.call_manager("RequestDefaultAgent", GLib.Variant("(o)", (AGENT_PATH,)))
            log("registered as default agent")
        except GLib.Error as e:
            log("registration failed: " + e.message)

    def on_bluez_vanished(self, _conn, _name):
        if self.bluez_owner is not None:
            log("org.bluez vanished, waiting for it to return")
        self.bluez_owner = None
        self.registered = False
        # Tell the shell, so an open prompt does not wait for its timeout.
        if self.pending:
            self.drop_pending()
            emit({"type": "cancel"})

    def unregister(self):
        if self.registered:
            try:
                self.call_manager("UnregisterAgent", GLib.Variant("(o)", (AGENT_PATH,)))
            except GLib.Error as e:
                log("unregister failed: " + e.message)
            self.registered = False

    # --- agent calls --------------------------------------------------

    def drop_pending(self):
        for invocation, _method in self.pending.values():
            invocation.return_dbus_error("org.bluez.Error.Canceled", "Canceled")
        self.pending.clear()

    def on_call(self, _conn, sender, _path, _iface, method, params, invocation):
        if not TEST_MODE and sender != self.bluez_owner:
            invocation.return_dbus_error("org.bluez.Error.Rejected", "Caller is not BlueZ")
            return
        args = params.unpack()

        if method == "Release":
            self.registered = False
            self.drop_pending()
            emit({"type": "release"})
            invocation.return_value(None)
            return
        if method == "Cancel":
            # BlueZ already gave up on the open request: drop its reply.
            self.pending.clear()
            emit({"type": "cancel"})
            invocation.return_value(None)
            return
        if method == "DisplayPasskey":
            emit({"id": self.take_id(), "type": "displayPasskey", "device": args[0],
                  "passkey": args[1], "entered": args[2]})
            invocation.return_value(None)
            return
        if method == "DisplayPinCode":
            emit({"id": self.take_id(), "type": "displayPin", "device": args[0], "pin": args[1]})
            invocation.return_value(None)
            return

        request = {"device": args[0]}
        if method == "RequestConfirmation":
            request.update(type="confirm", passkey=args[1])
        elif method == "RequestPinCode":
            request.update(type="pin")
        elif method == "RequestPasskey":
            request.update(type="passkey")
        elif method == "RequestAuthorization":
            request.update(type="authorize")
        elif method == "AuthorizeService":
            request.update(type="authorizeService", uuid=args[1])
        else:
            invocation.return_dbus_error("org.bluez.Error.Rejected", "Unknown method")
            return
        rid = self.take_id()
        request["id"] = rid
        self.pending[rid] = (invocation, method)
        emit(request)

    def take_id(self):
        rid = self.next_id
        self.next_id += 1
        return rid

    # --- answers from the shell ----------------------------------------

    def answer(self, msg):
        entry = self.pending.pop(msg.get("id"), None)
        if entry is None:
            return
        invocation, method = entry
        if not msg.get("accept"):
            invocation.return_dbus_error("org.bluez.Error.Rejected", "Rejected by user")
            return
        value = str(msg.get("value", ""))
        try:
            if method == "RequestPinCode":
                if not 1 <= len(value) <= 16:
                    raise ValueError("PIN must have 1 to 16 characters")
                invocation.return_value(GLib.Variant("(s)", (value,)))
            elif method == "RequestPasskey":
                passkey = int(value)
                if not 0 <= passkey <= 999999:
                    raise ValueError("passkey out of range")
                invocation.return_value(GLib.Variant("(u)", (passkey,)))
            else:
                invocation.return_value(None)
        except ValueError as e:
            log("bad answer for %s: %s" % (method, e))
            invocation.return_dbus_error("org.bluez.Error.Rejected", str(e))

    def on_stdin(self, fd, condition):
        data = os.read(fd, 4096) if condition & GLib.IO_IN else b""
        if not data:
            self.quit()
            return False
        self.stdin_buf += data
        while b"\n" in self.stdin_buf:
            line, self.stdin_buf = self.stdin_buf.split(b"\n", 1)
            if not line.strip():
                continue
            try:
                self.answer(json.loads(line))
            except (ValueError, AttributeError) as e:
                log("bad input line: %s" % e)
        return True

    def quit(self):
        self.drop_pending()
        self.unregister()
        self.loop.quit()


def main():
    loop = GLib.MainLoop()
    Agent(loop)
    try:
        loop.run()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
