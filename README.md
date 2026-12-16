# Roblox Gameplay Systems Engineer

**Independent Roblox engineer · Gameplay systems, combat, rounds, and multiplayer features**

I’m inbo, a Roblox developer with four years of experience building round-based frameworks, R6 combat, persistent data, rewards, shops, and interface logic. I take on focused commissions and long-term development, with organized Rojo and Git handoffs.

**Availability:** Open to individual commissions and long-term development  
**Timezone:** Asia/Tbilisi (UTC+4)  
**Email:** [maqsianelimd@gmail.com](mailto:maqsianelimd@gmail.com) · **Portfolio:** [inbodev.com](https://inbodev.com/)  
**Discord:** [inbo_scripts](https://discord.com/users/1481990642174263462) · **Roblox:** [@mr_inbo](https://www.roblox.com/search/users?keyword=mr_inbo)

![CI test status](https://github.com/SaBa-Dach/roblox-luau-portfolio/actions/workflows/tests.yml/badge.svg)

## Demos

- **Playable place:** [add a public Roblox experience URL]
- **Hole Game:** [rounds, R6 combat, and persistent scoring](https://inbodev.com/hole-game.html)
- **Tactical Weapon Framework:** [modular combat and server-authoritative hitscan](https://inbodev.com/tactical-weapons.html)
- **4R Studios Community Bot:** [verification, moderation, support tickets, and deployment](https://inbodev.com/4r-community-bot.html)
- **Repository:** [source, architecture notes, and test suite](https://github.com/SaBa-Dach/roblox-luau-portfolio)

The repository is a code-focused systems sample. The portfolio site links to recorded project demos and implementation details; add a playable place URL here when one is ready to share.

## Core competencies

- **Luau:** strict mode, exported API types, small modules, testable pure logic.
- **Gameplay architecture:** OOP service boundaries, finite-state machines, round and vote lifecycles, and data-oriented system design.
- **Networking and security:** intent-only client requests, server-owned targeting and damage, input validation, per-player cooldowns, and lifecycle cleanup, following [Roblox's client-server security guidance](https://create.roblox.com/docs/scripting/security/client-server-boundary).
- **Player data:** [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) session locking, schema reconciliation, and atomic inventory operations.
- **UI and product systems:** Roblox UI design and integration, reusable components, animated navigation, and state-driven client logic. [UI systems case study](https://inbodev.com/ui-systems.html)
- **Backend and community tooling:** Discord bots and service integrations, including [Roblox account verification, moderation, tickets, audit logs, and deployment](https://inbodev.com/4r-community-bot.html).
- **Tooling:** Rojo project mapping, Lune unit tests, and GitHub Actions.

For ECS or Rodux-specific work, share the project constraints and I’ll scope the implementation around the experience’s existing architecture.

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
| **Focused task** | A contained fix or mechanic with a clear acceptance condition | From **$10** | Delivery date agreed after scope review |
| **Standalone system** | A complete feature across client, server, UI, or persistent data | Scoped quote | Milestones and date agreed before kickoff |
| **Connected systems build** | A round framework or experience made of connected systems | Scoped quote | Milestone schedule agreed before kickoff |

- **Payment:** PayPal, crypto, or another agreed platform. Focused tasks are paid upfront; larger systems use 50% upfront and 50% on delivery.
- **Turnaround:** the delivery date is agreed in writing after reviewing scope, dependencies, and access. Multi-system work is split into milestones.
- **Scope and revisions:** acceptance criteria and review rounds are agreed before kickoff; additions outside scope are quoted separately.
- **Revenue share:** not accepted as payment.
- **Robux:** available only through an agreed Roblox-compliant group or experience payout; DevEx is a creator-side conversion program, not a client payment rail.

## Testimonials

Client reviews are collected through the [portfolio site](https://inbodev.com/). This repository does not reproduce review text without the reviewer’s approval.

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

For a scoped system build or code audit, [message me on Discord](https://discord.com/users/1481990642174263462) or email [maqsianelimd@gmail.com](mailto:maqsianelimd@gmail.com) with the experience link, player count target, required deliverables, budget, and deadline.
