# Overleaf

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/deploy/overleaf-1?utm_campaign=overleaf)

![Overleaf editor](assets/screenshot.png)
*Screenshot: upstream Overleaf Community Edition (overleaf/overleaf, AGPL-3.0).*

Self-hosted [Overleaf Community Edition](https://github.com/overleaf/overleaf) on Railway: the collaborative LaTeX editor with real-time co-editing, one-click PDF compile (full TeX Live in the image), project history, and templates — for papers, theses, CVs, and team documents that outgrow a shared Drive folder.

One click deploys three services with generated secrets and nothing to type on the deploy form:

- **overleaf** — the all-in-one upstream image (`sharelatex/sharelatex` 6.4.2, digest-pinned): web, realtime, compile (clsi), docstore, filestore, and history behind nginx, with a volume for project files and compiles
- **mongo** — MongoDB 8.0 as a single-node replica set (upstream requirement) with root auth and its own volume; private networking only
- **redis** — Redis 7.4 with password auth and AOF persistence; private networking only

## First run

1. Deploy, then open the **overleaf** service's Variables tab and copy `ADMIN_PASSWORD`.
2. Open your Railway domain and log in as **`admin@overleaf.local`** with that password. The admin account is seeded automatically on first boot, so the public `/launchpad` setup page is already closed.
3. In Account Settings, change the admin email and password to your own.
4. Create a project (blank or from a template), write LaTeX, and hit **Recompile** to get a PDF.

Invite collaborators from a project's Share menu. Without SMTP configured (see Configuration), invite emails are not delivered — share the project link with registered users, or set the `OVERLEAF_EMAIL_SMTP_*` variables.

## Why this template

- **Zero-field deploy** — admin password, invite-token secret, MongoDB and Redis passwords are all generated; companion wiring is automatic over private networking.
- **Authenticated companions** — MongoDB root auth and Redis `requirepass`, unlike the no-auth defaults in upstream's compose file.
- **Railway-native wiring** — domain target port pinned to nginx's fixed 80 (Railway's injected 8080 is taken by the internal compile-output nginx), and `OVERLEAF_SITE_URL` derived from your Railway domain so invite links and secure cookies use the right https origin.
- **Pinned by digest** — every image is digest-pinned (Overleaf 6.4.2, MongoDB 8.0.40, Redis 7.4.12); upgrades are deliberate, not surprise `:latest` pulls.
- **E2E-verified** — login, project creation, LaTeX compile to PDF, and persistence across redeploy are tested on both the repo path and the one-click template path before publishing.

## Common use cases

- **Research groups** — co-author papers with live cursors and comments instead of emailing `.tex` files.
- **Thesis and coursework** — a private Overleaf with no compile-time limits or project caps.
- **Team documents** — proposals, reports, and CVs with version history on your own infrastructure.

## Configuration

All variables below are generated or auto-wired by the template; the deploy form asks for nothing. Optional variables can be added to the **overleaf** service after deploy.

| Variable | Value | Notes |
| --- | --- | --- |
| `ADMIN_PASSWORD` | `${{secret(24)}}` | Password for the seeded admin `admin@overleaf.local`. Read it from the Variables tab, log in, then change it. |
| `OVERLEAF_INVITE_TOKEN_SECRET` | `${{secret(48)}}` | Signs project invite tokens. Generated once; changing it invalidates outstanding invites. |
| `MONGO_HOST` / `MONGO_PASSWORD` | auto-wired | MongoDB companion host and root password, over private networking. |
| `REDIS_HOST` / `REDIS_PASSWORD` | auto-wired | Redis companion host and password, over private networking. |
| `RAILWAY_HEALTHCHECK_TIMEOUT_SEC` | `1800` | First boot starts ~10 services plus Mongo replica-set initiation; keep 1800 or the first deployment can fail its healthcheck. |
| `OVERLEAF_SITE_URL` | derived | Set only for a custom domain, e.g. `https://overleaf.example.com`. Defaults to your Railway domain. |
| `OVERLEAF_APP_NAME` | `Overleaf Community Edition` | Instance name shown in the UI. |
| `OVERLEAF_ADMIN_EMAIL` | unset | Support contact shown to users. |
| `OVERLEAF_EMAIL_SMTP_HOST` / `_PORT` / `_USER` / `_PASS` / `_SECURE` | unset | SMTP for invite and password-reset email. Port 587, `_SECURE=false` for STARTTLS. |
| `OVERLEAF_EMAIL_FROM_ADDRESS` | unset | From address for outgoing mail. |
| `EMAIL_CONFIRMATION_DISABLED` | `true` (baked) | New accounts work without email confirmation, since no SMTP is configured by default. |

Baked into the image (not form fields): `ENABLED_LINKED_FILE_TYPES`, `ENABLE_CONVERSIONS=true` (PDF thumbnails), `OVERLEAF_SECURE_COOKIE=true`, and the MongoDB/Redis connection strings composed by the entrypoint.

### Deployment Dependencies

| Setting | Value |
| --- | --- |
| Runtime | Overleaf CE 6.4.2 (Node.js services + nginx + TeX Live) + MongoDB 8.0 + Redis 7.4 |
| Plan | Hobby or above; give the overleaf service ~2 GB RAM — compiles are CPU-heavy |
| Port | nginx fixed 80; template domain target port pinned to 80 |
| Persistence | overleaf volume `/var/lib/overleaf` (project files, compiles, history); mongo volume `/data/db`; redis volume `/data` (AOF) |
| Healthcheck | `GET /login` (unauthenticated 200) |
| Upstream | `overleaf/overleaf` Community Edition, AGPL-3.0 |

Notes:

- Community Edition is built for trusted users: compiles are not sandboxed (that is a Server Pro feature), so do not open registration to the public internet.
- Rotating `MONGO_PASSWORD` after first deploy does not change MongoDB's stored root credential (it is applied only on an empty volume) — update it inside MongoDB too, or leave it alone.
- Back up the mongo and overleaf volumes together; project metadata lives in MongoDB, file contents on the overleaf volume.
