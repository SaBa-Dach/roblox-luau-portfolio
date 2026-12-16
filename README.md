# Roblox Luau Systems Portfolio

![Tests](https://github.com/SaBa-Dach/roblox-luau-portfolio/actions/workflows/tests.yml/badge.svg)

Server-authoritative gameplay systems in Luau, structured for Rojo and covered by unit tests that run outside Roblox Studio with Lune.

- Portfolio and case studies: https://inbodev.com/
- Contact: maqsianelimd@gmail.com

## What is in this repository

- **Server-authoritative melee combat.** The client sends attack intent with no arguments. The server rate limits the request, selects the closest valid target, checks range, vertical offset, facing angle and line of sight with a raycast, advances the combo chain, applies damage and sends feedback events. Combo timing is isolated in a pure `ComboTracker` module and unit tested.
- **Round and map voting lifecycle.** `RoundService` owns every phase through an explicit state machine (`Waiting -> Voting -> Playing -> Ending -> Voting`, or back to `Waiting` when the server drops below the minimum player count). Players get one changeable vote, the tally is deterministic, tie breaks accept an injected random source, and a single short tick loop replaces long waits so no stale timer can fire in the wrong phase. Voting logic is pure and unit tested.
- **Slot inventory and profile lifecycle.** `Inventory` is a pure slot model with stack limits, atomic removal, explicit overflow reporting and deep copy snapshots, covered by tests. `ProfileManager` wraps the ProfileService session lifecycle: load retries before kicking, session locking, template reconciliation, release on leave and takeover handling.
- **Small reusable primitives.** `Signal` provides ordered listeners, `Once`, and safe disconnection during a fire. `StateMachine` supports declared transitions and fails closed on anything undeclared. Both are unit tested.

## Repository layout

```
src/
  shared/
    Signal.luau            ordered event primitive
    StateMachine.luau      declared-transition finite state machine
  server/
    init.server.luau       creates remotes, starts round and combat services
    Combat/
      CombatConfig.luau    range, angle, timing and combo tuning
      ComboTracker.luau    pure combo chain state
      HitValidator.luau    server-side target selection and validation
      CombatService.luau   request handling, damage, feedback
    Rounds/
      RoundConfig.luau     player minimums, phase durations, maps
      MapVoteService.luau  pure voting and tally logic
      RoundService.luau    phase lifecycle and tick loop
    Economy/
      Inventory.luau       pure slot inventory
      ProfileManager.luau  ProfileService session wrapper
  client/
    init.client.luau       client entry point
    CombatController.luau  sends attack intent only
tests/
  harness.luau             assertion and runner module
  run.luau                 Lune test entry point
  SignalSpec.luau
  StateMachineSpec.luau
  ComboTrackerSpec.luau
  MapVoteServiceSpec.luau
  InventorySpec.luau
docs/architecture.md       request flows, round lifecycle, trust boundaries
default.project.json       Rojo project mapping
```

## Design rules

- **The server decides outcomes.** The client sends intent only. `CombatController` calls `AttackRequest:FireServer()` with no target, damage or result values.
- **Invalid state transitions fail closed.** The round machine only moves along declared edges; an illegal transition leaves state untouched and returns `false`.
- **Pure logic stays separate from Roblox APIs.** Decision modules have no Roblox globals, so their rules are tested with Lune and can run on either side of the network.
- **No third party packages inside `src/`.** `ProfileManager` receives its ProfileStore and template from the caller.

## Running the tests

Install Lune 0.11.x, then run from the repository root:

```
lune run tests/run.luau
```

The runner prints every test and exits non zero when any test fails. GitHub Actions runs the same command on every push and pull request (`.github/workflows/tests.yml`). The suite covers `Signal`, `StateMachine`, `ComboTracker`, `MapVoteService` and `Inventory`.

## Running in Roblox Studio

With Rojo 7 installed:

```
rojo serve default.project.json
```

or build a place file:

```
rojo build default.project.json -o place.rbxl
```

The server bootstrap creates `ReplicatedStorage.Remotes.AttackRequest` and `CombatFeedback`, starts `RoundService` and loads `CombatService`. Rounds begin once at least two players are in the server (`RoundConfig.MinPlayers`), so use two or more test players in Studio. Combat expects characters with `Humanoid` and `HumanoidRootPart` parts, and line of sight is checked with a raycast between chest points.

## Scope and limitations

- `CombatService`, `HitValidator`, `RoundService`, `ProfileManager` and `CombatController` call Roblox services and are exercised in Studio. Their decision logic (`ComboTracker`, `MapVoteService`, `StateMachine`, `Signal`, `Inventory`) is covered by the Lune suite.
- `CombatService` applies damage directly and sends approved knockback data in feedback, but does not apply ragdoll or physics impulses itself. Hook those into `CombatFeedback` on the client or extend the service.
- `ProfileManager` expects a ProfileService module provided by the place and a store passed in by the caller. See the usage comment at the bottom of the module.
- This repository is a systems code sample. It contains no maps, models, sounds or UI assets.

## License

MIT. See [LICENSE](LICENSE).
