# The quiz: questions, picks and their entry points

## Anti-Pattern Verdict

Clean. No consent is prechecked, nothing creates urgency, and every opt-out is one tap. Warnings to avoid are kept
only when the reader turns that on.

## Priority Issues

### Minor (degraded experience, recoverable)

**Changing one answer means stepping through all seven questions**
- **What happens:** The results don't show the answers behind them. "Retake the quiz" starts again at question 1,
  with the earlier answers kept.
- **Why it matters:** A reader who wants to raise the spice limit taps Next six times and has to remember what they
  chose elsewhere.
- **Breaks:** recognition rather than recall, and flexibility and efficiency of use.
- **Change:** Show the answers above the picks, each opening its own question and returning to the results.

**Warning groups hide what is in them**
- **What happens:** Question 3 lists seven collapsed groups ([QuizView.swift:138](FernFiction/Views/QuizView.swift:138)).
  Names such as "Relationships" don't reveal that Cheating is inside. "Nothing to avoid" clears every choice in every
  group in one tap, with no notice ([QuizView.swift:134](FernFiction/Views/QuizView.swift:134)).
- **Why it matters:** A reader avoiding one specific theme opens several groups to find it, and can wipe a careful set
  of choices by mistake.
- **Breaks:** recognition rather than recall, and error prevention.
- **Change:** Show each group's warnings under its name, and let a whole group be avoided in one tap.

**Showing unreviewed books cannot be undone**
- **What happens:** "Show them" ([QuizView.swift:353](FernFiction/Views/QuizView.swift:353)) brings unreviewed books
  into the picks, and the control disappears.
- **Why it matters:** A reader who wants only checked books again has to retake the quiz.
- **Breaks:** user control and freedom.
- **Change:** Keep a control to hide unreviewed books again after showing them.

**Closing the quiz part-way drops the new answers without saying so**
- **What happens:** Answers are saved only on reaching the picks. "Close"
  ([QuizView.swift:40](FernFiction/Views/QuizView.swift:40)) on question 5 drops answers 1 to 4, and the quiz reopens
  on the previous run's answers.
- **Why it matters:** A reader interrupted mid-quiz returns to answers that are not the ones they just gave.
- **Breaks:** user control and freedom.
- **Change:** Keep answers as they are given, or start a closed run fresh.

### Cosmetic (polish, not blocking)

**"Surprise me" picks list the cottage as a reason**
- **What happens:** With no cottage chosen, every pick's first reason is its cottage name with the plus mark
  ([Quiz.swift:212](FernFiction/Model/Quiz.swift:212)).
- **Why it matters:** The plus reads as "this earned the pick" for something the reader didn't ask for.
- **Breaks:** match between system and real world.
- **Change:** Leave the cottage out of the reasons when the reader chose "Surprise me".

**The held-back line names one missing review**
- **What happens:** "2 more aren't reviewed for spice yet" counts books also missing a warnings review.
- **Why it matters:** A reader who reviews the cause expects spice reviews alone to release them.
- **Breaks:** match between system and real world.
- **Change:** Name every review the held-back books are missing.

## Positive Findings

- A book that breaks a spice, warning or audience answer is never picked, checked on 300 random catalogs in
  `QuizTests`.
- Unreviewed books are left out of review-based answers and counted, never passed off as fits.
- A fact that doesn't meet an answer, or isn't known, shows a dash in the softer ink and never a tick.
- Every question has an explicit "any" answer, selected by default, so Next skips it.
- Nothing is sent anywhere, no account is needed, and Profile can turn remembering off or forget the answers.
- Each pick's reasons add up to its score, so "why" and order cannot drift apart.
- A cottage whose picks are a draw among equals says how many fit equally well, and pages through them in place.
- The village's "Help me choose" sign carries its words, in every village view.
