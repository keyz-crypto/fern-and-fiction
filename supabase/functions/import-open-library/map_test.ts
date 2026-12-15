// Mapping tests against real Open Library records (fixtures/, fetched 13 Dec 2026). Run: deno test --allow-read
import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import {
  authorKeysOf,
  cleanIsbn13,
  description,
  editionIsbn13s,
  isbn10to13,
  keyId,
  mapBook,
  MappingError,
  type OLAuthor,
  type OLEdition,
  type OLWork,
  type OLSearchDoc,
  searchDocFor,
  searchPath,
  workKeyOf,
  year,
} from "./map.ts";
import { fixture } from "./fixtures.ts";

async function load(isbn: string, workKey: string, authorKey: string) {
  return {
    edition: await fixture<OLEdition>(`edition-${isbn}`),
    work: await fixture<OLWork>(`work-${workKey}`),
    author: await fixture<OLAuthor>(`author-${authorKey}`),
  };
}

Deno.test("Dune: ISBN-10 only edition, plain-string description, no first-publication year", async () => {
  const { edition, work, author } = await load("9780441172719", "OL893414W", "OL79034A");
  assertEquals(workKeyOf(edition), "OL893414W");
  assertEquals(authorKeysOf(work, edition), ["OL79034A"]);

  const book = mapBook("978-0-441-17271-9", edition, work, [author]);
  assertEquals(book.work.key, "OL893414W");
  assertEquals(book.work.title, "Dune");
  assertEquals(book.work.subtitle, null);
  assertEquals(book.work.first_published_year, null, "the 1987 edition date is not the year Dune came out");
  assertEquals(book.work.description?.startsWith("Set on the desert planet Arrakis"), true);
  assertEquals(book.work.description?.includes("\r"), false);
  assertEquals(book.edition, {
    key: "OL22597282M",
    isbn13: "9780441172719",
    title: "Dune",
    publisher: "Ace Books",
    published_date: "1987",
    page_count: 535,
    language: "eng",
    cover_id: 15166231,
  });
  assertEquals(book.authors, [{ key: "OL79034A", name: "Frank Herbert" }]);
  assertEquals(book.raw, { edition, work, authors: [author], search: null });
});

Deno.test("Fourth Wing: ISBN-13 listed, text-object description, placeholder cover skipped", async () => {
  const { edition, work, author } = await load("9781649374042", "OL29226517W", "OL7825177A");
  const book = mapBook("9781649374042", edition, work, [author]);
  assertEquals(book.work.title, "Fourth Wing");
  assertEquals(book.work.description?.startsWith("Twenty-year-old Violet Sorrengail"), true);
  assertEquals(book.edition.isbn13, "9781649374042");
  assertEquals(book.edition.publisher, "Entangled Publishing, LLC");
  assertEquals(book.edition.page_count, 517);
  assertEquals(book.edition.cover_id, 14605482);
  assertEquals(book.authors, [{ key: "OL7825177A", name: "Rebecca Yarros" }]);
});

Deno.test("an ISBN Open Library does not list for the edition is not attached to it", async () => {
  const { edition, work, author } = await load("9781649374042", "OL29226517W", "OL7825177A");
  assertEquals(mapBook("9780306406157", edition, work, [author]).edition.isbn13, null);
});

Deno.test("records that can't become a book are refused", async () => {
  const { edition, work, author } = await load("9780441172719", "OL893414W", "OL79034A");
  assertThrows(() => mapBook("9780441172719", edition, { ...work, key: "/works/OL1W" }, [author]), MappingError);
  assertThrows(() => mapBook("9780441172719", { ...edition, works: [] }, work, [author]), MappingError);
  assertEquals(mapBook("9780441172719", edition, { ...work, title: "  " }, [author]).work.title, "Dune",
    "a blank work title falls back to the edition's");
  assertThrows(
    () => mapBook("9780441172719", { ...edition, title: undefined }, { ...work, title: "  " }, [author]),
    MappingError,
  );
  assertThrows(() => mapBook("9780441172719", edition, work, [{ ...author, name: undefined }]), MappingError);
  assertThrows(() => mapBook("9780441172719", { ...edition, key: "/works/OL1W" }, work, [author]), MappingError);
});

Deno.test("missing edition details stay missing", async () => {
  const { edition, work, author } = await load("9780441172719", "OL893414W", "OL79034A");
  const bare: OLEdition = { key: edition.key, works: edition.works, isbn_10: edition.isbn_10 };
  assertEquals(mapBook("9780441172719", bare, work, [author]).edition, {
    key: "OL22597282M",
    isbn13: "9780441172719",
    title: null,
    publisher: null,
    published_date: null,
    page_count: null,
    language: null,
    cover_id: null,
  });
});

// Author lists as Open Library had them on 14 Dec 2026 for books in admin/launch-set.tsv.
Deno.test("authors: only people the edition credits, never narrators, translators, illustrators or editors", () => {
  const work = (...keys: string[]) =>
    ({ key: "/works/OL1W", authors: keys.map((k) => ({ author: { key: `/authors/${k}` } })) }) as OLWork;
  const edition = (...keys: string[]) =>
    ({ key: "/books/OL1M", authors: keys.map((k) => ({ key: `/authors/${k}` })) }) as OLEdition;

  // The Name of the Wind: the work adds the illustrator; the edition credits Patrick Rothfuss alone.
  assertEquals(authorKeysOf(work("OL2830895A", "OL9118672A"), edition("OL2830895A")), ["OL2830895A"]);
  // Jane Eyre: the edition adds an editor; the work credits Charlotte Brontë alone.
  assertEquals(authorKeysOf(work("OL113362A"), edition("OL113362A", "OL8548181A")), ["OL113362A"]);
  // Twin Crowns: two real authors, credited by both; the work's order wins.
  assertEquals(
    authorKeysOf(work("OL7614642A", "OL7635160A"), edition("OL7635160A", "OL7614642A")),
    ["OL7614642A", "OL7635160A"],
  );
  // Get a Life, Chloe Brown: the work adds the audiobook narrator and the edition lists nobody: first author only.
  assertEquals(authorKeysOf(work("OL7741087A", "OL7920548A"), edition()), ["OL7741087A"]);
  // The Hating Game: the edition points to a duplicate author record: the work's author.
  assertEquals(authorKeysOf(work("OL7609060A"), edition("OL7634007A")), ["OL7609060A"]);
  // A work with no authors: the edition's list.
  assertEquals(authorKeysOf(work(), edition("OL1A", "OL2A")), ["OL1A", "OL2A"]);
  // Repeated and malformed keys are dropped.
  assertEquals(authorKeysOf(work("OL1A", "OL1A", "nonsense"), edition("OL1A")), ["OL1A"]);
});

Deno.test("ISBNs", () => {
  assertEquals(cleanIsbn13("978-0-306-40615-7"), "9780306406157");
  assertEquals(cleanIsbn13("9780306406158"), null);
  assertEquals(isbn10to13("0-306-40615-2"), "9780306406157");
  assertEquals(isbn10to13("0-9752298-0-X"), "9780975229804");
  assertEquals(isbn10to13("0306406153"), null);
  assertEquals(editionIsbn13s({ key: "/books/OL1M", isbn_10: ["0306406152"], isbn_13: ["9780306406157", "junk"] }), [
    "9780306406157",
  ]);
});

Deno.test("keys, years and descriptions", () => {
  assertEquals(keyId("/works/OL893414W", "W"), "OL893414W");
  assertEquals(keyId("/works/OL893414W", "M"), null);
  assertEquals(keyId(undefined, "A"), null);
  assertEquals(year("1965"), 1965);
  assertEquals(year("August 1, 1965"), 1965);
  assertEquals(year("c1965"), 1965);
  assertEquals(year("19650"), null);
  assertEquals(year(""), null);
  assertEquals(year(1965), null);
  assertEquals(description({ type: "/type/text", value: " a\r\nb " }), "a\nb");
  assertEquals(description("   "), null);
  assertEquals(description(null), null);
});

Deno.test("the first-publication year comes from Open Library search when the work record has none", async () => {
  const { edition, work, author } = await load("9780441172719", "OL893414W", "OL79034A");
  const response = await fixture<unknown>("search-OL893414W");
  const doc = searchDocFor(response, "OL893414W");
  assertEquals(doc?.first_publish_year, 1965);
  const book = mapBook("9780441172719", edition, work, [author], doc);
  assertEquals(book.work.first_published_year, 1965);
  assertEquals(book.raw.search, doc);

  assertEquals(searchDocFor(response, "OL1W"), null, "a document for another work is not this one's");
  const other: OLSearchDoc = { key: "/works/OL1W", first_publish_year: 1900 };
  assertEquals(mapBook("9780441172719", edition, work, [author], other).work.first_published_year, null);
  assertEquals(
    mapBook("9780441172719", edition, { ...work, first_publish_date: "1965" }, [author], { ...doc!, first_publish_year: 1970 })
      .work.first_published_year,
    1965,
    "the work record's own year wins",
  );
  assertEquals(searchPath("OL893414W"), "/search.json?q=key%3A%2Fworks%2FOL893414W&fields=key,first_publish_year&limit=1");
});
