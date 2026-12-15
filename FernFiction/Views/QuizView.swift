import SwiftUI
import UIKit

/// The quiz (QUIZ.md): seven questions, one per screen, then the picks. Every question has an "any" answer chosen
/// by default, so Next with nothing changed skips it. Shown as a sheet from the village and from Profile.
struct QuizView: View {
    let catalog: Catalog
    @State private var answers: QuizAnswers
    /// 0–6 are the questions; 7 is the results.
    @State private var step: Int
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var questionFocused: Bool
    @State private var rememberWarnings: Bool
    @State private var confirmLeave = false
    /// The answers the quiz opened with, to tell whether leaving would lose anything.
    private let opening: QuizAnswers
    private let memory: QuizMemory

    static let questionCount = 7

    init(catalog: Catalog, answers: QuizAnswers? = nil, showResults: Bool = false, memory: QuizMemory = QuizMemory()) {
        self.catalog = catalog
        self.memory = memory
        let start = answers ?? memory.load() ?? QuizAnswers()
        opening = start
        _answers = State(initialValue: start)
        _step = State(initialValue: showResults ? Self.questionCount : 0)
        _rememberWarnings = State(initialValue: memory.remembersWarnings)
    }

    var body: some View {
        NavigationStack {
            Group {
                if step < Self.questionCount {
                    question
                } else {
                    QuizResultsView(catalog: catalog, answers: answers, retake: { go(to: 0) })
                }
            }
            .background(Theme.ground)
            .navigationTitle(step < Self.questionCount ? "Help me choose" : "Your picks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { if losesAnswers { confirmLeave = true } else { dismiss() } }
                        .tint(Theme.accent)
                        .confirmationDialog("Leave the quiz?", isPresented: $confirmLeave, titleVisibility: .visible) {
                            Button("Leave and lose these answers", role: .destructive) { dismiss() }
                            Button("Keep going", role: .cancel) {}
                        } message: {
                            Text("Answers are kept once you reach your picks.")
                        }
                }
            }
        }
        .font(.reading(.body))
        // A swipe down mid-quiz would drop the answers without a word; it asks through Close instead.
        .interactiveDismissDisabled(losesAnswers)
    }

    /// Mid-quiz with answers that differ from the ones it opened with: closing now would lose them.
    private var losesAnswers: Bool { step < Self.questionCount && answers.withoutSeed != opening.withoutSeed }

    private func go(to next: Int) {
        if next == Self.questionCount {
            answers.seed = UInt64.random(in: 1 ... UInt64.max)
            memory.save(answers)
        }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { step = next }
        questionFocused = true
    }

    // MARK: Questions

    private var question: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Question \(step + 1) of \(Self.questionCount)")
                        .font(.reading(.footnote, weight: 600))
                        .foregroundStyle(Theme.inkSoft)
                    Text(Self.titles[step])
                        .font(.poster(34, relativeTo: .title1))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($questionFocused)
                    Text(Self.hints[step])
                        .font(.reading(.subheadline))
                        .foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 8, leading: 4, bottom: 4, trailing: 4))
            }
            choices
        }
        .scrollContentBackground(.hidden)
        .id(step)
        .transition(.opacity)
        .safeAreaInset(edge: .bottom) { controls }
    }

    static let titles = [
        "Which cottages are you in the mood for?",
        "How much spice?",
        "Anything you'd rather not read about?",
        "Who's it for?",
        "How long?",
        "Older or newer?",
        "A book you loved?",
    ]

    static let hints = [
        "Pick as many as you like.",
        "We only pick books reviewed at or below your level.",
        "Books with these are never picked. Open a group to choose.",
        "From how the publisher shelves it.",
        "This changes the order, never what's left out.",
        "This changes the order, never what's left out.",
        "We'll favour the same author, the same cottages and similar spice.",
    ]

    @ViewBuilder private var choices: some View {
        switch step {
        case 0:
            Section {
                ChoiceRow(title: "Surprise me", detail: "Every cottage", selected: answers.cottages.isEmpty, multi: false) {
                    answers.cottages = []
                }
                ForEach(Genre.allCases) { genre in
                    ChoiceRow(title: genre.name, selected: answers.cottages.contains(genre), multi: true) {
                        if !answers.cottages.insert(genre).inserted { answers.cottages.remove(genre) }
                    }
                }
            }
        case 1:
            Section {
                ForEach(SpiceLevel.allCases.filter { $0 != .explicit }, id: \.self) { level in
                    ChoiceRow(title: level == .noSpice ? "No spice" : "Up to \(level.name.lowercased())",
                              detail: level.meaning, selected: answers.spiceCeiling == level, multi: false) {
                        answers.spiceCeiling = level
                    }
                }
                ChoiceRow(title: "Any", detail: "Spice doesn't matter", selected: answers.spiceCeiling == nil, multi: false) {
                    answers.spiceCeiling = nil
                }
            }
        case 2:
            Section {
                ChoiceRow(title: "Nothing to avoid", selected: answers.avoid.isEmpty, multi: false) { answers.avoid = [] }
            }
            ForEach(WarningVocabulary.groups, id: \.name) { group in
                Section {
                    DisclosureGroup {
                        ForEach(group.warnings, id: \.self) { warning in
                            ChoiceRow(title: warning, selected: answers.avoid.contains(warning), multi: true) {
                                if !answers.avoid.insert(warning).inserted { answers.avoid.remove(warning) }
                            }
                        }
                    } label: {
                        let chosen = group.warnings.filter(answers.avoid.contains).count
                        HStack {
                            Text(group.name).font(.reading(.body, weight: 600)).foregroundStyle(Theme.ink)
                            Spacer()
                            if chosen > 0 {
                                Text("\(chosen) chosen").font(.reading(.subheadline)).foregroundStyle(Theme.inkSoft)
                            }
                        }
                    }
                    .tint(Theme.accent)
                    .listRowBackground(Theme.plate)
                }
            }
            // What a reader avoids can say what they've lived through, so it isn't kept unless they ask.
            Section {
                if memory.remembers {
                    Toggle("Remember these on this phone", isOn: $rememberWarnings)
                        .font(.reading(.body, weight: 600))
                        .tint(Theme.accent)
                        .listRowBackground(Theme.plate)
                        .onChange(of: rememberWarnings) { _, on in memory.remembersWarnings = on }
                }
            } footer: {
                Text(memory.remembers && rememberWarnings
                     ? "Anyone who opens the quiz on this phone will see these chosen."
                     : "These are used for this quiz only and forgotten when it closes.")
                    .font(.reading(.footnote))
            }
        case 3:
            Section {
                ForEach(Audience.allCases, id: \.self) { audience in
                    ChoiceRow(title: audience.name, selected: answers.audience == audience, multi: false) {
                        answers.audience = audience
                    }
                }
                ChoiceRow(title: "Either", selected: answers.audience == nil, multi: false) { answers.audience = nil }
            }
        case 4:
            Section {
                ForEach(QuizLength.allCases) { length in
                    ChoiceRow(title: length.name, detail: length.range, selected: answers.length == length, multi: false) {
                        answers.length = length
                    }
                }
                ChoiceRow(title: "Any length", selected: answers.length == nil, multi: false) { answers.length = nil }
            }
        case 5:
            Section {
                ForEach(QuizEra.allCases) { era in
                    ChoiceRow(title: era.name, detail: era.range, selected: answers.era == era, multi: false) {
                        answers.era = era
                    }
                }
                ChoiceRow(title: "Either", selected: answers.era == nil, multi: false) { answers.era = nil }
            }
        default:
            LovedBookPicker(catalog: catalog, lovedID: $answers.lovedBookID)
        }
    }

    private var controls: some View {
        HStack(spacing: 12) {
            if step > 0 {
                Button("Back") { go(to: step - 1) }
                    .font(.reading(.body, weight: 600))
                    .frame(minHeight: 44)
                    .tint(Theme.accent)
            }
            Spacer()
            // The system's prominent button; plate-coloured text keeps contrast on marigold at dusk, where white fails.
            Button { go(to: step + 1) } label: {
                Text(step == Self.questionCount - 1 ? "See my picks" : "Next")
                    .font(.reading(.body, weight: 700))
                    .foregroundStyle(Theme.plate)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 32)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: 2))
            .controlSize(.large)
            .tint(Theme.accent)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Theme.ground)
    }
}

/// One answer. Single-choice answers show a radio mark, multi-choice ones a tick box; VoiceOver hears "selected".
private struct ChoiceRow: View {
    let title: String
    var detail: String? = nil
    let selected: Bool
    let multi: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.reading(.body, weight: 600)).foregroundStyle(Theme.ink)
                    if let detail {
                        Text(detail).font(.reading(.subheadline)).foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: multi ? (selected ? "checkmark.square.fill" : "square")
                                        : (selected ? "largecircle.fill.circle" : "circle"))
                    .font(.reading(.title3))
                    .foregroundStyle(selected ? Theme.accent : Theme.inkSoft)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(Theme.plate)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Question 7: search the catalog for a book the reader loved.
private struct LovedBookPicker: View {
    let catalog: Catalog
    @Binding var lovedID: String?
    @State private var query = ""

    var body: some View {
        let loved = lovedID.flatMap { id in catalog.books.first { $0.id == id } }
        Section {
            if let loved {
                HStack(spacing: 12) {
                    CoverView(book: loved, width: 36)
                    BookRow(book: loved)
                    Spacer(minLength: 8)
                    Button("Clear") { lovedID = nil }
                        .font(.reading(.subheadline, weight: 600))
                        .tint(Theme.accent)
                }
                .listRowBackground(Theme.plate)
            } else {
                TextField("Search by title or author", text: $query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .frame(minHeight: 44)
                    .listRowBackground(Theme.plate)
            }
        } footer: {
            Text(loved == nil ? "Optional. Skip it with Next." : "Not picked back to you.")
                .font(.reading(.footnote))
        }
        if loved == nil && !query.trimmingCharacters(in: .whitespaces).isEmpty {
            let found = catalog.search(query).prefix(8)
            Section {
                if found.isEmpty {
                    Text("No book in the catalog matches.").foregroundStyle(Theme.inkSoft).listRowBackground(Theme.plate)
                }
                ForEach(Array(found)) { book in
                    Button { lovedID = book.id; query = "" } label: {
                        HStack(spacing: 12) {
                            CoverView(book: book, width: 36)
                            BookRow(book: book)
                        }
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Theme.plate)
                }
            }
        }
    }
}

/// The picks: one section per chosen cottage, each pick with why. Unreviewed books stay out unless asked for.
struct QuizResultsView: View {
    let catalog: Catalog
    let answers: QuizAnswers
    let retake: () -> Void
    @State private var showUnreviewed: Bool
    /// Which handful of each cottage's equally good fits is showing.
    @State private var pages: [Genre: Int] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(catalog: Catalog, answers: QuizAnswers, showUnreviewed: Bool = false, retake: @escaping () -> Void) {
        self.catalog = catalog
        self.answers = answers
        self.retake = retake
        _showUnreviewed = State(initialValue: showUnreviewed)
    }

    var body: some View {
        let results = Quiz.picks(from: catalog.books, answers: answers, showUnreviewed: showUnreviewed, pages: pages)
        // Only when unreviewed books are hidden can showing them add any.
        let heldBack = showUnreviewed ? 0 : results.heldBack
        List {
            if catalog.isSample { SampleBanner() }
            ForEach(results.sections) { section in
                Section {
                    ForEach(section.picks) { pick in
                        NavigationLink { BookDetailView(book: pick.book) } label: { PickRow(pick: pick) }
                            .listRowBackground(Theme.plate)
                    }
                    // In the section itself, so the reader sees the handful change where they tapped.
                    if let draw = section.draw {
                        Button {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { pages[section.genre, default: 0] += 1 }
                            UIAccessibility.post(notification: .announcement,
                                                 argument: "Showing \(draw.shown) other \(section.genre.name) books")
                        } label: {
                            Label("Show \(draw.shown) others", systemImage: "arrow.triangle.2.circlepath")
                                .font(.reading(.body, weight: 600))
                                .frame(minHeight: 44)
                        }
                        .tint(Theme.accent)
                        .listRowBackground(Theme.plate)
                    }
                } header: {
                    HStack(spacing: 8) {
                        BlazeView(blaze: section.genre.blaze, size: 20)
                        Text(section.genre.name)
                            .font(.poster(24, weight: 700, relativeTo: .title3))
                            .foregroundStyle(Theme.ink)
                            .textCase(nil)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                } footer: {
                    if let note = section.drawNote ?? section.shortfall {
                        Text(note).font(.reading(.footnote))
                    }
                }
            }
            if heldBack > 0 {
                Section {
                    Button { showUnreviewed = true } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(heldBack == 1 ? "1 more book might fit but isn't reviewed yet."
                                               : "\(heldBack) more books might fit but aren't reviewed yet.")
                                .font(.reading(.subheadline)).foregroundStyle(Theme.ink)
                            Text("Show them").font(.reading(.body, weight: 600)).foregroundStyle(Theme.accent)
                        }
                        .frame(minHeight: 44)
                    }
                    .listRowBackground(Theme.plate)
                }
            }
            Section {
                Button("Retake the quiz", action: retake)
                    .font(.reading(.body, weight: 600)).tint(Theme.accent).listRowBackground(Theme.plate)
            } footer: {
                Text("Picked on this phone from your answers. Nothing is sent anywhere.").font(.reading(.footnote))
            }
        }
        .scrollContentBackground(.hidden)
    }
}

/// A pick: cover, title, author, then each reason on its own line.
private struct PickRow: View {
    let pick: QuizPick

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            CoverView(book: pick.book, width: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(pick.book.title).font(.reading(.body, weight: 600)).foregroundStyle(Theme.ink)
                Text(pick.book.author).font(.reading(.subheadline)).foregroundStyle(Theme.inkSoft)
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(pick.reasons, id: \.text) { reason in
                        Label { Text(reason.text) } icon: {
                            Image(systemName: reason.points > 0 ? "plus" : reason.fits ? "checkmark" : "minus")
                        }
                        .labelStyle(ReasonLabelStyle(fits: reason.fits))
                    }
                }
                .padding(.top, 4)
                if !pick.unreviewed.isEmpty {
                    Text(BookRow.note(pick.unreviewed))
                        .font(.reading(.caption1, weight: 500))
                        .foregroundStyle(Theme.inkSoft)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .overlay(Unmapped(cornerRadius: 2))
                        .padding(.top, 4)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// Plus: earned points. Tick: meets an answer. Dash, in the softer ink: a plain fact that doesn't (or isn't known).
private struct ReasonLabelStyle: LabelStyle {
    let fits: Bool

    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            configuration.icon.font(.reading(.caption1, weight: 700)).foregroundStyle(fits ? Theme.trail : Theme.inkSoft)
                .accessibilityHidden(true)
            configuration.title.font(.reading(.footnote)).foregroundStyle(fits ? Theme.ink : Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
