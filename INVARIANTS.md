# Invariants

The rules the app relies on without saying so, each with its evidence: a proof, a property test, or a
counterexample. Property tests live in `FernFictionTests/` and use the small kit in `PropertyTesting.swift`.
Every run uses a fresh random seed and prints it on failure. To replay a failure, set the
`PROPERTY_SEED=<seed>` environment variable on the test scheme.

## Catalog and data

| Invariant | Evidence | Test |
|---|---|---|
| Unreviewed spice or warnings always read "Not yet reviewed". Reviewed values never do. | Proof by cases on `spiceLabel` and `warningsLabel`, plus a property test | `testUnreviewedAndReviewedLabelsNeverMeet` |
| Saving and loading a book changes nothing. A missing spice level stays missing and never becomes "No spice" (raw value 0). | Property test | `testJSONRoundTripKeepsEveryField` |
| Every book stands in each of its cottages (home first, then `alsoIn`) exactly once and in no other, and each cottage lists its books by title. With no `alsoIn` this is the old one-cottage partition. | Proof, see C1 below, plus property tests | `testCottagesCoverTheCatalog`, `testCottagesStartAtHomeAndNeverRepeat` |
| Search returns only catalog books, never repeats one, and orders results by title. A blank query returns everything. | Property test | `testSearchReturnsSortedSubsetAndBlankReturnsAll` |
| Any piece of a title or author finds its book, in any case and with or without accents. | Property test | `testAnyPieceOfTitleOrAuthorFindsTheBook` |
| A longer query never finds more than a query it contains. | Property test | `testLongerQueriesNarrowResults` |
| The indexed catalog shelves exactly like the original code. Its search finds everything the original did, in the same order, plus matches inside letters that fold to several letters (ﬁ → fi, ß → ss). The one exception is the original's half-letter matches for ẞ, described in counterexample 5. | Property test against the original code, kept as `ReferenceCatalog` | `testIndexedCatalogMatchesReference` |
| The bundled sample is well formed: trimmed titles, real years, and valid ISBN-13 check digits. | Exhaustive check over the sample | `testSampleDataIsWellFormed` |

**C1, cottages cover the catalog.** The init walks the title-sorted books once and appends each book to the
shelf of every genre in `book.cottages`, which lists each genre once, so a book lands on each of its shelves
exactly once and on no other. Books are appended to their shelves in input order. The input is the title-sorted
list, and Swift's sort is stable, so each group is sorted by title, and books with the same title keep
their catalog order. The original filter-then-sort code gives the same order, which the reference test
confirms.

## Trail map geometry

`TrailLayout` takes the screen width and the height of the tallest signboard as inputs. The tests sample
widths from 320 to 1366 pt and board heights from 40 to 260 pt, which covers the standard text sizes and
goes past the largest accessibility size (194 pt).

| Invariant | Evidence | Test |
|---|---|---|
| The trail only runs downhill: y strictly increases along it. | Proof, see T1 below, plus a property test | `testTrailOnlyRunsDownhill` |
| The trail is one unbroken line, with no kink, fork or hook where its curves meet. | Proof, see T2 below, plus a test at 115 layouts | `testTrailJointsAreSmooth` |
| Each side path starts on the trail (within 0.5 pt), heads steadily toward its cottage, and ends at the door. | Property test | `testSidePathsBranchFromTheTrailToTheirDoor` |
| Each house is drawn on its map point at every width of 303.7 pt or more, with its door beside the wall that faces the trail. | Proof, see T3 below, plus a property test, with the boundary found by bisection | `testHousesSitOnTheirMapPoints` |
| The trail never cuts through a house. | Test at every device width | `testTrailNeverCrossesAHouse` |
| At every text size, the trail stays at least 2 pt clear of every signboard (plus half the stroke width), and no board or post runs into the next cottage or its pin. | Proof for the board-to-cottage part, see T4 below. Test with board sizes measured from the real view at all 12 text sizes. | `testTrailAndCottagesStayClearAtEveryTextSize` |

**T1, the trail runs downhill.** The trail is a chain of cubic Béziers. A cubic's y-derivative is a
non-negative combination of the differences between its control points' y-values, so a piece whose control
y-values never decrease is itself monotone. Measuring from each piece's start:
- **From the trailhead to the first junction:** the control y-values are `0, d/2, d/2, d`. They never decrease.
- **From a junction to its midpoint, and from the midpoint to the end of the straight run:** the control
  y-values are `0, 30, h/2 − 30, h/2`, where `h` is the hold. They never decrease when `h ≥ 120`. The hold
  is at least 126 pt.
- **From the end of the straight run to the next junction, and to the trail's end:** the control y-values are
  `0, 50, g − 50, g`, where `g` is the gap. They can decrease, so the proof uses the derivative directly.
  With `s = t(1 − t) ∈ [0, 1/4]`, `y′(t)/3 = 50 + 2s(g − 150)`. That is smallest at `s = 1/4`, where it
  equals `(g − 50)/2`. So the piece strictly descends whenever `g > 50`.
  - **Between cottages,** `g = spacing − hold`. With board height `b`, `spacing = max(196, b + 120)` and
    `hold = max(126, b + 64)`. If `b ≤ 62`, then `g ≥ 196 − 126 = 70`. If `62 < b ≤ 76`, then
    `g = 196 − b − 64 ≥ 56`. If `b > 76`, then `g = 56`.
  - **The last piece** has `g = 56` by construction.

  So `g ≥ 56 > 50` everywhere. ∎

**T2, the joints are smooth.** At every joint, the handles on either side are vertical, point down, and have
non-zero length:
- The first piece ends with control point `(first.x, mid)`, directly above the first junction.
- The midpoint curves use controls `(j.x, j.y + 30)` and `(m.x, m.y ∓ 30)`.
- The crossings use `(hold.x, hold.y + 50)` and `(next.x, next.y − 50)`.

So both sides of every joint share one tangent direction. ∎

**T3, houses sit on their map points.** The on-screen clamp moves a marker only when
`0.27W − 70 < 12` (left-hand cottages) or `0.73W − 98 > W − 180` (right-hand ones). Both reduce to
`W < 82 / 0.27 ≈ 303.70`. The narrowest iPhone or iPad layout is 320 pt, so no house ever leaves its point.
The bisection in the test prints the same boundary. ∎

**T4, boards clear the next cottage.** A board and its post end at `house.y + 46 + b`. The next cottage's pin
starts at `house.y + spacing − 70`, and `spacing ≥ b + 120`. So there are always at least 4 pt between them. ∎
The rule that the trail clears the boards depends on how wide each rendered board is, so it is tested
rather than proved.

## Colour

| Rule (and the fix it guards) | Measured | Test |
|---|---|---|
| Signpost posts reach 3:1 against the meadow (126fd6f) | Day 12.7:1, dusk 13:1 | `testSignpostPostsShowOnTheMeadow` |
| Neighbouring backdrop bands differ by at least 1.2:1 (5dfedf3, where the dusk ridges merged) | Closest pair: the dusk far and mid ridges, at 1.23:1 | `testBackdropBandsStayDistinct` |
| The trail reaches 3:1 against the meadow | Day 3.4:1, dusk 7.5:1 | `testTrailShowsOnTheMeadow` |
| The sun shows above the far ridge: at least 25% of it at dusk, and at least a peek by day (8c1bb3e) | Checked at all 15 device widths | `testSunShowsAboveTheRidge` |
| Every colour rule in this table is checked in all eight palettes: day and dusk in each season (`Valley.all`) | Closest: the winter dusk roof, 3.1:1 | all `ValleyColorTests` |
| Roofs reach 3:1 against the meadow (WCAG 1.4.11) | Day 3.4:1. Dusk 3.1:1 since the roof moved from `#8A3F2C` (2.2:1) to `#B04D35` | `testRoofsMeetNonTextContrast` |
| Lit windows reach 3:1 against the wall | Day 7.8:1, dusk 4.3:1 | `testWindowsShowOnTheWall` |
| Signboards stand out from the meadow: by fill, or by the routed line against both board and meadow | Dusk fill 13.3:1. Day fill only 1.06:1, so the routed charcoal line carries it (13.4:1 on oat, 12.7:1 on the meadow) | `testSignboardsShowOnTheMeadow` |

## Database (Supabase)

Enforced by Postgres itself (constraints, triggers, privileges), so no import job or admin edit can break them.
Tests are pgTAP in `supabase/tests/catalog_test.sql`, run by the `Database` workflow.

| Invariant | Enforced by | Test |
|---|---|---|
| No made-up books: a work must have a provider record, on itself or on one of its editions, by the end of the transaction that creates it | Deferred constraint trigger `works_need_provider_record` | "a work with no provider record is refused at commit" |
| Unreviewed spice and warnings are null, never 0 or an empty list. A reviewed work with no warnings reads `{}` ("None noted") | `spice_has_review` check; `check_warning_review` triggers; `catalog_books` view | the "Unknown is never none" block |
| One row per ISBN-13, per Open Library work/edition key, per Google Books id, per provider record | Unique constraints; ISBN-13 check digit validated | the "Duplicates are refused" block |
| Genre ids are exactly the app's `Genre` raw values, in cottage order | Seeded in the migration | "genres are the app's eight Genre raw values" |
| Search folds like `Catalog.searchKey` (ß → ss, ligatures split) and sorts like `ReaderSortKey` (folded title, exact title, id, code point order) | `fold()`, `search_books()` with collation "C" | the search tests |
| A book's other cottages (`also_in`) come in village order, never repeat its home cottage, and read `{}` rather than null | `catalog_books` view | "other cottages come in village order…" |
| Guests read the catalog but write nothing, and never see provider payloads or import runs | RLS read policies; write privileges revoked from `anon`/`authenticated`; `review_queue` is service-role only | the "Access" block |

## Counterexamples found, and what happened to them

1. **At accessibility text sizes, signboards grew into the next cottage and the trail cut through them.**
   Boards measured 94 to 194 pt tall, against the 56 pt the layout assumed. Fixed: the map measures its
   tallest board, and cottage spacing and the trail's straight runs grow to fit it (T1 and T4 hold for any
   board height).
2. **At the largest text size, the trail climbed back uphill to its end and crossed the last board.** Fixed:
   the trail's end now moves down with the runs (`g = 56`, as in T1).
3. **Searching "ß" stopped finding "ss"** after the speed-up. Foundation's folding leaves ß alone. Fixed: the
   search key spells ß as "ss".
4. **"i" matches inside "ﬁ"** with the new search, and the original code didn't match it. Kept: the ligature
   folds to "fi", so "fish" finds "ﬁsh". The reference test allows extra matches only where such a letter
   explains them.
5. **The original search matched half of an expanded letter:** capital ẞ found a title with a single "s".
   The indexed search needs the whole "ss". The reference test allows this difference only for queries
   that contain such a letter.
6. **Larger text lifted each house off the end of its side path.** Markers were centred on a point, so a
   taller board pushed the house up. This was found by reasoning while writing T3, not by a test run. Fixed:
   markers are now anchored by their top edge.
7. **Dusk roofs were 2.2:1 against the meadow,** below the 3:1 that WCAG 1.4.11 asks for graphics. Fixed: the dusk roof is now `#B04D35`, 3.1:1.
8. **Titles sorted with `<` came out in different orders for a whole catalog and for one genre.** A property run (seed 18074685152488408609) found Swift's string comparison inconsistent on titles mixing accents, ß and ligatures, so a cottage could list its books out of order. Finder-style `localizedStandardCompare` failed the same check (on ẞ, İ and ı). Fixed: titles sort by `ReaderSortKey`, the folded title, then the exact title, then the id, compared code point by code point, which is a strict total order by construction. Checked by `testReaderOrderIsAStrictTotalOrder` and `testShelvesComeOutInReaderOrder`.
9. **Searching "ÉS" found a book through its tag "ëẞü"** once search matched tags (seed 18422289723138501576). Kept: ẞ folds to "ss" in tags exactly as in titles (counterexample 4), so the match is right; the reference check now allows folding in tags as it does in titles and authors.

Not covered by these tests:
- **Poster text and SwiftUI's text size:** poster text (`PosterFont`) is scaled by UIKit's app-wide text size,
  not by SwiftUI's `dynamicTypeSize`. So a `.dynamicTypeSize` cap or override won't reach it, and a text-size
  change made while the app is open may not show until the view is rebuilt.
- **Things only visible in screenshots:** the sun's distance from the title, and the scrolled-map bar. These
  are checked by the screenshot review instead.

## Speed

`CatalogBenchmarks` times the original code against the indexed catalog on the same synthetic books. These
times come from the CI Debug build, so treat them as ratios, not absolute speeds.

| Operation | 2,000 books | 20,000 books |
|---|---|---|
| One village redraw (all nine cottages, measured before Young Adult left) | 10.8 ms → 0.002 ms (about 6,000×) | 103 ms → 0.002 ms (about 57,000×) |
| Opening Browse (empty search) | 10.3 ms → 0.001 ms (about 12,000×) | 93 ms → 0.001 ms (about 106,000×) |
| 100 searches, one per keystroke | 1,856 ms → 141 ms (13×) | 16,613 ms → 1,375 ms (12×) |
| Building the indexes, once at load | 16 ms | 148 ms |
