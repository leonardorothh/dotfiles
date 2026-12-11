#!/usr/bin/env python3
"""A stand-in for greetd, for the preview and the tests.

Speaks the greetd IPC protocol (4-byte length, then JSON) on the socket given
as the first argument. The password is the second argument (default "atol").
Every request is printed as one JSON line, secrets included: never use a real
password here.
"""
import json
import os
import socket
import struct
import sys


def read(conn, size):
    data = b""
    while len(data) < size:
        part = conn.recv(size - len(data))
        if not part:
            raise EOFError
        data += part
    return data


def send(conn, message):
    body = json.dumps(message).encode()
    conn.sendall(struct.pack("=I", len(body)) + body)


def serve(path, password, otp):
    if os.path.exists(path):
        os.remove(path)
    server = socket.socket(socket.AF_UNIX)
    server.bind(path)
    server.listen()
    while True:
        conn, _ = server.accept()
        step = 0
        try:
            while True:
                size = struct.unpack("=I", read(conn, 4))[0]
                request = json.loads(read(conn, size))
                print(json.dumps(request), flush=True)
                kind = request["type"]
                if kind == "create_session":
                    step = 0
                    send(conn, {"type": "auth_message", "auth_message_type": "secret",
                                "auth_message": "Password: "})
                elif kind == "post_auth_message_response":
                    expected = password if step == 0 else otp
                    if request.get("response") != expected:
                        send(conn, {"type": "error", "error_type": "auth_error",
                                    "description": "AUTH_ERR"})
                    elif otp and step == 0:
                        step = 1
                        send(conn, {"type": "auth_message", "auth_message_type": "visible",
                                    "auth_message": "Code: "})
                    else:
                        send(conn, {"type": "success"})
                else:
                    send(conn, {"type": "success"})
        except (EOFError, ConnectionResetError):
            conn.close()


if __name__ == "__main__":
    serve(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "atol",
          sys.argv[3] if len(sys.argv) > 3 else "")
