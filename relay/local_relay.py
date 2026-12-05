#!/usr/bin/env python3
"""Zero-dependency Python 3 asyncio RFC-6455 WebSocket 4-letter room relay for OVERCLOCK.

Run locally:
    python3 relay/local_relay.py --port 8787
Clients connect to:
    ws://127.0.0.1:8787/room/ABCD
"""
import argparse
import asyncio
import base64
import hashlib
import json
import re
import struct

WS_GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
ROOMS: dict[str, list["WSClient"]] = {}


class WSClient:
    def __init__(self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter, room: str):
        self.reader = reader
        self.writer = writer
        self.room = room
        self.seat = -1
        self.closed = False

    async def send_text(self, text: str) -> None:
        if self.closed:
            return
        payload = text.encode("utf-8")
        length = len(payload)
        header = bytearray([0x81])  # FIN + text frame
        if length < 126:
            header.append(length)
        elif length < 65536:
            header.append(126)
            header.extend(struct.pack("!H", length))
        else:
            header.append(127)
            header.extend(struct.pack("!Q", length))
        try:
            self.writer.write(header + payload)
            await self.writer.drain()
        except Exception:
            self.closed = True

    async def send_json(self, obj: dict) -> None:
        await self.send_text(json.dumps(obj, separators=(",", ":")))

    async def recv_text(self) -> str | None:
        while True:
            try:
                head = await self.reader.readexactly(2)
            except Exception:
                return None
            opcode = head[0] & 0x0F
            masked = (head[1] & 0x80) != 0
            length = head[1] & 0x7F
            if length == 126:
                length = struct.unpack("!H", await self.reader.readexactly(2))[0]
            elif length == 127:
                length = struct.unpack("!Q", await self.reader.readexactly(8))[0]
            mask_key = await self.reader.readexactly(4) if masked else b""
            data = bytearray(await self.reader.readexactly(length))
            if masked:
                for i in range(length):
                    data[i] ^= mask_key[i % 4]
            if opcode == 0x8:  # close
                return None
            if opcode == 0x9:  # ping -> pong
                self.writer.write(bytes([0x8A, len(data)]) + bytes(data))
                await self.writer.drain()
                continue
            if opcode == 0x1:  # text
                return data.decode("utf-8", errors="replace")


async def handle_client(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    try:
        req = await asyncio.wait_for(reader.readuntil(b"\r\n\r\n"), timeout=5.0)
    except Exception:
        writer.close()
        return

    lines = req.decode("utf-8", errors="replace").split("\r\n")
    if not lines:
        writer.close()
        return
    parts = lines[0].split(" ")
    path = parts[1] if len(parts) >= 2 else "/"
    headers = {}
    for line in lines[1:]:
        if ":" in line:
            k, v = line.split(":", 1)
            headers[k.strip().lower()] = v.strip()

    ws_key = headers.get("sec-websocket-key", "")
    m = re.match(r"^/room/([A-Za-z0-9]{4})$", path)
    if not ws_key or not m:
        writer.write(b"HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\n\r\n")
        await writer.drain()
        writer.close()
        return

    room_code = m.group(1).upper()
    accept = base64.b64encode(hashlib.sha1((ws_key + WS_GUID).encode()).digest()).decode()
    resp = (
        "HTTP/1.1 101 Switching Protocols\r\n"
        "Upgrade: websocket\r\n"
        "Connection: Upgrade\r\n"
        f"Sec-WebSocket-Accept: {accept}\r\n\r\n"
    )
    writer.write(resp.encode())
    await writer.drain()

    client = WSClient(reader, writer, room_code)
    peers = ROOMS.setdefault(room_code, [])
    if len(peers) >= 2:
        await client.send_json({"type": "error", "code": "room_full", "message": "Room is full."})
        await asyncio.sleep(0.08)
        writer.write(b"\x88\x00")
        await writer.drain()
        writer.close()
        return

    used_seats = {p.seat for p in peers}
    client.seat = 0 if 0 not in used_seats else 1
    peers.append(client)
    print(f"[Relay] Room {room_code}: Seat {client.seat} joined ({len(peers)}/2)")

    await client.send_json({"type": "joined", "room": room_code, "seat": client.seat, "peers": len(peers)})
    for other in peers:
        if other is not client:
            await other.send_json({"type": "peer_joined", "room": room_code, "peers": len(peers)})

    try:
        while True:
            msg = await client.recv_text()
            if msg is None:
                break
            try:
                if json.loads(msg).get("type") == "join":
                    continue
            except Exception:
                pass
            for other in list(ROOMS.get(room_code, [])):
                if other is not client:
                    await other.send_text(msg)
    finally:
        client.closed = True
        if room_code in ROOMS and client in ROOMS[room_code]:
            ROOMS[room_code].remove(client)
            print(f"[Relay] Room {room_code}: Seat {client.seat} left ({len(ROOMS[room_code])}/2)")
            for other in list(ROOMS[room_code]):
                await other.send_json({"type": "peer_left", "room": room_code})
            if not ROOMS[room_code]:
                del ROOMS[room_code]
        try:
            writer.close()
        except Exception:
            pass


async def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="0.0.0.0")
    parser.add_argument("--port", type=int, default=8787)
    args = parser.parse_args()
    server = await asyncio.start_server(handle_client, args.host, args.port)
    print(f"[OVERCLOCK Relay] Listening on ws://{args.host}:{args.port}/room/<4-LETTER-CODE>")
    async with server:
        await server.serve_forever()


if __name__ == "__main__":
    asyncio.run(main())
