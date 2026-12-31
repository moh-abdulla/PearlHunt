import SwiftUI

/// Search: opens with the keyboard ready, recent and popular searches, and results that update
/// while typing. The Filters and Sort buttons are always there, before and after searching,
/// and results look the same while typing and after submitting.
struct SearchView: View {
    @Environment(DiscoveryStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var model: SearchViewModel
    @State private var showFilters: Bool
    @State private var showSort = false
    @State private var hasAppeared = false
    @FocusState private var isFieldFocused: Bool

    init(category: DiscoverCategory? = nil, opensFilters: Bool = false) {
        _model = State(initialValue: SearchViewModel(category: category))
        _showFilters = State(initialValue: opensFilters)
    }

    var body: some View {
        let results = model.results(in: store)

        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.s) {
                    filterControls
                    if model.query.isEmpty && (isFieldFocused || model.filters.isEmpty) {
                        suggestions
                    } else {
                        resultList(results)
                    }
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.bottom, PHSpacing.xl)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .phScreenBackground()
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            // Only on the first visit (not when coming back from a result), and not when saved
            // filters already have results to show.
            guard !hasAppeared else { return }
            hasAppeared = true
            if !showFilters && model.filters.isEmpty { isFieldFocused = true }
        }
        .sheet(isPresented: $showFilters) {
            FiltersSheet(filters: model.filters, hasLocation: store.origin != nil,
                         areaOptions: SearchFilters.areaOptions(for: store.listings)) { newFilters in
                model.filters = newFilters
                // Show the filtered results straight away, not the suggestions.
                isFieldFocused = false
            }
        }
        .sheet(isPresented: $showSort) {
            SortSheet(sort: $model.sort)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: PHSpacing.s) {
            Button { dismiss() } label: {
                CircleIconButton(systemImage: "chevron.left", label: "Back")
            }
            .buttonStyle(.plain)

            HStack(spacing: PHSpacing.xs) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Color.phInk2)
                TextField("Search activities…", text: $model.query)
                    .font(.phBody)
                    .foregroundStyle(Color.phInk)
                    .focused($isFieldFocused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .onSubmit {
                        model.commitSearch()
                        isFieldFocused = false
                    }
                if !model.query.isEmpty {
                    Button {
                        model.query = ""
                        isFieldFocused = true
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.phInk2)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 48)
            // Tapping anywhere on the pill starts typing, not only on the text line.
            .contentShape(Rectangle())
            .onTapGesture { isFieldFocused = true }
            .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
                    .strokeBorder(isFieldFocused ? Color.phInk : Color.phLine, lineWidth: isFieldFocused ? 2 : 1)
            )
        }
        .padding(.horizontal, PHSpacing.l)
        .padding(.vertical, PHSpacing.s)
    }

    // MARK: Recent & popular

    @ViewBuilder
    private var suggestions: some View {
        if !model.recentSearches.isEmpty {
            Text("Recent searches").phOverline().padding(.top, PHSpacing.xs)
            VStack(spacing: 0) {
                ForEach(model.recentSearches, id: \.self) { term in
                    HStack(spacing: PHSpacing.s) {
                        Button {
                            run(term)
                        } label: {
                            HStack(spacing: PHSpacing.s) {
                                Image(systemName: "clock").foregroundStyle(Color.phInk2)
                                Text(term).font(.phBody).foregroundStyle(Color.phInk)
                                Spacer()
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Button {
                            withAnimation(.snappy) { model.removeRecent(term) }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color.phInk3)
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove \(term)")
                    }
                    Divider().overlay(Color.phLine)
                }
            }
        }

        Text("Popular searches").phOverline().padding(.top, PHSpacing.s)
        FlowLayout(spacing: PHSpacing.xs) {
            ForEach(SearchViewModel.popularSearches, id: \.self) { term in
                ChipView(term, isSelected: false) { run(term) }
            }
        }
    }

    private func run(_ term: String) {
        model.query = term
        model.commitSearch()
        isFieldFocused = false
    }

    // MARK: Filters & sort (always shown)

    @ViewBuilder
    private var filterControls: some View {
        HStack(spacing: PHSpacing.xs) {
            Button {
                isFieldFocused = false
                showFilters = true
            } label: {
                Label(model.filters.isEmpty ? "Filters" : "Filters • \(model.filters.chips.count)",
                      systemImage: "line.3.horizontal.decrease")
                    .font(.phCallout)
                    .foregroundStyle(model.filters.isEmpty ? Color.phInk : Color.phBackground)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .background(model.filters.isEmpty ? Color.phSurface : Color.phInk, in: Capsule())
                    .overlay(Capsule().strokeBorder(model.filters.isEmpty ? Color.phLine : .clear))
            }
            .buttonStyle(.plain)
            Button {
                isFieldFocused = false
                showSort = true
            } label: {
                HStack(spacing: 4) {
                    Text("Sort: \(model.sort.shortName)")
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
                }
                .font(.phCallout)
                .foregroundStyle(Color.phInk)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(Color.phSurface, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.phLine))
            }
            .buttonStyle(.plain)
        }
        .padding(.top, PHSpacing.xxs)

        let chips = model.filters.chips
        if !chips.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: PHSpacing.xs) {
                    ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
                        Button {
                            withAnimation(.snappy) { chip.remove(&model.filters) }
                        } label: {
                            HStack(spacing: 6) {
                                Text(chip.label)
                                Image(systemName: "xmark").font(.system(size: 11, weight: .bold))
                            }
                            .font(.phCallout)
                            .foregroundStyle(Color.phInk)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(Color.phSurface, in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.phLine))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove filter \(chip.label)")
                    }
                }
            }
            .scrollClipDisabled()
        }
    }

    // MARK: Results (same rows while typing and after submitting)

    @ViewBuilder
    private func resultList(_ results: [Listing]) -> some View {
        if results.isEmpty {
            noResults
        } else {
            Text(results.count == 1 ? "1 result" : "\(results.count) results")
                .font(.phFootnote)
                .foregroundStyle(Color.phInk2)

            ForEach(results) { listing in
                NavigationLink(value: DiscoveryRoute.detail(listing.id ?? "")) {
                    ActivityRow(listing: listing, distance: store.distance(to: listing),
                                highlight: model.query.isEmpty ? nil : model.query)
                }
                .buttonStyle(.plain)
                // Opening a result while typing counts as a search, so it goes into Recent searches.
                .simultaneousGesture(TapGesture().onEnded { model.commitSearch(isFieldFocused ? listing.title : nil) })
            }

            if !model.filters.isEmpty {
                Label("Your filters are saved on this phone and applied again when you come back to Search.",
                      systemImage: "info.circle")
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)
                    .padding(PHSpacing.s)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.phSand, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
                            .strokeBorder(Color.phLine, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    )
            }
        }
    }

    private var noResults: some View {
        VStack(spacing: PHSpacing.s) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Color.phInk2)
                .frame(width: 96, height: 96)
                .background(Color.phSand, in: Circle())
            Text("No results found")
                .font(.phTitle2)
                .foregroundStyle(Color.phInk)
            Text(model.filters.isEmpty ? "Try searching for a different word."
                                       : "Try removing some filters or searching for a different word.")
                .font(.phSubhead)
                .foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)
            if !model.filters.isEmpty {
                PHButton("Clear filters") {
                    withAnimation(.snappy) { model.clearFilters() }
                }
                .frame(maxWidth: 200)
                .padding(.top, PHSpacing.xs)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 100)
    }
}

/// Lays chips out in rows, wrapping onto the next line when a row is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let height = rows.reduce(0) { $0 + $1.height } + CGFloat(max(rows.count - 1, 0)) * spacing
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let extra = rows[rows.count - 1].indices.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + extra > width && !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            let isFirst = rows[rows.count - 1].indices.isEmpty
            rows[rows.count - 1].indices.append(index)
            rows[rows.count - 1].width += isFirst ? size.width : size.width + spacing
            rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
        }
        return rows
    }
}
