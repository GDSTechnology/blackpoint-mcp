/**
 * HTTP startup policy for service-to-service auth.
 *
 * GDS fork: S2S enforcement is CONDITIONAL on CONDUIT_S2S_SECRET.
 *  - Secret set: every /mcp request must carry a valid X-Gateway-S2S header
 *    (src/http.ts), exactly as upstream. This is how kvm1 runs blackpoint,
 *    because Nexus signs its requests.
 *  - Secret unset: the server starts WITHOUT S2S and logs one warning, like
 *    the other GDS MCP images whose callers (n8n, the OpenAI tunnel client)
 *    cannot sign. Upstream v1.2.1 refused to start here unless
 *    MCP_ALLOW_INSECURE_DEV=1; that flag is still accepted but no longer needed.
 *
 * These messages are static. Never interpolate the secret into them.
 */

export const HTTP_S2S_OFF_WARNING =
  'WARNING: CONDUIT_S2S_SECRET is not set, so S2S enforcement is OFF: the HTTP server is starting WITHOUT service-to-service authentication and /mcp accepts unsigned requests. Keep this port reachable only from trusted callers (bind it to 127.0.0.1 on the host), or set CONDUIT_S2S_SECRET to require signed requests.';

export type HttpStartupDecision = { enforceS2s: boolean };

export function evaluateHttpStartup(env: NodeJS.ProcessEnv = process.env): HttpStartupDecision {
  return { enforceS2s: Boolean(env.CONDUIT_S2S_SECRET) };
}

/** Bind address for the HTTP server. Unset or empty stays on loopback. */
export function resolveHttpBindHost(env: NodeJS.ProcessEnv = process.env): string {
  const configured = env.MCP_HTTP_HOST;
  if (configured === undefined || configured === '') {
    return '127.0.0.1';
  }
  return configured;
}
