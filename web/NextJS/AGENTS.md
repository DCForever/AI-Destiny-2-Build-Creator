# Agent guide — Next.js (`web/NextJS`)

Parent: [`../../AGENTS.md`](../../AGENTS.md). Read parent first for domain + product-map.

<!-- BEGIN:nextjs-agent-rules -->
# This is NOT the Next.js you know

This version has breaking changes — APIs, conventions, and file structure may all differ from your training data. Read the relevant guide in `node_modules/next/dist/docs/` **in this directory** before writing any code. Heed deprecation notices.
<!-- END:nextjs-agent-rules -->

## App root

- **Package root:** this directory. Monorepo root `npm run <script>` proxies here.
- Cache/env: `.cache/`, `.env.local` under **this** directory (`process.cwd()`). Do not symlink monorepo-root `.cache` into this tree (Turbopack rejects out-of-root symlinks).
- Nest layout enforced by `node scripts/ci/check-monorepo-layout.mjs` (no Next `src/` at monorepo root).
- Path alias: `@/*` → `./src/*`.

## Quality gates

```bash
npm run typecheck && npm run lint && npm run test && npm run build
npm run gate   # product-map:ci → typecheck → lint → test → build
```

CI uses `working-directory: web/NextJS`.

## Product-map / scripts

Scripts under `scripts/product-map/` resolve **monorepo root** via walk-up. After hub edits: `npm run product-map:sync` and commit generated files. Hand-edits of generated inventory/drawio fail `product-map:check-dirty` / `product-map:ci`.

## Next-specific constraints (safety)

- **SQLite:** single-process local (`better-sqlite3`). Not Edge/serverless multi-worker.
- **Bungie OAuth (this stack):** Confidential client + httpOnly session. Secrets stay server-only — never ship `BUNGIE_CLIENT_SECRET` / `SESSION_SECRET` to the client bundle.
- Soft suggestions never auto-apply; hard blocks only where DBR/DAC say so.
- Prefer production surfaces under `src/app/{build,sets,synergy,catalog,loadouts,settings}`; `/debug/*` is operator-only. Production 404 + route inventory: `node scripts/ci/check-debug-docs.mjs` + root [`DEBUG.md`](../../DEBUG.md).

## When touching Flutter / Dart

Stop and open [`../../flutter/AGENTS.md`](../../flutter/AGENTS.md). Do not invent parallel domain rules per stack.
