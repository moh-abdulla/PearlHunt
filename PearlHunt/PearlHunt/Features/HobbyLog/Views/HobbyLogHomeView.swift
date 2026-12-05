import SwiftUI

// this here is shown inside the profile tab, the profile already has the NavigationStack
struct HobbyLogHomeView: View {
    @State private var viewModel = HobbyLogViewModel()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.l) {
                HStack(spacing: PHSpacing.xs) {
                    StatBox(value: viewModel.totalCount, label: "Experiences")
                    StatBox(value: viewModel.categoryCount, label: "Categories")
                    StatBox(value: viewModel.thisMonthCount, label: "This month")
                }

                if !viewModel.categories.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: PHSpacing.xs) {
                            ChipView("All", isSelected: viewModel.selectedCategory == nil) {
                                viewModel.selectedCategory = nil
                            }
                            ForEach(viewModel.categories, id: \.self) { category in
                                ChipView(category, isSelected: viewModel.selectedCategory == category) {
                                    viewModel.selectedCategory = category
                                }
                            }
                        }
                    }
                    .scrollClipDisabled()
                }

                if viewModel.filteredEntries.isEmpty {
                    EmptyStateView(systemImage: "book.closed",
                                   title: "No entries yet",
                                   message: "Log an activity you did to start your hobby journey.")
                } else {
                    ForEach(viewModel.sections) { section in
                        VStack(alignment: .leading, spacing: PHSpacing.s) {
                            Text(section.title).phOverline()
                            ForEach(section.entries) { entry in
                                EntryCard(entry: entry)
                            }
                        }
                    }
                }
            }
            .padding(PHSpacing.l)
            .animation(.snappy, value: viewModel.selectedCategory)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                // new entry screen comes in sprint 2
                Button {} label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add entry")
            }
        }
        .onAppear { viewModel.load() }
    }
}

private struct StatBox: View {
    let value: Int
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.phTitle1)
                .foregroundStyle(Color.phInk)
                .contentTransition(.numericText())
            Text(label)
                .font(.phCaption)
                .foregroundStyle(Color.phInk2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, PHSpacing.s)
        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))
        .accessibilityElement(children: .combine)
    }
}

struct EntryCard: View {
    let entry: HobbyEntry

    var body: some View {
        HStack(alignment: .top, spacing: PHSpacing.s) {
            CategoryThumbnail(category: entry.category, size: 64)

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title)
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                Text(entry.dateText)
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)
                Text(entry.notes)
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
                    .lineLimit(2)
                Label(entry.visibility.label, systemImage: entry.visibility.systemImage)
                    .font(.phCaption)
                    .foregroundStyle(Color.phInk3)
                    .padding(.top, 2)
            }

            Spacer(minLength: 0)
        }
        .phCard()
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        HobbyLogHomeView()
            .navigationTitle("Hobby Log")
    }
}
