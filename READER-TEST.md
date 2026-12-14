# Reader test

**Status:** drafted 14 Dec 2026, waiting for the owner's approval. The decision rules (section 7) are proposals until
they are approved, and they must be approved **before** the test starts, so the results can't be bent to fit afterwards.

The roadmap puts this test between Phase 3 (catalog) and Phase 4 (quiz and picks). The village is built, but nobody has
used the catalog yet. Before more polish, real readers use the real app for a week.

## 1. What we need to learn

One main question: **how do readers actually choose their next book, and does Fern & Fiction help them do it?**

It feeds these decisions:

| Decision | Options |
|---|---|
| Does the village stay the home screen? | Keep it as home / make Browse or search home, and move the village to its own tab |
| Does the quiz move earlier? | Build it next (Phase 4 as planned, or sooner) / it waits behind accounts and lists |
| Do readers trust and use spice and warnings? | Keep the current page / change how they're shown / review faster |
| What breaks or confuses? | A fix list to finish before Phase 4 |

What this test can't tell us: whether strangers would download the app, or how many would. Five to ten readers show
problems and patterns. They are too few for percentages, so section 7 uses counts.

## 2. Before it starts

The test needs all of these. Every one is waiting on the owner.

- [ ] Supabase project created and linked, so the app reads the live catalog and feedback can be sent
- [ ] Launch set reviewed: at least the Romance and Romantasy cottages, with spice, warnings and audience
- [ ] Apple keys in GitHub, so a build reaches TestFlight
- [ ] The decision rules in section 7 approved
- [ ] Readers found (section 3), each with a tester code

Feedback works without TestFlight changes: it's the "Send feedback" form in the app (section 6).

## 3. Who

- **5 to 10 readers.** Eight is a good aim, since one or two usually drop out.
- **Mix:**
  - At least 3 who read romance or romantasy, where spice matters most.
  - At least 2 who don't care about spice.
  - At least 1 who uses large text or VoiceOver, if you can find one.
- **Real readers:** each one should finish at least a book a month, and have an iPhone that can run TestFlight (iOS 17 or
  later).
- **Watch for:**
  - Friends and family are kind. Ask them to be blunt, and weigh praise lightly.
  - Nobody who has seen the app being built.
- **Tester codes:** give each reader a short code: `R1`, `R2` and so on. Keep the list of who is who in your own notes,
  never in the app or the database. Readers type their code in the feedback form once, so their notes can be grouped
  without their names.
- **Thank-you:** your call. A small book voucher is common. It's a payment, so you send it.

## 4. Consent and privacy

Tell each reader this before they start, and get an OK in writing (a message is fine):

- What the test is, and that it lasts a week.
- What the app sends:
  - only what they type in the feedback form;
  - their tester code;
  - the screen and book it was sent from;
  - the app version.
- What it doesn't send: no name, email, location, device ID or usage tracking. The app has no analytics.
- The sessions are notes, not recordings, unless they agree to a recording.
- Quotes may be used inside the team, without their name.
- Their feedback is deleted 90 days after the test ends (section 8). They can ask for theirs to be deleted sooner.

## 5. The week

| When | What | Who runs it | Time |
|---|---|---|---|
| Day 0 | Kick-off: install from TestFlight, then the first-use tasks below, thinking aloud | Owner, in person or on a video call with screen share | 30 min |
| Days 1 to 6 | Use it whenever they'd normally look for a book. Send feedback from the app each time it helps or doesn't | Reader | Their own pace |
| Day 3 | One short nudge: "Anything you went looking for this week?" | Owner | 1 message |
| Day 7 | Exit interview (below) | Owner | 20 to 30 min |

### Day 0 tasks

Read each one out. Don't help, don't explain the app, don't point. If they're stuck for 2 minutes, move on and write
down where.

1. "Open the app. Before you touch anything, what do you think this is for?"
2. "Find a book you might actually read this month."
3. "Find a romance with little or no spice." (Spice-reading readers only.)
4. "Is there anything you'd rather not read about? Find a book without it."
5. "Pick any book you've found. Where would you get it?"
6. "Open a book whose spice says 'Not yet reviewed'. What does that tell you?"

For each task, note:

- whether they finished it;
- where they went first (village, Browse, search, filter);
- where they hesitated;
- anything they said, word for word.

Use the sheet in section 8.

### Exit interview (day 7)

Ask about what they did, not what they'd do. Don't defend the app or explain how it was meant to work. Leave silences;
people fill them.

1. "Think of the last book you chose before this week. How did you choose it?"
2. "This week, when did you open the app? What were you looking for?"
3. "Tell me about a time it helped. And a time it didn't."
4. "When you opened it, where did you go first? Why there?"
5. "What did the cottages do for you, if anything?"
6. "Did you look at spice or warnings? Did you believe them? What did you do with them?"
7. "When a book said 'Not yet reviewed', what did you do?"
8. "Did you get a book from it, or go somewhere else to look? Where?"
9. "Would anything make you open it next week? What would make you delete it?"
10. "Anything I should have asked?"

Ask about a quiz last, and only once: "Some apps ask you a few questions and then suggest five books. Would that have
helped this week?" People are poor at predicting what they'd use, so this answer counts for little next to what they
actually did.

## 6. Feedback in the app

**Profile > Send feedback**, and **"Something wrong with this book?"** at the bottom of every book page.

- **Topics:** How I chose a book, This book's details, Something broke, Anything else. Each has its own prompt.
- **Tester code:** typed once and remembered on the phone.
- **Before sending,** the form shows exactly what goes with the message: the topic, the tester code, the screen and
  book it came from, and the app version. Nothing else.
- **Without a connection** (or in builds with no Supabase), the reader can share the note by message or email instead.
- **TestFlight** also lets readers send a screenshot with a comment (take a screenshot, then tap Share Beta Feedback).
  It's a good backup for "this looks broken".

**Where it lands:**

- The `reader_feedback` table in Supabase.
- Guests can add a note but can't read any, not even their own.
- At most 100 notes an hour across everyone, so a leaked key can't flood it.

Read it in Supabase Studio (SQL editor):

```sql
select created_at, tester_code, topic, book_title, screen, message
from reader_feedback
order by tester_code, created_at;
```

## 7. Decision rules (proposed; approve before the test)

Counts are out of the readers who finished the week.

| Decision | Rule |
|---|---|
| Village stays the home screen | Keep it if at least half went to the village first on their own in Day 0 task 2 **and** at least 3 said, unprompted, that the cottages helped them choose. Otherwise Browse becomes the first tab and the village moves to a tab of its own. |
| Quiz moves earlier | Build it next (before accounts) if at least half chose books by mood, trope or "something like X" and couldn't get there with search and filters. Otherwise keep Phase 4 as planned. |
| "Not yet reviewed" | If **any** reader took it to mean "nothing to warn about", the wording is changed before Phase 4. The Phase 6 gate depends on it. |
| Spice and warnings | If fewer than half looked at them, find out why before adding more warning work. If readers looked but didn't believe them, show who reviewed and when. |
| Fix list | Any Day 0 task that 3 or more readers couldn't finish, and anything that crashed, is fixed before Phase 4. |

## 8. After the test

1. **Within 2 days:** one line per reader in the sheet below, then the themes that came up for 3 or more readers.
2. Apply the rules in section 7, and record each result in DECISIONS.md with the date.
3. Fix-list items go into ROADMAP.md before Phase 4.
4. **90 days after the test ends:** delete the feedback (`delete from reader_feedback;`) and your tester-code list.

### Notes sheet (one per reader)

```
Reader:            Reads: genres ......  spice matters? y/n   Text size / VoiceOver: ......
Day 0 task:        1     2     3     4     5     6
  finished?
  went first to
  stuck at
Quotes:
Exit interview, how they choose books, in their words:
Used the app on days:          Feedback notes sent:
```

## Open questions for the owner

1. Who are the readers, and who runs the sessions? The sessions need a person; I can't run them.
2. Is there a thank-you, and what?
3. Do you approve the decision rules in section 7 as written?
