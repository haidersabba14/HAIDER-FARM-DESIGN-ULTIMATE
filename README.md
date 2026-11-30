# HAIDER FARM DESIGN ULTIMATE

An independent farm-planning companion for Hay Day. It is not affiliated with, endorsed by, or connected to Supercell.

## Implemented in the current iOS stage

- Native SwiftUI onboarding with player name and level.
- Local inventory entry, category assignment, quantity editing, search, and CSV export.
- Photo-library screenshot import and Apple Vision text extraction with per-line OCR confidence.
- Three deterministic offline layout drafts generated only from player-entered inventory.
- Inventory quantity, grid bounds, and cell-overlap validation.
- Interactive 12×12 planning editor: place items, select and move items, remove items, undo/redo, and export layout coordinates.
- Local persistence with UserDefaults.

## Accuracy and scope limits

The scanner currently extracts visible text. It does **not** yet recognize Hay Day object classes (decorations, trees, fences, buildings), reliably count sprites, or verify item unlock levels. OCR confidence describes text recognition confidence only, not the correctness of an item identity. Players must confirm inventory entries manually.

The planner is a deterministic offline layout generator, not a trained AI model. It respects entered quantities and grid capacity, but its 12×12 planning grid is not a verified reproduction of Hay Day's actual farm tile geometry. Drafts are planning suggestions and are not guaranteed to be directly executable in-game.

The editor currently supports placing, selecting, moving, removing, undo/redo, validation, and CSV export. Multi-select, rotation, group movement, real-game tile calibration, and automatic game modification are not implemented.

No connection is made to Hay Day servers, and the app does not modify the game.

## Build iOS

The GitHub Actions workflow generates the Xcode project with XcodeGen, builds an unsigned iOS app, and packages it as an IPA artifact. An unsigned IPA is **not directly installable** on a standard iPhone. Installation requires valid signing and provisioning.

## Web

The static web app lives in `web/`. Cloudflare Pages project: `haider-farm-design`, connected to this repository's `main` branch with the web root directory set to `/web`.

## Local-first and free operation

Implemented features run locally. No API key, paid AI provider, or user account is required. GitHub-hosted build minutes remain subject to GitHub plan quotas and policies.

## Planned phases

1. Core inventory, planner, and editor (current implementation).
2. Image classification using a validated Hay Day item dataset, multi-image inventory review, and calibrated farm photo analysis.
3. More advanced editor tools, design comparisons, step-by-step placement guide, and localization.
4. Optional secure account sync and community backend, only after privacy and moderation design.
