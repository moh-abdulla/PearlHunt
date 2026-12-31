import SwiftUI

// one hobby log entry with its whole photo and note, opened by tapping it on the timeline
struct EntryDetailView: View {
    let entry: HobbyEntry
    // these run after this sheet has closed
    var onEdit: () -> Void = {}
    var onDelete: () -> Void = {}

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    photo

                    Text(entry.title)
                        .font(.phTitle1)
                        .foregroundStyle(Color.phInk)

                    VStack(alignment: .leading, spacing: PHSpacing.xs) {
                        Label(entry.date.formatted(.dateTime.weekday(.wide).day().month(.wide).year()), systemImage: "calendar")
                        Label(entry.category, systemImage: "tag")
                        Label(entry.visibility.label, systemImage: entry.visibility.systemImage)
                        if entry.bookingId != nil {
                            Label("From a PearlHunt booking", systemImage: "ticket")
                        }
                    }
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)

                    if !entry.notes.isEmpty {
                        Text(entry.notes)
                            .font(.phBody)
                            .foregroundStyle(Color.phInk)
                    }
                }
                .padding(PHSpacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .phScreenBackground()
            .navigationTitle("Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Edit", systemImage: "pencil") {
                            onEdit()
                            dismiss()
                        }
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            onDelete()
                            dismiss()
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .accessibilityLabel("Edit or delete")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder
    private var photo: some View {
        if let urlString = entry.photoURL, let url = URL(string: urlString) {
            AsyncImage(url: url) { image in
                image.resizable().scaledToFit()
            } placeholder: {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 180)
            }
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
            .accessibilityLabel("Photo of \(entry.title)")
        } else {
            CategoryThumbnail(category: entry.category, size: 88)
        }
    }
}

#Preview {
    EntryDetailView(entry: HobbyEntry(id: nil, userId: "demo", title: "Pottery for Beginners", category: "Pottery",
                                      date: .now, notes: "Made my first bowl.", photoURL: nil,
                                      visibility: .friends, bookingId: nil, createdAt: .now))
}
