---
name: Fern & Fiction
description: A genre village drawn as a national-park trail map, printed in six flat silkscreen inks.
colors:
  pine: "#2F4A3A"
  marigold: "#E7A23B"
  rust: "#C6553A"
  lake: "#7FA6B5"
  oat: "#F2E6C9"
  charcoal: "#1B1F1D"
  ground-day: "#E4ECE6"
  ground-dusk: "#161B18"
  plate-day: "#FBF8F0"
  plate-dusk: "#222D27"
  ink-soft-day: "#4A5A50"
  ink-soft-dusk: "#B9C2B3"
  meadow-day: "#DCE4CF"
  contour-day: "#C2CFB6"
  ridge-far-day: "#5E8798"
  meadow-dusk: "#18211C"
  contour-dusk: "#26332C"
  ridge-far-dusk: "#3B5566"
  sky-dusk: "#26364A"
  wall-dusk: "#3A4A42"
  roof-dusk: "#B04D35"
typography:
  display:
    fontFamily: "Big Shoulders Display, SF Pro Compressed Black"
    fontSize: "60pt"
    fontWeight: 800
  headline:
    fontFamily: "Big Shoulders Display, SF Pro Compressed Black"
    fontSize: "44pt"
    fontWeight: 800
  title:
    fontFamily: "Big Shoulders Display, SF Pro Compressed Black"
    fontSize: "34pt"
    fontWeight: 800
  sign:
    fontFamily: "Big Shoulders Display, SF Pro Compressed Black"
    fontSize: "22pt"
    fontWeight: 800
  stop-number:
    fontFamily: "Big Shoulders Display, SF Pro Compressed Black"
    fontSize: "24pt"
    fontWeight: 800
  body:
    fontFamily: "Libre Franklin, SF Pro Text"
    fontSize: "17pt"
    fontWeight: 400
  body-strong:
    fontFamily: "Libre Franklin, SF Pro Text"
    fontSize: "17pt"
    fontWeight: 600
  secondary:
    fontFamily: "Libre Franklin, SF Pro Text"
    fontSize: "15pt"
    fontWeight: 400
  label:
    fontFamily: "Libre Franklin, SF Pro Text"
    fontSize: "13pt"
    fontWeight: 500
  caption:
    fontFamily: "Libre Franklin, SF Pro Text"
    fontSize: "12pt"
    fontWeight: 500
rounded:
  sign: "2px"
  capsule: "999px"
spacing:
  xs: "6px"
  sm: "8px"
  md: "12px"
  lg: "14px"
  xl: "20px"
components:
  signboard:
    backgroundColor: "{colors.oat}"
    textColor: "{colors.charcoal}"
    typography: "{typography.sign}"
    rounded: "{rounded.sign}"
    padding: "7px 10px"
    height: "44px"
  trail-end-sign:
    backgroundColor: "{colors.oat}"
    textColor: "{colors.charcoal}"
    typography: "{typography.label}"
    rounded: "{rounded.sign}"
    padding: "8px 14px"
    width: "260px"
  cottage-header:
    backgroundColor: "{colors.oat}"
    textColor: "{colors.charcoal}"
    typography: "{typography.title}"
  blaze-plate:
    backgroundColor: "{colors.oat}"
    size: "28px"
  list-row-day:
    backgroundColor: "{colors.plate-day}"
    textColor: "{colors.charcoal}"
    typography: "{typography.body-strong}"
  list-row-dusk:
    backgroundColor: "{colors.plate-dusk}"
    textColor: "{colors.oat}"
    typography: "{typography.body-strong}"
  stop-number-day:
    textColor: "{colors.rust}"
    typography: "{typography.stop-number}"
  stop-number-dusk:
    textColor: "{colors.marigold}"
    typography: "{typography.stop-number}"
  here-badge:
    backgroundColor: "{colors.marigold}"
    textColor: "{colors.charcoal}"
    typography: "{typography.caption}"
    rounded: "{rounded.capsule}"
    padding: "3px 8px"
  here-pin:
    backgroundColor: "{colors.marigold}"
    textColor: "{colors.charcoal}"
    size: "22px"
  sample-banner:
    backgroundColor: "{colors.oat}"
    textColor: "{colors.charcoal}"
    typography: "{typography.label}"
---

# Design System: Fern & Fiction

## Overview

**Creative North Star: "The Trailhead Map"**

The village is a national-park trail map: one trail winds down a silkscreened valley and each genre is a trailhead cottage with its own blaze. The home tab is a poster you scroll through: a sky band with a marigold sun and the title set in poster type, three stacked ridge bands, then a long meadow where a dashed trail switchbacks past eight cottages, each with a painted blaze and a park signpost. It refuses the category default of a cover carousel under a cute header illustration.

Everything the app draws is printed, not rendered: flat ink areas, hard edges, no gradients, no shadows. Light mode is the day valley; dark mode is the same valley at dusk with lit windows and a marigold trail. The screens the map opens (cottage, book, browse) are working screens and keep iOS inset-grouped list conventions, carrying the world through ink-tinted grounds, oat signboards, blazes and poster-type stop numbers rather than through illustration.

The owner has rejected three failure modes outright: too childish, too generic-bookish (cream paper with an old serif) and too plain. The poster face and the flat inks keep it adult and graphic; the trail map keeps it from being plain; keeping oat off the ground keeps it from being cream paper.

**Key Characteristics:**
- Six silkscreen inks, plus screens and overprints of those inks; never a new hue.
- Flat ink only: no gradients, blur or shadows in anything the app draws.
- Big Shoulders Display as the signpost voice; Libre Franklin as the reading voice on every screen.
- Genres are trail blazes: one ink plus one shape, so no two trails look alike.
- Day valley in light mode, dusk valley in dark mode.
- Honest data: missing review data is shown as missing, and the sample shelf is labelled.

## Colors

Six flat silkscreen inks printed straight onto the screen, with a handful of screens and overprints for the valley and the list grounds.

### Primary
- **Pine** (pine): the backbone ink. Near ridge, trees, day cottage windows, the Fantasy and Literary blazes, and the control tint by day (`Theme.accent` light).
- **Marigold** (marigold): the one warm signal. The sun, the "you are here" pin and badge, the Romantasy blaze, the dusk trail, dusk lit windows, stop numbers at dusk, and the control tint at dusk (`Theme.accent` dark).

### Secondary
- **Rust** (rust): the trail by day, day roofs, stop numbers by day (`Theme.trail` light), and the Romance and Historical blazes.
- **Lake** (lake): the day sky, and the Science Fiction blaze.

### Neutral
- **Oat** (oat): signboards, blaze plates, the cottage header row, the sample banner, the trail-end sign, and day cottage walls. Also the body-text colour at dusk (`Theme.ink` dark) and the dusk title.
- **Charcoal** (charcoal): body text by day (`Theme.ink` light), all text on oat in both modes, doors, the day title, signpost stakes by day, and the Mystery and Horror blazes.
- **Ground** (ground-day / ground-dusk): the screen ground behind every list: a pale pine screen by day, near-charcoal pine at dusk.
- **Plate** (plate-day / plate-dusk): list rows on that ground: a very light oat screen by day, a pine-charcoal overprint at dusk.
- **Ink Soft** (ink-soft-day / ink-soft-dusk): secondary text (author and year, book counts, placeholder lines), tinted from pine rather than grey.

### Screen palette
- **Every screen uses `Theme.ground` as its background, `Theme.plate` as its one surface, and one accent: `Theme.trail` on content, `Theme.accent` for system chrome. States (unreviewed, pending, empty) use muted treatments such as the dashed outline, never saturated red, green or yellow badges. No raw `Color(hex:)` outside `Theme.swift` and the `Valley` palette.**
  Why: one background, one surface and one accent is what makes the screens feel deliberate.
  <!-- 2026-12-11: "one background, one surface, one primary accent, and muted semantic states" (checked by StyleRuleTests) -->
- **Every map graphic a reader needs to see (roofs, posts, trail, signboards, windows) reaches 3:1 against what it sits on, by day and at dusk.**
  Why: WCAG 1.4.11; the owner approved brightening the dusk roof to meet it.
  <!-- 2026-12-11: "Yes, brighten roofs" (checked by ValleyColorTests) -->

### Valley tints (the palette exception)

Six inks: pine, marigold, rust, lake, oat, charcoal. The valley also prints screens and overprints of those inks, never new hues: meadow and contours are pine screens (meadow-day / contour-day by day, meadow-dusk / contour-dusk at dusk); the far ridge is a lake overprint (ridge-far-day / ridge-far-dusk); the dusk sky, walls and roofs are lake, pine and rust overprinted with charcoal (sky-dusk, wall-dusk, roof-dusk). The list ground, plate and ink-soft roles follow the same logic. Oat is never the ground, because the owner asked for no cream paper; it is kept for signboards, blaze plates, blazes and day cottage walls. No gradients, blur or shadows.

Of the tints, sky-dusk drifts furthest from its parent (it reads bluer than lake). It is a recorded dusk value, not a licence for more blues.

### Named Rules
**The Six Inks Rule.** Every colour on screen is one of the six inks or a screen or overprint of one. If a new value can't be named as "X screened" or "X over charcoal", it does not ship.

**The Oat Is for Signs Rule.** Oat is never a screen ground and never a full-bleed background. It marks things you read off a post: signboards, plates, blazes, banners.

**The Signs Don't Change at Dusk Rule.** Signboards stay oat with charcoal text in both modes; the valley around them changes. Only the signpost stake changes colour (charcoal by day, oat at dusk, from the valley title colour).

## Typography

**Display Font:** Big Shoulders Display, variable, weight 800 (SIL Open Font License; bundled as `big-shoulders-display-latin.woff2` in `FernFiction/Resources/Fonts`), falling back to SF Compressed Black if it fails to load.
**Body Font:** Libre Franklin, variable (SIL Open Font License; bundled as `libre-franklin-latin.woff2`), through `Font.reading(_:weight:)`: each iOS text style's size, scaled with `UIFontMetrics`, falling back to SF if it fails to load. Every screen uses it; `RootView` sets it as the default font, so text without its own font reads in it too.

**Why this pair:** Libre Franklin descends from Franklin Gothic, the American gothic that condensed park-poster lettering was set beside. It is plainer and wider than Big Shoulders, so the two never compete: the sign shouts, the text explains.

**Character:** A tall, condensed park-signpost face against a plain gothic reading face. The poster face is the sign; Libre Franklin is the information.

### Hierarchy
- **Display** (800, 60pt, scaled relative to Large Title): "Fern & Fiction" in the village poster header only.
- **Headline** (800, 44pt): the title row at the top of the List (trail index) view.
- **Title** (800, 34pt): the trail name on a cottage screen's oat header row, beside a 44pt blaze.
- **Sign** (800, 22pt, scaled relative to Headline): the genre name on a cottage signboard; one line, shrinks to 70% before truncating.
- **Stop number** (800, 24pt, scaled relative to Headline): the numbered stops down a cottage's book list, in the trail colour.
- **Book title** (800, 44pt, scaled relative to Large Title): the title at the top of the Book page.
- **Section** (700, 24pt, scaled relative to Title 3): "Before you read" and "Read, borrow or buy" on the Book page.
- **Reading** (Libre Franklin, body size): the byline (author 600, "first published" 400 in ink-soft, on one baseline), fact labels (500) and reviewed values (600); "Not yet reviewed" tags at subheadline 500.
- **Body** (`Font.reading(.body)`, 600 for titles): book titles, trail names in lists, labelled values.
- **Secondary** (`Font.reading(.subheadline)`): author and year, book counts, the poster subtitle (500).
- **Label** (`Font.reading(.footnote)`): the sample banner and trail-end sign (500).
- **Caption** (`Font.reading(.caption1)`, 500/600): the book count on a signboard and the "You are here" badge.

### Named Rules
- **All app text uses the bundled pair: Big Shoulders through `Font.poster`, everything else Libre Franklin through `Font.reading(_:weight:)`. Never SF text styles (`.font(.body)`, `.headline`, `.subheadline`, `.footnote`, `.caption`, `.title…`), Inter or Roboto.** System chrome (tab bar, navigation bar, segmented picker, search field) keeps the system font.
  Why: the system font makes the app read as a stock template.
  <!-- 2026-12-11: "pairing distinct display and body fonts rather than default system/Inter/Roboto fonts" (checked by StyleRuleTests) -->
- **Never use emoji as icons.** Use trail blazes (`BlazeView`) or SF Symbols.
  Why: emoji render differently on every OS and read as childish, which the owner rejected.
  <!-- 2026-12-11: "Avoid … emojis used as UI icons" (checked by StyleRuleTests) -->
- **A row that mixes faces or weights (author and year, a label and its value) aligns with `HStack(alignment: .firstTextBaseline)`.**
  Why: mixed sizes on centre alignment sit slightly off and look unconsidered.
  <!-- 2026-12-11: "align baselines" -->

**The Signpost Voice Rule.** Big Shoulders Display is used for titles, signboards, trail names, stop numbers and Book page section headings only. Every sentence, label, value and control is the reading face, Libre Franklin.

**The Scales With the Reader Rule.** Poster type is passed through `UIFontMetrics` against a matching text style, so it grows with Dynamic Type like the reading text around it. Never set a fixed poster size outside `Font.poster`.

## Layout

- **Never lay out three or more same-size cards in a row or grid.** Use the list, the trail, or varied sizes.
  Why: the uniform card row is the most recognisable template pattern.
  <!-- 2026-12-11: "Avoid … three-card uniform grids" -->

The Wander view is one tall scrolling canvas sized from the screen width. The sky band runs 0–460pt, the meadow's near hill line sits at ~400pt, and the trail starts at the trailhead (centre, 406pt). Cottages alternate left (27% of width) and right (73%), starting at 500pt and spaced 196pt apart (more at large text sizes: spacing is the tallest signboard + 120pt when that is larger). The main trail passes 32pt to the far side of centre at each cottage, holds its line for 126pt beside it (or the tallest board + 64pt), then crosses the valley and ends 56pt below its last straight run; a short spur bends into each cottage door. Signposts hang under the house toward the outer edge, away from the trail, and each marker is 168pt wide, clamped 12pt inside the screen edges. Contour lines repeat every 98pt; pine stands sit on the side of the valley each cottage isn't on. The title block is inset 20pt and starts 124pt from the top, under the Wander / List segmented picker (200pt wide) in the navigation bar.

The working screens use standard inset-grouped lists on the ground colour, with plate-coloured rows. Spacing inside rows steps through 6, 8, 12 and 14pt; sign padding is 9 × 12pt.

## Elevation & Depth

The system is flat. Nothing the app draws has a shadow, blur or gradient. Depth on the map comes from stacked flat bands, front to back: meadow, near ridge (pine), far ridge (lake overprint), sky, with the sun tucked behind the far ridge. On list screens depth is one tonal step: plate rows on a ground. System chrome (navigation bar, tab bar, segmented control) keeps its stock iOS materials and is not restyled.

### Named Rules
**The Silkscreen Rule.** Every drawn surface is a flat ink area with a hard edge. Separation comes from a change of ink, never from a shadow or a fade.

## Shapes

Signs are nearly square-cornered (2px radius): signboards, the trail-end sign. Blaze plates round their corners at 8% of their size. Houses, ridges, trees and blazes are built from hard primitives: triangles, rectangles, circles, a 45° diamond and twin bars. The trail is a 4pt round-capped dash (10 on, 9 off); contours are 1.5pt strokes. The only fully rounded shapes are the HerePin head and the "You are here" capsule badge. List rows take the system inset-grouped radius.

## Components

### Signboard (cottage marker)
Park sign hung under a house. The whole marker (house plus sign) is one button.
- **Shape:** oat board (`SignPlate`), 2px radius, a 1.25pt charcoal line routed 3pt inside the edge, min height 44pt, padded 9 × 12pt, on a 4 × 12pt stake. The routed line is what outlines the board by day, where oat and the meadow are 1.06:1. The trail-end sign and the Book page's trail sign use the same plate.
- **Content:** an unplated 26pt blaze, the genre name in Sign type, and "N books" in caption medium at 75% charcoal.
- **Press:** scales to 0.96 with a 0.15s ease-out.
- **Accessibility:** decorative parts hidden; one label, "Romance cottage, 1 book, you are here".

### Blaze and BlazeView
The genre's painted trail marker, one ink plus one shape. On its own oat plate in lists and on dark grounds (default 28pt, mark inset 20%); painted straight onto a signboard that is already oat (`plated: false`, inset 8%). Always hidden from VoiceOver, because the genre name sits beside it.

| Genre | Mark | Ink |
|---|---|---|
| Romance | circle | rust |
| Romantasy | diamond | marigold |
| Fantasy | triangle | pine |
| Mystery & Thriller | square | charcoal |
| Science Fiction | circle | lake |
| Literary | twin bars | pine |
| Horror | triangle | charcoal |
| Historical | square | rust |

No two genres share both mark and ink. Trail names read "<Genre> Trail".

### Trail and its draw
The dashed main trail and spurs, in rust by day and marigold at dusk. On first view the trail draws itself down the valley: `trim` from 0 to 1 over 1.8s with `timingCurve(0.16, 1, 0.3, 1)`. Under Reduce Motion it appears fully drawn with no animation. It draws once per view lifetime.

### Door
Tapping a cottage folds its door toward the hinge (scale to 18% from the leading edge, 0.24s ease-out) onto a marigold doorway, then the cottage screen slides in at 0.28s; the door shuts again, unanimated, once the screen covers the map. Under Reduce Motion the screen opens at once and the door never moves.

### Seasons
The valley follows the calendar, flipped for southern-hemisphere regions (`Season.current`; `-season` pins one for screenshots). Each season adds one mark, from the six inks only:
- **Spring:** dots of rust and marigold below each pine stand (marigold at dusk).
- **Summer:** the valley as designed.
- **Autumn:** pines take rust, pine and marigold in turn (the dusk roof red, pine and marigold at dusk).
- **Winter:** oat snow caps with a zigzag snowline on every ridge peak; the meadow becomes lake screened over it (`#E6EDEF` by day, `#172024` at dusk) with matching contours.
Every season's palette passes the same contrast tests as summer (`Valley.all`).

### Cottage interior
The head of a cottage screen is the inside of the house (`CottageInterior`): a pine-panelled room (charcoal plank lines every 26pt) that stays pine in both modes; the trail's sign on the wall (`SignPlate`, 36pt blaze, poster 30pt), kept clear of the window and wrapping at large text sizes; a window in an oat frame onto the valley in the current season and light; and a rust shelf over a charcoal floor holding one spine per book (oat, lake, marigold, rust, charcoal in turn, each with a band), as many as fit.

### HerePin
A marigold map pin (22pt head with a charcoal dot, 12 × 9pt point) sitting over the house of the last cottage visited. In the List view the same fact is a marigold capsule badge reading "You are here" in charcoal caption semibold.

### TrailEndSign
An oat sign (2px radius, 8 × 14pt padding, max 260pt wide) at the bottom of the trail in footnote medium charcoal. While the catalog is the sample it reads "End of the trail. These are sample books while the catalog is built."; with the live catalog, "End of the trail. More cottages as the catalog grows."

### Cottage screen
Opens with the cottage interior (above) as its first row.
A "N stops" section of plate rows, each led by its stop number in Poster type, rust by day and marigold at dusk. Opening a cottage records it as "you are here".

### Book detail
A trail-guide page on the ground, not a grouped list. From the top: the cover (120pt wide) when the book has one; the title in the poster face (44pt); the byline in Libre Franklin on one baseline; the book's trail as a village signboard (oat, 2px radius, blaze painted on, a 4×12 post in the title ink); one run of the dashed trail (4pt, dash 10/9, in `Theme.trail`) as the page's only rule; "Before you read" with Spice and Content warnings on a single plate (`Theme.plate`, 2px radius, hairline between rows); "About this book" (when there is a description) in reading body with 3pt extra leading and a footnote crediting Open Library; "Read, borrow or buy" as one plate of link rows (symbol in the accent, title in body semibold, site name in subheadline ink-soft, an up-right arrow; hairlines between rows; 56pt minimum height), library first and bookshop last, with a footnote that the links search each site and earn nothing. Links open in an in-app Safari sheet. Spacing: 20pt side margins, 16pt header gaps, 24pt around the trail rule, 28pt between sections, 10pt from a section heading to its content. At accessibility text sizes a fact's label and value stack instead of sitting side by side.

**The Unmapped Rule (the page's signature).** Anything not surveyed yet sits in a dashed outline: ink-soft at 70%, 1.5pt, dash 4/3, the trail's dash in miniature. Reviewed facts print solid in ink. So "Not yet reviewed" and "links are on the way" read as gaps on the map, never as answers. A missing review reads "Not yet reviewed", never "none"; a reviewed book with no warnings reads "None noted".

### Browse
A searchable list of plate rows ("Title, author, mood or trope"), pull to refresh when there is a catalog server, and a footnote row in ink-soft when the last refresh failed ("Couldn't update the catalog. Showing the copy saved …"), each led by the book's cover (`CoverView`, 40pt wide) and a book row. The system "no results" view handles empty searches.

### Cover
`CoverView`: the Open Library cover at 2:3, 2px radius, a 1pt ink hairline at 12%. Until it loads, or when a book has no cover or it fails, the book's plated blaze stands on a plate in the same frame, so rows never jump and no broken image shows. Decorative to VoiceOver: the title beside it is what's read. Covers sit in rows and at the head of the Book page only; never a carousel.

### Sample banner
An oat row with a leaf symbol and footnote charcoal text, shown at the top of the List view and Browse (when not searching) while the catalog is a sample. On Wander the trail-end sign carries the same fact ("These are sample books while the catalog is built."); the sky stays clear of body text.

### Navigation
A four-tab `TabView` (Village, Browse, Library, Profile) with SF Symbols, tinted with `Theme.accent`: pine by day, marigold at dusk. The Village tab's navigation bar holds the Wander / Map / List segmented picker; the choice persists. Wander is the 3D village: one genre's cabin at a time, dressed for its genre, with a carved trail sign by the path. Swipe, the arrow plates or the blaze strip walk the trail to another cabin (the scene slides the way you walked, and the camera settles in over 1.1s); tapping the cabin, its sign or "Go in" walks the camera up to the door (1.0s), the door swings open onto a lit room, and the cottage screen opens. Under Reduce Motion cabins cross-fade and "Go in" opens at once. Map is the flat silkscreen trail map with its seasons. List is the plain trail index and the VoiceOver-friendly way through the village.

## Do's and Don'ts

### Do:
- **Do** draw every new surface from the six inks, or from a screen or overprint of one that you can name.
- **Do** keep signboards oat with charcoal text and a charcoal routed line, 2px radius, in both modes (`SignPlate`).
- **Do** give every new genre a blaze whose mark-and-ink pair is unused.
- **Do** set titles, signs, trail names, stop numbers and Book page section headings in Big Shoulders Display through `Font.poster`, and reading text through `Font.reading`.
- **Do** put unreviewed or not-yet-available information in the dashed Unmapped outline.
- **Do** ship a dusk value for every day value: light mode is the day valley, dark mode the dusk valley.
- **Do** show unreviewed spice and warnings as "Not yet reviewed", and label the sample catalog on Wander, List and Browse.
- **Do** keep the trail draw at 1.8s `timingCurve(0.16, 1, 0.3, 1)` and skip it under Reduce Motion.
- **Do** keep a List equivalent for anything added to the Wander map.

### Don't:
- **Don't** add gradients, blur or shadows to anything the app draws.
- **Don't** use oat, or any cream, as a screen ground; no cream-paper look.
- **Don't** introduce a hue that isn't one of the six inks.
- **Don't** make it too childish; the owner rejected that outright.
- **Don't** make it generic-bookish: no cream paper, no old serif, no cover carousel under a cute header.
- **Don't** make it too plain: working screens still carry blazes, oat signs and poster-type numbers.
- **Don't** write "none" or "0" for a review that hasn't happened.
- **Don't** use Big Shoulders Display for sentences, buttons or values.

## Known Gaps

- The `AccentColor` asset is still the old green pair (#2E6648 / #8FC9A3), not `Theme.accent`. Anything that reads the asset instead of the theme tints green.
- The Big Shoulders Display and Libre Franklin OFL licence texts aren't bundled with the fonts yet.
- No Dynamic Type (large accessibility sizes) or VoiceOver captures yet; the review shots cover default size only.
