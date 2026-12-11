#!/usr/bin/env python3
"""Set the cursor of XWayland's root window.

    x-root-cursor.py <theme> <size>

XWayland shows the root cursor for one frame when the pointer enters an X11
window. `hyprctl setcursor` does not update it, so after a change of theme or
size the old cursor would flash there until the next login.
"""
import ctypes
import os
import sys

if len(sys.argv) != 3 or not sys.argv[2].isdigit():
    sys.exit("usage: x-root-cursor.py <theme> <size>")
if not os.environ.get("DISPLAY"):
    sys.exit(0)

x11 = ctypes.CDLL("libX11.so.6")
xcursor = ctypes.CDLL("libXcursor.so.1")
# Pointers and XIDs are wider than ctypes' default int.
display_t, xid_t = ctypes.c_void_p, ctypes.c_ulong
for function, result, arguments in (
    (x11.XOpenDisplay, display_t, [ctypes.c_char_p]),
    (x11.XDefaultRootWindow, xid_t, [display_t]),
    (x11.XDefineCursor, ctypes.c_int, [display_t, xid_t, xid_t]),
    (x11.XCloseDisplay, ctypes.c_int, [display_t]),
    (xcursor.XcursorSetTheme, ctypes.c_int, [display_t, ctypes.c_char_p]),
    (xcursor.XcursorSetDefaultSize, ctypes.c_int, [display_t, ctypes.c_int]),
    (xcursor.XcursorLibraryLoadCursor, xid_t, [display_t, ctypes.c_char_p]),
):
    function.restype, function.argtypes = result, arguments

display = x11.XOpenDisplay(None)
if not display:
    sys.exit(0)
xcursor.XcursorSetTheme(display, sys.argv[1].encode())
xcursor.XcursorSetDefaultSize(display, int(sys.argv[2]))
cursor = xcursor.XcursorLibraryLoadCursor(display, b"left_ptr")
if cursor:
    x11.XDefineCursor(display, x11.XDefaultRootWindow(display), cursor)
x11.XCloseDisplay(display)
