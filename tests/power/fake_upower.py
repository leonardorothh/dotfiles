#!/usr/bin/env python3
"""Minimal UPower on the bus named by DBUS_SYSTEM_BUS_ADDRESS, for
tests/power_unplugged_test.sh. Starts on mains; OnBattery turns
true 3 s after the name is owned and false again 2 s later."""

from gi.repository import Gio, GLib

DEVICE = "/org/freedesktop/UPower/devices/DisplayDevice"
XML = """
<node>
  <interface name="org.freedesktop.UPower">
    <method name="EnumerateDevices"><arg type="ao" direction="out"/></method>
    <method name="GetDisplayDevice"><arg type="o" direction="out"/></method>
    <property name="OnBattery" type="b" access="read"/>
  </interface>
  <interface name="org.freedesktop.UPower.Device">
    <property name="Type" type="u" access="read"/>
    <property name="State" type="u" access="read"/>
    <property name="Percentage" type="d" access="read"/>
    <property name="IsPresent" type="b" access="read"/>
    <property name="PowerSupply" type="b" access="read"/>
  </interface>
</node>
"""
node = Gio.DBusNodeInfo.new_for_xml(XML)
state = {"on_battery": False}


def get(_conn, _sender, _path, _iface, name):
    return {
        "OnBattery": GLib.Variant("b", state["on_battery"]),
        "Type": GLib.Variant("u", 2),
        "State": GLib.Variant("u", 2 if state["on_battery"] else 1),
        "Percentage": GLib.Variant("d", 50.0),
        "IsPresent": GLib.Variant("b", True),
        "PowerSupply": GLib.Variant("b", True),
    }[name]


def call(_conn, _sender, _path, _iface, method, _args, invocation):
    if method == "GetDisplayDevice":
        invocation.return_value(GLib.Variant("(o)", (DEVICE,)))
    else:
        invocation.return_value(GLib.Variant("(ao)", ([],)))


def flip(bus, value):
    state["on_battery"] = value
    changed = {"OnBattery": GLib.Variant("b", value)}
    bus.emit_signal(None, "/org/freedesktop/UPower", "org.freedesktop.DBus.Properties",
                    "PropertiesChanged",
                    GLib.Variant("(sa{sv}as)", ("org.freedesktop.UPower", changed, [])))
    print("fake: OnBattery", value, flush=True)
    return False


def register(bus):
    bus.register_object("/org/freedesktop/UPower", node.interfaces[0], call, get, None)
    bus.register_object(DEVICE, node.interfaces[1], None, get, None)


def start(_bus, _name):
    print("fake: ready", flush=True)
    GLib.timeout_add(3000, flip, bus, True)
    GLib.timeout_add(5000, flip, bus, False)


bus = Gio.bus_get_sync(Gio.BusType.SYSTEM)
register(bus)
Gio.bus_own_name_on_connection(bus, "org.freedesktop.UPower", Gio.BusNameOwnerFlags.NONE, start, None)
GLib.MainLoop().run()
