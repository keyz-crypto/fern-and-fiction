// The gap-filling job without its wiring: Google Books and the database come in as functions, so tests run it
// offline.
//
// POST { "limit": 25 }   (optional; 1-40 editions per call)
// Only the service role may call it. Asks the database which editions still have gaps, looks each one up on Google
// Books by ISBN, and fills what it can. One import run per call; each edition is its own transaction. If Google
// says the quota is used up, the run stops there and says so: the rest wait for the next call.

import { type MappedVolume, mapVolume, volumeFor } from "./map.ts";

export const DEFAULT_LIMIT = 25;
export const MAX_LIMIT = 40;

/** Google Books refused because the day's quota is used up; asking again today won't help. */
export class QuotaError extends Error {}

export interface Gap {
  isbn13: string;
  slug: string;
}

export type FillOutcome = { slug: string; filled: string[] } | { slug: string; not_found: true };

export interface Deps {
  /** GET Google Books' search for one ISBN, as JSON. Throws QuotaError when the quota is used up. */
  googleBooks(isbn13: string): Promise<unknown>;
  gaps(limit: number): Promise<Gap[]>;
  startRun(): Promise<number>;
  fill(runId: number, isbn13: string, volume: MappedVolume | null): Promise<FillOutcome>;
  finishRun(runId: number, error: string | null): Promise<void>;
  /** True when the request carries the service role's key. */
  isServiceRole(req: Request): boolean;
}

export type FillResult =
  | { isbn13: string; slug: string; status: "filled"; filled: string[] }
  | { isbn13: string; slug: string; status: "not_found" }
  | { isbn13: string; slug: string; status: "failed"; error: string };

/** The limit from the request body, or a message saying what is wrong. An empty body means the default. */
export function parseLimit(body: unknown): number | string {
  if (body === null || body === undefined) return DEFAULT_LIMIT;
  if (typeof body !== "object" || Array.isArray(body)) return "body must be an object";
  const limit = (body as { limit?: unknown }).limit;
  if (limit === undefined) return DEFAULT_LIMIT;
  if (typeof limit !== "number" || !Number.isInteger(limit) || limit < 1 || limit > MAX_LIMIT) {
    return `limit must be a whole number from 1 to ${MAX_LIMIT}`;
  }
  return limit;
}

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
}

export function makeHandler(deps: Deps): (req: Request) => Promise<Response> {
  return async (req) => {
    if (req.method !== "POST") return json(405, { error: "use POST" });
    if (!deps.isServiceRole(req)) return json(403, { error: "only the service role can fill" });

    let body: unknown = null;
    const raw = await req.text();
    if (raw.trim() !== "") {
      try {
        body = JSON.parse(raw);
      } catch {
        return json(400, { error: "body is not JSON" });
      }
    }
    const limit = parseLimit(body);
    if (typeof limit === "string") return json(400, { error: limit });

    const gaps = await deps.gaps(limit);
    if (gaps.length === 0) return json(200, { run_id: null, results: [], note: "no editions have gaps to fill" });

    const runId = await deps.startRun();
    const results: FillResult[] = [];
    let stopped: string | null = null;
    try {
      for (const { isbn13, slug } of gaps) {
        try {
          const volume = volumeFor(await deps.googleBooks(isbn13), isbn13);
          const outcome = await deps.fill(runId, isbn13, volume === null ? null : mapVolume(volume));
          results.push("not_found" in outcome
            ? { isbn13, slug: outcome.slug, status: "not_found" }
            : { isbn13, slug: outcome.slug, status: "filled", filled: outcome.filled });
        } catch (e) {
          if (e instanceof QuotaError) {
            stopped = `stopped: ${e.message}`;
            break;
          }
          results.push({ isbn13, slug, status: "failed", error: e instanceof Error ? e.message : String(e) });
        }
      }
    } finally {
      const failures = results.filter((r) => r.status === "failed")
        .map((r) => `${r.isbn13}: ${(r as { error: string }).error}`);
      const unreached = gaps.length - results.length;
      const problems = [
        ...failures,
        ...(stopped ? [stopped] : []),
        ...(unreached > 0 ? [`${unreached} editions not reached`] : []),
      ];
      await deps.finishRun(runId, problems.length === 0 ? null : problems.join("; "));
    }
    return json(200, { run_id: runId, results, ...(stopped ? { stopped } : {}) });
  };
}
