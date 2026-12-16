# Architecture

This document explains how the modules in `src/` fit together, where the trust boundaries are, and what is covered by automated tests. More detail is available in the module headers.

## Goals

1. Outcomes are decided on the server. The client sends input intent only.
2. Decision logic lives in pure modules with no Roblox globals, so it can be tested with Lune and reused on either side of the network.
3. Lifecycle code (round phases, profile sessions) is explicit and fails closed instead of silently accepting invalid transitions.
4. Roblox-bound modules stay thin: they read live engine state, call the pure rules, and apply the result.

## Module map

| Module | Side | Uses Roblox APIs | Automated tests |
| --- | --- | --- | --- |
| `shared/Maid` | shared | no | lifecycle behavior should be exercised in Studio |
| `shared/Signal` | shared | no | `SignalSpec` |
| `shared/StateMachine` | shared | no | `StateMachineSpec` |
| `server/Combat/CombatConfig` | server | no | tuning data |
| `server/Combat/ComboTracker` | server | no | `ComboTrackerSpec` |
| `server/Combat/HitValidator` | server | Players, Workspace, RaycastParams | Studio behavior |
| `server/Combat/CombatService` | server | RemoteEvents, Humanoids | uses tested `ComboTracker` |
| `server/Rounds/RoundConfig` | server | no | tuning data |
| `server/Rounds/MapVoteService` | server | no | `MapVoteServiceSpec` |
| `server/Rounds/RoundService` | server | Players, task scheduler | uses tested `StateMachine` and `MapVoteService` |
| `server/Economy/Inventory` | server | no | `InventorySpec` |
| `server/Economy/ProfileManager` | server | Players, ProfileStore (injected) | session wrapper, not run under Lune |
| `client/CombatController` | client | UserInputService, RemoteEvent | Studio behavior |

## Combat request flow

1. `CombatController` fires `AttackRequest:FireServer()` with zero arguments on mouse button 1, touch, or gamepad R1. It keeps a 0.25 second local interval to reduce network chatter. That interval is not a security control; the server enforces its own limits.
2. `CombatService` rate limits each player with `CombatConfig.RequestCooldown` before doing any gameplay work. Requests that arrive too early are dropped without a reply; responding to every spammed request would create avoidable outbound traffic.
3. `HitValidator.SelectTarget` walks the live player list and calls `Validate` for each candidate. `Validate` rejects:
   - the attacker targeting themselves or a player who has left `Players`
   - teammates when `FriendlyFire` is false
   - attackers or targets without an alive character, `Humanoid` and `HumanoidRootPart`
   - targets beyond `MaxRange + TargetRadius` horizontally
   - targets beyond `MaxVerticalOffset` vertically
   - targets outside `MaxAngleDegrees` of the attacker's horizontal look vector
   - targets behind geometry: a raycast between chest points, excluding both characters and ignoring water, must be clear

   The closest valid target wins. Positions are read when the server handles the request; there is no lag compensation.
4. `ComboTracker:ConfirmHit` advances the chain. Hits within `Combo.Window` of the previous hit step from 1 to 2 to 3 and then wrap back to 1. A request that finds no target clears the chain. `Prune` is available to remove idle entries; normal player removal also clears that player's state. `Peek` reads the next step without mutating state.
5. `CombatService` applies `step.Damage` with `Humanoid:TakeDamage` on the server.
6. `CombatFeedback` sends the server decision:
   - to the attacker: `{ ok = true, target, step, damage }`
   - to the target: `{ ok = true, attacker, step, damage, knockback }`
   - to the requester on gameplay rejection: `{ ok = false, reason }`; cooldown packets are silent

### What a modified client cannot do

The remote ignores arguments, so a client cannot name a target, request a specific damage value, or force a combo step. Damage is applied by the server only. Client code should treat `CombatFeedback` as presentation data and never subtract health from it. Local cooldowns and UI predictions are for responsiveness only.

### Known tradeoffs

- Target selection scans all players for each accepted request. That is fine at typical server sizes; a spatial index would be the next step for very large servers.
- Rate limiting is per player, not per character state. The character checks in `HitValidator` cover dead or missing characters.

## Round lifecycle

`RoundService` uses `StateMachine` with these declared transitions:

```
Waiting -> Voting
Voting  -> Playing | Waiting
Playing -> Ending
Ending  -> Voting | Waiting
```

- `Waiting -> Voting` happens when the player count reaches `MinPlayers`.
- `Voting -> Playing` happens when the voting timer ends. The winning map is `MapVoteService:Winner()`, falling back to `Maps[1]` when nobody voted.
- `Playing -> Ending` happens when the round timer ends, when gameplay code calls `RequestEnd(reason, results)`, or when the player count drops below `MinPlayers` (reason `not_enough_players`).
- `Ending -> Voting` happens when the ending timer expires and enough players remain; otherwise the machine returns to `Waiting`.

`RoundService` keeps one `phaseEndsAt` timestamp, updated on every transition, and a single tick loop at `TickInterval` (0.25 seconds by default). No long `task.wait` calls are used, so a phase change, an early round end, or a player leaving can never be overwritten by an old timer firing later.

Voting rules (`MapVoteService`):

- Every player has at most one vote. Casting again replaces the previous vote.
- Votes for unknown maps are rejected without overwriting an existing vote.
- `Tally` lists every map, sorted by vote count descending and then by map id ascending, so the order does not depend on hash table iteration.
- `Winner` returns `nil` when nobody voted. Ties are broken through an injectable random function in `[0, 1)`, which makes the tie break deterministic in tests.

Public surface:

- `Start()` and `Stop()` control the tick loop.
- `CastVote(player, mapId)` is accepted only during `Voting`.
- `RequestEnd(reason, results)` is accepted only during `Playing`.
- `GetState()` returns `{ phase, remaining, roundNumber, mapId }` for replication or debugging.
- Signals: `PhaseChanged(phase, payload)`, `RoundStarted(roundNumber, mapId)`, `RoundEnded(roundNumber, mapId, payload)`.

## Profile lifecycle

`ProfileManager` is a player-lifecycle adapter around a caller-supplied ProfileStore. It does not vendor the persistence dependency or hide the host game's template and store name.

On join:

1. Call `StartSessionAsync` with a `Cancel` callback tied to player presence and service lifetime. ProfileStore owns the datastore retry/session-lock policy.
2. If no session is returned while the player remains connected, kick rather than start with empty data.
3. Associate the user ID, fill missing fields with `Reconcile`, and subscribe to `OnSessionEnd`.
4. If the player leaves or the service stops during loading, call `EndSession` immediately. Otherwise store the session and fire `ProfileLoaded(player, profile)`.

While playing, an external session end clears the profile, fires `ProfileReleased(player)`, and kicks the player if they are still in the server. `PlayerRemoving` and `Stop()` call `EndSession`. Maid-owned connections are disconnected during stop/destroy, and signals are cleared when the manager is destroyed.

Gameplay mutations to `Profile.Data` belong on the server and should be synchronous between validation and commit; do not yield while a purchase or transfer is half-applied. For a transfer involving two players, confirm both sessions are active before changing either profile, then make both writes without yielding. `Inventory:Remove` is all-or-nothing, while `Add` reports overflow so the caller can decide whether to reject, mail, or drop the remainder.

## Economy inventory

`Inventory` is a pure slot model:

- Fixed `maxSlots`, each slot holds one `ItemId` and `Count`.
- `Add` fills existing partial stacks first, then opens new slots, and returns `(added, remainder)` so callers decide what to do with overflow.
- `Remove` is all or nothing. It takes from the last matching slot first and frees empty slots.
- `CapacityFor` reports how many more units of an item fit right now.
- `ToTable` returns a deep copy that is safe to persist in a profile or hand to callers.
- Item definitions map an id to `StackLimit`; items without a limit default to one per slot.

## Testing strategy

Pure modules are tested with Lune 0.11.x using a small dependency free harness (`tests/harness.luau`). The harness supports `test`, `expect(value):toBe`, `:toEqual`, `:toBeCloseTo` and `:toThrow`, prints each result, and exits non zero on failure. CI installs Lune on Ubuntu and runs:

```
lune run tests/run.luau
```

Roblox-bound modules (`CombatService`, `HitValidator`, `RoundService`, `ProfileManager`, `CombatController`) cannot run under Lune because they require the Roblox data model. They are kept thin around tested logic and require Roblox Studio integration validation in the consuming place.
