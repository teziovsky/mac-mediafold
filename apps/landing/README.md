# Mediafold website

https://mediafold.jakubsoboczynski.pl, in English at `/` and in Polish at `/pl/`. Run commands from the repository root.

| Command | What it does |
|---|---|
| `pnpm landing:dev` | Local server on port 8030; `LANDING_SAMPLE=1 pnpm landing:dev` shows the page as it will be after a release |
| `pnpm landing:test` | Types, both builds, Playwright in Chromium and WebKit |
| `pnpm landing:deploy` | Checks that offered files can be downloaded, builds, and publishes to Cloudflare (`wrangler login` first) |

- `src/release.ts` is `null` until the first release: no download, no Homebrew command, no link to the source, `noindex`. How to release: `apps/mac/README.md`.
- `public/appcast.xml` is the app's update feed. It appears with the first release.
- After changing the headline, the landscape or the demo, redraw the sharing pictures: `pnpm build && pnpm og` in this folder.
