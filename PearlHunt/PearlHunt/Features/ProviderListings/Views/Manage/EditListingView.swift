import SwiftUI
import MapKit
import PhotosUI

/// Edit listing: change the title, category, level, setting, description, price, group size,
/// location and photos. Changes to title, price or photos of a live listing are re-checked by an
/// admin, which takes it off Discover until it's approved again, so the provider is asked first.
struct EditListingView: View {
    let listingId: String
    /// Set when opened from one of the admin's "Fix these items" rows, so saving ticks it off.
    var fixItemId: String?

    @Environment(ProviderStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var category: ActivityCategory?
    @State private var level: DifficultyLevel?
    @State private var setting: ActivitySetting?
    @State private var description = ""
    @State private var priceText = ""
    @State private var groupSizeText = ""
    @State private var locationName = ""
    /// Photos already uploaded (kept unless removed) and new ones picked here.
    @State private var photoURLs: [String] = []
    @State private var newPhotos: [PhotoDraft] = []
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var hasLoaded = false
    @State private var isSaving = false
    @State private var confirmRecheck = false
    @State private var errorMessage: String?

    private var listing: Listing? { store.listing(id: listingId) }
    private var price: Double? { Double(priceText.replacingOccurrences(of: ",", with: ".")) }
    private var groupSize: Int? { Int(groupSizeText) }
    private var photoCount: Int { photoURLs.count + newPhotos.count }

    /// The most spots already taken in any upcoming session; the group size can't go below it.
    private var mostBooked: Int {
        store.slots.filter { $0.activityId == listingId && $0.startDate > .now }.map(\.bookedCount).max() ?? 0
    }

    private var titleError: String? {
        let count = title.trimmingCharacters(in: .whitespaces).count
        if count == 0 { return "Title is required." }
        if count < NewListingViewModel.minTitle { return "Use at least \(NewListingViewModel.minTitle) characters." }
        return nil
    }

    private var groupSizeError: String? {
        guard let groupSize, groupSize > 0 else { return "Enter a size." }
        if groupSize < mostBooked { return "\(mostBooked) people are already booked on one session." }
        return nil
    }

    private var isValid: Bool {
        titleError == nil && groupSizeError == nil
            && !description.trimmingCharacters(in: .whitespaces).isEmpty
            && description.count <= NewListingViewModel.maxDescription
            && (price ?? 0) > 0
            && !locationName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// Saving these sends a live listing back to the admin and hides it until it's approved.
    private var needsRecheck: Bool {
        guard let listing, listing.status == .approved else { return false }
        return title.trimmingCharacters(in: .whitespaces) != listing.title
            || price != listing.pricePerPerson
            || !newPhotos.isEmpty || photoURLs != listing.photoURLs
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    PHTextField("Title", text: $title, error: titleError)

                    PHDropdown(label: "Category", selection: $category,
                               options: ActivityCategory.allCases, title: \.rawValue, prompt: "Choose a category")

                    HStack(alignment: .top, spacing: PHSpacing.s) {
                        PHDropdown(label: "Level", selection: $level,
                                   options: DifficultyLevel.allCases, title: \.rawValue, prompt: "Choose")
                        PHDropdown(label: "Setting", selection: $setting,
                                   options: ActivitySetting.allCases, title: \.rawValue, prompt: "Choose")
                    }

                    PHTextArea(label: "Description", text: $description,
                               limit: NewListingViewModel.maxDescription,
                               error: description.trimmingCharacters(in: .whitespaces).isEmpty ? "Description is required." : nil)

                    HStack(alignment: .top, spacing: PHSpacing.s) {
                        PHTextField("Price (BHD)", text: $priceText, keyboard: .decimalPad,
                                    error: (price ?? 0) > 0 ? nil : "Enter a price.")
                        PHTextField("Max group size", text: $groupSizeText, keyboard: .numberPad,
                                    error: groupSizeError)
                    }

                    PHTextField("Location", text: $locationName, systemImage: "mappin.and.ellipse")

                    Text("Photos (up to \(NewListingViewModel.maxPhotos))").phOverline()
                    photoGrid

                    Label("Changes to title, price or photos are re-checked by an admin. Until they're approved the listing is hidden from Explorers. Existing bookings stay and keep their original price.",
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
                    if needsRecheck {
                        confirmRecheck = true
                    } else {
                        Task { await save() }
                    }
                }
                .disabled(!isValid)
            }
        }
        .phScreenBackground()
        .navigationTitle("Edit listing")
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar(.hidden, for: .tabBar)
        .onAppear(perform: loadFields)
        .onChange(of: pickerItems) { _, items in
            Task { await addPhotos(from: items) }
        }
        .alert("Send for review?", isPresented: $confirmRecheck) {
            Button("Cancel", role: .cancel) {}
            Button("Save and send") { Task { await save() } }
        } message: {
            Text("Changing the title, price or photos hides this listing from Explorers until an admin approves it. Existing bookings aren't affected.")
        }
    }

    // MARK: Photos

    private var photoGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(84), spacing: PHSpacing.s), count: 3),
                  alignment: .leading, spacing: PHSpacing.s) {
            ForEach(photoURLs, id: \.self) { url in
                ListingThumbnail(category: category ?? listing?.categoryKind ?? .artsAndCrafts, photoURL: url, size: 84)
                    .overlay(alignment: .topTrailing) {
                        removeButton { photoURLs.removeAll { $0 == url } }
                    }
            }
            ForEach(newPhotos) { photo in
                Image(uiImage: photo.image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 84, height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: PHRadius.s, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        removeButton { newPhotos.removeAll { $0.id == photo.id } }
                    }
            }
            if photoCount < NewListingViewModel.maxPhotos {
                PhotosPicker(selection: $pickerItems,
                             maxSelectionCount: NewListingViewModel.maxPhotos - photoCount,
                             matching: .images) {
                    RoundedRectangle(cornerRadius: PHRadius.s, style: .continuous)
                        .fill(Color.phSand)
                        .strokeBorder(Color.phInk3, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .frame(width: 84, height: 84)
                        .overlay {
                            Image(systemName: "plus")
                                .font(.system(size: 20, weight: .regular))
                                .foregroundStyle(Color.phInk2)
                        }
                }
                .accessibilityLabel("Add photos")
            }
        }
    }

    private func removeButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "xmark.circle.fill")
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, Color.phInk.opacity(0.7))
                .font(.system(size: 20))
                .frame(width: 44, height: 44, alignment: .topTrailing)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Remove photo")
    }

    private func addPhotos(from items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        for item in items {
            guard photoCount < NewListingViewModel.maxPhotos,
                  let data = try? await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else { continue }
            newPhotos.append(PhotoDraft(data: image.jpegData(compressionQuality: 0.7) ?? data, image: image))
        }
        pickerItems = []
    }

    // MARK: Load & save

    private func loadFields() {
        guard !hasLoaded, let listing else { return }
        title = listing.title
        category = listing.categoryKind
        level = listing.level
        setting = listing.settingKind
        description = listing.description
        priceText = listing.pricePerPerson.formatted(.number.precision(.fractionLength(0...3)).grouping(.never))
        groupSizeText = "\(listing.maxGroupSize)"
        locationName = listing.locationName
        photoURLs = listing.photoURLs
        hasLoaded = true
    }

    private func save() async {
        guard var updated = listing, let price, let groupSize else { return }
        isSaving = true
        defer { isSaving = false }
        errorMessage = nil

        let newLocation = locationName.trimmingCharacters(in: .whitespaces)
        // A changed place is looked up again so the map pin and distances move with it.
        if newLocation != updated.locationName {
            guard let point = await NewListingViewModel.findPlace(newLocation) else {
                errorMessage = "We couldn't find \"\(newLocation)\" on the map. Add the area, e.g. \"Studio name, Seef\"."
                return
            }
            updated.latitude = point.latitude
            updated.longitude = point.longitude
        }

        updated.title = title.trimmingCharacters(in: .whitespaces)
        if let category { updated.category = category.rawValue }
        updated.difficulty = level?.rawValue
        updated.setting = setting?.rawValue
        updated.description = description.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.pricePerPerson = price
        updated.maxGroupSize = groupSize
        updated.locationName = newLocation

        do {
            var urls = photoURLs
            for photo in newPhotos {
                urls.append(try await CloudinaryService.shared.uploadImage(photo.data, folder: "activities").absoluteString)
            }
            updated.photoURLs = urls
            try await store.saveEdits(updated, fixItemId: fixItemId)
            dismiss()
        } catch {
            errorMessage = "Couldn't save your changes. \(error.localizedDescription)"
        }
    }

}
