// fill-from-google-books Edge Function: wires handler.ts to Google Books and the database.
//
// Needs a Google Books API key in the function's secrets (Google allows no requests without one):
//   npx -y supabase@3.6.0 secrets set GOOGLE_BOOKS_API_KEY=...
// Call it with the service role key, never from the app:
//   curl -X POST "$SUPABASE_URL/functions/v1/fill-from-google-books" \
//     -H "Authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY" -H "Content-Type: application/json" -d '{"limit":25}'

import { createClient } from "npm:@supabase/supabase-js@2";
import { type Gap, makeHandler, QuotaError } from "./handler.ts";

const GOOGLE_BOOKS = "https://www.googleapis.com/books/v1/volumes";
const SPACING_MS = 250;

const url = Deno.env.get("SUPABASE_URL")!;
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const apiKey = Deno.env.get("GOOGLE_BOOKS_API_KEY") ?? "";
const db = createClient(url, serviceKey, { auth: { persistSession: false } });

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
let lastRequest = 0;

async function googleBooks(isbn13: string): Promise<unknown> {
  for (let attempt = 1; ; attempt++) {
    const wait = lastRequest + SPACING_MS - Date.now();
    if (wait > 0) await sleep(wait);
    lastRequest = Date.now();

    const query = new URLSearchParams({ q: `isbn:${isbn13}`, key: apiKey });
    const res = await fetch(`${GOOGLE_BOOKS}?${query}`, {
      headers: { Accept: "application/json" },
      signal: AbortSignal.timeout(15_000),
    });
    if (res.ok) return await res.json();
    const text = await res.text();
    // 429 is either a burst limit (worth one wait) or the day's quota (not worth any).
    if (res.status === 429) {
      if (/1\/d\//.test(text) || attempt >= 2) throw new QuotaError("Google Books quota used up for today");
      await sleep(2_000);
      continue;
    }
    if (res.status >= 500 && attempt < 3) {
      await sleep(1_000 * 2 ** attempt);
      continue;
    }
    throw new Error(`Google Books isbn:${isbn13}: HTTP ${res.status}`);
  }
}

/** Compares in constant time, so the key can't be guessed from response timing. */
function sameSecret(a: string, b: string): boolean {
  const x = new TextEncoder().encode(a);
  const y = new TextEncoder().encode(b);
  let diff = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  return diff === 0;
}

const handler = makeHandler({
  googleBooks,
  isServiceRole: (req) => sameSecret(req.headers.get("Authorization") ?? "", `Bearer ${serviceKey}`),
  async gaps(limit) {
    const { data, error } = await db.rpc("google_books_gaps", { p_limit: limit });
    if (error) throw new Error(`could not list gaps: ${error.message}`);
    return data as Gap[];
  },
  async startRun() {
    const { data, error } = await db.from("import_runs").insert({ provider: "google_books" }).select("id").single();
    if (error) throw new Error(`could not start the import run: ${error.message}`);
    return data.id as number;
  },
  async fill(runId, isbn13, volume) {
    const { data, error } = await db.rpc("fill_from_google_books", {
      p_run_id: runId,
      p_isbn13: isbn13,
      p_volume: volume,
    });
    if (error) throw new Error(error.message);
    return data;
  },
  async finishRun(runId, error) {
    const { error: dbError } = await db.from("import_runs")
      .update({ status: error === null ? "succeeded" : "failed", finished_at: new Date().toISOString(), error })
      .eq("id", runId);
    if (dbError) throw new Error(`could not finish import run ${runId}: ${dbError.message}`);
  },
});

Deno.serve((req) =>
  apiKey === ""
    ? new Response(JSON.stringify({ error: "set the GOOGLE_BOOKS_API_KEY secret first" }), {
      status: 503,
      headers: { "Content-Type": "application/json" },
    })
    : handler(req)
);
