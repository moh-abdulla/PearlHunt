import SwiftUI

/// Edit listing: change the title, description, price, group size and location.
/// Changes to title, price or photos of a live listing are re-checked by an admin.
struct EditListingView: View {
    let listingId: String
    /// Set when opened from one of the admin's "Fix these items" rows, so saving ticks it off.
    var fixItemId: String?

    @Environment(ProviderStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var description = ""
    @State private var priceText = ""
    @State private var groupSizeText = ""
    @State private var locationName = ""
    @State private var hasLoaded = false
    @State private var isSaving = false
    @State private var errorMessage: String?

    private var listing: Listing? { store.listing(id: listingId) }
    private var price: Double? { Double(priceText.replacingOccurrences(of: ",", with: ".")) }
    private var groupSize: Int? { Int(groupSizeText) }

    private var isValid: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty
            && !description.trimmingCharacters(in: .whitespaces).isEmpty
            && description.count <= NewListingViewModel.maxDescription
            && (price ?? 0) > 0 && (groupSize ?? 0) > 0
            && !locationName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    if let listing {
                        ListingBanner(category: listing.categoryKind, photoURL: listing.photoURLs.first, height: 130)
                    }

                    PHTextField("Title", text: $title,
                                error: title.trimmingCharacters(in: .whitespaces).isEmpty ? "Title is required." : nil)

                    PHTextArea(label: "Description", text: $description,
                               limit: NewListingViewModel.maxDescription,
                               error: description.trimmingCharacters(in: .whitespaces).isEmpty ? "Description is required." : nil)

                    HStack(alignment: .top, spacing: PHSpacing.s) {
                        PHTextField("Price (BHD)", text: $priceText, keyboard: .decimalPad,
                                    error: (price ?? 0) > 0 ? nil : "Enter a price.")
                        PHTextField("Max group size", text: $groupSizeText, keyboard: .numberPad,
                                    error: (groupSize ?? 0) > 0 ? nil : "Enter a size.")
                    }

                    PHTextField("Location", text: $locationName, systemImage: "mappin.and.ellipse")

                    Label("Changes to title, price or photos are re-checked by an admin before going live. Existing bookings keep their original price.",
                          systemImage: "shield")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                        .padding(PHSpacing.s)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.phSand, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
                                .strokeBorder(Color.phLine, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        )

                    if let errorMessage {
                        MessageBanner(text: errorMessage)
                    }
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.bottom, PHSpacing.xl)
            }
            .scrollDismissesKeyboard(.interactively)

            BottomActionBar {
                PHButton("Save changes", isLoading: isSaving) {
                    Task { await save() }
                }
                .disabled(!isValid)
            }
        }
        .phScreenBackground()
        .navigationTitle("Edit listing")
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar(.hidden, for: .tabBar)
        .onAppear(perform: loadFields)
    }

    private func loadFields() {
        guard !hasLoaded, let listing else { return }
        title = listing.title
        description = listing.description
        priceText = listing.pricePerPerson.formatted(.number.precision(.fractionLength(0...3)).grouping(.never))
        groupSizeText = "\(listing.maxGroupSize)"
        locationName = listing.locationName
        hasLoaded = true
    }

    private func save() async {
        guard var updated = listing, let price, let groupSize else { return }
        updated.title = title.trimmingCharacters(in: .whitespaces)
        updated.description = description.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.pricePerPerson = price
        updated.maxGroupSize = groupSize
        updated.locationName = locationName.trimmingCharacters(in: .whitespaces)

        isSaving = true
        defer { isSaving = false }
        do {
            try await store.saveEdits(updated, fixItemId: fixItemId)
            dismiss()
        } catch {
            errorMessage = "Couldn't save your changes. \(error.localizedDescription)"
        }
    }
}
