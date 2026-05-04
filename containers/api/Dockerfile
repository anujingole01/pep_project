# ── Stage 1: build ────────────────────────────────────────────────────────────
FROM node:20-alpine AS build
WORKDIR /build

# Install dependencies first (layer-cache friendly)
COPY package*.json ./
RUN npm ci

# Copy source and compile
COPY tsconfig.json ./
COPY src/ ./src/
RUN npm run build

# ── Stage 2: runtime ──────────────────────────────────────────────────────────
FROM node:20-alpine AS runtime
WORKDIR /app

# Install Docker CLI so the API can spawn runner containers via the host socket
RUN apk add --no-cache docker-cli

# Add node user to the docker group so it can use the host Docker socket
RUN addgroup docker 2>/dev/null || true && adduser node docker

# Install only production deps
COPY package*.json ./
RUN npm ci --omit=dev

# Copy compiled output
COPY --from=build /build/dist ./dist

# Copy static web UI
COPY public/ ./public/

# Create tmp directory with open permissions (node user + docker socket access)
RUN mkdir -p /app/tmp && chown -R node:node /app

# Run as non-root (built-in 'node' user in node:alpine, UID=1000)
USER node

ENV NODE_ENV=production \
    PORT=3000 \
    TMP_DIR=/app/tmp

EXPOSE 3000
CMD ["node", "dist/index.js"]
