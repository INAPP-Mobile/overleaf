# Deploy and Host

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/deploy/overleaf-1?utm_campaign=overleaf)

![Overleaf editor](https://raw.githubusercontent.com/INAPP-Mobile/overleaf/main/assets/screenshot.png)

Overleaf Community Edition is the collaborative LaTeX editor (AGPL-3.0, 18k+ GitHub stars) — real-time co-editing, one-click PDF compile with a full TeX Live, project history, and templates. One click deploys it with MongoDB and Redis companions, generated secrets, a seeded admin account, and nothing to type on the deploy form.

## About Hosting

This template wraps the official upstream images, pinned by digest: `sharelatex/sharelatex` 6.4.2 (web, realtime, compile, docstore, filestore, and history in one container behind nginx), MongoDB 8.0, and Redis 7.4, wired over Railway private networking.

What gets deployed:

- **overleaf** — editor + PDF compile, public domain, healthcheck `GET /login`, volume at `/var/lib/overleaf` for project files, compiles, and history
- **mongo** — MongoDB 8.0 single-node replica set (upstream requirement) with root auth and its own volume; private networking only, no public domain
- **redis** — sessions, realtime pub/sub, and queues, with password auth, AOF persistence, and its own volume; private networking only
- **Zero-field deploy form** — admin password, invite-token secret, and companion passwords are generated; wiring is automatic

First run: read `ADMIN_PASSWORD` from the overleaf service's Variables tab, open your domain, and log in as `admin@overleaf.local` — the admin is seeded on first boot, so the public setup page is already closed. Change the admin email and password in Account Settings, create a project, and hit Recompile.

## Why Deploy

- **No SaaS limits** — no compile timeouts, project caps, or per-seat pricing; your papers and theses stay on your infrastructure.
- **Authenticated companions** — MongoDB root auth and Redis password auth, not the no-auth defaults of a stock compose deploy.
- **Railway-native wiring** — domain target port pinned to nginx's fixed 80 (the injected 8080 is taken by the internal compile-output nginx), site URL derived from your Railway domain for correct invite links and secure cookies, and a seeded admin so `/launchpad` cannot be claimed by a stranger.
- **Pinned and verified** — digest-pinned images, e2e-tested on the real one-click path (login, create project, compile LaTeX to PDF, persistence across redeploy).

## Common Use Cases

- **Research groups** — co-author papers with live cursors instead of emailing `.tex` files.
- **Thesis and coursework** — a private Overleaf for a lab, class, or department.
- **Team documents** — proposals, reports, and CVs with version history you control.

## Dependencies for

| Setting | Value |
| --- | --- |
| Runtime | Overleaf CE 6.4.2 (Node.js + nginx + TeX Live) + MongoDB 8.0 + Redis 7.4 |
| Plan | Hobby or above; ~2 GB RAM for the overleaf service, compiles are CPU-heavy |
| Port | nginx fixed 80; template domain target port pinned to 80 |
| Persistence | overleaf volume (project files/history); mongo volume (metadata); redis volume (AOF) |
| Healthcheck | `GET /login` (unauthenticated 200) |
| Upstream | `overleaf/overleaf` Community Edition, AGPL-3.0 |

### Deployment Dependencies

| Variable | Value | Notes |
| --- | --- | --- |
| `ADMIN_PASSWORD` | `${{secret(24)}}` | Seeded admin `admin@overleaf.local` password. Read it from the overleaf Variables tab, log in, then change it. |
| `OVERLEAF_INVITE_TOKEN_SECRET` | `${{secret(48)}}` | Signs invite tokens. Generated once; changing it invalidates outstanding invites. |
| `MONGO_HOST` / `MONGO_PASSWORD` | auto-wired | MongoDB companion over private networking. |
| `REDIS_HOST` / `REDIS_PASSWORD` | auto-wired | Redis companion over private networking. |
| `RAILWAY_HEALTHCHECK_TIMEOUT_SEC` | `1800` | First boot starts ~10 services plus replica-set initiation; keep 1800. |
| `OVERLEAF_SITE_URL` | derived | Only for a custom domain; defaults to your Railway domain. |
| `OVERLEAF_EMAIL_SMTP_*` | unset | Optional SMTP for invite/password-reset email. |

Community Edition compiles are not sandboxed (a Server Pro feature) — run it for trusted users, not public registration. Baked defaults (thumbnail conversion, secure cookies, email confirmation off) are documented in the repo README.
