import SwiftUI
import MapKit
import PhotosUI

/// Step 2 · Price, place & photos: price per person in BHD, the location with a map preview,
/// and up to six photos (uploaded to Cloudinary when the listing is submitted).
struct ListingPlaceStep: View {
    @Bindable var model: NewListingViewModel
    @State private var pickerItems: [PhotosPickerItem] = []

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.m) {
            StepHeading(step: 2, title: "Price, place & photos")

            PHTextField("Price per person (BHD) *", text: $model.priceText, prompt: "12",
                        keyboard: .decimalPad, error: model.priceError)
                .onChange(of: model.priceText) { model.priceTouched = true }

            PHTextField("Location *", text: $model.locationText, systemImage: "mappin.and.ellipse",
                        prompt: "e.g. Seef, Manama", error: model.locationError)
                .onChange(of: model.locationText) { model.locationTouched = true }
                .task(id: model.locationText) {
                    // Wait until the provider stops typing before looking the place up.
                    try? await Task.sleep(for: .milliseconds(600))
                    guard !Task.isCancelled else { return }
                    await model.lookUpLocation()
                }

            LocationPreview(coordinate: model.coordinate)

            Text("Photos (up to \(NewListingViewModel.maxPhotos))")
                .phOverline()
                .padding(.top, PHSpacing.xxs)

            photoGrid
        }
        .onChange(of: pickerItems) { _, items in
            Task { await addPhotos(from: items) }
        }
    }

    private var photoGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(84), spacing: PHSpacing.s), count: 3),
                  alignment: .leading, spacing: PHSpacing.s) {
            ForEach(model.photos) { photo in
                Image(uiImage: photo.image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 84, height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: PHRadius.s, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        Button {
                            model.photos.removeAll { $0.id == photo.id }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, Color.phInk.opacity(0.7))
                                .font(.system(size: 20))
                        }
                        .padding(4)
                        .accessibilityLabel("Remove photo")
                    }
            }

            if model.photos.count < NewListingViewModel.maxPhotos {
                PhotosPicker(selection: $pickerItems,
                             maxSelectionCount: NewListingViewModel.maxPhotos - model.photos.count,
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

    private func addPhotos(from items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        for item in items {
            guard model.photos.count < NewListingViewModel.maxPhotos,
                  let data = try? await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else { continue }
            // Shrink big camera photos before upload.
            let jpeg = image.jpegData(compressionQuality: 0.7) ?? data
            model.photos.append(PhotoDraft(data: jpeg, image: image))
        }
        pickerItems = []
    }
}

/// A small, non-interactive map that shows the pin for the entered location.
struct LocationPreview: View {
    let coordinate: CLLocationCoordinate2D?

    var body: some View {
        let center = coordinate ?? .bahrain
        Map(position: .constant(.region(MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: coordinate == nil ? 0.5 : 0.03,
                                   longitudeDelta: coordinate == nil ? 0.5 : 0.03)))),
            interactionModes: []) {
            if let coordinate {
                Marker("", systemImage: "mappin", coordinate: coordinate)
                    .tint(Color.phBrand)
            }
        }
        .frame(height: 130)
        .clipShape(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))
        .accessibilityLabel(coordinate == nil ? "Map preview, no location found yet" : "Map preview with the listing pin")
    }
}
