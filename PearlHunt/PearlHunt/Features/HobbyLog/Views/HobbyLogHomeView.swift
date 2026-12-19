import SwiftUI

// this here is shown inside the profile tab, the profile already has the NavigationStack
struct HobbyLogHomeView: View {
    @Environment(SessionStore.self) private var session
    @State private var viewModel = HobbyLogViewModel()
    @State private var showNewEntry = false
    @State private var entryToEdit: HobbyEntry?
    @State private var entryToDelete: HobbyEntry?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.l) {
                if let error = viewModel.errorMessage {
                    MessageBanner(text: error)
                }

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

                if viewModel.isLoading && viewModel.entries.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, PHSpacing.xl)
                } else if viewModel.filteredEntries.isEmpty {
                    EmptyStateView(systemImage: "book.closed",
                                   title: "No entries yet",
                                   message: "Log an activity you did to start your hobby journey.",
                                   actionTitle: "Add an entry") {
                        showNewEntry = true
                    }
                } else {
                    Text("Press and hold an entry to edit or delete it.")
                        .font(.phCaption)
                        .foregroundStyle(Color.phInk3)

                    ForEach(viewModel.sections) { section in
                        VStack(alignment: .leading, spacing: PHSpacing.s) {
                            Text(section.title).phOverline()
                            ForEach(section.entries) { entry in
                                EntryCard(entry: entry)
                                    .contextMenu {
                                        Button("Edit", systemImage: "pencil") {
                                            entryToEdit = entry
                                        }
                                        Button("Delete", systemImage: "trash", role: .destructive) {
                                            entryToDelete = entry
                                        }
                                    }
                            }
                        }
                    }
                }
            }
            .padding(PHSpacing.l)
            .animation(.snappy, value: viewModel.selectedCategory)
        }
        .refreshable { await viewModel.load(userId: session.currentUser?.id) }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    MyBookingsView()
                } label: {
                    Image(systemName: "ticket")
                }
                .accessibilityLabel("My bookings")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showNewEntry = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add entry")
            }
        }
        .sheet(isPresented: $showNewEntry) {
            NewEntryView { entry in
                viewModel.add(entry)
            }
        }
        .sheet(item: $entryToEdit) { entry in
            NewEntryView(editing: entry) { updated in
                viewModel.update(updated)
            }
        }
        .confirmationDialog("Delete this entry?",
                            isPresented: Binding(get: { entryToDelete != nil },
                                                 set: { if !$0 { entryToDelete = nil } }),
                            titleVisibility: .visible,
                            presenting: entryToDelete) { entry in
            Button("Delete entry", role: .destructive) {
                Task { await viewModel.delete(entry) }
            }
            Button("Keep it", role: .cancel) {}
        } message: { entry in
            Text("\(entry.title) on \(entry.dateText) will be removed from your hobby log.")
        }
        .task { await viewModel.load(userId: session.currentUser?.id) }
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
            thumbnail

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title)
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                Text(entry.dateText)
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)
                if !entry.notes.isEmpty {
                    Text(entry.notes)
                        .font(.phSubhead)
                        .foregroundStyle(Color.phInk2)
                        .lineLimit(2)
                }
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

    // the entry's photo from cloudinary if there actually is one, if there isn't then its the the category icon
    @ViewBuilder
    private var thumbnail: some View {
        if let urlString = entry.photoURL, let url = URL(string: urlString) {
            AsyncImage(url: url) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                CategoryThumbnail(category: entry.category, size: 64)
            }
            .frame(width: 64, height: 64)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        } else {
            CategoryThumbnail(category: entry.category, size: 64)
        }
    }
}

#Preview {
    NavigationStack {
        HobbyLogHomeView()
            .navigationTitle("Hobby Log")
    }
    .environment(SessionStore())
}
