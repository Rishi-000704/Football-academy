# Football on Railway (with Vercel in front, optional)

Status: **prepared and tested locally in Docker; not deployed.** The container image builds, passes the production preflight, serves
`/api/health` and `/api/ready`, and keeps its data across a restart on a volume (sign-up, restart, sign-in all worked).

## 1. Why Railway holds the app and Vercel cannot

Football keeps everything in **one SQLite file on a local disk** and supports **one running instance** (see `docs/DEPLOYMENT.md`).
Vercel runs short-lived serverless functions with no persistent disk and many parallel copies, so the app and its database cannot live
there. Railway can run one container with a persistent **volume**, which is exactly what Football needs. Vercel can only sit in front
as a forwarder (section 5), and that adds nothing the app needs.

## 2. Deploy on Railway (about 15 minutes)

1. Railway: **New Project > Deploy from GitHub repo > rishirathodmegavath-maker/Football-academy**. Railway reads `railway.json` and the `Dockerfile`.
2. **Settings > Networking > Generate Domain.** Copy the address (for example `https://sportozen-football.up.railway.app`). A custom domain works the same way.
3. **Variables** (the address must be set **before the first build**, because Next.js bakes the security headers into the build):

   | Variable | Value |
   |---|---|
   | `BETTER_AUTH_URL` | the public https address from step 2, no path, no trailing slash |
   | `BETTER_AUTH_SECRET` | 32 or more random characters (`openssl rand -base64 48`). Keep a copy; changing it signs everyone out |
   | `SPORTOZEN_ACADEMY_APPROVAL` | leave unset (academies open directly) or `required` to review each new academy |

   Everything else has a safe default (`deploy/sportozen.env.example` lists the optional settings: email, backups, two-step sign-in).
4. **Volume:** add a volume to the service, mount path **`/data`**. The database lives at `/data/workspaces.sqlite` (set in the Dockerfile).
5. Keep **replicas at 1** (already in `railway.json`). Two instances would corrupt the single-file design.
6. **Deploy.** The container runs the production preflight first; if a setting is wrong it refuses to start and the log says which check failed.
7. Check from outside: `https://<address>/api/health` answers 200; the sign-in page loads; `https://<address>/api/ready` answers 403 from the internet (it is for the server itself).
8. Create the first platform administrator only if you chose `SPORTOZEN_ACADEMY_APPROVAL=required`: Railway shell, `node scripts/platform-admin.mjs <registered-account-email>`.

## 3. Backups and safety (read before real data)

- The volume is the only copy. Turn on Railway volume backups and set `SPORTOZEN_BACKUP_*` (see `docs/BACKUP_AND_RECOVERY.md`) before storing anything you cannot lose.
- Do **not** admit real children's records until the production blockers in `docs/PHASE2_REPORT.md` are closed and the owner has approved the region and the backup plan. Use fictional data for demonstrations. Player invitation links stay off in production (`SPORTOZEN_PLAYER_LINKS_ENABLED` unset).
- The container runs as root because Railway volumes are root-owned; the data directory is set to mode 0700 and the file to 0600 on every start.
- Logs contain no tokens, links, passwords or message text.

## 4. Updating

Push to `main` on GitHub; Railway rebuilds and starts the new version against the same volume. A failed start keeps the previous deployment serving. Migrations are additive.

## 5. Vercel in front (optional, not recommended for real data)

If you want a Vercel address, create a **separate, nearly empty Vercel project** whose only file is `vercel.json` copied from `deploy/vercel/vercel.json.example` with the Railway domain filled in. Then:

- Set `BETTER_AUTH_URL` on Railway to the **Vercel** address (the browser's `Origin` must equal it) and redeploy so it is baked in.
- Know the trade-offs: every visitor reaches the app from Vercel's addresses, so the app's per-address sign-in limiter sees fewer distinct addresses; the Railway address stays reachable on its own, so someone can bypass Vercel; and each request passes two proxies (more latency, Vercel request-size and time limits apply to uploads and PDFs).
- If you only need a nice name, a custom domain pointed straight at Railway gives the same result without these costs.
