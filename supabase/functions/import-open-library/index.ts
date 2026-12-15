// import-open-library Edge Function: wires handler.ts to Open Library and the database.
//
// Call it with a secret key (sb_secret_..., or the legacy service_role key), never from the app:
//   curl -X POST "$SUPABASE_URL/functions/v1/import-open-library" \
//     -H "apikey: $SUPABASE_SECRET_KEY" -H "Content-Type: application/json" \
//     -d '{"books":[{"isbn13":"9780441172719","genre":"sciFi"}]}'

import { createClient } from "npm:@supabase/supabase-js@2";
import { databaseKey, hasSecretKey, secretKeys } from "../_shared/keys.ts";
import { makeHandler } from "./handler.ts";

const OPEN_LIBRARY = "https://openlibrary.org";
// Open Library asks API clients to identify themselves; identified clients may make 3 requests a second.
const USER_AGENT = "FernFiction-import/0.1 (+https://github.com/keyz-crypto/fern-and-fiction)";
const SPACING_MS = 350;

const url = Deno.env.get("SUPABASE_URL")!;
const keys = secretKeys((name) => Deno.env.get(name));
const db = createClient(url, databaseKey((name) => Deno.env.get(name)), { auth: { persistSession: false } });

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
let lastRequest = 0;

async function openLibrary(path: string): Promise<unknown | null> {
  for (let attempt = 1; ; attempt++) {
    const wait = lastRequest + SPACING_MS - Date.now();
    if (wait > 0) await sleep(wait);
    lastRequest = Date.now();

    const res = await fetch(`${OPEN_LIBRARY}${path}`, {
      headers: { "User-Agent": USER_AGENT, Accept: "application/json" },
      redirect: "follow",
      signal: AbortSignal.timeout(15_000),
    });
    if (res.status === 404) {
      await res.body?.cancel();
      return null;
    }
    if (res.ok) return await res.json();
    await res.body?.cancel();
    if ((res.status === 429 || res.status >= 500) && attempt < 3) {
      await sleep(1_000 * 2 ** attempt);
      continue;
    }
    throw new Error(`Open Library ${path}: HTTP ${res.status}`);
  }
}

Deno.serve(makeHandler({
  openLibrary,
  isServiceRole: (req) => hasSecretKey(req, keys),
  async startRun() {
    const { data, error } = await db.from("import_runs").insert({ provider: "open_library" }).select("id").single();
    if (error) throw new Error(`could not start the import run: ${error.message}`);
    return data.id as number;
  },
  async importBook(runId, genre, book) {
    const { data, error } = await db.rpc("import_open_library_book", {
      p_run_id: runId,
      p_genre: genre,
      p_book: book,
    });
    if (error) throw new Error(error.message);
    return data as { slug: string };
  },
  async finishRun(runId, error) {
    const { error: dbError } = await db.from("import_runs")
      .update({ status: error === null ? "succeeded" : "failed", finished_at: new Date().toISOString(), error })
      .eq("id", runId);
    if (dbError) throw new Error(`could not finish import run ${runId}: ${dbError.message}`);
  },
}));
