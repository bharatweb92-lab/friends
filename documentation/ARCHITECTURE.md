# Architecture

## Overview

Chain Brothers 3D uses an **authoritative host** model. One phone runs the
simulation server (and Player 1); the second phone is a thin client (Player 2)
that sends input and renders the host's authoritative state. There is no
dedicated server and no internet.

The codebase is split into focused modules rather than a single monolithic
script. Autoload singletons provide shared services; gameplay logic lives in
reusable obstacle classes and a per-level `GameplayController`.

## Autoload singletons

| Singleton | Responsibility |
|-----------|----------------|
| `GameManager` | Top-level state machine (menu → lobby → playing → complete), session state, pause/resume, completion rewards, player registry. |
| `NetworkManager` | ENet host/join, LAN discovery beacon, packet protocol, heartbeats, reconnection, latency/stats. |
| `LevelManager` | 45-level campaign data, deterministic blueprint generation, progression (unlocks/stars/best times/coins/achievements). |
| `SaveManager` | Versioned, atomic JSON persistence in `user://`. |
| `SettingsManager` | All tunables (graphics preset, resolution, audio, controls, chain/gravity constants). |
| `AudioManager` | Procedural SFX + per-world ambient, pooled, volume-controlled. |
| `PerformanceManager` | Frame/memory/draw-call stats, debug overlay, adaptive quality. |
| `InputManager` | Touch control layer (joystick, buttons, camera swipe), multitouch. |
| `UIManager` | Builds and manages all screens. |

## Character controller

`PlayerController` (`CharacterBody3D`) implements movement, jumping, sprint,
air control, acceleration/deceleration, slope handling, ground/falling
detection, checkpoint respawn, and platform riding. **Jump buffering** and
**coyote time** make mobile platforming forgiving. All movement constants are
read from `SettingsManager` (not hard-coded).

The character is a procedurally-built low-poly humanoid (torso, head, arms,
legs) with **procedural animation** driven by a state machine: idle, walk,
run, jump, fall, land, pull, victory. Appearance colors are applied from the
selected character (`characters.json`).

**Platform riding:** each moving/rotating/conveyor platform implements
`get_surface_velocity(world_pos)`. The controller reads its
`get_floor_body()` each tick and, if that body exposes surface velocity, adds
it to its position — so riders are carried smoothly without dynamic-physics
chaos. This uniform interface covers horizontal/vertical movers, elevators,
rotating/orbit platforms and conveyors.

## Chain physics (`ChainConstraint`)

The chain is a **single authoritative distance constraint**, not a stack of
rigid-body links. Per physics tick the host:

1. Computes the vector and distance between the two brothers.
2. Derives **tension** (0 while slack, →1 at full stretch) for the indicator.
3. Applies a **bounded number of iterations** (default 4) of positional
   correction: when the distance exceeds `max_length`, both brothers are pulled
   toward each other, each capped by a per-frame correction budget
   (`max_correction_speed`) to prevent **oscillation** and **tunneling** through
   platforms.
4. Runs a **cooperative recovery** step: a falling brother is pulled gently
   toward the standing one (capped), giving the teammate a recovery tool.
5. Guards against NaN/Inf numeric states.

The chain's visual is a lightweight pooled mesh along the curve between the
brothers (no per-link collision). A tension indicator shows green/yellow/red,
with optional vibration at max stretch. The host is authoritative; the client
never independently solves the chain.

## Networking

**Transport:** `ENetMultiplayerPeer` (UDP). The host creates a server on the
game port (default 7777); the client creates a client to the host's IP.

**Discovery:** a `PacketPeerUDP` socket on the discovery port (7778) broadcasts
a beacon (`CB3D-BEACON|name|host|version|port`). Joiners scan and populate a
room list; the host also answers `CB3D-PING` with a `CB3D-PONG`. Manual-IP join
is the fallback for hotspots that drop broadcasts.

**Packet protocol:**

- **Snapshots** (frequent, 18 Hz): compact `PackedByteArray` sent via
  `put_packet(..., UNRELIABLE)`. Layout:
  `[player_idx(1), seq(2), pos(3f), rot_y(f), vel(3f), tension(f), anim(1), falling(1)]`.
  Tolerates loss; the client interpolates/reconciles.
- **Critical events** (checkpoints, coins, gates, finish, player input):
  reliable `rpc_id`/`rpc` calls. Input is sent reliably and rate-limited so a
  lost packet can never drop a jump.
- **Heartbeats** every 1 s; a 60 s timeout triggers the reconnect flow.

**Synchronization scope:** character position/rotation/velocity, jump & anim
state, chain tension/length, platform state, switch activation, shared
checkpoints, coins, timer, completion, pause, respawn. Visual effects are not
transmitted per-frame.

**Client prediction + reconciliation:** the local brother runs physics locally
for responsiveness; host snapshots are applied smoothly (`apply_reconciliation`)
to correct drift. The remote brother is display-only (snapped from snapshots).

**Reconnection:** on loss, the shared world freezes, the timer stops, a
reconnecting overlay shows, and automatic reconnection is attempted for ~60 s.
The last shared checkpoint is preserved in local storage so the session can be
recreated. The game never converts to single-player.

## Level system

`LevelManager` owns the campaign. `generate_blueprint(level_id, mode)` is a
**deterministic** generator (xorshift32 seeded by level id) that places
platforms, cooperative obstacles, checkpoints, coins and a finish along a
forward path with widening gaps. Each world introduces new obstacle vocabulary
(`WORLD_MODULES`), so levels differ in mechanics, not just recoloring.

`LevelBuilder` assembles the scene from a blueprint: it builds platforms with
primitive collision, instantiates the reusable obstacle modules, configures the
world environment/lighting, and spawns the `GameplayController`. **Only the
active level is built and loaded** — nothing is loaded ahead of time, and
unused levels are freed on exit.

`Endless Challenge` uses the same generator with varying parameters/seeds, so
every generated sequence is solvable by two players.

## Game modes

Adventure (primary), Time Attack (best times), Hardcore (fewer checkpoints,
tighter chain), Endless (generated sequences), Practice (tutorial). Adventure
is fully implemented first.

## Save system

`SaveManager` writes a versioned JSON payload atomically (temp file + rename) to
`user://save/chain_brothers_save.json`. Sections: profile, progression
(unlocks/stars/best times/coins/achievements), settings, last_checkpoint.
Saves are validated on load and recovered gracefully from corruption.

## Diagnostics

`PerformanceManager` maintains an optional overlay (FPS, frame time, memory,
draw calls, physics time, network latency, packet counts). It is **disabled**
during normal play and toggled for testing. Adaptive performance lowers the
graphics preset on sustained frame drops — purely visual, never touching
physics/sync.
