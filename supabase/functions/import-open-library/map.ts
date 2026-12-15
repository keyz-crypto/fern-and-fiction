// Open Library records -> the book shape public.import_open_library_book takes.
//
// Honest data: a value Open Library does not give stays null. Nothing is guessed: an edition's publish date is not
// a first-publication year, and an ISBN Open Library does not list for the edition is not attached to it.

/** Cottage ids, matching public.genres and the app's Genre raw values. */
export const GENRES = [
  "romance",
  "romantasy",
  "fantasy",
  "mystery",
  "sciFi",
  "literary",
  "horror",
  "historical",
] as const;
export type Genre = typeof GENRES[number];

export interface OLRef {
  key: string;
}
export interface OLText {
  type?: string;
  value: string;
}

export interface OLEdition {
  key: string;
  title?: string;
  isbn_13?: string[];
  isbn_10?: string[];
  publishers?: string[];
  publish_date?: string;
  number_of_pages?: number;
  languages?: OLRef[];
  covers?: number[];
  works?: OLRef[];
  authors?: OLRef[];
  [field: string]: unknown;
}

export interface OLWork {
  key: string;
  title?: string;
  subtitle?: string;
  first_publish_date?: string;
  description?: string | OLText;
  authors?: { author: OLRef }[];
  [field: string]: unknown;
}

export interface OLAuthor {
  key: string;
  name?: string;
  [field: string]: unknown;
}

export interface MappedBook {
  work: {
    key: string;
    title: string;
    subtitle: string | null;
    first_published_year: number | null;
    description: string | null;
  };
  edition: {
    key: string;
    isbn13: string | null;
    title: string | null;
    publisher: string | null;
    published_date: string | null;
    page_count: number | null;
    language: string | null;
    cover_id: number | null;
  };
  authors: { key: string; name: string }[];
  raw: { edition: OLEdition; work: OLWork; authors: OLAuthor[]; search: OLSearchDoc | null };
}

/** One document from Open Library's search, asked for only its first-publication year. */
export interface OLSearchDoc {
  key: string;
  first_publish_year?: number;
  [field: string]: unknown;
}

/** The search path that finds a work's first-publication year (work records usually leave it out). */
export function searchPath(workKey: string): string {
  const q = encodeURIComponent(`key:/works/${workKey}`);
  return `/search.json?q=${q}&fields=key,first_publish_year&limit=1`;
}

/** The search document for this work from a search response, or null. */
export function searchDocFor(response: unknown, workKey: string): OLSearchDoc | null {
  const docs = (response as { docs?: unknown })?.docs;
  if (!Array.isArray(docs)) return null;
  return (docs as OLSearchDoc[]).find((d) => d?.key === `/works/${workKey}`) ?? null;
}

/** A record that can't become a book. The message says which field and why. */
export class MappingError extends Error {
  override name = "MappingError";
}

export function isValidIsbn13(isbn: string): boolean {
  if (!/^97[89][0-9]{10}$/.test(isbn)) return false;
  let sum = 0;
  for (let i = 0; i < 13; i++) sum += Number(isbn[i]) * (i % 2 === 0 ? 1 : 3);
  return sum % 10 === 0;
}

/** "978-0-441-17271-9" -> "9780441172719"; null unless it is a valid ISBN-13. */
export function cleanIsbn13(raw: string): string | null {
  const isbn = raw.replace(/[\s-]/g, "");
  return isValidIsbn13(isbn) ? isbn : null;
}

/** A valid ISBN-10 as its ISBN-13 (978 prefix); null if the ISBN-10 is not valid. */
export function isbn10to13(raw: string): string | null {
  const isbn = raw.replace(/[\s-]/g, "").toUpperCase();
  if (!/^[0-9]{9}[0-9X]$/.test(isbn)) return null;
  let sum = 0;
  for (let i = 0; i < 10; i++) sum += (isbn[i] === "X" ? 10 : Number(isbn[i])) * (10 - i);
  if (sum % 11 !== 0) return null;
  const body = "978" + isbn.slice(0, 9);
  let s = 0;
  for (let i = 0; i < 12; i++) s += Number(body[i]) * (i % 2 === 0 ? 1 : 3);
  return body + ((10 - (s % 10)) % 10);
}

/** Every ISBN-13 Open Library lists for the edition, ISBN-10s included as their ISBN-13. */
export function editionIsbn13s(edition: OLEdition): string[] {
  const all = [
    ...(edition.isbn_13 ?? []).map(cleanIsbn13),
    ...(edition.isbn_10 ?? []).map(isbn10to13),
  ];
  return [...new Set(all.filter((i): i is string => i !== null))];
}

/** "/works/OL893414W" -> "OL893414W", checked against the kind of key expected. */
export function keyId(key: string | undefined, kind: "W" | "M" | "A"): string | null {
  const id = key?.split("/").pop() ?? "";
  return new RegExp(`^OL[0-9]+${kind}$`).test(id) ? id : null;
}

/** Trimmed text, or null when blank or not text. */
export function text(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const t = value.trim();
  return t === "" ? null : t;
}

/** Open Library descriptions are a string or { type, value }; line endings become \n. */
export function description(value: unknown): string | null {
  const raw = typeof value === "object" && value !== null && "value" in value
    ? (value as OLText).value
    : value;
  const t = text(raw);
  return t === null ? null : t.replace(/\r\n?/g, "\n");
}

/** The four-digit year in "1965", "August 1, 1965" or "c1965"; null when there is none. */
export function year(value: unknown): number | null {
  const t = text(value);
  const match = t?.match(/(?<![0-9])([0-9]{4})(?![0-9])/);
  if (!match) return null;
  const y = Number(match[1]);
  return y >= 1 && y <= 2100 ? y : null;
}

function positiveInt(value: unknown): number | null {
  return typeof value === "number" && Number.isInteger(value) && value > 0 ? value : null;
}

/** The work key an edition belongs to. */
export function workKeyOf(edition: OLEdition): string {
  const id = keyId(edition.works?.[0]?.key, "W");
  if (id === null) throw new MappingError(`edition ${edition.key} names no Open Library work`);
  return id;
}

/**
 * Author keys in credit order. Open Library work records sometimes list an audiobook narrator, a translator or an
 * illustrator as an author (The Name of the Wind lists its illustrator), and editions add editors and the writers
 * of introductions. So: the work's authors that this edition also credits; when it credits none of them (it lists
 * no authors, or points to a duplicate author record), only the work's first author, because a missing co-author is
 * better than a wrong one. A work with no authors falls back to the edition's list.
 */
export function authorKeysOf(work: OLWork, edition: OLEdition): string[] {
  const ids = (keys: (string | undefined)[]) =>
    [...new Set(keys.map((k) => keyId(k, "A")).filter((k): k is string => k !== null))];
  const fromWork = ids((work.authors ?? []).map((a) => a.author?.key));
  const fromEdition = ids((edition.authors ?? []).map((a) => a.key));
  if (fromWork.length === 0) return fromEdition;
  const credited = fromWork.filter((k) => fromEdition.includes(k));
  return credited.length > 0 ? credited : fromWork.slice(0, 1);
}

/**
 * Builds the book for one requested ISBN from the edition Open Library returned for it, the edition's work and the
 * work's authors (fetched by authorKeysOf, in that order), and the work's search document when the work record
 * gives no year: Open Library's search works out the first-publication year from all the work's editions.
 */
export function mapBook(
  requestedIsbn: string,
  edition: OLEdition,
  work: OLWork,
  authors: OLAuthor[],
  search: OLSearchDoc | null = null,
): MappedBook {
  const editionKey = keyId(edition.key, "M");
  if (editionKey === null) throw new MappingError(`"${edition.key}" is not an Open Library edition key`);
  const workKey = keyId(work.key, "W");
  if (workKey === null || workKey !== workKeyOf(edition)) {
    throw new MappingError(`work ${work.key} is not the work edition ${edition.key} names`);
  }
  const title = text(work.title) ?? text(edition.title);
  if (title === null) throw new MappingError(`work ${workKey} has no title`);

  const mappedAuthors = authors.map((a) => {
    const key = keyId(a.key, "A");
    const name = text(a.name);
    if (key === null || name === null) throw new MappingError(`author ${a.key} has no key or no name`);
    return { key, name };
  });

  const isbn = cleanIsbn13(requestedIsbn);
  // "/languages/eng" -> "eng" (MARC language code).
  const languageKey = edition.languages?.[0]?.key ?? "";
  const language = /^\/languages\/[a-z]{3}$/.test(languageKey) ? languageKey.slice("/languages/".length) : null;

  return {
    work: {
      key: workKey,
      title,
      subtitle: text(work.subtitle),
      first_published_year: year(work.first_publish_date) ??
        (search?.key === work.key ? year(String(search.first_publish_year ?? "")) : null),
      description: description(work.description),
    },
    edition: {
      key: editionKey,
      isbn13: isbn !== null && editionIsbn13s(edition).includes(isbn) ? isbn : null,
      title: text(edition.title),
      publisher: (edition.publishers ?? []).map(text).find((p) => p !== null) ?? null,
      published_date: text(edition.publish_date),
      page_count: positiveInt(edition.number_of_pages),
      language,
      cover_id: (edition.covers ?? []).map(positiveInt).find((c) => c !== null) ?? null,
    },
    authors: mappedAuthors,
    raw: { edition, work, authors, search },
  };
}
