// Cloudflare Workers + Durable Object 4-Letter Room Relay for OVERCLOCK
// Deploy free in 1 command: cd relay && npx wrangler deploy

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const match = url.pathname.match(/^\/room\/([A-Za-z0-9]{4})$/);
    if (!match) {
      return new Response("OVERCLOCK Relay OK. Connect via WebSocket to /room/<4-LETTER-CODE>.", { status: 200 });
    }
    const roomCode = match[1].toUpperCase();
    const id = env.ROOMS.idFromName(roomCode);
    const stub = env.ROOMS.get(id);
    return stub.fetch(request);
  },
};

export class RoomDurableObject {
  constructor(state) {
    this.state = state;
    this.peers = []; // [{ ws, seat }]
  }

  async fetch(request) {
    if (request.headers.get("Upgrade") !== "websocket") {
      return new Response("Expected WebSocket", { status: 426 });
    }
    const url = new URL(request.url);
    const roomCode = url.pathname.split("/").pop().toUpperCase();

    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair);
    server.accept();

    if (this.peers.length >= 2) {
      server.send(JSON.stringify({ type: "error", code: "room_full", message: "Room is full." }));
      server.close(1008, "Room full");
      return new Response(null, { status: 101, webSocket: client });
    }

    const usedSeats = new Set(this.peers.map((p) => p.seat));
    const seat = usedSeats.has(0) ? 1 : 0;
    const entry = { ws: server, seat };
    this.peers.push(entry);

    server.send(JSON.stringify({ type: "joined", room: roomCode, seat, peers: this.peers.length }));
    for (const other of this.peers) {
      if (other !== entry) {
        other.ws.send(JSON.stringify({ type: "peer_joined", room: roomCode, peers: this.peers.length }));
      }
    }

    server.addEventListener("message", (evt) => {
      try {
        const parsed = JSON.parse(String(evt.data));
        if (parsed && parsed.type === "join") return;
      } catch (_) {}
      for (const other of this.peers) {
        if (other !== entry) {
          try {
            other.ws.send(evt.data);
          } catch (_) {}
        }
      }
    });

    const cleanup = () => {
      this.peers = this.peers.filter((p) => p !== entry);
      for (const other of this.peers) {
        try {
          other.ws.send(JSON.stringify({ type: "peer_left", room: roomCode }));
        } catch (_) {}
      }
    };
    server.addEventListener("close", cleanup);
    server.addEventListener("error", cleanup);

    return new Response(null, { status: 101, webSocket: client });
  }
}
