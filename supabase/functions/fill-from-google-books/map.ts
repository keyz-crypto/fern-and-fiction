// Google Books volumes -> the shape public.fill_from_google_books takes.
//
// Honest data: a volume is used only when it lists exactly the ISBN we asked about (Google's search also returns
// near matches), a value Google does not give stays null, and nothing is guessed. A volume's publishedDate is that
// edition's date, never the book's first-publication year, so it fills the edition only.

import { cleanIsbn13, isbn10to13 } from "../import-open-library/map.ts";

export interface GBIdentifier {
  type: string;
  identifier: string;
}

export interface GBVolume {
  id: string;
  volumeInfo?: {
    title?: string;
    publisher?: string;
    publishedDate?: string;
    description?: string;
    pageCount?: number;
    industryIdentifiers?: GBIdentifier[];
    imageLinks?: { smallThumbnail?: string; thumbnail?: string };
    [field: string]: unknown;
  };
  [field: string]: unknown;
}

export interface GBVolumes {
  totalItems?: number;
  items?: GBVolume[];
}

export interface MappedVolume {
  id: string;
  publisher: string | null;
  published_date: string | null;
  page_count: number | null;
  description: string | null;
  cover_url: string | null;
  raw: GBVolume;
}

/** The ISBN-13s a volume lists, its ISBN-10s converted. */
export function isbnsOf(volume: GBVolume): string[] {
  const out: string[] = [];
  for (const id of volume.volumeInfo?.industryIdentifiers ?? []) {
    const isbn = id.type === "ISBN_13" ? cleanIsbn13(id.identifier) : id.type === "ISBN_10" ? isbn10to13(id.identifier) : null;
    if (isbn !== null && !out.includes(isbn)) out.push(isbn);
  }
  return out;
}

/** The volume in a search response that lists exactly this ISBN; null when none does. */
export function volumeFor(response: unknown, isbn13: string): GBVolume | null {
  const items = (response as GBVolumes | null)?.items ?? [];
  return items.find((v) => typeof v?.id === "string" && isbnsOf(v).includes(isbn13)) ?? null;
}

const ENTITIES: Record<string, string> = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'", nbsp: " " };

/** Google's descriptions carry HTML (<p>, <b>, <br>, entities). Plain text, paragraphs kept; null when empty. */
export function plainText(html: string | undefined): string | null {
  if (!html) return null;
  const text = html
    .replace(/<\s*br\s*\/?>/gi, "\n")
    .replace(/<\/\s*(p|div|li)\s*>/gi, "\n\n")
    .replace(/<[^>]*>/g, "")
    .replace(/&(#x[0-9a-f]+|#[0-9]+|[a-z]+);/gi, (whole, name: string) => {
      if (name[0] === "#") {
        const code = name[1] === "x" || name[1] === "X" ? parseInt(name.slice(2), 16) : parseInt(name.slice(1), 10);
        return Number.isFinite(code) && code > 0 && code <= 0x10ffff ? String.fromCodePoint(code) : whole;
      }
      return ENTITIES[name.toLowerCase()] ?? whole;
    })
    .split(/\n{2,}/)
    .map((p) => p.replace(/[ \t\r\n]+/g, " ").trim())
    .filter((p) => p !== "")
    .join("\n\n");
  return text === "" ? null : text;
}

/** Google's cover link over https, without the page-curl effect; null unless it is a books.google.com image. */
export function coverUrl(link: string | undefined): string | null {
  if (!link) return null;
  let url: URL;
  try {
    url = new URL(link);
  } catch {
    return null;
  }
  if (url.hostname !== "books.google.com" || !url.pathname.startsWith("/books/")) return null;
  url.protocol = "https:";
  url.searchParams.delete("edge");
  return url.toString();
}

function text(value: unknown): string | null {
  return typeof value === "string" && value.trim() !== "" ? value.trim() : null;
}

export function mapVolume(volume: GBVolume): MappedVolume {
  const info = volume.volumeInfo ?? {};
  const pages = info.pageCount;
  return {
    id: volume.id,
    publisher: text(info.publisher),
    published_date: text(info.publishedDate),
    page_count: typeof pages === "number" && Number.isInteger(pages) && pages > 0 ? pages : null,
    description: plainText(info.description),
    cover_url: coverUrl(info.imageLinks?.thumbnail ?? info.imageLinks?.smallThumbnail),
    raw: volume,
  };
}
