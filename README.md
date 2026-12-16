# Roblox Gameplay Systems Engineer

**Independent Luau engineer · Server-authoritative gameplay · Rojo workflows**

I build maintainable Roblox gameplay systems with clear ownership boundaries, typed APIs, and security checks enforced on the server.

**Availability:** [Open to commissions / limited / unavailable — update before publishing]  
**Timezone:** Asia/Tbilisi (UTC+4)  
**Email:** [maqsianelimd@gmail.com](mailto:maqsianelimd@gmail.com) · **Portfolio:** [inbodev.com](https://inbodev.com/)  
**Discord:** [add public handle] · **Roblox:** [add profile link]

![CI test status](https://github.com/SaBa-Dach/roblox-luau-portfolio/actions/workflows/tests.yml/badge.svg)

## Demos

- **Playable place:** [publish Roblox experience URL]
- **Combat system:** [add short gameplay video or GIF]
- **Round voting and lifecycle:** [add short gameplay video or GIF]
- **Repository:** [source, architecture notes, and test suite](https://github.com/SaBa-Dach/roblox-luau-portfolio)

The repository is a focused systems sample. It does not include a finished map, production UI, sound, or published place yet; add a playable demo and media before sending this page to clients.

## Core competencies

- **Luau:** strict mode, exported API types, small modules, testable pure logic.
- **Gameplay architecture:** OOP service boundaries, finite-state machines, round and vote lifecycles. ECS/data-oriented work: [link a shipped or playable example].
- **Networking and security:** intent-only client requests, server-owned targeting and damage, input validation, per-player cooldowns, and lifecycle cleanup, following [Roblox's client-server security guidance](https://create.roblox.com/docs/scripting/security/client-server-boundary).
- **Player data:** [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) session locking, schema reconciliation, and atomic inventory operations.
- **UI and product systems:** Roblox UI / Rodux: [link an implementation or demo].
- **Backend and community tooling:** Discord bots / service integrations: [link an implementation or demo].
- **Tooling:** Rojo project mapping, Lune unit tests, and GitHub Actions.

The linked source directly demonstrates the first four areas. The bracketed links are evidence slots for work not included in this repository; replace them with real examples or remove those claims before publishing.

## Featured systems

### Server-authoritative melee combat

**Problem:** A client must not choose its target, damage, or combo result.  
**Design:** The client sends an empty attack intent. The server enforces a per-player cooldown, selects a target from live players, checks character health, range, vertical offset, facing, team rules, and line of sight, then applies damage and sends presentation feedback.

```mermaid
flowchart LR
    Input[Client input] -->|empty intent| Remote[AttackRequest]
    Remote --> Limit[Server cooldown]
    Limit --> Validate[Target and character validation]
    Validate --> Combo[Combo state]
    Combo --> Damage[Server applies damage]
    Damage --> Feedback[CombatFeedback]
```

The server ignores caller-supplied arguments. Early cooldown violations are dropped without a reply, so request spam cannot cause one rejection packet per request. Per accepted player, the configured 0.18 second cooldown caps processing at about **5.6 requests per second** before target checks.

### Round and map-vote lifecycle

**Problem:** Long timers and stale callbacks can move a round into the wrong phase after player counts change.  
**Design:** A declared state machine owns `Waiting → Voting → Playing → Ending`. A single short server tick checks player count and phase deadlines; votes are changeable, unknown map IDs fail closed, and ties use an injectable random source.

### Profile and inventory lifecycle

**Problem:** Concurrent servers must not mutate the same player profile, and failed inventory operations must not leave partial state.  
**Design:** The injected ProfileStore owns session locking, autosave, and `UpdateAsync` persistence. The adapter cancels loads when a player leaves, reconciles the profile, ends sessions on cleanup, and kicks when a session is lost. The pure inventory model performs all-or-nothing removals and returns explicit add overflow.

## Performance and operational evidence

| Area | Evidence in source | Measured footprint |
| --- | --- | --- |
| Combat ingress | One no-payload request remote; 0.18 s per-player cooldown (~5.6 accepted requests/s maximum) | Network bytes and server time: **not benchmarked** |
| Target search | Linear scan of current players; nearest valid target wins | CPU at target server size: **not benchmarked** |
| Per-player combat state | One request timestamp and one combo record; cleared on `PlayerRemoving` | Heap MB: **not benchmarked** |
| Round updates | One 0.25 s tick loop per service instance | Heartbeat cost: **not benchmarked** |
| Data persistence | ProfileStore session autosave and end-session save | DataStore budget under live traffic: **not benchmarked** |

These are code-level bounds, not a device benchmark. Before quoting memory, network, or latency numbers, profile a published test place with a stated player count, device, and capture method, then replace the unmeasured entries here.

## Commission terms

| Tier | Scope | Starting rate | Delivery target |
| --- | --- | --- | --- |
| **Audit** | Written architecture/security review and prioritized fixes | [USD rate] | [business days] |
| **Feature** | One bounded gameplay or data system with handoff notes | [USD rate] | [business days] |
| **Production system** | Scoped implementation, integration support, and agreed review window | [USD rate] | [agreed schedule] |

- **Payment:** USD by [invoice method]. Robux only by an agreed Roblox-compliant group or experience payout; DevEx conversion is handled by eligible creators and is not a direct client payment method.
- **Milestones:** written scope, acceptance criteria, and delivery dates agreed before work starts. Larger work is split into reviewable milestones.
- **Turnaround:** dates are confirmed after scope and access are agreed. No automatic turnaround guarantee is offered until these fields are set and capacity is checked.
- **Revisions and support:** [number] review rounds and [support period] are included; additions outside the accepted scope are quoted separately.
- **Ownership:** source and asset handoff terms are documented in the proposal and take effect after final payment.

Replace the bracketed rates and service terms with your actual offer before publishing; they are intentionally not invented here.

## Testimonials

> “[Insert an approved client or teammate quote describing a delivered result.]”  
> — [Name, role, project link]

> “[Insert a second approved vouch, or remove this block.]”  
> — [Name, role, project link]

No testimonials are currently represented as real endorsements.

## Repository map

```text
src/
  client/                 input intent and presentation feedback
  server/
    Combat/               request handling, hit validation, combo rules
    Economy/              atomic inventory and ProfileStore lifecycle
    Rounds/               voting, configuration, phase lifecycle
  shared/                 Maid cleanup, signals, finite-state machine
tests/                    pure Luau unit tests for deterministic logic
docs/architecture.md      trust boundaries and system flows
default.project.json      Rojo DataModel mapping
```

## Run and inspect

With Rojo 7 installed:

```sh
rojo serve default.project.json
```

Or build a place file:

```sh
rojo build default.project.json -o place.rbxl
```

Pure module tests run with Lune 0.11.x:

```sh
lune run tests/run.luau
```

`ProfileManager` expects a ProfileStore module installed by the consuming experience and injected as `Store`. The example place bootstrap starts rounds and combat only; data services are composed by the host game so its template, store name, and migration policy stay explicit.

## Contact

For a scoped system build or code audit, email [maqsianelimd@gmail.com](mailto:maqsianelimd@gmail.com) with the experience link, player count target, required deliverables, and deadline.
