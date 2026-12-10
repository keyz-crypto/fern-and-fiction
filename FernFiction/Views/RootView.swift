import SwiftUI

struct RootView: View {
    let catalog: Catalog

    var body: some View {
        TabView {
            NavigationStack { VillageView(catalog: catalog) }
                .tabItem { Label("Village", systemImage: "house.lodge") }
            NavigationStack { BrowseView(catalog: catalog) }
                .tabItem { Label("Browse", systemImage: "books.vertical") }
            NavigationStack { LibraryView() }
                .tabItem { Label("Library", systemImage: "bookmark") }
            NavigationStack { ProfileView(catalog: catalog) }
                .tabItem { Label("Profile", systemImage: "person.crop.circle") }
        }
        .tint(Theme.fern)
    }
}

/// The list version of the village: one row per cottage. The SpriteKit village (Phase 2) sits on top of this,
/// and this list stays as the VoiceOver and Reduce Motion alternative.
struct VillageView: View {
    let catalog: Catalog

    var body: some View {
        List {
            if catalog.isSample {
                SampleBanner()
            }
            if let error = catalog.loadError {
                Text(error).foregroundStyle(.red)
            }
            Section("Cottages") {
                ForEach(Genre.allCases) { genre in
                    NavigationLink {
                        CottageView(genre: genre, books: catalog.books(in: genre))
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(genre.name).font(.headline)
                                Text(countLabel(catalog.books(in: genre).count))
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: genre.symbol).foregroundStyle(Theme.fern)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.paper)
        .navigationTitle("Fern & Fiction")
    }

    private func countLabel(_ n: Int) -> String {
        n == 1 ? "1 book" : "\(n) books"
    }
}

struct CottageView: View {
    let genre: Genre
    let books: [Book]

    var body: some View {
        List {
            if books.isEmpty {
                Text("No books in this cottage yet.").foregroundStyle(.secondary)
            }
            ForEach(books) { book in
                NavigationLink { BookDetailView(book: book) } label: { BookRow(book: book) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.paper)
        .navigationTitle(genre.name)
    }
}

struct BrowseView: View {
    let catalog: Catalog
    @State private var query = ""

    var body: some View {
        let results = catalog.search(query)
        List {
            ForEach(results) { book in
                NavigationLink { BookDetailView(book: book) } label: { BookRow(book: book) }
            }
        }
        .overlay {
            if results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.paper)
        .searchable(text: $query, prompt: "Title or author")
        .navigationTitle("Browse")
    }
}

struct BookRow: View {
    let book: Book

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(book.title).font(.headline)
            Text("\(book.author) · \(String(book.year))")
                .font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

struct BookDetailView: View {
    let book: Book

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(book.title).font(.title2.bold())
                    Text(book.author).font(.headline).foregroundStyle(Theme.bark)
                    Text("\(book.genre.name) · first published \(String(book.year))")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
            Section("Before you read") {
                LabeledContent("Spice", value: book.spiceLabel)
                LabeledContent("Content warnings", value: book.warningsLabel)
            }
            Section("Read, borrow or buy") {
                Text("Links arrive with the real catalog (Phase 6).")
                    .foregroundStyle(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.paper)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct LibraryView: View {
    var body: some View {
        ContentUnavailableView(
            "Your library",
            systemImage: "bookmark",
            description: Text("Favorites, reading lists and reading status come with accounts (Phase 5). You'll still be able to browse as a guest.")
        )
        .background(Theme.paper)
        .navigationTitle("Library")
    }
}

struct ProfileView: View {
    let catalog: Catalog

    var body: some View {
        List {
            Section {
                Text("Sign in with Apple, Google or email arrives in Phase 5.")
                    .foregroundStyle(.secondary)
            }
            Section("About") {
                LabeledContent("Books", value: "\(catalog.books.count)")
                LabeledContent("Data", value: catalog.isSample ? "Sample" : "Live")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.paper)
        .navigationTitle("Profile")
    }
}

struct SampleBanner: View {
    var body: some View {
        Label("Sample shelf: a few real classics and favourites while the catalog is built. Spice and warnings aren't reviewed yet.", systemImage: "leaf")
            .font(.footnote)
            .foregroundStyle(Theme.bark)
            .listRowBackground(Theme.card)
    }
}
