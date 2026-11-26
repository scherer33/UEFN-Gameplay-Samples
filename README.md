# UEFN Gameplay Samples

A collection of gameplay systems, Verse examples, multiplayer mechanics, and gameplay architecture patterns built with **Unreal Editor for Fortnite (UEFN)**.

This repository documents how to design maintainable and scalable Fortnite experiences using modern UEFN workflows — devices, Verse, and multiplayer-first architecture — with a featured Capture The Flag sample as the primary demonstration.

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

---

## Featured Sample

### Capture The Flag

A complete multiplayer game mode covering core mechanic design:

- Team Assignment (Red / Blue)
- Flag Capture Logic and Flag State tracking
- Score Tracking
- Match Timer
- Respawn System

The mode ships as working Verse code in [`Verse/CTF/`](Verse/CTF/) — a single
`creative_device` game mode plus focused service classes for teams, scoring,
flags and respawns.

[Read the full Capture The Flag design →](docs/CaptureTheFlag.md)
[Browse the Verse implementation →](Verse/CTF/README.md)

---

## Documentation

Architecture and design notes covering the whole UEFN development surface:

| Topic | Description |
| --- | --- |
| [UEFN Overview](docs/UEFNOverview.md) | What UEFN is and its main building blocks |
| [Verse Fundamentals](docs/VerseFundamentals.md) | Epic's scripting language for UEFN gameplay |
| [Devices](docs/Devices.md) | Prebuilt gameplay tools and the Device + Verse workflow |
| [Event Driven Architecture](docs/EventDrivenArchitecture.md) | Reacting to events instead of polling state |
| [Multiplayer Flow](docs/MultiplayerFlow.md) | Server authority, replication, and event-driven updates |
| [Optimization](docs/Optimization.md) | Memory budgets, gameplay, device, and multiplayer optimization |
| [Publishing Workflow](docs/PublishingWorkflow.md) | Validation and publishing pipeline |
| [Capture The Flag](docs/CaptureTheFlag.md) | Featured sample: features, gameplay flow, and systems |
| [Future Features](docs/FutureFeatures.md) | Planned gameplay modes and systems |

---

## Project Goals

This repository demonstrates:

- UEFN Development Workflows
- Verse Programming
- Multiplayer Design
- Event Driven Gameplay
- Device Integration
- Fortnite Gameplay Systems

---

## Technologies

- UEFN
- Fortnite Creative
- Verse
- Devices
- Multiplayer Systems

---

## Repository Structure

```
docs/        Architecture and design documentation
Verse/CTF/   Capture The Flag game mode (Verse)
Devices/     Device configurations
Maps/        Gameplay layouts and map designs
```

---

## Roadmap

Planned gameplay modes and systems — see [Future Features](docs/FutureFeatures.md):

- Team Deathmatch, Domination, King of the Hill, Extraction
- Quest framework, daily objectives, reward systems
- Matchmaking, ranking, progression

---

## License

Licensed under the [MIT License](LICENSE).
