# HAIDER FARM DESIGN ULTIMATE

Independent planning and design companion for Hay Day. Not affiliated with, endorsed by, or connected to Supercell.

## Current implemented iOS capabilities

### Existing core
- SwiftUI onboarding with player name and level.
- Local inventory entry, category assignment, quantity editing, search, and CSV export.
- Photo-library screenshot import and Apple Vision OCR with per-line text confidence.
- Three deterministic offline layout drafts based on player-confirmed inventory.
- Inventory quantity, grid bounds, and cell-overlap validation.
- Interactive planning grid with place, select, move, remove, undo/redo, and CSV export.

### Advanced Design Studio
- Farm Doctor structural report with reproducible metrics: inventory compliance, grid occupancy efficiency, category entropy, and quadrant distribution. It does not pretend to measure subjective beauty or game-native pathfinding.
- Preview-before-apply text commands for removing paths/fences, horizontal symmetry, compacting current items, and moving a selected category to an available planning region. Commands modify only the draft after the user presses Apply.
- Farm districts: assign each placed item to a named district; assignments are stored locally.
- Professional layers: assign items to layers, hide/show layers in the editor, and lock/unlock layers. Locked items cannot be moved or removed.
- Version snapshots and restore, saved templates, and template duplication.
- Local design XP and simple achievements derived from saved versions/templates.

### Tests and build
- XCTest coverage for planner inventory limits, invalid coordinates, overlapping cells, command preview/apply behavior, compaction identity preservation, and deterministic evaluation.
- GitHub Actions runs the unit-test scheme before building the unsigned IPA.
- Build output is unsigned. A standard iPhone requires valid signing and provisioning before installation.


## AI provider integration

### Deployed Cloudflare Worker
- Worker: `haider-farm-design-ai`
- Endpoint: `https://haider-farm-design-ai.haider-sabba.workers.dev`
- Health check: `GET /health`
- Safe command interpreter: `POST /v1/design/interpret`
- Source: `worker/index.js`
- Default providers: Gemini `gemini-3.5-flash-lite` with Cloudflare Workers AI fallback `@cf/meta/llama-3.3-70b-instruct-fp8-fast`. The fallback model can be overridden with the optional Worker variable `WORKERS_AI_MODEL`.
- The Worker validates model output against a strict action/category allow-list. It never executes arbitrary model code and does not store prompts or inventory.
- A basic per-isolate request throttle is enabled. It is a best-effort throttle, not a durable distributed rate limiter.

### Website AI
- The website loads Puter.js and can use the browser-only Puter provider without a developer API key.
- Puter uses a user-pays model: each user may need to authenticate and their AI usage is covered by their Puter account/usage terms. It is not a promise of unlimited free inference.
- The website applies only the supported local edit actions after the user explicitly presses Apply.

### Native iOS AI gateway
The iOS app calls the Cloudflare Worker. To activate a provider, create your own key and add it as a Worker secret in Cloudflare Dashboard:

1. Open **Workers & Pages** and select `haider-farm-design-ai`.
2. Open **Settings → Variables and Secrets**.
3. Enable the Workers AI binding named `AI` in the Worker settings. Optionally add `GEMINI_API_KEY` with a key created in Google AI Studio for Gemini as the preferred provider.
4. Save and redeploy/restart the Worker if the dashboard requests it.
5. Open `/health` and confirm at least one provider reports `true`.

Never paste API keys into the GitHub repository, iOS source, web JavaScript, or public chat. The repository containing free API provider links does not provide transferable API keys.

Provider registration:
- Google AI Studio: https://aistudio.google.com/
- Groq Console: https://console.groq.com/

The Worker is deployed, but no third-party provider secret was supplied or copied from another user's public code. Until the Workers AI binding is enabled, native iOS AI requests return `AI_NOT_CONFIGURED` unless you have configured the optional Gemini secret. The website's Puter option is separate and does not depend on those secrets.

Pollinations is not enabled. Its current API documentation requires a secret key or a user-authorized Pollinations Pay flow for generation requests; an old "no auth" entry in a free-API list should not be treated as current credentials.

## Accuracy and known limitations

The scanner currently extracts visible text. It does **not** yet classify Hay Day decorations, trees, fences, buildings, or count objects. OCR confidence is text-reading confidence, not object-identification confidence. Inventory still needs player confirmation.

The planner and command engine are deterministic local algorithms, not a trained AI model. The planning grid is a generic 12×12 canvas, not verified Hay Day tile geometry. Layout previews are not guaranteed to be directly executable in-game.

Layer assignments are local planning metadata. Districts are labels assigned to items; they are not yet independent movable/resizable zone objects. Templates save layout snapshots. Version history is created when the user explicitly saves a snapshot; automatic full edit timeline and arbitrary point-in-time restore are not implemented.

Not yet implemented: object-recognition model/dataset, reliable screenshot-to-layout reconstruction, game-calibrated map geometry, true landscape/water/bridge generation, multi-selection/group transforms, rotation, seasonal 3D/lighting preview, visual color matching, full Arabic RTL localization, community backend, moderation, marketplace, account sync, and remote AI chat. These require additional validated datasets, significant editor work, or a secure backend. No fake UI claims these are live.

No connection is made to Hay Day servers and the app does not modify the game.

## Cloudflare Pages website

The static website is in `web/`. Cloudflare Pages project: `haider-farm-design`, with repository `main` and build output directory `web`. Current advanced iOS studio functionality is not yet mirrored into the website.

## Privacy and cost

Current implemented functions run locally. No paid AI API or user account is required. Do not add API secrets to the app. Optional cloud AI, sync, community, uploads, comments, and moderation require a backend with authentication, abuse controls, privacy rules, and server-side secrets.

GitHub-hosted build minutes and Cloudflare usage remain subject to their current plan quotas and policies.
