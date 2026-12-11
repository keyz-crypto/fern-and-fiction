import SwiftUI

/// Places the Village tab can navigate to.
enum Route: Hashable {
    case cottage(Genre)
    case book(Book)
}

struct RootView: View {
    let catalog: Catalog
    @State private var villagePath: [Route] = []
    @State private var tab = "village"
    private let screen = UserDefaults.standard.string(forKey: "screen") ?? ""

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack(path: $villagePath) {
                VillageView(catalog: catalog, path: $villagePath,
                            scrollTarget: ["village-end": "trail-end", "village-mid": "cottage-2"][screen])
                    .navigationDestination(for: Route.self) { route in
                        switch route {
                        case .cottage(let genre): CottageView(genre: genre, books: catalog.books(in: genre))
                        case .book(let book): BookDetailView(book: book)
                        }
                    }
            }
            .tabItem { Label("Village", systemImage: "house.lodge") }
            .tag("village")

            NavigationStack { BrowseView(catalog: catalog) }
                .tabItem { Label("Browse", systemImage: "books.vertical") }
                .tag("browse")
            NavigationStack { LibraryView() }
                .tabItem { Label("Library", systemImage: "bookmark") }
                .tag("library")
            NavigationStack { ProfileView(catalog: catalog) }
                .tabItem { Label("Profile", systemImage: "person.crop.circle") }
                .tag("profile")
        }
        .tint(Theme.accent)
        .onAppear(perform: openLaunchScreen)
    }

    /// Screenshot hook: `-screen list|cottage|book|village-end|browse` opens that screen at launch.
    private func openLaunchScreen() {
        switch screen {
        case "list": UserDefaults.standard.set("List", forKey: "villageMode")
        case "cottage": villagePath = [.cottage(.fantasy)]
        case "book":
            if let book = catalog.books(in: .fantasy).first { villagePath = [.cottage(.fantasy), .book(book)] }
        case "browse": tab = "browse"
        case "village-end", "village-mid", "village": UserDefaults.standard.set("Wander", forKey: "villageMode")
        default: break
        }
    }
}

/// A genre's cottage: its trail sign, then each book as a stop along the trail.
struct CottageView: View {
    let genre: Genre
    let books: [Book]
    @AppStorage("lastCottage") private var lastCottage: String = ""

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    BlazeView(blaze: genre.blaze, size: 44)
                    Text(genre.trailName)
                        .font(.poster(34))
                        .foregroundStyle(Theme.charcoal)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.vertical, 6)
                .listRowBackground(Theme.oat)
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
    @State private var query = ""

    var body: some View {
        let results = catalog.search(query)
        List {
            if catalog.isSample && query.isEmpty {
                SampleBanner()
            }
            ForEach(results) { book in
                NavigationLink { BookDetailView(book: book) } label: {
                    HStack(spacing: 12) {
                        BlazeView(blaze: book.genre.blaze, size: 24)
                        BookRow(book: book)
                    }
                }
                .listRowBackground(Theme.plate)
            }
        }
        .overlay {
            if results.isEmpty { ContentUnavailableView.search(text: query) }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground)
        .searchable(text: $query, prompt: "Title or author")
        .navigationTitle("Browse")
    }
}

struct BookRow: View {
    let book: Book

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(book.title).font(.headline).foregroundStyle(Theme.ink)
            Text("\(book.author) · \(String(book.year))")
                .font(.subheadline).foregroundStyle(Theme.inkSoft)
        }
        .padding(.vertical, 2)
    }
}

struct BookDetailView: View {
    let book: Book

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(book.title).font(.title2.bold()).foregroundStyle(Theme.ink)
                    Text("\(book.author) · first published \(String(book.year))")
                        .font(.subheadline).foregroundStyle(Theme.inkSoft)
                }
                .padding(.vertical, 4)
                .listRowBackground(Theme.plate)
                LabeledContent("Trail") {
                    HStack(spacing: 8) {
                        BlazeView(blaze: book.genre.blaze, size: 22)
                        Text(book.genre.trailName)
                    }
                }
                .listRowBackground(Theme.plate)
            }
            Section("Before you read") {
                LabeledContent("Spice", value: book.spiceLabel)
                    .listRowBackground(Theme.plate)
                LabeledContent("Content warnings", value: book.warningsLabel)
                    .listRowBackground(Theme.plate)
            }
            Section("Read, borrow or buy") {
                Text("Library, ebook and bookshop links are on the way.")
                    .foregroundStyle(Theme.inkSoft)
                    .listRowBackground(Theme.plate)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground)
        .navigationBarTitleDisplayMode(.inline)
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

    var body: some View {
        List {
            Section {
                Text("Sign in with Apple, Google or email is on the way.")
                    .foregroundStyle(Theme.inkSoft)
                    .listRowBackground(Theme.plate)
            }
            Section("About") {
                LabeledContent("Books", value: "\(catalog.books.count)").listRowBackground(Theme.plate)
                LabeledContent("Data", value: catalog.isSample ? "Sample" : "Live").listRowBackground(Theme.plate)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground)
        .navigationTitle("Profile")
    }
}

struct SampleBanner: View {
    var body: some View {
        Label("Sample shelf: a few well-known books while the catalog is built. Spice and warnings aren't reviewed yet.", systemImage: "leaf")
            .font(.footnote)
            .foregroundStyle(Theme.charcoal)
            .listRowBackground(Theme.oat)
    }
}
