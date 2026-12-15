# The quiz: questions, picks and "why this pick"

**Status: approved by the owner as written, 15 Dec 2026** (the six decisions in section 9). DECISIONS.md points here.
Built 15 Dec 2026: `FernFiction/Model/Quiz.swift` (rules, tested in `FernFictionTests/QuizTests.swift`) and
`FernFiction/Views/QuizView.swift`. Readers get it once the Romance and Romantasy reviews are in (section 10).

Phase 4 of the roadmap: a short quiz that hands a reader a few books per cottage, each with the reason it was picked.
The gate: it works as a guest, and the reader can reset or turn off anything it remembers.

## 1. What it is for

A reader who doesn't know what they want next answers a few questions and gets up to 5 books per cottage they chose.
Every pick says why, in facts from the book page. It never shows a book that breaks an answer, and it never pads the
list with books that don't fit: three honest picks beat five padded ones.

It is not a ranking of "best books". We have no ratings or popularity data, and we don't make any up.

## 2. What it can honestly use

The quiz can only ask about things the catalog knows. Checked against the hosted catalog on 15 Dec 2026:

| Data | State | Used for |
|---|---|---|
| Home cottage and other cottages | All 163 books | Which cottages |
| First-publication year | All 163 | Older or newer |
| Page count | 150 of 163 (from the edition) | Length. Needs `page_count` added to `catalog_books` |
| Spice | 0 reviewed yet | Spice ceiling, once reviewed |
| Content warnings | 0 reviewed yet | Warnings to avoid, once reviewed |
| Audience (adult / young adult) | 0 reviewed yet | Who it's for, once reviewed |
| Moods and tropes ("cosy", "enemies to lovers") | **None.** The tag list is empty | Nothing yet (see 7) |
| Popularity, ratings, trending | **None** | Nothing. Trending waits for our own saves and views |

So the quiz is only as good as the reviews. Until the Romance and Romantasy books are reviewed, a reader who sets a
spice ceiling gets almost nothing back in those cottages (see 6).

## 3. The questions

Seven questions, one per screen, each skippable ("Any" or "Skip"). About a minute in all.

| # | Question | Answers | Kind |
|---|---|---|---|
| 1 | Which cottages are you in the mood for? | Any of the 8, several allowed; or "Surprise me" (all) | Must match |
| 2 | How much spice? | No spice / Up to mild / Up to moderate / Up to high / Any, each with its REVIEWING.md line | Must match (a ceiling) |
| 3 | Anything you'd rather not read about? | The 7 warning groups, each opening to its warnings; or "Nothing to avoid" | Must match |
| 4 | Who's it for? | Adult / Young adult / Either | Must match |
| 5 | How long? | Short (under 300 pages) / Medium (300–450) / Long (over 450) / Any length | Preference |
| 6 | Older or newer? | Classics (before 1960) / Modern (1960–2009) / Recent (2010 on) / Either | Preference |
| 7 | A book you loved? (optional) | Search the catalog and pick one | Preference |

**Must match:** a book that breaks the answer is never picked. **Preference:** it changes the order, never removes a book.

Question 7 is "something like X", which readers often use and the catalog can support honestly: same author, same
cottages, spice within one level. It is not "readers who liked X also liked", which needs data we don't have.

## 4. Choosing the picks

Done on the phone, from the catalog the app already keeps for offline use. Nothing is sent anywhere.

1. **Filter:** keep books in the chosen cottages (home or other) that meet every must-match answer.
2. **Score** each remaining book. Points, so the "why" can be read straight off them:

   | Reason | Points |
   |---|---|
   | Home cottage is a chosen one (a book standing in it as an "also" gets 1) | 2 |
   | Length matches | 2 |
   | Era matches | 1 |
   | Like your book: same author | 3 |
   | Like your book: shares a cottage | 2 |
   | Like your book: spice within one level | 1 |

   A missing page count scores 0 for length: neither a match nor a mismatch.
3. **Order:** score first; among equals, fully reviewed books first, then a shuffle that is fixed for this quiz run,
   so reopening the results doesn't reshuffle them.
4. **Cut:** up to 5 per chosen cottage. The book you loved is never picked back to you. A book standing in two chosen
   cottages appears once, under its home cottage.
5. **Draws:** when the last places go to books that fit exactly as well as others left out, those places are a random
   draw, and the cottage says so: "47 Romance books fit your answers equally well. These 5 are a random handful of
   them." "Show 5 others" in that cottage pages through every tied book; higher-scoring picks keep their places.

## 5. "Why this pick"

Each pick lists only facts and how they meet the answers, in the reader's words. The layout (the spice and length
here are placeholders, not review data):

> **Fourth Wing**: Romantasy (you chose it) · Spice: High (you said up to high) · None of the warnings you avoid ·
> 517 pages, a long one · Like *A Court of Thorns and Roses*: also Romantasy and Fantasy

If a reason rests on missing data, it says so ("length unknown"), never guessing.

## 6. Books not yet reviewed

Same rule as the Browse filters. When an answer needs a review (a spice ceiling, warnings to avoid, an audience), a book
not yet reviewed for it is left out, because we can't say it fits. Under the results: "N more books might fit but
aren't reviewed yet. Show them", and those then appear marked "Not yet reviewed". A reader who skips those questions
sees every book.

When a cottage has fewer than 5 picks, it says how many and what's holding it back: "Only 2 Romance books fit. Most
Romance books aren't reviewed for spice yet."

## 7. Moods and tropes: not in this version

Moods and tropes are the thing readers most often mention, and we have no data for them. Making them up would break
the first product principle. Two honest routes, both later:

- **A small tag list on the review page** (about 15 moods and 25 tropes), ticked while reviewing. It adds roughly
  2 minutes a book, so about 5 more hours for the launch set.
- **Wait for the reader test.** It asks how readers really choose (READER-TEST.md, section 7). If at least half choose by
  mood or trope, the tag list goes on the review page and the quiz gains a question 8.

My recommendation is to wait for the test: it's the evidence the test exists to give, and it keeps reviewing at its
planned size.

## 8. Where it lives in the app

- **Village:** a "Help me choose" sign with its words on it, at the top of the village in Wander, Map and List,
  opens the quiz. The quiz screens use the app's own type and
  marks, with no emoji. VoiceOver reads each question and its choices, and Reduce Motion turns off the transitions.
- **Results:** one section per cottage, each pick a row with its cover, title, author and why. Tapping one opens the
  book page.
- **Memory:** answers are saved on the phone only, so the quiz opens with your last answers. Warnings to avoid are
  the exception: they can say what a reader has lived through, and anyone opening the quiz on that phone would see
  them, so they're kept only when the reader turns on "Remember these on this phone" in question 3. Profile gets
  "Retake the quiz" and "Forget my quiz answers", and a switch to turn remembering off. No account, no server, no
  analytics.

## 9. Decisions (approved 15 Dec 2026)

1. The seven questions in section 3, with spice, warnings and audience as must-match.
2. The points in section 4, and fully reviewed books first among equals.
3. Up to 5 picks per chosen cottage, with no padding.
4. Unreviewed books left out when an answer needs a review, with an opt-in to show them.
5. No mood or trope question until the reader test says it's needed.
6. The era lines: before 1960, 1960–2009, 2010 on.

## 10. Building and testing it

- **Database:** add the edition's page count to `catalog_books`, with a pgTAP test.
- **App:** `Quiz.swift`, the questions, answers and scoring, kept free of UI so it can be unit-tested; then
  `QuizView.swift` and the results.
- **Unit tests** against a fixed small catalog:
  - a book breaking a must-match answer never appears;
  - unreviewed books are left out and counted;
  - "why" lines match the scores;
  - the shuffle is fixed per run;
  - "forget my answers" clears everything.
- **Screenshots** for the quiz and results, light and dark, added to the CI run.
- **Timing:** build it after these rules are approved. Give it to readers once the Romance and Romantasy reviews are
  in, because before that most answers return almost nothing in those two cottages.
