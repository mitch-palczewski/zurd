# Snappier flight plan

Status: approved and built 2026-11-23. Branch: `tinker/pursuit-zurds` (the experimental EK test build, not merged into `main`).

## Goal

After the cloud blast playtest, the stick steering felt slow and sludgy. Make the ship respond faster
and fly faster.

## Changes (`scenes/characters/player/player_ship.tscn`, the flight controller's values)

| Setting | Before | Now |
|---|---|---|
| Top speed | 55 m/s | 70 m/s |
| Acceleration | 23 m/s² (2.4 s to top speed) | 58 m/s² (1.2 s to the new top speed) |
| Turn rate | 45°/s | 75°/s |
| Stick ramp | 0.3 s | 0.12 s |
| Stopping from top speed | 1.5 s | 0.9 s |
| Reverse speed, rise and sink | 40 m/s | unchanged |

The flight tests read these values from the ship, so they need no changes.

## Declined (2026-11-23)

Also proposed after the playtest, and declined: holding a new cloud in place longer, lowering the
cloud zone so clouds stay in view, and a gentler Zurd push. For the record, a new cloud leaves the view
because of its own rise (`CloudSky`: 0.8 s hold, then 40 s up to 1,000 to 1,550 m), not because Zurds
touch it.
