import SafariServices
import SwiftUI

/// Places the Village tab can navigate to.
enum Route: Hashable {
    case cottage(Genre)
    case book(Book)
}

struct RootView: View {
    let catalog: Catalog
    var origin: CatalogStore.Origin = .sample
    /// Why the catalog on screen isn't the latest, if it isn't.
    var notice: String? = nil
    /// Fetches the catalog again; `nil` when there is no server (sample-only builds).
    var refresh: (() async -> Void)? = nil
    @State private var villagePath: [Route] = []
    @State private var tab = "village"
    @State private var quiz: QuizLaunch?
    private let screen = UserDefaults.standard.string(forKey: "screen") ?? ""

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack(path: $villagePath) {
                VillageView(catalog: catalog, path: $villagePath,
                            scrollTarget: ["map-end": "trail-end", "map-mid": "cottage-2"][screen],
                            openQuiz: { quiz = QuizLaunch() })
                    .navigationDestination(for: Route.self) { route in
                        switch route {
                        case .cottage(let genre): CottageView(genre: genre, books: catalog.books(in: genre))
                        case .book(let book): BookDetailView(book: book)
                        }
                    }
            }
            .tabItem { Label("Village", systemImage: "house.lodge") }
            .tag("village")

            NavigationStack { BrowseView(catalog: catalog, notice: notice, refresh: refresh) }
                .tabItem { Label("Browse", systemImage: "books.vertical") }
                .tag("browse")
            NavigationStack { LibraryView() }
                .tabItem { Label("Library", systemImage: "bookmark") }
                .tag("library")
            NavigationStack { ProfileView(catalog: catalog, origin: origin, openQuiz: { quiz = QuizLaunch() }) }
                .tabItem { Label("Profile", systemImage: "person.crop.circle") }
                .tag("profile")
        }
        .tint(Theme.accent)
        // Text without its own font (list rows, labelled values, empty states) reads in Libre Franklin too.
        .font(.reading(.body))
        .onAppear(perform: openLaunchScreen)
        .sheet(item: $quiz) { launch in
            QuizView(catalog: catalog, answers: launch.answers, showResults: launch.showResults)
        }
    }

    /// Screenshot hook: `-screen village|village-door|map|map-end|map-mid|list|cottage|book|browse|browse-filters|
    /// browse-filtered|feedback|quiz|quiz-results|quiz-held` opens that screen at launch.
    private func openLaunchScreen() {
        switch screen {
        case "list": UserDefaults.standard.set("List", forKey: "villageMode")
        case "cottage": villagePath = [.cottage(.fantasy)]
        case "book":
            if let book = catalog.books(in: .fantasy).first { villagePath = [.cottage(.fantasy), .book(book)] }
        case "browse", "browse-filters", "browse-filtered": tab = "browse"
        case "feedback": tab = "profile"
        case "village", "village-door": UserDefaults.standard.set("Wander", forKey: "villageMode")
        case "quiz": quiz = QuizLaunch(answers: QuizAnswers())
        // Answers no review is needed for, so the unreviewed sample shelf still shows picks and their reasons.
        case "quiz-results":
            quiz = QuizLaunch(answers: QuizAnswers(cottages: [.fantasy, .romantasy], era: .modern, seed: 1), showResults: true)
        // A spice ceiling and a warning to avoid: on an unreviewed shelf, everything is held back for review.
        case "quiz-held":
            quiz = QuizLaunch(answers: QuizAnswers(cottages: [.romance, .romantasy], spiceCeiling: .mild,
                                                   avoid: ["Sexual assault"], seed: 1), showResults: true)
        case "map", "map-end", "map-mid": UserDefaults.standard.set("Map", forKey: "villageMode")
        default: break
        }
    }
}

/// How to open the quiz sheet: with given answers (screenshots) or the remembered ones, at question 1 or the picks.
struct QuizLaunch: Identifiable {
    let id = UUID()
    var answers: QuizAnswers? = nil
    var showResults = false
}

/// A genre's cottage: its trail sign, then each book as a stop along the trail.
struct CottageView: View {
    let genre: Genre
    let books: [Book]
    @AppStorage("lastCottage") private var lastCottage: String = ""

    var body: some View {
        List {
            Section {
                CottageInterior(genre: genre, bookCount: books.count)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Theme.pine)
            }
            Section(books.count == 1 ? "1 stop" : "\(books.count) stops") {
                if books.isEmpty {
                    Text("No books on this trail yet.").foregroundStyle(Theme.inkSoft)
                }
                ForEach(Array(books.enumerated()), id: \.element) { i, book in
                    NavigationLink(value: Route.book(book)) {
                        HStack(spacing: 12) {
                            Text("\(i + 1)")
                                .font(.poster(24, relativeTo: .headline))
                                .foregroundStyle(Theme.trail)
                                .frame(minWidth: 24)
                            BookRow(book: book)
                        }
                    }
                    .listRowBackground(Theme.plate)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground)
        .navigationTitle(genre.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1) } }
        .onAppear { lastCottage = genre.rawValue }
    }
}

struct BrowseView: View {
    let catalog: Catalog
    var notice: String? = nil
    var refresh: (() async -> Void)? = nil
    @State private var query = ""
    @State private var filter: BrowseFilter
    @State private var showFilters: Bool

    init(catalog: Catalog, notice: String? = nil, refresh: (() async -> Void)? = nil) {
        self.catalog = catalog
        self.notice = notice
        self.refresh = refresh
        // Screenshot hooks: `-screen browse-filters` opens the sheet; `-screen browse-filtered` filters to Mild or
        // less with no sexual assault, which on the unreviewed sample shelf shows the "not yet reviewed" empty state.
        let screen = UserDefaults.standard.string(forKey: "screen")
        _showFilters = State(initialValue: screen == "browse-filters")
        _filter = State(initialValue: screen == "browse-filtered"
            ? BrowseFilter(spice: [.noSpice, .mild], leaveOut: ["Sexual assault"]) : BrowseFilter())
    }

    var body: some View {
        // One search pass: the books that match once unreviewed ones are let in, then the reviewed matches among them.
        // The wider list also says whether "Show books not yet reviewed" would list anything.
        let candidates = catalog.browse(query, filter: filter.withUnreviewed)
        let results = filter.showUnreviewed ? candidates : candidates.filter(filter.matches)
        let list = List {
            if let notice, query.isEmpty {
                Label(notice, systemImage: "wifi.exclamationmark")
                    .font(.reading(.footnote))
                    .foregroundStyle(Theme.inkSoft)
                    .listRowBackground(Theme.plate)
            }
            if catalog.isSample && query.isEmpty && !filter.isActive {
                SampleBanner()
            }
            if filter.isActive || filter.sort != .title {
                FilterSummary(filter: filter, count: results.count, edit: { showFilters = true },
                              clear: { filter = BrowseFilter() })
            }
            ForEach(results) { book in
                NavigationLink { BookDetailView(book: book) } label: {
                    HStack(spacing: 12) {
                        CoverView(book: book, width: 40)
                        BookRow(book: book, unreviewed: filter.unreviewedParts(of: book))
                    }
                }
                .listRowBackground(Theme.plate)
            }
        }
        .overlay { if results.isEmpty { empty(unreviewedWouldMatch: !candidates.isEmpty) } }
        .scrollContentBackground(.hidden)
        .background(Theme.ground)
        .searchable(text: $query, prompt: "Title, author, mood or trope")
        .navigationTitle("Browse")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showFilters = true } label: {
                    Label("Filter and sort", systemImage: filter.isActive
                          ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                }
                .tint(Theme.accent)
                .accessibilityValue(filter.isActive ? "\(filter.count) on" : "Off")
            }
        }
        .sheet(isPresented: $showFilters) {
            FilterSheet(filter: $filter) { catalog.browse(query, filter: $0).count }
        }
        // Pull to refresh only where there is a catalog server to ask.
        if let refresh {
            list.refreshable { await refresh() }
        } else {
            list
        }
    }

    /// Why nothing is listed, and the one change that would list something. `unreviewedWouldMatch`: showing books not
    /// yet reviewed would list something.
    @ViewBuilder private func empty(unreviewedWouldMatch: Bool) -> some View {
        if filter.needsReviews && !filter.showUnreviewed && unreviewedWouldMatch {
            ContentUnavailableView {
                Label { Text("No reviewed books match").font(.poster(26, relativeTo: .title2)) }
                    icon: { Image(systemName: "leaf") }
            } description: {
                Text("Books nobody has reviewed for spice, warnings or audience yet are hidden while those filters are on, so an unchecked book never slips through.")
                    .font(.reading(.subheadline))
            } actions: {
                Button("Show books not yet reviewed") { filter.showUnreviewed = true }
                    .font(.reading(.body, weight: 600))
                    .tint(Theme.accent)
            }
        } else if !query.isEmpty {
            ContentUnavailableView.search(text: query)
        } else if filter.isActive {
            ContentUnavailableView {
                Label { Text("Nothing matches").font(.poster(26, relativeTo: .title2)) }
                    icon: { Image(systemName: "line.3.horizontal.decrease.circle") }
            } description: {
                Text("No book in the catalog fits all of these filters.").font(.reading(.subheadline))
            } actions: {
                Button("Clear filters") { filter = BrowseFilter() }
                    .font(.reading(.body, weight: 600))
                    .tint(Theme.accent)
            }
        }
    }
}

struct BookRow: View {
    let book: Book
    /// Parts a filter asked about that nobody has reviewed yet ("spice", "warnings"), shown so an unchecked book
    /// is never mistaken for a match.
    var unreviewed: [String] = []

    static func note(_ parts: [String]) -> String {
        let joined = parts.joined(separator: " and ")
        return joined.prefix(1).uppercased() + joined.dropFirst() + " not yet reviewed"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(book.title).font(.reading(.body, weight: 600)).foregroundStyle(Theme.ink)
            Text(book.year.map { "\(book.author) · \(String($0))" } ?? book.author)
                .font(.reading(.subheadline)).foregroundStyle(Theme.inkSoft)
            if !unreviewed.isEmpty {
                Text(Self.note(unreviewed))
                    .font(.reading(.caption1, weight: 500))
                    .foregroundStyle(Theme.inkSoft)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .overlay(Unmapped(cornerRadius: 2))
                    .padding(.top, 4)
            }
        }
        .padding(.vertical, 2)
    }
}

struct BookDetailView: View {
    let book: Book
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var openLink: BookLink?
    @State private var showFeedback = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                TrailRule().padding(.vertical, 24)
                section("Before you read") {
                    VStack(spacing: 0) {
                        FactRow(label: "Spice", value: book.spiceLabel, reviewed: book.spice != nil,
                                detail: book.spice?.meaning, stacked: typeSize.isAccessibilitySize)
                        Rectangle().fill(Theme.ink.opacity(0.12)).frame(height: 1).padding(.leading, 16)
                        FactRow(label: "Content warnings", value: book.warningsLabel, reviewed: book.warnings != nil,
                                stacked: typeSize.isAccessibilitySize)
                        Rectangle().fill(Theme.ink.opacity(0.12)).frame(height: 1).padding(.leading, 16)
                        FactRow(label: "Written for", value: book.audienceLabel, reviewed: book.audience != nil,
                                stacked: typeSize.isAccessibilitySize)
                    }
                    .background(Theme.plate, in: RoundedRectangle(cornerRadius: 2))
                }
                if let about = book.about {
                    section("About this book") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(about)
                                .font(.reading(.body))
                                .foregroundStyle(Theme.ink)
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(book.descriptionCredit)
                                .font(.reading(.footnote))
                                .foregroundStyle(Theme.inkSoft)
                        }
                    }
                    .padding(.top, 28)
                }
                section("Read, borrow or buy") {
                    VStack(alignment: .leading, spacing: 8) {
                        VStack(spacing: 0) {
                            ForEach(Array(book.links.enumerated()), id: \.element.id) { i, link in
                                if i > 0 {
                                    Rectangle().fill(Theme.ink.opacity(0.12)).frame(height: 1).padding(.leading, 52)
                                }
                                LinkRow(link: link) { openLink = link }
                            }
                        }
                        .background(Theme.plate, in: RoundedRectangle(cornerRadius: 2))
                        Text("Each link searches that site. We don't earn anything from them.")
                            .font(.reading(.footnote))
                            .foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 28)
                Button { showFeedback = true } label: {
                    Label("Something wrong with this book? Tell us", systemImage: "exclamationmark.bubble")
                        .font(.reading(.subheadline, weight: 600))
                        .frame(minHeight: 44)
                }
                .padding(.top, 20)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .background(Theme.ground)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $openLink) { link in
            SafariView(url: link.url).ignoresSafeArea()
        }
        .sheet(isPresented: $showFeedback) {
            FeedbackSheet(screen: "book", book: book, topic: .book)
        }
    }

    /// Title in the poster face, byline on one baseline, then the book's trail sign: the same board as in the village.
    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            if book.coverURL != nil {
                CoverView(book: book, width: 120)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(book.title)
                    .font(.poster(44, relativeTo: .largeTitle))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                (Text(book.author).font(.reading(.body, weight: 600)).foregroundStyle(Theme.ink)
                 + Text(book.year.map { "  ·  first published \(String($0))" } ?? "").font(.reading(.body)).foregroundStyle(Theme.inkSoft))
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    BlazeView(blaze: book.genre.blaze, size: 24, plated: false)
                    Text(book.genre.trailName)
                        .font(.poster(22, relativeTo: .headline))
                        .foregroundStyle(Theme.charcoal)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .modifier(SignPlate())
                Rectangle().fill(Theme.ink).frame(width: 4, height: 12).padding(.leading, 23)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Trail: \(book.genre.trailName)")
            if book.cottages.count > 1 {
                Text("Also on the " + book.cottages.dropFirst().map(\.trailName).joined(separator: " and the "))
                    .font(.reading(.subheadline))
                    .foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 16)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.poster(24, weight: 700, relativeTo: .title3))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

/// A book's cover from Open Library at a 2:3 shape. Until it loads, or when the book has no cover or it fails to
/// load, the book's trail blaze stands in on a plate, so a row never jumps or shows a broken image. Decorative:
/// the title beside it is what VoiceOver reads.
struct CoverView: View {
    let book: Book
    let width: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 2)
        AsyncImage(url: book.coverURL, transaction: Transaction(animation: nil)) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                ZStack {
                    Theme.plate
                    BlazeView(blaze: book.genre.blaze, size: min(24, width * 0.6))
                }
            }
        }
        .frame(width: width, height: width * 1.5)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Theme.ink.opacity(0.12), lineWidth: 1))
        .accessibilityHidden(true)
    }
}

/// One read, borrow or buy link: what it does, the site's name, and an arrow out. Opens in a Safari sheet.
struct LinkRow: View {
    let link: BookLink
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 14) {
                Image(systemName: link.symbol)
                    .font(.reading(.body, weight: 600))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(link.title).font(.reading(.body, weight: 600)).foregroundStyle(Theme.ink)
                    Text(link.site).font(.reading(.subheadline)).foregroundStyle(Theme.inkSoft)
                }
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right")
                    .font(.reading(.subheadline, weight: 600))
                    .foregroundStyle(Theme.inkSoft)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(link.title), \(link.site)")
        .accessibilityHint("Opens the site")
        .accessibilityAddTraits(.isLink)
    }
}

/// The site in an in-app Safari sheet, so the reader comes straight back to the book.
struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let safari = SFSafariViewController(url: url)
        safari.preferredControlTintColor = UIColor(Theme.accent)
        return safari
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

/// One reviewed fact. Reviewed values print solid in ink; unreviewed ones sit in a dashed "unmapped" outline,
/// the same dash as the trail, so a gap in the data never reads as an answer.
struct FactRow: View {
    let label: String
    let value: String
    let reviewed: Bool
    /// A plain-words line under the row, e.g. what a spice level means on the page.
    var detail: String? = nil
    var stacked = false

    var body: some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                             : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        VStack(alignment: .leading, spacing: 4) {
            row(layout)
            if let detail {
                Text(detail).font(.reading(.subheadline)).foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func row(_ layout: AnyLayout) -> some View {
        layout {
            Text(label).font(.reading(.body, weight: 500)).foregroundStyle(Theme.ink)
            if !stacked { Spacer(minLength: 0) }
            if reviewed {
                Text(value).font(.reading(.body, weight: 600)).foregroundStyle(Theme.ink)
                    .multilineTextAlignment(stacked ? .leading : .trailing)
            } else {
                Text(value).font(.reading(.subheadline, weight: 500)).foregroundStyle(Theme.inkSoft)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .overlay(Unmapped(cornerRadius: 2))
            }
        }
    }
}

/// A dashed outline for anything not surveyed yet.
struct Unmapped: View {
    var cornerRadius: CGFloat = 2

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .strokeBorder(Theme.inkSoft.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            .accessibilityHidden(true)
    }
}

/// A short run of the village trail, used as the page's one rule.
struct TrailRule: View {
    var body: some View {
        Canvas { ctx, size in
            var p = Path()
            p.move(to: CGPoint(x: 2, y: size.height / 2))
            p.addLine(to: CGPoint(x: size.width - 2, y: size.height / 2))
            ctx.stroke(p, with: .color(Theme.trail), style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [10, 9]))
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

struct LibraryView: View {
    var body: some View {
        ContentUnavailableView(
            "Your library",
            systemImage: "bookmark",
            description: Text("Save favorites, build reading lists and track what you're reading once accounts open. Browsing will always work without one.")
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.ground)
        .navigationTitle("Library")
    }
}

struct ProfileView: View {
    let catalog: Catalog
    var origin: CatalogStore.Origin = .sample
    var openQuiz: () -> Void = {}
    @State private var remembersQuiz = QuizMemory().remembers
    @State private var hasQuizAnswers = QuizMemory().hasAnswers
    // Screenshot hook: `-screen feedback` opens the feedback form.
    @State private var showFeedback = UserDefaults.standard.string(forKey: "screen") == "feedback"

    /// Where the books on screen came from, in words.
    static func dataLabel(_ origin: CatalogStore.Origin) -> String {
        switch origin {
        case .sample: "Sample"
        case .live: "Live"
        case .saved(let date): "Saved " + date.formatted(date: .abbreviated, time: .omitted)
        }
    }

    var body: some View {
        List {
            Section {
                Text("Sign in with Apple, Google or email is on the way.")
                    .foregroundStyle(Theme.inkSoft)
                    .listRowBackground(Theme.plate)
            }
            Section {
                Button { openQuiz() } label: {
                    Label(hasQuizAnswers ? "Retake the quiz" : "Take the quiz", systemImage: "signpost.right")
                }
                .listRowBackground(Theme.plate)
                Toggle("Remember my answers", isOn: $remembersQuiz)
                    .tint(Theme.accent)
                    .listRowBackground(Theme.plate)
                    .onChange(of: remembersQuiz) { _, on in
                        QuizMemory().remembers = on
                        hasQuizAnswers = QuizMemory().hasAnswers
                    }
                Button("Forget my quiz answers", role: .destructive) {
                    QuizMemory().forget()
                    hasQuizAnswers = false
                }
                .disabled(!hasQuizAnswers)
                .listRowBackground(Theme.plate)
            } header: {
                Text("Quiz")
            } footer: {
                Text("Your answers stay on this phone, so the quiz opens with them next time. They're never sent anywhere.")
                    .font(.reading(.footnote))
            }
            Section {
                Button { showFeedback = true } label: {
                    Label("Send feedback", systemImage: "text.bubble")
                }
                .listRowBackground(Theme.plate)
            } header: {
                Text("Reader test")
            } footer: {
                Text("Tell us how you looked for a book, what helped and what got in the way.")
                    .font(.reading(.footnote))
            }
            Section("About") {
                LabeledContent("Books", value: "\(catalog.books.count)").listRowBackground(Theme.plate)
                LabeledContent("Data", value: ProfileView.dataLabel(origin)).listRowBackground(Theme.plate)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground)
        .navigationTitle("Profile")
        .sheet(isPresented: $showFeedback) { FeedbackSheet(screen: "profile") }
        // The quiz may have saved answers since this screen last drew.
        .onAppear { hasQuizAnswers = QuizMemory().hasAnswers }
    }
}

struct SampleBanner: View {
    var body: some View {
        Label("Sample shelf: a few well-known books while the catalog is built. Spice and warnings aren't reviewed yet.", systemImage: "leaf")
            .font(.reading(.footnote))
            .foregroundStyle(Theme.charcoal)
            .listRowBackground(Theme.oat)
    }
}
