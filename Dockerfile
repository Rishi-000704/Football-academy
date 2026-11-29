# Football academy for Railway (or any host with ONE container and a persistent volume).
# SQLite is a single-host design: run exactly one instance, and mount a volume at /data (see docs/RAILWAY_VERCEL.md).
FROM node:24-bookworm-slim
WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1 CI=true
RUN corepack enable
COPY package.json pnpm-lock.yaml ./
COPY pnpm-workspace.yaml* .npmrc* ./
RUN pnpm install --frozen-lockfile
COPY . .
# The public address must be known at build time: Next.js bakes the security headers (HSTS) into the build.
ARG BETTER_AUTH_URL
# The build opens the auth module, which needs a secret and a database path. Throw-away values: neither is stored in the image.
RUN test -n "$BETTER_AUTH_URL" || (echo "Set BETTER_AUTH_URL (https://your-domain) as a build variable." && exit 1)
RUN BETTER_AUTH_SECRET="$(head -c 48 /dev/urandom | base64)" SPORTOZEN_DATABASE_PATH=/tmp/build.sqlite \
    sh -c "node scripts/preflight.mjs --build && pnpm build"
ENV NODE_ENV=production SPORTOZEN_ENVIRONMENT=production SPORTOZEN_DATABASE_PATH=/data/workspaces.sqlite PORT=3000
EXPOSE 3000
# Runs as root on purpose: Railway mounts volumes owned by root. The app creates /data with mode 0700 and the file with 0600.
CMD ["sh", "-c", "d=$(dirname \"$SPORTOZEN_DATABASE_PATH\") && mkdir -p \"$d\" && chmod 700 \"$d\" && node scripts/preflight.mjs --artifact && exec node node_modules/next/dist/bin/next start --hostname 0.0.0.0 --port ${PORT:-3000}"]
