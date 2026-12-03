# Hotspot & Offline Connection Guide

Chain Brothers 3D runs **fully offline**. This guide covers connecting two
phones without any internet access.

## What you need

- Two Android phones, each with the **same APK** installed.
- A way to share a local network between them:
  - **Mobile hotspot** (recommended): one phone enables its hotspot; the other
    joins it. Mobile data is **not** required to be on — the hotspot only
    provides a local network.
  - **Shared Wi-Fi router**: both phones join the same Wi-Fi network (the
    router does **not** need internet).

## Connection workflow

1. **Create the local network**
   - On Player 1's phone, enable **Mobile Hotspot** (Settings → Network →
     Hotspot), **or** connect both phones to the same Wi-Fi router.
   - On Player 2's phone, join the hotspot / Wi-Fi network.

2. **Open the game on both phones.**

3. **Player 1 hosts**
   - Main menu → **Play Offline Multiplayer** → **Host Game** → **Create Room**.
   - The host screen shows the detected local IP addresses (with a copy option).
   - The host begins broadcasting a room beacon on the discovery port.

4. **Player 2 joins**
   - Main menu → **Play Offline Multiplayer** → **Join Game**.
   - The **Discovered Rooms** list shows the host's room after a short scan.
   - Select the room and join.
   - **If no room appears** (some hotspots block broadcast discovery), choose
     **Manual IP** and enter Player 1's displayed local IP (e.g. `192.168.43.1`
     for many hotspots) and tap **Join by IP**.

5. **Lobby**
   - Both players enter the **Multiplayer Lobby**.
   - Check the connection status, latency and local IP.
   - Each player toggles **Ready**.
   - Only the **host** can start. The host taps **Select Level** (optional) then
     **Start Game**. The game will not start until both players are connected.

## Ports

| Port | Protocol | Purpose |
|------|----------|---------|
| 7777 | UDP | Game traffic (ENet authoritative host) |
| 7778 | UDP | LAN discovery beacon + ping |

Both are configurable as constants at the top of
`scripts/autoload/NetworkManager.gd` (`DEFAULT_PORT`, `DISCOVERY_PORT`) if a
network blocks these ports.

## Why the INTERNET permission?

Godot's networking stack (ENet/UDP sockets) requires the `INTERNET` permission
to open sockets **even for purely local communication**. No data ever leaves the
local network; the permission is a platform requirement, not an online
feature. Additional local-network permissions (`ACCESS_WIFI_STATE`,
`CHANGE_WIFI_MULTICAST_STATE`, etc.) are declared so multicast discovery works.

## If the connection drops

- The game **freezes** the shared world, stops the timer, and shows a
  **Reconnecting** overlay. It preserves the last shared checkpoint and attempts
  automatic reconnection for ~60 seconds.
- Once reconnected, both brothers and their shared state are restored and a
  synchronized countdown resumes. If reconnection fails, both can restart from
  the last shared checkpoint.
- The game **never** silently continues as single-player.

## Tips

- Keep both phones on the same hotspot/Wi-Fi; do not switch networks mid-game.
- Hotspots that block multicast/broadcast are the most common cause of "no
  discovered rooms" — use the manual IP fallback.
- For best results, keep the host phone stationary and reasonably central.
