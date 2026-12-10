# Current-engine compatibility restoration

## Source and scope

- Upstream: [Hirasmous/Left-4-Dead-1-2-SNPCs](https://github.com/Hirasmous/Left-4-Dead-1-2-SNPCs).
- Fork: [Jacoby6000/Left-4-Dead-1-2-SNPCs](https://github.com/Jacoby6000/Left-4-Dead-1-2-SNPCs).
- Imported upstream baseline: `461d5ff0923d7afaa347b1ed3d0cf26152a109a6` (2024-12-28).
- Work branch: `compat/current-gmod-vjbase`.
- Goal: restore this **original source**, not build on the third-party compatibility reupload, against current Garry's Mod/VJ Base, then validate real Special Infected lifecycle and the separate Onslaught integration.

Upstream describes an unfinished revamp and unresolved Witch work. Its notices/attribution remain intact. This fork does not establish a new general redistribution/relicensing permission, official endorsement, or a ready Workshop release.

## Dependency and runtime status

Current target under review: Windows x86-64 Garry's Mod and VJ Base 3.2.0. Exact downloaded VJ package identity, API findings and real runtime baseline must be recorded before claiming compatibility. Dependency source/assets remain ignored and unmodified under `external/`; no dependency is silently vendored.

The initial VJ artifact is now downloaded unmounted and independently path/CRC-audited: Workshop `131759821`, 82,069,645 bytes, SHA-256 `0b0e172dc59a0164c4fcb99f1ec08ef0e975fa18a660b3c48d1aaa2f7fbb6571`, **747** extracted files, source `VJBASE_VERSION = "3.2.0"`. `dependency-lock.json` also anchors a canonical prepared-tree digest; the opt-in runner rechecks package and complete prepared tree before leasing its link. The one-time archive audit used independently authored local inspection tooling from the adjacent restoration workspace; no Onslaught gameplay/source/assets or third-party compatibility patch were copied here.

Use `.\scripts\prepare-dependency.ps1 -WorkshopArchive <path-to-pinned-gma>` to prepare the dependency offline. This checks the locked archive and extracted-tree hashes before installing them under ignored `external/`; it never mounts the addon. If Steam has replaced its download with a different artifact, use the exact reviewed archive.

`scripts/test-runtime.ps1` runs an opt-in stock-map fixture in the interactive Windows desktop with AI disabled. It checks real server construction/removal, client loading, and scripted ability execution through the provider. The runner leases only this clone and the pinned VJ directory, captures errors/reports under ignored `logs/`, and stops only its own process. The locally installed Onslaught addon was visible to Sandbox; its survival gamemode was not selected.

Latest accepted checkpoint: **46/46 checks** on Windows x86-64 GMod `2026.12.03` / pinned VJ Base `3.2.0`: construction/client loading, Spitter acid, and Hunter dismount, removal and callback isolation. Pinned-player lifecycle across all actors and release reasons, VJ traversal on NAV-only L4D2 maps, and two-client ability behavior remain open. The accepted Onslaught common/Director/weapon pilot is in a separate repository and remains unchanged/unadvertised for specials.

## Acceptance sequence

1. Review/pin VJ Base; isolated server/client load and actor construction on a known stock map. Record actual errors and repair incrementally.
2. Test each ability's start, active state, cancellation/release, death/removal and victim disconnect. Preserve real inventory/ammo, viewmodel, parent, collision and movement state.
3. Test simultaneous instances and delayed callbacks; no globally overwritten per-actor hooks or stale releases.
4. Two real clients: ability targeting/effects, rescue, release, reconnect and cleanup. Keep distinct-account, Internet and dedicated-hosting limits explicit.
5. Separately test factions, bounded special budgets, phase fencing and traversal on the admitted Onslaught L4D2/NAV-only maps. Do not infer this from stock-map success.

## Findings/evidence

Initial real-engine run: **22 construction/removal/client assertions passed**, but the run was correctly rejected for an unhandled load error: `AddCSLuaFile: Couldn't find 'cl_init.lua'`, originating at `lua/entities/npc_vj_l4d_hunter/init.lua:1`. Evidence: ignored `logs/runtime-results.json` and `logs/runtime-console.log`.

The L4D1 Hunter variant now has a client entrypoint including its own shared metadata while inheriting the L4D2 Hunter's client behavior. This avoids duplicating global pounce receivers. The expanded baseline constructs/removes that variant and checks both Hunter initialization sentinels and client availability. The rerun passes **26/26** with clean addon-error logs; this is not full ability acceptance. Static command `python -m unittest discover -s tests -v` passes **2/2** narrow entrypoint regressions and is not a GLua parser/runtime substitute.

The exact VJ 3.2.0 source still calls `CustomOnInitialize` through its compatibility path (`npc_vj_creature_base/init.lua`); no speculative global alias or wholesale hook rename is needed for that method. Static historical/reupload findings remain hypotheses to verify against this exact revision, not patches to copy indiscriminately. Upstream `to-do.txt` is retained unchanged.

The Spitter fixture calls the pinned VJ `ExecuteRangeAttack` with a real player target. The first run verified a moving owned projectile, real collision, puddle creation and player health loss. It reproduced `Changing collision rules within a callback is likely to cause crashes!` and a spent projectile still present at the 16-second check. Evidence is in `logs/spitter-before-console.log` and `logs/spitter-before-results.json`. The fix defers impact resolution, limits it to one collision, and gives the projectile and each puddle bounded lifetimes.

The clean 33-check rerun verifies ranged acid damage and expiration, then kills the Spitter and observes all eight death-acid puddles appear and expire. This exercises VJ range execution and real physics while AI scheduling stays disabled. It does not establish autonomous attack selection, particle appearance, NAV traversal, or multiplayer.

A later full regression intermittently found only seven of eight death puddles. The stationary puddles now sample the floor and disable inherited projectile physics and touch triggers while retaining VJ's sound and Think behavior. `.\scripts\test-runtime.ps1 -Scenario spitter-v1` passes **8/8** with clean logs, including all eight death puddles and timely expiration. Disabling physics alone reproduced VJ's null physics-object error from `StartTouch`; the trigger is disabled before destroying the object.

The first Hunter fixture invokes VJ's `OnLeapAttack("PostInit")` and observes the real pin and manual dismount. It reproduced replacement of the survivor's pistol entity, the survivor tint changing to white, and the pin camera surviving release (`logs/hunter-before-results.json`). The same run observed only six death puddles at the four-second sample, despite the clean Spitter run observing eight; the fixture now samples at six seconds to allow for physics settling before the timed spread completes.

The clean 43-check rerun pins the player twice and verifies manual dismount and removal of the Hunter. Both retain the exact pistol and ammo, restore movement/collision/render/observer state, and remove the pin camera. The server blocks weapon use while pinned instead of stripping and re-granting the inventory. The release hooks now identify the Hunter and that specific pin. Autonomous selection, controller input, simultaneous pounces, victim or actor death/disconnect, and client HUD/viewmodel rendering are still acceptance work.

The 46-check expansion starts the L4D1 and L4D2 Hunters' pounce paths concurrently. Both target timers and controller input hooks coexist; cancelling/removing one Hunter leaves the other's callbacks in place. Delayed pounce work now checks its exact actor and pounce attempt. This run exercises concurrent callback ownership, with no claim of two simultaneous player pins. It also checks positive Spitter projectile travel after physics updates rather than requiring velocity to read nonzero in the spawn tick.

The stock-map suite now passes **57/57** with the addon-error and physics-warning gates clear. Fatal bullet-type damage to a pinning L4D2 Hunter releases the live player within 0.25 seconds, preserving the original pistol, ammo, movement, collision and observer state. Killing the pinned player leaves the Hunter alive and clears the parent, camera and Hunter input hook within the same bound; the respawn has its original observer state. The fixture invokes VJ's pounce entry point and single-player death paths; it does not validate teammate rescue or disconnect. Evidence: `logs/hunter-death-results.json` and `logs/hunter-death-console.log`.

Run `.\scripts\test-runtime.ps1 -Scenario smoker-v1` for the targeted Smoker probe. It exercises VJ range execution, physical tongue impact and early cancellation against a real Sandbox player.

The initial Smoker probe reproduced `bad argument #1 to 'SetMass' (number expected, got no value)` in `obj_vj_l4d2_tongue` during the pinned projectile base's compatibility initialization hook. VJ constructed the entity handle but tongue initialization aborted before the player grab. The console and fixture results are recorded under `logs/smoker-before-*`.

With projectile initialization restored, the live tongue hit a player. That run exposed physics-callback collision warnings, a case error in the tongue segments' physics initialization, and a delayed restraint hiding the player after early release (`logs/smoker-first-grab-*`). After deferring impact, fixing the segment callback, and fencing the delay by the exact grab, the checks passed but the log gate caught `Tried to use a NULL CNewParticleEffect!` during client tongue destruction (`logs/smoker-before-client-cleanup-*`). Client cleanup now verifies handles and uses the same per-grab ID as creation.

The targeted rerun passes **5/5** with a clean addon-error/physics-warning gate. It verifies real tongue impact and early release, including restoration of the player's pre-grab tint, gravity and movement after the stale callbacks would have run. Sustained restraints, inventory, rescue, death/disconnect and tongue appearance still need acceptance.

Extending the fixture past the delayed restraint reproduced removal of the survivor's original pistol during a sustained grab. The preceding early-release checks still passed. Evidence: `logs/smoker-sustained-before-*`. The sustain path now keeps the live weapon entities and blocks weapon inputs only for the active grab; the same release routine owns victim, camera, drag and callback cleanup.

The expanded Smoker fixture passes **15/15** without addon errors or unsafe physics warnings. Early cancellation, sustained dismount, and removing the Smoker while its live player victim is pinned all preserve the original pistol, clips/reserve, movement, gravity, tint and observer/FOV state and remove the drag anchor and camera. Rescue, victim/actor death and disconnect, autonomous selection and multiplayer remain open.

The `charger-v1` probe runs the stock Charger charge entry point and VJ leap-contact path against a real Sandbox player. The first run confirmed capture and reproduced replacement of the pinned player's original pistol and loss of their tint after the Charger was removed (`logs/charger-before-*`). The **4/4** rerun preserves the exact pistol, ammo, movement, collision, observer/FOV and tint and removes the camera after actor removal. Input and collision callbacks now belong to that exact pin. This probe does not exercise autonomous charge selection, rescue, victim/actor death/disconnect or NAV traversal.

The `jockey-v1` probe stages the actual Jump animation after model initialization, then exercises rider selection against a real Sandbox player. It reproduced a successful ride followed by replacement of the original pistol and loss of the player's tint on actor removal (`logs/jockey-before-*`). The **5/5** rerun retains the weapon, clip/reserve, tint, movement, collision and observer/FOV state and removes the navigator and camera. Ride input and cleanup hooks now belong to the exact pair. This does not verify a player controlling the Jockey, autonomous navigation, rescues, or two-client rides.

The `effects-v1` probe reproduced missing legacy projectile-velocity methods in Boomer and Tank, unsafe physics changes while creating Tank impact chunks, and Witch reset errors from a malformed enemy-reset call and missing legacy sequence method. Boomer residue initialization also mutated its caller's victim table and inherited projectile collision removal. The repairs use the pinned VJ trajectory and animation APIs, give the residue its own victim list and nonphysical lifetime, and defer physics chunk creation. The **9/9** rerun verifies Boomer victim marking, ranged and death residue, Tank rock flight and five impact chunks, Witch contact and aggression reset, and bounded residue/chunk cleanup. This does not verify Boomer attraction in Onslaught, the Tank's log variant, Witch chase/strike behavior, or autonomous attack selection.

### Park native-navigation baseline

`.\scripts\test-runtime.ps1 -Scenario navigation-v1` leases the installed L4D2 mount and runs Park in Sandbox with NPC AI enabled. The local compiled `.ain` headers for Park, Atrium and Concert contain zero nodes. The live Park probe reported **5,136 loaded NAV areas and zero native nodes**. A Hunter reached a visible goal using the pinned VJ native `SCHEDULE_GOTO_POSITION`. On two brush-occluded NAV routes it moved at most **4 units**, remaining **162.5** and **274.5 units** from the requested goals. For the second route, the same native schedule reached within **5.45 units** when the test issued the seven geometric route points in sequence (including the starting point). This demonstrates a bounded workaround in the probe; the provider still cannot plan the tested route around the obstacle by itself. The navigation assertion intentionally fails while that gap remains. Logs record the actual coordinates and both modes; the original mount bytes and temporary addon links were restored. No Special Infected provider has been enabled in Onslaught.

### Opt-in Hunter pursuit

`lua/l4d_si_compat/navigation.lua` extends a spawned Hunter's ordinary VJ chase schedule when a host opts that instance in on a loaded NAV mesh with zero native nodes. It plans against the enemy's last known position, checks directed NAV links with the Hunter's collision hull, and runs each leg through VJ's native movement schedule. Native chase resumes when the direct path clears. Brush-only traces missed a blocked first leg on Concert; the pursuit now traces with `MASK_NPCSOLID` and the fixture selects routes using the same mask. Moving targets, recovery from changing obstructions, distances beyond 900 units, ladders/jumps, other specials' hulls, and multiplayer remain unverified.

Run `.\scripts\test-runtime.ps1 -Scenario pursuit-v1 -NavigationMap c5m2_park` for the live probe; the runner also accepts `c1m4_atrium` and `c2m5_concert`. Unlike the staged-waypoint comparison, this scenario seeds normal VJ enemy memory and lets the Hunter choose and follow the route. It checks that the target is initially occluded, that the Hunter regains sight and lands damage or a pin, and that a separate Hunter relinquishes its active NAV schedule within 0.35 seconds of chase being disabled. An Atrium rerun found the Sandbox player already dead during setup, so the fixture now respawns a dead player before placing the target. The final sequential rerun passed **9/9 on each map**: Park registered Hunter damage, Atrium and Concert registered pins, and chase cancellation registered after **0.105 seconds** on all three. Evidence: `logs/pursuit-<map>-results.json`. Onslaught admission and its lifecycle authority are separate gates.
