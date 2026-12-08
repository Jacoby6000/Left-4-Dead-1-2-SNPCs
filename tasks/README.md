# Active compatibility work

**Goal:** update the original Hirasmous Special Infected source for current GMod/VJ Base, preserving attribution and proving real abilities/lifecycle/multiplayer behavior before integration or release.

## Ordered queue

1. **In progress — dependency/runtime baseline.** Pin the exact VJ Base artifact, create isolated opt-in test setup, collect real server/client errors for the upstream revision and representative actors. Do not trust static registration alone.
2. **Queued — focused VJ/engine API repairs.** Fix observed load/construction failures first, without global API overrides or unrelated formatting.
3. **Queued — per-actor abilities and exact release lifecycle.** Hunter, Smoker, Charger, Jockey; then Boomer/Spitter/Tank/Witch behavior. Victim inventory and render/movement state must survive cancellation, rescue, death/removal and disconnect.
4. **Queued — simultaneous-instance and two-real-client acceptance.** Effects/HUD, callbacks, navigation and cleanup; report actual scope.
5. **Queued — Onslaught/NAV-only map integration.** Keep the separate common pilot's phase, spawn/budget, ownership and reward authority intact; do not advertise specials before this gate passes.

Evidence and limitations live in [COMPATIBILITY.md](../COMPATIBILITY.md). Keep the fork's compatibility branch pushed incrementally; this does not authorize repackaging unrelated source/assets or publishing a Workshop release.
