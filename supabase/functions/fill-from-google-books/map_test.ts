import { assertEquals } from "jsr:@std/assert@1";
import { coverUrl, isbnsOf, mapVolume, plainText, volumeFor } from "./map.ts";
import { fixture } from "./fixtures.ts";

Deno.test("only a volume listing exactly the ISBN is used, never a near match", async () => {
  const response = await fixture("volumes-match");
  assertEquals(volumeFor(response, "9780441172719")?.id, "TEST-volume-1");
  assertEquals(volumeFor(await fixture("volumes-near-match-only"), "9780441172719"), null);
  assertEquals(volumeFor(await fixture("volumes-empty"), "9780441172719"), null);
  assertEquals(volumeFor(await fixture("quota-exceeded"), "9780441172719"), null);
});

Deno.test("an ISBN-10 counts as its ISBN-13", async () => {
  const response = await fixture("volumes-isbn10-only");
  assertEquals(isbnsOf(volumeFor(response, "9780441172719")!), ["9780441172719"]);
});

Deno.test("maps a volume, keeping what Google gives and nulling what it doesn't", async () => {
  const volume = volumeFor(await fixture("volumes-match"), "9780441172719")!;
  const mapped = mapVolume(volume);
  assertEquals(mapped.id, "TEST-volume-1");
  assertEquals(mapped.publisher, "Test Publisher");
  // The edition's date, as given: it is not the book's first-publication year and is never used as one.
  assertEquals(mapped.published_date, "1990-09-01");
  assertEquals(mapped.page_count, 535);
  assertEquals(mapped.description, "A test description with markup & an entity — and a line break.\n\nSecond paragraph.");
  assertEquals(
    mapped.cover_url,
    "https://books.google.com/books/content?id=TEST-volume-1&printsec=frontcover&img=1&zoom=1&source=gbs_api",
  );
  assertEquals(mapped.raw, volume);

  const bare = mapVolume(volumeFor(await fixture("volumes-isbn10-only"), "9780441172719")!);
  assertEquals([bare.publisher, bare.published_date, bare.page_count, bare.description, bare.cover_url],
    [null, null, null, null, null]);
});

Deno.test("descriptions lose their HTML but keep their paragraphs", () => {
  assertEquals(plainText("<p>One</p><p>Two &lt;3</p>"), "One\n\nTwo <3");
  assertEquals(plainText("Plain &#39;quoted&#x27; text"), "Plain 'quoted' text");
  assertEquals(plainText("<p> </p>"), null);
  assertEquals(plainText(undefined), null);
  assertEquals(plainText("Keeps &unknown; as written"), "Keeps &unknown; as written");
});

Deno.test("covers only from books.google.com, always https", () => {
  assertEquals(coverUrl("http://books.google.com/books/content?id=x&edge=curl"), "https://books.google.com/books/content?id=x");
  assertEquals(coverUrl("https://example.com/books/cover.jpg"), null);
  assertEquals(coverUrl("not a url"), null);
  assertEquals(coverUrl(undefined), null);
});
