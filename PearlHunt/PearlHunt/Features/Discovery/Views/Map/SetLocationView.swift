import SwiftUI

/// Set your location manually: shown when location access is off, or opened from "Set location"
/// on the Map. The explorer types an area and picks a suggestion; distances are then measured
/// from there until they go back to their current location.
struct SetLocationView: View {
    @Environment(ExplorerLocation.self) private var location
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var suggestions = PlaceSuggestions()
    @State private var query = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                Label(location.isAuthorized
                      ? "Pick an area to measure distances from, e.g. where you'll be that day."
                      : "Location is off. Enter an area so we can still show activities near you.",
                      systemImage: location.isAuthorized ? "mappin.and.ellipse" : "location.slash")
                    .fixedSize(horizontal: false, vertical: true)
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
                    .padding(PHSpacing.s)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.phWarningTint, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
                            .strokeBorder(Color.phWarning.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    )

                HStack(spacing: PHSpacing.xs) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Color.phInk2)
                    TextField("Search an area, e.g. Saar", text: $query)
                        .font(.phBody)
                        .focused($isFocused)
                        .autocorrectionDisabled()
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color.phInk2)
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Clear")
                    }
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phInk, lineWidth: 2))

                if !suggestions.results.isEmpty {
                    Text("Suggestions").phOverline()
                    VStack(spacing: 0) {
                        ForEach(suggestions.results) { result in
                            Button {
                                location.setManualPlace(result.place)
                                dismiss()
                            } label: {
                                HStack(spacing: PHSpacing.s) {
                                    Image(systemName: "mappin.and.ellipse")
                                        .foregroundStyle(Color.phInk)
                                        .frame(width: 36, height: 36)
                                        .background(Color.phSand, in: Circle())
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(result.title).font(.phBody).foregroundStyle(Color.phInk)
                                        if !result.subtitle.isEmpty {
                                            Text(result.subtitle).font(.phFootnote).foregroundStyle(Color.phInk2)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(PHSpacing.s)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if result.id != suggestions.results.last?.id {
                                Divider().overlay(Color.phLine)
                            }
                        }
                    }
                    .phCard(padding: 0)
                } else if let place = location.manualPlace {
                    Label("Current area: \(place.name)", systemImage: "mappin.circle")
                        .font(.phSubhead)
                        .foregroundStyle(Color.phInk2)
                }
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.bottom, PHSpacing.m)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            Group {
                if location.isAuthorized {
                    PHButton("Use my current location", kind: .secondary) {
                        location.useCurrentLocation()
                        dismiss()
                    }
                } else {
                    PHButton("Turn on location in Settings", kind: .secondary) {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.vertical, PHSpacing.s)
        }
        .phScreenBackground()
        .navigationTitle("Set your location")
        .toolbarTitleDisplayMode(.inlineLarge)
        .onChange(of: query) { suggestions.update(query: query) }
        .onAppear { isFocused = true }
    }
}
