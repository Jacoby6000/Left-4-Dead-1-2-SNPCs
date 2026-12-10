# Active compatibility work

**Goal:** update the original Hirasmous Special Infected source for current GMod/VJ Base, preserving attribution and proving real abilities/lifecycle/multiplayer behavior before integration or release.

## Ordered queue

1. **Accepted initial construction baseline.** Exact VJ Base 3.2.0 package/tree pinned and isolated runner added. The first run's 22 assertions passed but log gate rejected a missing L4D1 Hunter client file. That entrypoint is repaired; expanded real server/client rerun passes **26/26**, and two static entrypoint regressions pass. This is not ability/AI acceptance.
2. **In progress — focused VJ/engine/ability repairs.** The **46/46** stock-map fixture covers Spitter ranged impact, player acid damage, death acid, and cleanup, plus Hunter pin, dismount, removal and per-actor callbacks. Do not rename working legacy APIs merely because VJ retains them as compatibility hooks.
3. **In progress — per-actor abilities and exact release lifecycle.** Smoker **15/15** covers physical grab, early/sustained release and actor removal. Charger **4/4** covers charge contact and actor-removal release. Jockey **5/5** covers the ride and actor-removal release, including its navigator. The **9/9** effects probe covers Boomer vomit/death residue, Tank rock impact and Witch aggression reset. Rescue, death/disconnect, autonomous attacks, direct controller input, and client presentation remain open.
4. **Queued — simultaneous-instance and two-real-client acceptance.** Effects/HUD, callbacks, navigation and cleanup; report actual scope.
5. **Blocked on native traversal — Onslaught/NAV-only map integration.** Park's live test reaches a visible goal but fails two brush-occluded goals with the unassisted VJ schedule. The staged-waypoint experiment hits the second goal; assess a runtime NAV adapter, verify autonomous pursuit and preserve the common pilot's phase, budget, ownership and reward authority before activation.

Evidence and limitations live in [COMPATIBILITY.md](../COMPATIBILITY.md). Keep the fork's compatibility branch pushed incrementally; this does not authorize repackaging unrelated source/assets or publishing a Workshop release.
