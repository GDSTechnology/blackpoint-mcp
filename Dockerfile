FROM node:26-alpine AS builder

WORKDIR /app

# Copy package files
COPY package*.json ./

# GitHub Packages auth comes in as a BuildKit secret (the release workflow
# passes --secret id=npmrc) so the token never lands in a layer or in image
# metadata. Local builds: --secret id=npmrc,src=$HOME/.npmrc
# Install dependencies (ignore scripts to prevent premature builds)
RUN --mount=type=secret,id=npmrc,target=/root/.npmrc npm ci --ignore-scripts

# Copy source code
COPY . .

# Build the application
RUN npm run build

# Prune dev dependencies in builder stage (has auth)
RUN npm prune --omit=dev

# Production stage
FROM node:26-alpine

# Pull patched busybox (1.38.0-r13+) for CVE-2026-124747, CVE-2026-38753,
# CVE-2026-38755 and CVE-2025-60876; the node:26-alpine base still ships 1.38.0-r9
RUN apk upgrade --no-cache busybox busybox-binsh

WORKDIR /app

# Set production environment
ENV NODE_ENV=production
ENV AUTH_MODE=gateway
ENV MCP_TRANSPORT=http
ENV MCP_HTTP_PORT=8080
# Listen on all container interfaces. Startup still refuses to run unless
# CONDUIT_S2S_SECRET is set; do not publish this port beyond the host loopback.
ENV MCP_HTTP_HOST=0.0.0.0

# Create non-root user
RUN addgroup -g 1001 -S mcp && adduser -u 1001 -S mcp -G mcp

# Copy built application from builder
COPY --from=builder /app/dist ./dist
COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/package.json ./

# Add OCI labels for GHCR repository linking
LABEL org.opencontainers.image.source=https://github.com/WYRE-AI/blackpoint-mcp
LABEL org.opencontainers.image.description="MCP server for Blackpoint Cyber CompassOne"
LABEL org.opencontainers.image.version="0.1.0"
LABEL io.modelcontextprotocol.server.name="io.github.WYRE-AI/blackpoint-mcp"

# Switch to non-root user
USER mcp

# Expose HTTP port
EXPOSE 8080

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD curl -f http://localhost:8080/ || exit 1

# Start the server
CMD ["node", "dist/index.js"]