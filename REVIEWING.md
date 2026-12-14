# Reviewing a book: spice, content warnings, audience

**Status: approved by the owner, 14 Dec 2026.** The warning list is seeded into `content_warnings` by
`supabase/migrations/20261214120000_warning_vocabulary.sql`; the review page shows each level's and each warning's line,
and the app shows readers what a spice level means. To change anything here, edit this file first, then add a migration.

Why this exists: spice and warnings are the one thing Fern & Fiction tells readers that other apps don't. A reader who
trusts "Mild" and gets an explicit scene, or trusts "None noted" and meets a suicide, stops trusting all of it. So every
reviewer scores the same book the same way, from what is on the page, never from reputation, the cover or other sites.

## How to review

1. Read the book, or enough of it to be sure (skimming for scenes is fine; guessing from blurbs is not).
2. Score **spice** with the scale below. Rate this book only, not the series.
3. Tick every **warning** that fits the "tick it when" line. Leave the rest unticked. Tick "Warnings reviewed" even when
   nothing applies: that is what shows readers "None noted" instead of "Not yet reviewed".
4. Set **audience** (Adult or Young Adult) from how the publisher shelves it.
5. If you're unsure, leave that part unreviewed and say why in the reviewers' chat. Unreviewed is honest; a guess is not.

## Spice scale

Spice measures how much sex is on the page and how explicitly it's written. Nothing else: violence, swearing and dark
themes don't raise it (they're warnings). Romance with no sex at all is 0, however intense the feelings.

| Level | Name | On the page |
|---|---|---|
| 0 | No spice | No sexual content. Affection at most: hand-holding, a hug, a brief kiss. Sex may be mentioned as a fact ("they'd been married ten years") but never shown or led up to. |
| 1 | Mild | Kissing and attraction on the page. Any sex happens off the page, and the scene cuts before anything beyond kissing. No sexual description of bodies. |
| 2 | Moderate | Real sexual tension and some lead-up shown (making out, undressing starts), then the scene fades to black. Or one brief on-page moment with no explicit description. |
| 3 | High | Open door: one or two on-page sex scenes described with some detail, in non-graphic language. |
| 4 | Explicit | Three or more on-page sex scenes, or any scene in graphic anatomical language or extended detail. Sex is a major part of the book. |

**Between two levels, pick the higher one.** A reader avoiding spice is hurt more by a surprise than one seeking it is
by a tamer book.

**Rate the most explicit scene,** then use the count to choose between 3 and 4.

**Non-consent is not spice.** Rate how explicit the scene is, and also tick Sexual assault or Dubious consent.

**Young Adult books get the same scale.** Most YA lands at 0–2, but rate what's there.

## Content warnings

A warning is ticked when the thing **happens on the page, or is recounted in enough detail that a reader lives through
it** (a flashback, a vivid memory). A single passing mention ("her father had died years ago") is not ticked. When in
doubt, tick: an unneeded warning costs a reader a second's reading; a missing one can cost them much more.

Each warning has a fixed id (used in the database), the name readers see, and the line reviewers decide by.

### Sexual content

| Id | Name | Tick it when |
|---|---|---|
| `sexual-assault` | Sexual assault | Rape or any sexual act without consent, shown or recounted. |
| `dubious-consent` | Dubious consent | Consent is unclear or compromised (magic, drugs, coercion, power imbalance) and the book treats it as romantic or leaves it unexamined. |
| `child-sexual-abuse` | Child sexual abuse | Any sexual abuse of a child, shown or recounted. |
| `incest` | Incest | Sexual or romantic contact between close relatives, including step-relatives raised as family. |

### Abuse and control

| Id | Name | Tick it when |
|---|---|---|
| `domestic-abuse` | Domestic abuse | A partner or family member hurts, threatens or controls another physically. |
| `emotional-abuse` | Emotional abuse | Sustained manipulation, gaslighting, isolation or degradation by someone close. |
| `child-abuse` | Child abuse | A child is physically harmed or neglected by a carer (sexual abuse has its own warning). |
| `stalking` | Stalking | Someone is followed, watched or tracked without wanting it, including by a love interest. |
| `kidnapping` | Kidnapping and captivity | Someone is abducted or held against their will. |
| `slavery` | Slavery and trafficking | People are owned, sold or trafficked. |

### Self-harm and mental health

| Id | Name | Tick it when |
|---|---|---|
| `suicide` | Suicide | A character dies by suicide or attempts it. |
| `suicidal-thoughts` | Suicidal thoughts | A character seriously considers suicide, without an attempt. |
| `self-harm` | Self-harm | A character deliberately injures themselves. |
| `eating-disorder` | Eating disorder | Anorexia, bulimia, bingeing or similar is shown. |
| `addiction` | Addiction | Dependence on drugs or alcohol is shown, including relapse or overdose. |

### Death and loss

| Id | Name | Tick it when |
|---|---|---|
| `child-death` | Death of a child | A child dies. |
| `parent-death` | Death of a parent | A main character's parent dies during the story. |
| `animal-death` | Animal harm or death | An animal, especially a pet, is hurt or killed. |
| `pregnancy-loss` | Pregnancy loss | Miscarriage, stillbirth or the loss of a pregnancy. |
| `terminal-illness` | Terminal illness | A character has a terminal illness or dies of one. |

### Violence

| Id | Name | Tick it when |
|---|---|---|
| `graphic-violence` | Graphic violence | Injuries, killing or gore described in detail. Violence that happens without lingering is not ticked. |
| `torture` | Torture | Someone is deliberately made to suffer, shown or recounted in detail. |
| `war` | War | Battle, massacre or the atrocities of war are shown. |
| `body-horror` | Body horror | Bodies are mutilated, transformed or violated in disturbing detail. |

### Hate and prejudice

| Id | Name | Tick it when |
|---|---|---|
| `racism` | Racism | Characters face racist abuse, slurs or violence. |
| `homophobia` | Homophobia | Characters face homophobic abuse, slurs or violence. |
| `transphobia` | Transphobia | Characters face transphobic abuse, slurs or violence. |

### Relationships

| Id | Name | Tick it when |
|---|---|---|
| `cheating` | Cheating | A main character, or a love interest, is unfaithful to a partner. |

## Agreeing with each other

- Each book is reviewed by one person. One book in ten is reviewed again by a second person without seeing the first
  score.
- If the two differ, they talk it through and the guide gets clearer (a new line, an example), so the next book doesn't
  split the same way.
- Changing a level's meaning, or adding or removing a warning, is the owner's call and happens here first, then in the
  database.

## Open questions for the owner

1. **Severity.** Warnings are yes/no for now. Some apps add "on page" versus "mentioned". Worth it later, once the
   launch set is done?
2. **More warnings.** Ableism, misogyny, fatphobia, gun violence, medical trauma and religious trauma are left out to
   keep the list short enough to review consistently. Add any?
3. **Reader reports.** Should readers be able to report a missing warning from the book page (Phase 6, issue reports)?
