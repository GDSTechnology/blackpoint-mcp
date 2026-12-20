# GDS fork: every dependency comes from the public npm registry. The CompassOne
# client is vendored as the workspace package packages/node-blackpoint (built
# here), so no GitHub Packages token or BuildKit secret is needed.
# See CHANGELOG.GDS.md.
FROM node:26.15.1-alpine AS builder

ARG VERSION="unknown"
ARG COMMIT_SHA="unknown"
ARG BUILD_DATE="unknown"

WORKDIR /app

# Copy package files (root + workspace packages) so `npm ci` can be cached
COPY package*.json ./
COPY packages/node-blackpoint/package.json ./packages/node-blackpoint/

# Install dependencies (ignore scripts to prevent premature builds)
RUN npm ci --ignore-scripts && \
    npm audit signatures

# Copy source code
COPY . .

# Build the vendored client, then the server
RUN npm run build

# Prune dev dependencies in builder stage
RUN npm prune --omit=dev

# Production stage
FROM node:26.15.1-alpine

# Pull patched busybox (1.38.0-r13+) for CVE-2026-124747, CVE-2026-38753,
# CVE-2026-38755 and CVE-2025-60876 (upstream #93)
RUN apk upgrade --no-cache busybox busybox-binsh

WORKDIR /app

# Set production environment
ENV NODE_ENV=production
ENV AUTH_MODE=gateway
ENV MCP_TRANSPORT=http
ENV MCP_HTTP_PORT=8080
# Listen on all container interfaces. With CONDUIT_S2S_SECRET set (how kvm1 runs
# it) every /mcp request must carry a valid X-Gateway-S2S header. With it unset
# the server starts WITHOUT S2S and logs a warning (GDS fork); then set
# AUTH_MODE=env and keep the host port bound to 127.0.0.1.
ENV MCP_HTTP_HOST=0.0.0.0

# Create non-root user
RUN addgroup -g 1001 -S mcp && adduser -u 1001 -S mcp -G mcp

# Copy built application from builder
COPY --from=builder /app/dist ./dist
COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/package.json ./
# node_modules/@gdstechnology/node-blackpoint is a workspace symlink to here
COPY --from=builder /app/packages/node-blackpoint/package.json ./packages/node-blackpoint/
COPY --from=builder /app/packages/node-blackpoint/dist ./packages/node-blackpoint/dist
COPY --from=builder /app/packages/node-blackpoint/LICENSE ./packages/node-blackpoint/

ARG VERSION="unknown"
ARG COMMIT_SHA="unknown"
ARG BUILD_DATE="unknown"

# OCI labels
LABEL org.opencontainers.image.title="blackpoint-mcp"
LABEL org.opencontainers.image.source=https://github.com/GDSTechnology/blackpoint-mcp
LABEL org.opencontainers.image.description="MCP server for Blackpoint Cyber CompassOne (GDS fork of WYRE-AI/blackpoint-mcp)"
LABEL org.opencontainers.image.version="${VERSION}"
LABEL org.opencontainers.image.revision="${COMMIT_SHA}"
LABEL org.opencontainers.image.created="${BUILD_DATE}"
LABEL org.opencontainers.image.licenses="Apache-2.0"
LABEL org.opencontainers.image.vendor="GDS Technology"
LABEL io.modelcontextprotocol.server.name="io.github.GDSTechnology/blackpoint-mcp"

# Switch to non-root user
USER mcp

# Expose HTTP port
EXPOSE 8080

# Health check (GDS: wget, which the alpine base ships; upstream used curl, which it doesn't)
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://127.0.0.1:8080/health || exit 1

# Start the server
CMD ["node", "dist/index.js"]
