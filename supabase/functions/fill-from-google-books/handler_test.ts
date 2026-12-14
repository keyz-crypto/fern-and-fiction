// The gap-filling job end to end, offline: Google Books is served from fixtures/, the database is a recorder.
import { assertEquals, assertMatch } from "jsr:@std/assert@1";
import { type Deps, type FillOutcome, type Gap, makeHandler, MAX_LIMIT, parseLimit, QuotaError } from "./handler.ts";
import type { MappedVolume } from "./map.ts";
import { fixture } from "./fixtures.ts";

const GAPS: Gap[] = [
  { isbn13: "9780441172719", slug: "dune" },
  { isbn13: "9781649374042", slug: "fourth-wing" },
];

function fakeDeps(responses: Record<string, string | Error>, overrides: Partial<Deps> = {}) {
  const calls = {
    asked: [] as string[],
    filled: [] as { runId: number; isbn13: string; volume: MappedVolume | null }[],
    finished: [] as { runId: number; error: string | null }[],
    limit: 0,
  };
  const deps: Deps = {
    async googleBooks(isbn13) {
      calls.asked.push(isbn13);
      const r = responses[isbn13];
      if (r instanceof Error) throw r;
      return await fixture(r ?? "volumes-empty");
    },
    gaps(limit) {
      calls.limit = limit;
      return Promise.resolve(GAPS);
    },
    startRun: () => Promise.resolve(9),
    fill(runId, isbn13, volume): Promise<FillOutcome> {
      calls.filled.push({ runId, isbn13, volume });
      const slug = GAPS.find((g) => g.isbn13 === isbn13)!.slug;
      return Promise.resolve(volume === null ? { slug, not_found: true } : { slug, filled: ["description"] });
    },
    finishRun(runId, error) {
      calls.finished.push({ runId, error });
      return Promise.resolve();
    },
    isServiceRole: (req) => req.headers.get("Authorization") === "Bearer service",
    ...overrides,
  };
  return { deps, calls };
}

function post(body?: unknown, auth = "Bearer service"): Request {
  return new Request("http://localhost/fill-from-google-books", {
    method: "POST",
    headers: { Authorization: auth, "Content-Type": "application/json" },
    body: body === undefined ? undefined : typeof body === "string" ? body : JSON.stringify(body),
  });
}

Deno.test("fills what Google has, records what it hasn't, and finishes the run cleanly", async () => {
  const { deps, calls } = fakeDeps({ "9780441172719": "volumes-match", "9781649374042": "volumes-near-match-only" });
  const res = await makeHandler(deps)(post());
  assertEquals(res.status, 200);
  const body = await res.json();
  assertEquals(body.results, [
    { isbn13: "9780441172719", slug: "dune", status: "filled", filled: ["description"] },
    { isbn13: "9781649374042", slug: "fourth-wing", status: "not_found" },
  ]);
  assertEquals(calls.limit, 25);
  assertEquals(calls.filled[0].volume?.id, "TEST-volume-1");
  // A near match is not this book: the database is told Google has nothing, so the edition is marked as checked.
  assertEquals(calls.filled[1].volume, null);
  assertEquals(calls.finished, [{ runId: 9, error: null }]);
});

Deno.test("stops when the quota is used up and says how far it got", async () => {
  const { deps, calls } = fakeDeps({
    "9780441172719": new QuotaError("Google Books quota used up for today"),
    "9781649374042": "volumes-match",
  });
  const body = await (await makeHandler(deps)(post({ limit: 2 }))).json();
  assertEquals(body.results, []);
  assertEquals(body.stopped, "stopped: Google Books quota used up for today");
  assertEquals(calls.asked, ["9780441172719"]);
  assertEquals(calls.finished[0].error, "stopped: Google Books quota used up for today; 2 editions not reached");
});

Deno.test("one failing edition fails alone", async () => {
  const { deps, calls } = fakeDeps({ "9780441172719": new Error("HTTP 503"), "9781649374042": "volumes-empty" });
  const body = await (await makeHandler(deps)(post({}))).json();
  assertEquals(body.results.map((r: { status: string }) => r.status), ["failed", "not_found"]);
  assertMatch(calls.finished[0].error!, /^9780441172719: HTTP 503$/);
});

Deno.test("nothing to do starts no run", async () => {
  const { deps, calls } = fakeDeps({}, { gaps: () => Promise.resolve([]) });
  const body = await (await makeHandler(deps)(post())).json();
  assertEquals(body.run_id, null);
  assertEquals(calls.finished, []);
});

Deno.test("only the service role, only POST, only a sensible limit", async () => {
  const { deps } = fakeDeps({});
  const handler = makeHandler(deps);
  assertEquals((await handler(post(undefined, "Bearer anon"))).status, 403);
  assertEquals((await handler(new Request("http://localhost/", { method: "GET" }))).status, 405);
  assertEquals((await handler(post("{nope"))).status, 400);
  assertEquals(parseLimit({ limit: MAX_LIMIT + 1 }), `limit must be a whole number from 1 to ${MAX_LIMIT}`);
  assertEquals(parseLimit({ limit: 2.5 }), `limit must be a whole number from 1 to ${MAX_LIMIT}`);
  assertEquals(parseLimit([]), "body must be an object");
  assertEquals(parseLimit(null), 25);
  assertEquals(parseLimit({ limit: 3 }), 3);
});
