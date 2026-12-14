// The import job without its wiring: Open Library and the database come in as functions, so tests run it offline.
//
// POST { "books": [ { "isbn13": "9780441172719", "genre": "sciFi" }, ... ] }   (1-25 books per call)
// Only the service role may call it. One import run per call; each book is its own transaction, so one bad record
// fails that book alone. The response lists what happened to every book.

import {
  authorKeysOf,
  cleanIsbn13,
  GENRES,
  type Genre,
  mapBook,
  MappingError,
  searchDocFor,
  searchPath,
  workKeyOf,
  year,
} from "./map.ts";
import type { MappedBook, OLAuthor, OLEdition, OLSearchDoc, OLWork } from "./map.ts";

export const MAX_BOOKS = 25;

export interface Deps {
  /** GET an Open Library path ("/isbn/9780441172719.json") as JSON; null when Open Library has no such record. */
  openLibrary(path: string): Promise<unknown | null>;
  startRun(): Promise<number>;
  importBook(runId: number, genre: Genre, book: MappedBook): Promise<{ slug: string }>;
  finishRun(runId: number, error: string | null): Promise<void>;
  /** True when the request carries the service role's key. */
  isServiceRole(req: Request): boolean;
}

export interface BookRequest {
  isbn13: string;
  genre: Genre;
}

export type BookResult =
  | { isbn13: string; status: "imported"; slug: string }
  | { isbn13: string; status: "not_found" }
  | { isbn13: string; status: "failed"; error: string };

/** Checks the request body; returns the books or a message saying what is wrong. */
export function parseRequest(body: unknown): BookRequest[] | string {
  const books = (body as { books?: unknown })?.books;
  if (!Array.isArray(books) || books.length === 0) return "books must be a non-empty list";
  if (books.length > MAX_BOOKS) return `at most ${MAX_BOOKS} books per call`;
  const seen = new Set<string>();
  const out: BookRequest[] = [];
  for (const [i, b] of books.entries()) {
    const isbn = typeof b?.isbn13 === "string" ? cleanIsbn13(b.isbn13) : null;
    if (isbn === null) return `books[${i}].isbn13 is not a valid ISBN-13`;
    if (!(GENRES as readonly string[]).includes(b?.genre)) return `books[${i}].genre is not a cottage`;
    if (seen.has(isbn)) return `books[${i}] repeats ISBN ${isbn}`;
    seen.add(isbn);
    out.push({ isbn13: isbn, genre: b.genre });
  }
  return out;
}

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
}

/** Fetches and maps one book; null when Open Library has no edition for the ISBN. */
export async function fetchBook(deps: Deps, isbn13: string): Promise<MappedBook | null> {
  const edition = await deps.openLibrary(`/isbn/${isbn13}.json`) as OLEdition | null;
  if (edition === null) return null;
  const workKey = workKeyOf(edition);
  const work = await deps.openLibrary(`/works/${workKey}.json`) as OLWork | null;
  if (work === null) throw new MappingError(`work ${workKey} of edition ${edition.key} is missing`);
  const authors: OLAuthor[] = [];
  for (const key of authorKeysOf(work, edition)) {
    const author = await deps.openLibrary(`/authors/${key}.json`) as OLAuthor | null;
    if (author === null) throw new MappingError(`author ${key} of work ${workKey} is missing`);
    authors.push(author);
  }
  // Only when the work record has no year. A failed search leaves the year missing; it is not worth the book.
  let search: OLSearchDoc | null = null;
  if (year(work.first_publish_date) === null) {
    try {
      search = searchDocFor(await deps.openLibrary(searchPath(workKey)), workKey);
    } catch {
      search = null;
    }
  }
  return mapBook(isbn13, edition, work, authors, search);
}

export function makeHandler(deps: Deps): (req: Request) => Promise<Response> {
  return async (req) => {
    if (req.method !== "POST") return json(405, { error: "use POST" });
    if (!deps.isServiceRole(req)) return json(403, { error: "only the service role can import" });

    let body: unknown;
    try {
      body = await req.json();
    } catch {
      return json(400, { error: "body is not JSON" });
    }
    const books = parseRequest(body);
    if (typeof books === "string") return json(400, { error: books });

    const runId = await deps.startRun();
    const results: BookResult[] = [];
    try {
      for (const { isbn13, genre } of books) {
        try {
          const book = await fetchBook(deps, isbn13);
          if (book === null) {
            results.push({ isbn13, status: "not_found" });
            continue;
          }
          const { slug } = await deps.importBook(runId, genre, book);
          results.push({ isbn13, status: "imported", slug });
        } catch (e) {
          results.push({ isbn13, status: "failed", error: e instanceof Error ? e.message : String(e) });
        }
      }
    } finally {
      const problems = results.filter((r) => r.status !== "imported");
      const unfinished = books.length - results.length;
      const error = problems.length === 0 && unfinished === 0 ? null : [
        ...problems.map((r) => `${r.isbn13}: ${r.status === "failed" ? r.error : "not on Open Library"}`),
        ...(unfinished > 0 ? [`${unfinished} books not reached`] : []),
      ].join("; ");
      await deps.finishRun(runId, error);
    }
    return json(200, { run_id: runId, results });
  };
}
