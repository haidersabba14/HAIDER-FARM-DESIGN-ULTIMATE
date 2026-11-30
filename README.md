# HAIDER FARM DESIGN ULTIMATE

An independent Hay Day farm-planning companion for iOS and web. Not affiliated with Supercell.

## Current implementation (Stage 1)
- Native SwiftUI onboarding, dashboard, inventory entry, photo import, Vision OCR text extraction, local farm grid editor, three deterministic layout presets, and local persistence.
- Responsive web companion with inventory management, farm layout generator/editor, image preview, and browser-local saving.
- GitHub Actions workflows for an unsigned iOS IPA build artifact and GitHub Pages deployment.

## Accuracy boundaries
The scanner currently imports photos and extracts visible text with Apple Vision. It does **not** yet identify every Hay Day decoration or reliably count objects. Inventory quantities are user-confirmed. The planner only places catalog items entered by the player and labels layouts as drafts. It does not connect to or modify Hay Day.

## iOS build
Open `HAIDERFarmDesign.xcodeproj` in Xcode, select an iPhone simulator, and build. The GitHub workflow builds an unsigned app bundle and packages it as an IPA artifact. An unsigned IPA is not directly installable on a normal iPhone; installation requires a valid signing method/certificate.

## Web build
The site is static HTML/CSS/JavaScript in `web/`. GitHub Pages deploys it automatically after a push to `main`. Enable Pages with **Build and deployment → GitHub Actions** if GitHub asks.

## Free services
Core features work locally. No API keys, paid AI service, backend, or account are required. GitHub-hosted runner usage is subject to GitHub plan quotas and policies.