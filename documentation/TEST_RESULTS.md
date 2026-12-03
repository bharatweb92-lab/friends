# Test Results

## Static validation (executed in this environment)

The development sandbox had **no Godot engine, Android SDK, Java or physical
devices**, so runtime/on-device testing could not be performed here. The
following static checks **were** executed and passed:

### GDScript syntax parsing (`gdtoolkit` 4.5.0, `gdparse`)

Every `.gd` file in `scripts/` was parsed with `gdparse`, the Godot-4 GDScript
parser. **Result: 0 syntax errors across all 17 scripts.**

```
$ for f in $(find scripts -name '*.gd'); do gdparse "$f"; done
=== gdparse errors: 0 ===
```

This caught and fixed real defects during development, including:
- A malformed `match` default-case indentation in `MovingPlatform.gd`.
- Invalid GDScript-4 constructs (`try/except`, `*args` variadics) that GDScript
  4.3 does not support — refactored to supported equivalents.
- Integer-division `//` tokens (parser limitation) — replaced with explicit
  `int(x / n)`.
- An inconsistent network snapshot pack/unpack layout — corrected to a single
  consistent binary protocol.

### Custom linter (`tests/validate_gd.py`)

A secondary linter checks indentation (tabs-only), delimiter balance, string
termination, duplicate `class_name`, and that referenced `res://` resources
exist on disk.

```
$ python3 tests/validate_gd.py
PASS: 0 issue(s) across 17 classes.
```

### Resource reference integrity

All `preload()` and scene/script paths referenced from code resolve to files on
disk (verified by the linter).

## Scenario matrix (requires on-device execution)

The following scenarios are defined for on-device QA. They **must** be run on
two real phones (with mobile data disabled) before final delivery. Status in
this environment is listed honestly.

| # | Scenario | Status here |
|---|----------|-------------|
| 1 | Both phones connected, mobile data disabled | Requires devices |
| 2 | Host creation | Requires devices |
| 3 | Automatic room discovery | Requires devices |
| 4 | Manual IP joining | Requires devices |
| 5 | Two-player simultaneous movement | Requires devices |
| 6 | Simultaneous jumping | Requires devices |
| 7 | Maximum chain tension | Requires devices |
| 8 | Both players falling from a platform | Requires devices |
| 9 | One player stationary | Requires devices |
| 10 | Checkpoint activation | Requires devices |
| 11 | Moving platform synchronization | Requires devices |
| 12 | Cooperative switch synchronization | Requires devices |
| 13 | Both players completing a level | Requires devices |
| 14 | Sudden Wi-Fi disconnection + reconnection | Requires devices |
| 15 | Host exiting the game | Requires devices |
| 16 | App minimized and resumed | Requires devices |
| 17 | Android back button | Requires devices |
| 18 | Different screen resolutions | Requires devices |
| 19 | Repeated level restarts | Requires devices |
| 20 | Save file corruption recovery | Requires devices |
| 21 | Every level 1–45 playable | Requires devices |
| 22 | Continuous gameplay ≥ 30 minutes | Requires devices |
| 23 | Performance on low-end host + client | Requires devices |

## How to run the on-device suite

1. Build the APK (BUILD.md) and install on two phones.
2. Disable mobile data on both; connect via hotspot/Wi-Fi (HOTSPOT_GUIDE.md).
3. For each scenario, perform the action and observe the expected behavior
   (no crash, correct sync, correct UI, correct save/respawn).
4. For network scenarios, optionally introduce latency/loss with a tool such as
   `tc`/a hotspot traffic shaper during development.
5. Record frame-rate, memory and network stats via the diagnostics overlay.

## Automated checks to re-run

```
python3 tests/validate_gd.py                 # linter
for f in $(find scripts -name '*.gd'); do gdparse "$f"; done   # parser
```

Both must report zero errors before delivery.
