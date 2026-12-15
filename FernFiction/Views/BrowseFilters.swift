import SwiftUI

extension BrowseFilter {
    /// The filters that are on, in words, for the summary row above the results.
    var summary: [String] {
        var parts: [String] = []
        if !cottages.isEmpty {
            let names = Genre.allCases.filter(cottages.contains).map(\.name)
            parts.append(names.count <= 2 ? names.joined(separator: ", ") : "\(names.count) cottages")
        }
        if filtersSpice {
            parts.append("Spice: " + SpiceLevel.allCases.filter(spice.contains).map(\.name).joined(separator: ", "))
        }
        if filtersWarnings {
            let names = WarningVocabulary.all.filter(leaveOut.contains) + leaveOut.subtracting(WarningVocabulary.all).sorted()
            parts.append(names.count <= 2 ? "Without " + names.joined(separator: ", ") : "Without \(names.count) warnings")
        }
        if let audience { parts.append("Written for: \(audience.name)") }
        if needsReviews && showUnreviewed { parts.append("Including books not yet reviewed") }
        if sort != .title { parts.append(sort.name) }
        return parts
    }
}

/// The row above filtered results: what's on, how many books, and the way back.
struct FilterSummary: View {
    let filter: BrowseFilter
    let count: Int
    let edit: () -> Void
    let clear: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(filter.summary.joined(separator: " · "))
                .font(.reading(.subheadline, weight: 500))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 16) {
                Text(count == 1 ? "1 book" : "\(count) books")
                    .font(.reading(.subheadline))
                    .foregroundStyle(Theme.inkSoft)
                Spacer()
                Button("Change", action: edit)
                Button("Clear", action: clear)
            }
            .font(.reading(.subheadline, weight: 600))
            .buttonStyle(.borderless)
            .tint(Theme.accent)
        }
        .padding(.vertical, 4)
        .listRowBackground(Theme.plate)
    }
}

/// Filter and sort Browse. Changes apply as they're made; the Done button says how many books they leave.
struct FilterSheet: View {
    @Binding var filter: BrowseFilter
    /// How many books a filter leaves, with the current search.
    let count: (BrowseFilter) -> Int
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(selection: $filter.sort) {
                        ForEach(BrowseSort.allCases) { Text($0.name).font(.reading(.body)).tag($0) }
                    } label: {
                        Text("Sort by").font(.reading(.body))
                    }
                    .tint(Theme.accent)
                } footer: {
                    note("Books with no year or no spice review go last.")
                }
                .listRowBackground(Theme.plate)

                Section {
                    ForEach(Genre.allCases) { genre in
                        check(filter.cottages.contains(genre), label: genre.name, toggle: { filter.cottages.formSymmetricDifference([genre]) }) {
                            BlazeView(blaze: genre.blaze, size: 22)
                        }
                    }
                } header: { heading("Cottages") } footer: { note("None ticked shows every cottage.") }
                .listRowBackground(Theme.plate)

                Section {
                    ForEach(SpiceLevel.allCases, id: \.self) { level in
                        check(filter.spice.contains(level), label: level.name, detail: level.meaning,
                              toggle: { filter.spice.formSymmetricDifference([level]) }) { EmptyView() }
                    }
                } header: { heading("Spice") } footer: {
                    note("Tick the levels you want. None ticked shows any spice.")
                }
                .listRowBackground(Theme.plate)

                Section {
                    NavigationLink {
                        WarningPicker(leaveOut: $filter.leaveOut)
                    } label: {
                        HStack {
                            Text("Content warnings").font(.reading(.body)).foregroundStyle(Theme.ink)
                            Spacer()
                            Text(filter.leaveOut.isEmpty ? "None" : "\(filter.leaveOut.count)")
                                .font(.reading(.body)).foregroundStyle(Theme.inkSoft)
                        }
                    }
                } header: { heading("Leave out books with") }
                .listRowBackground(Theme.plate)

                Section {
                    Picker(selection: $filter.audience) {
                        Text("Anyone").tag(Audience?.none)
                        ForEach(Audience.allCases, id: \.self) { Text($0.name).tag(Optional($0)) }
                    } label: {
                        Text("Written for").font(.reading(.body))
                    }
                    .pickerStyle(.segmented)
                } header: { heading("Written for") }
                .listRowBackground(Theme.plate)

                Section {
                    Toggle(isOn: $filter.showUnreviewed) {
                        Text("Show books not yet reviewed").font(.reading(.body)).foregroundStyle(Theme.ink)
                    }
                    .tint(Theme.accent)
                } footer: {
                    note("Off: a spice, warning or audience filter hides books nobody has reviewed for it yet, so an unchecked book never slips through. On: they're listed and marked \"not yet reviewed\".")
                }
                .listRowBackground(Theme.plate)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.ground)
            .navigationTitle("Filter and sort")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Reset") { filter = BrowseFilter() }
                        .disabled(filter == BrowseFilter())
                }
                // At accessibility sizes the two bar buttons grow into each other, so the count button
                // moves to a full-width button under the form.
                if !typeSize.isAccessibilitySize {
                    ToolbarItem(placement: .confirmationAction) { showButton }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if typeSize.isAccessibilitySize {
                    showButton
                        .font(.reading(.body, weight: 600))
                        .frame(maxWidth: .infinity)
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.roundedRectangle(radius: 2))
                        .controlSize(.large)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Theme.ground)
                }
            }
            .tint(Theme.accent)
        }
    }

    private var showButton: some View {
        let n = count(filter)
        return Button(n == 1 ? "Show 1 book" : "Show \(n) books") { dismiss() }
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.reading(.footnote, weight: 600)).foregroundStyle(Theme.inkSoft)
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.reading(.footnote)).foregroundStyle(Theme.inkSoft)
    }

    /// A row that ticks on and off: optional leading mark, a name, an optional line under it, a checkmark.
    private func check<Mark: View>(_ on: Bool, label: String, detail: String? = nil, toggle: @escaping () -> Void,
                                   @ViewBuilder mark: () -> Mark) -> some View {
        Button(action: toggle) {
            HStack(spacing: 12) {
                mark()
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).font(.reading(.body)).foregroundStyle(Theme.ink)
                        .lineLimit(label.contains(" ") ? nil : 1)
                        .minimumScaleFactor(0.7)
                    if let detail {
                        Text(detail).font(.reading(.subheadline)).foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: "checkmark")
                    .font(.reading(.body, weight: 600))
                    .foregroundStyle(Theme.accent)
                    .opacity(on ? 1 : 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The approved warnings in their groups; each one ticked leaves out every book that has it.
struct WarningPicker: View {
    @Binding var leaveOut: Set<String>

    var body: some View {
        List {
            ForEach(WarningVocabulary.groups, id: \.name) { group in
                Section {
                    ForEach(group.warnings, id: \.self) { name in
                        Button {
                            leaveOut.formSymmetricDifference([name])
                        } label: {
                            HStack {
                                Text(name).font(.reading(.body)).foregroundStyle(Theme.ink)
                                Spacer()
                                Image(systemName: "checkmark")
                                    .font(.reading(.body, weight: 600))
                                    .foregroundStyle(Theme.accent)
                                    .opacity(leaveOut.contains(name) ? 1 : 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(leaveOut.contains(name) ? .isSelected : [])
                    }
                } header: {
                    Text(group.name).font(.reading(.footnote, weight: 600)).foregroundStyle(Theme.inkSoft)
                }
                .listRowBackground(Theme.plate)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.ground)
        .navigationTitle("Leave out")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Clear") { leaveOut = [] }.disabled(leaveOut.isEmpty)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Text("Ticked warnings hide every book reviewed as having them.")
                .font(.reading(.footnote)).foregroundStyle(Theme.inkSoft)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20).padding(.vertical, 10)
                .background(Theme.ground)
        }
    }
}
