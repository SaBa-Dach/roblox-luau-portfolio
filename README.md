# Roblox Gameplay Systems Engineer

**Independent Roblox engineer · gameplay systems, combat, rounds, and multiplayer features**

I’m inbo, a Roblox developer with four years of experience. I build round-based frameworks, R6 combat, persistent data, rewards, shops, and interface logic. I’m open to focused commissions and long-term development, with organized Rojo and Git handoffs.

- **Availability:** Open for commissions and long-term work
- **Email:** [maqsianelimd@gmail.com](mailto:maqsianelimd@gmail.com)
- **Discord:** [inbo_scripts](https://discord.com/users/1481990642174263462)
- **Portfolio:** [inbodev.com](https://inbodev.com/)
- **Roblox:** [@mr_inbo](https://www.roblox.com/search/users?keyword=mr_inbo)

![CI test status](https://github.com/SaBa-Dach/roblox-luau-portfolio/actions/workflows/tests.yml/badge.svg)

## Project demos

- [Hole Game — watch full demo and read case study](https://inbodev.com/hole-game.html) — round flow, R6 combat, and persistent scoring.
- [Tactical Weapon Framework — watch demo and read case study](https://inbodev.com/tactical-weapons.html) — modular weapon and combat systems.
- [4R Studios Community Bot — read case study](https://inbodev.com/4r-community-bot.html) — account verification, moderation, support tickets, and deployment.
- [UI Systems — watch demo and read case study](https://inbodev.com/ui-systems.html) — interface design and implementation.
- [This repository](https://github.com/SaBa-Dach/roblox-luau-portfolio) — runnable Rojo source, architecture notes, and pure-logic tests.

Recorded project footage is embedded in the linked case studies. This repository demonstrates the systems described below; it does not claim a public playable place or publish client testimonials.

## Testimonials

No public client quotes are published. Please use the linked case studies and runnable source to assess the work.

## What I build

- **Luau systems:** strict-typed modules, explicit APIs, and testable gameplay rules.
- **Gameplay architecture:** service boundaries, state machines, round flow, map voting, and inventory rules.
- **Networking and security:** intent-only remotes, server-owned target and damage decisions, input validation, per-player cooldowns, and cleanup.
- **Player data:** ProfileStore session lifecycle integration and atomic inventory operations.
- **UI and product systems:** Roblox UI design, reusable components, navigation, and input handling.
- **Community tooling:** Discord bot integrations, including verification, moderation, support tickets, and audit tooling.
- **Workflow:** Rojo project mapping, Lune tests, and Git-based handoff.

## Repository systems

### Server-authoritative melee sample

**Problem:** Client input must not let a player select a target, set damage, or advance a combo.

**Design:** The client sends an empty attack intent. The server applies a cooldown, selects a live target, validates character state, range, vertical offset, facing, team rules, and line of sight, then advances combo state and applies damage.

```mermaid
flowchart LR
    Input[Client input] -->|empty intent| Remote[AttackRequest]
    Remote --> Cooldown[Server cooldown]
    Cooldown --> Validation[Character and hit validation]
    Validation --> Combo[Combo rules]
    Combo --> Damage[Server applies damage]
    Damage --> Feedback[Combat feedback]
```

The request handler ignores client arguments. Cooldown violations are silently dropped; client-side throttling only reduces ordinary traffic and is not a security boundary.

### Round and map-vote lifecycle

**Problem:** Stale timers and changing player counts can leave a round in the wrong phase.

**Design:** A finite-state machine owns the phase lifecycle. One tick loop checks deadlines and player count; each player can change their vote, invalid map IDs are rejected, tallies are sorted deterministically, and ties use an injectable random source. The vote rules are tested as pure Luau; a complete voting UI/remote integration is not included in this sample.

### Profile and inventory lifecycle

**Problem:** A server must not run gameplay against missing data or accept malformed persisted inventory.

**Design:** `ProfileManager` adapts an injected ProfileStore to player join/leave and session-end events. Failed session requests fail closed. The pure inventory model validates configuration and restored slots, performs all-or-nothing removals, and reports add overflow. The consuming experience supplies its own store, template, migrations, and Roblox integration checks.

## Evidence and verification

Pure gameplay rules have a Lune test suite. Roblox-bound behavior requires Studio validation in the consuming place; that validation is not represented as completed here. No memory, network-byte, latency, or server-time benchmark is published for these samples.

## Commission terms

- **Focused task:** from **$10**, paid upfront.
- **Standalone or connected system:** scoped quote; **50% upfront and 50% on delivery**.
- **Payment:** PayPal, crypto, or another platform agreed before work begins. Revenue share may be considered for games already generating revenue.
- **Schedule:** delivery date and milestones are agreed after scope and dependencies are reviewed. No blanket turnaround promise.

## Inspect and run

The project maps `src/server`, `src/client`, and `src/shared` into a Roblox DataModel using Rojo. Pure rules are tested outside Studio with Lune:

```sh
rojo build default.project.json -o place.rbxl
lune run tests/run.luau
```

`ProfileManager` expects the host experience to inject a configured ProfileStore. Roblox service behavior and UI integration must be checked in Studio.

## Contact

For a system build or code audit, [message me on Discord](https://discord.com/users/1481990642174263462) or email [maqsianelimd@gmail.com](mailto:maqsianelimd@gmail.com). Share the experience, requested deliverables, budget, and target date so I can scope the work.
