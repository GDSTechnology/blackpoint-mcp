# GDS blackpoint-mcp — Fork Changelog

This file records how GDSTechnology/blackpoint-mcp diverges from upstream
(`WYRE-AI/blackpoint-mcp`, Apache-2.0). It is kept by hand; the automated
`CHANGELOG.md` is upstream's and is left as it was. Newest entry first.

---

## Unreleased — 2026-12-20 — Peel: our own image, no private registry, conditional S2S

- **Why:** GDS stops running vendor (WYRE) MCP images and waiting on WYRE for fixes. kvm1 ran
  `ghcr.io/wyre-ai/blackpoint-mcp@sha256:1edff3900b66…`, upstream v1.2.1 (label
  `org.opencontainers.image.revision` = `6ae3b7f`, the `v1.2.1` tag).
- **Base:** branch `gds/peel-2026-12` starts at tag `v1.2.1`, so the code and its tools are exactly
  what kvm1 ran.
- **Vendored client:** `@wyre-ai/node-blackpoint` (GitHub Packages, token-only) is replaced by the
  workspace package `packages/node-blackpoint`, named `@gdstechnology/node-blackpoint`.
  - Source: WYRE-AI/node-blackpoint tag `v1.1.0` (`65d8ad0`), the version kvm1's image contains.
    GDSTechnology/node-blackpoint stops at 1.0.2, so the upstream tag was used.
  - Licence: Apache-2.0; its `LICENSE` is kept in `packages/node-blackpoint/` and copied into the
    image. Upstream ships no NOTICE file.
  - No runtime dependencies. It builds with `tsup` (ESM + CJS + types) as upstream; the root
    `build`, `lint` and `test` scripts build and check it first.
  - Imports changed from `@wyre-ai/node-blackpoint` to `@gdstechnology/node-blackpoint`.
  - `.npmrc` (the `npm.pkg.github.com` scope mappings) is removed; the Dockerfile no longer needs
    the `npmrc` BuildKit secret. `npm ci` needs only the public registry.
- **Authentication (conditional S2S):**
  - `CONDUIT_S2S_SECRET` set: unchanged. Every `/mcp` request must carry
    `X-Gateway-S2S: t=<unix>,v1=<hex>`, the hex HMAC-SHA256 of `t=<unix>` with the secret, at most
    300 s skew; otherwise HTTP 401 before credentials are read. `src/s2s-verify.ts` and the check in
    `src/http.ts` are byte-for-byte upstream's (only comments changed). This is how kvm1 runs it:
    Nexus signs each request and the Caddy gateway passes the header through.
  - `CONDUIT_S2S_SECRET` unset: upstream v1.2.1 refused to start HTTP unless
    `MCP_ALLOW_INSECURE_DEV=1`. The fork starts anyway, without S2S, and logs one `WARNING` line
    (`HTTP_S2S_OFF_WARNING`, printed with `console.error` so `LOG_LEVEL=error` can't hide it). Set
    `AUTH_MODE=env` then (the image default stays `gateway`, as kvm1 relies on it) and keep the host
    port on `127.0.0.1`. `MCP_ALLOW_INSECURE_DEV` is still accepted but no longer needed.
  - Tests in `src/__tests__/http-startup.test.ts` were changed to match.
- **Upstream security fixes brought in:**
  - Runtime image runs `apk upgrade busybox busybox-binsh` (upstream #93: CVE-2026-124747,
    CVE-2026-38753, CVE-2026-38755, CVE-2025-60876).
  - `overrides: { "tar@^7.0.0": "^7.5.24" }` from upstream #90, and `npm audit fix` on the lockfile
    (the #90 / #89 Dependabot set), so `npm audit --omit=dev` shows 0 critical and 0 high.
  - Not brought in: a55149c (#85, CompassOne alert-group item parsing). It is a behaviour fix, not a
    security fix, and is left for a separate change.
- **Image:** `FROM node:26.15.1-alpine` (pinned) for both stages, non-root `USER mcp`. The
  HEALTHCHECK uses `wget` on `/health`; upstream's used `curl`, which the alpine base doesn't ship, so
  the container always reported unhealthy. Build with `scripts/build-image.sh` (from psarelay):
  `--platform linux/amd64`, tags `:<version>` and `:<short-sha>`, VERSION / COMMIT_SHA / BUILD_DATE in
  the labels, refuses a dirty tree. Image name `ghcr.io/gdstechnology/blackpoint-mcp`.
