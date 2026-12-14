// The import job end to end, offline: Open Library is served from fixtures/, the database is a recorder.
import { assertEquals, assertMatch } from "jsr:@std/assert@1";
import { type Deps, makeHandler, MAX_BOOKS, parseRequest } from "./handler.ts";
import { type Genre, type MappedBook, searchPath } from "./map.ts";
import { fixture } from "./fixtures.ts";

const ROUTES: Record<string, string> = {
  "/isbn/9780441172719.json": "edition-9780441172719",
  "/works/OL893414W.json": "work-OL893414W",
  "/authors/OL79034A.json": "author-OL79034A",
  [searchPath("OL893414W")]: "search-OL893414W",
  "/isbn/9781649374042.json": "edition-9781649374042",
  "/works/OL29226517W.json": "work-OL29226517W",
  "/authors/OL7825177A.json": "author-OL7825177A",
  [searchPath("OL29226517W")]: "search-OL29226517W",
};

function fakeDeps(overrides: Partial<Deps> = {}) {
  const calls = {
    paths: [] as string[],
    imported: [] as { runId: number; genre: Genre; book: MappedBook }[],
    finished: [] as { runId: number; error: string | null }[],
  };
  const deps: Deps = {
    async openLibrary(path) {
      calls.paths.push(path);
      return path in ROUTES ? await fixture(ROUTES[path]) : null;
    },
    startRun: () => Promise.resolve(7),
    importBook(runId, genre, book) {
      calls.imported.push({ runId, genre, book });
      return Promise.resolve({ slug: book.work.title.toLowerCase().replace(/ /g, "-") });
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

function post(body: unknown, auth = "Bearer service"): Request {
  return new Request("http://localhost/import-open-library", {
    method: "POST",
    headers: { Authorization: auth, "Content-Type": "application/json" },
    body: typeof body === "string" ? body : JSON.stringify(body),
  });
}

Deno.test("imports each book, reports a missing ISBN, and finishes the run with what went wrong", async () => {
  const { deps, calls } = fakeDeps();
  const res = await makeHandler(deps)(post({
    books: [
      { isbn13: "9780441172719", genre: "sciFi" },
      { isbn13: "978-0-306-40615-7", genre: "literary" },
      { isbn13: "9781649374042", genre: "romantasy" },
    ],
  }));
  assertEquals(res.status, 200);
  assertEquals(await res.json(), {
    run_id: 7,
    results: [
      { isbn13: "9780441172719", status: "imported", slug: "dune" },
      { isbn13: "9780306406157", status: "not_found" },
      { isbn13: "9781649374042", status: "imported", slug: "fourth-wing" },
    ],
  });
  assertEquals(calls.paths, [
    "/isbn/9780441172719.json",
    "/works/OL893414W.json",
    "/authors/OL79034A.json",
    searchPath("OL893414W"),
    "/isbn/9780306406157.json",
    "/isbn/9781649374042.json",
    "/works/OL29226517W.json",
    "/authors/OL7825177A.json",
    searchPath("OL29226517W"),
  ]);
  assertEquals(calls.imported.map((c) => [c.runId, c.genre, c.book.edition.key, c.book.work.first_published_year]), [
    [7, "sciFi", "OL22597282M", 1965],
    [7, "romantasy", "OL39767438M", 2023],
  ]);
  assertEquals(calls.finished, [{ runId: 7, error: "9780306406157: not on Open Library" }]);
});

Deno.test("a book the database refuses fails alone; the rest still import", async () => {
  const { deps, calls } = fakeDeps({
    importBook: (_run, _genre, book) =>
      book.work.key === "OL893414W"
        ? Promise.reject(new Error("edition OL22597282M is held under a different work"))
        : Promise.resolve({ slug: "fourth-wing" }),
  });
  const res = await makeHandler(deps)(post({
    books: [{ isbn13: "9780441172719", genre: "sciFi" }, { isbn13: "9781649374042", genre: "romantasy" }],
  }));
  const { results } = await res.json();
  assertEquals(results.map((r: { status: string }) => r.status), ["failed", "imported"]);
  assertMatch(calls.finished[0].error ?? "", /^9780441172719: edition OL22597282M is held under a different work$/);
});

Deno.test("a successful run finishes with no error", async () => {
  const { deps, calls } = fakeDeps();
  await makeHandler(deps)(post({ books: [{ isbn13: "9780441172719", genre: "sciFi" }] }));
  assertEquals(calls.finished, [{ runId: 7, error: null }]);
});

Deno.test("only the service role, only POST, only well-formed books", async () => {
  const { deps, calls } = fakeDeps();
  const handle = makeHandler(deps);
  const ok = { books: [{ isbn13: "9780441172719", genre: "sciFi" }] };
  assertEquals((await handle(post(ok, "Bearer anon"))).status, 403);
  assertEquals((await handle(post(ok, ""))).status, 403);
  assertEquals((await handle(new Request("http://localhost/", { method: "GET" }))).status, 405);
  assertEquals((await handle(post("not json"))).status, 400);
  assertEquals((await handle(post({ books: [] }))).status, 400);
  assertEquals(calls.paths, [], "nothing is fetched for a refused request");
  assertEquals(calls.finished, [], "no run is started for a refused request");
});

Deno.test("parseRequest says what is wrong", () => {
  const book = (isbn13: unknown, genre: unknown) => ({ isbn13, genre });
  assertEquals(parseRequest({}), "books must be a non-empty list");
  assertEquals(parseRequest({ books: [book("9780306406158", "sciFi")] }), "books[0].isbn13 is not a valid ISBN-13");
  assertEquals(parseRequest({ books: [book("9780306406157", "youngAdult")] }), "books[0].genre is not a cottage");
  assertEquals(
    parseRequest({ books: [book("9780306406157", "sciFi"), book("978-0-306-40615-7", "fantasy")] }),
    "books[1] repeats ISBN 9780306406157",
  );
  assertEquals(
    parseRequest({ books: Array.from({ length: MAX_BOOKS + 1 }, () => book("9780306406157", "sciFi")) }),
    `at most ${MAX_BOOKS} books per call`,
  );
  assertEquals(parseRequest({ books: [book("978-0-306-40615-7", "literary")] }), [
    { isbn13: "9780306406157", genre: "literary" },
  ]);
});

Deno.test("a failed year search leaves the year missing and still imports the book", async () => {
  const { deps, calls } = fakeDeps();
  const plain = deps.openLibrary;
  deps.openLibrary = (path) => path.startsWith("/search.json") ? Promise.reject(new Error("HTTP 503")) : plain(path);
  const res = await makeHandler(deps)(post({ books: [{ isbn13: "9780441172719", genre: "sciFi" }] }));
  assertEquals((await res.json()).results[0].status, "imported");
  assertEquals(calls.imported[0].book.work.first_published_year, null);
});
