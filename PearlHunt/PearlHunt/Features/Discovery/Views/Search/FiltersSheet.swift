import SwiftUI

/// The Filters sheet: category, price range, dates, distance, difficulty, area and setting.
/// Changes are only applied when the explorer taps Apply.
struct FiltersSheet: View {
    let hasLocation: Bool
    let areaOptions: [String]
    let onApply: (SearchFilters) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var filters: SearchFilters

    init(filters: SearchFilters, hasLocation: Bool, areaOptions: [String], onApply: @escaping (SearchFilters) -> Void) {
        self.hasLocation = hasLocation
        self.areaOptions = areaOptions
        self.onApply = onApply
        _filters = State(initialValue: filters)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Filters")
                    .font(.phTitle2)
                    .foregroundStyle(Color.phInk)
                Spacer()
                Button("Clear all") {
                    withAnimation(.snappy) { filters = SearchFilters() }
                }
                .font(.phSubhead)
                .foregroundStyle(Color.phBrand)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.top, PHSpacing.l)
            .padding(.bottom, PHSpacing.s)

            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    section("Category") {
                        FlowLayout(spacing: PHSpacing.xs) {
                            ForEach(DiscoverCategory.allCases) { category in
                                ChipView(category.rawValue, isSelected: filters.categories.contains(category)) {
                                    filters.categories.formSymmetricDifference([category])
                                }
                            }
                        }
                    }

                    section("Price • BHD \(Int(filters.minPrice)) – \(Int(filters.maxPrice))") {
                        RangeSlider(lower: $filters.minPrice, upper: $filters.maxPrice, bounds: SearchFilters.priceRange)
                    }

                    section("Dates") {
                        if let from = filters.fromDate, let to = filters.toDate {
                            HStack(spacing: PHSpacing.s) {
                                dateField("From", date: Binding(get: { from }, set: {
                                    filters.fromDate = $0
                                    if let to = filters.toDate, to < $0 { filters.toDate = $0 }
                                }))
                                dateField("To", date: Binding(get: { to }, set: { filters.toDate = max($0, from) }))
                            }
                            Button("Clear dates") {
                                filters.fromDate = nil
                                filters.toDate = nil
                            }
                            .font(.phSubhead)
                            .foregroundStyle(Color.phBrand)
                            .frame(minHeight: 44)
                        } else {
                            Button {
                                filters.fromDate = Calendar.current.startOfDay(for: .now)
                                filters.toDate = Calendar.current.date(byAdding: .day, value: 7, to: filters.fromDate ?? .now)
                            } label: {
                                Label("Any date — tap to choose", systemImage: "calendar")
                                    .font(.phBody)
                                    .foregroundStyle(Color.phInk2)
                                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                                    .padding(.horizontal, 14)
                                    .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    section(filters.maxDistance >= SearchFilters.anyDistance
                            ? "Distance • any"
                            : "Distance • within \(Int(filters.maxDistance)) km") {
                        ValueSlider(value: $filters.maxDistance, bounds: 1...SearchFilters.anyDistance,
                                    label: "Maximum distance",
                                    valueText: filters.maxDistance >= SearchFilters.anyDistance ? "Any distance" : "\(Int(filters.maxDistance)) km")
                        if !hasLocation {
                            Text("Set your location on the Map to filter by distance.")
                                .font(.phFootnote)
                                .foregroundStyle(Color.phInk2)
                        }
                    }

                    section("Difficulty") {
                        FlowLayout(spacing: PHSpacing.xs) {
                            ForEach(DifficultyLevel.allCases) { level in
                                ChipView(level.rawValue, isSelected: filters.difficulties.contains(level)) {
                                    filters.difficulties.formSymmetricDifference([level])
                                }
                            }
                        }
                    }

                    section("Area") {
                        FlowLayout(spacing: PHSpacing.xs) {
                            ForEach(areaOptions, id: \.self) { area in
                                ChipView(area, isSelected: filters.areas.contains(area)) {
                                    filters.areas.formSymmetricDifference([area])
                                }
                            }
                        }
                    }

                    section("Setting") {
                        FlowLayout(spacing: PHSpacing.xs) {
                            ForEach(ActivitySetting.allCases) { setting in
                                ChipView(setting.rawValue, isSelected: filters.settings.contains(setting)) {
                                    filters.settings.formSymmetricDifference([setting])
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.bottom, PHSpacing.m)
            }

            PHButton("Apply") {
                onApply(filters)
                dismiss()
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.vertical, PHSpacing.s)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.phSurface)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: PHSpacing.xs) {
            Text(title).phOverline()
            content()
        }
    }

    /// "From" / "To" above the date, so both boxes are the same size and the label never gets squeezed out.
    private func dateField(_ label: String, date: Binding<Date>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(label, systemImage: "calendar")
                .font(.phFootnote)
                .foregroundStyle(Color.phInk2)
            DatePicker(label, selection: date, in: Calendar.current.startOfDay(for: .now)..., displayedComponents: .date)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "en_GB"))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))
    }
}

/// The Sort by sheet: Relevance, Price (low or high first), Rating or Distance.
struct SortSheet: View {
    @Binding var sort: SearchSort
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.m) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Sort by")
                    .font(.phTitle2)
                    .foregroundStyle(Color.phInk)
                Text("Choose how your results are ordered.")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
            }

            ForEach(SearchSort.allCases) { option in
                Button {
                    sort = option
                } label: {
                    HStack(alignment: .top, spacing: PHSpacing.s) {
                        Image(systemName: sort == option ? "largecircle.fill.circle" : "circle")
                            .font(.system(size: 22))
                            .foregroundStyle(sort == option ? Color.phBrand : Color.phInk3)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(option.rawValue)
                                .font(.phBody)
                                .foregroundStyle(Color.phInk)
                            if let explanation = option.explanation {
                                Text(explanation)
                                    .font(.phFootnote)
                                    .foregroundStyle(Color.phInk2)
                            }
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(sort == option ? .isSelected : [])
            }

            PHButton("Done") { dismiss() }
        }
        .padding(PHSpacing.l)
        // Keep the title at the top of the sheet instead of floating in the middle.
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents([.height(600), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.phSurface)
    }
}

/// A one-handle slider that looks like the price range slider (used for distance).
struct ValueSlider: View {
    @Binding var value: Double
    let bounds: ClosedRange<Double>
    let label: String
    let valueText: String

    private let thumb: CGFloat = 28

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width - thumb
            let span = bounds.upperBound - bounds.lowerBound
            let x = CGFloat((value - bounds.lowerBound) / span) * width

            ZStack(alignment: .leading) {
                Capsule().fill(Color.phLine).frame(height: 4)
                    .padding(.horizontal, thumb / 2)
                Capsule().fill(Color.phBrand)
                    .frame(width: max(x, 0), height: 4)
                    .offset(x: thumb / 2)
                Circle()
                    .fill(Color.phSurface)
                    .overlay(Circle().strokeBorder(Color.phBrand, lineWidth: 2.5))
                    .frame(width: thumb, height: thumb)
                    .contentShape(Circle().inset(by: -8))
                    .offset(x: x)
                    .gesture(DragGesture().onChanged { drag in
                        let raw = bounds.lowerBound + Double(min(max(0, drag.location.x - thumb / 2), width) / width) * span
                        value = raw.rounded()
                    })
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 36)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue(valueText)
        .accessibilityAdjustableAction { direction in
            value = direction == .increment ? min(value + 1, bounds.upperBound) : max(value - 1, bounds.lowerBound)
        }
    }
}

/// A slider with two handles for a price range.
struct RangeSlider: View {
    @Binding var lower: Double
    @Binding var upper: Double
    let bounds: ClosedRange<Double>

    private let thumb: CGFloat = 28

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width - thumb
            let span = bounds.upperBound - bounds.lowerBound
            let lowerX = CGFloat((lower - bounds.lowerBound) / span) * width
            let upperX = CGFloat((upper - bounds.lowerBound) / span) * width

            ZStack(alignment: .leading) {
                Capsule().fill(Color.phLine).frame(height: 4)
                    .padding(.horizontal, thumb / 2)
                Capsule().fill(Color.phBrand)
                    .frame(width: max(upperX - lowerX, 0), height: 4)
                    .offset(x: lowerX + thumb / 2)

                handle.offset(x: lowerX)
                    .gesture(DragGesture().onChanged { value in
                        let raw = bounds.lowerBound + Double(min(max(0, value.location.x - thumb / 2), width) / width) * span
                        lower = min(raw.rounded(), upper - 1)
                    })
                    .accessibilityElement()
                    .accessibilityLabel("Minimum price")
                    .accessibilityValue("BHD \(Int(lower))")
                    .accessibilityAdjustableAction { direction in
                        lower = direction == .increment ? min(lower + 1, upper - 1) : max(lower - 1, bounds.lowerBound)
                    }

                handle.offset(x: upperX)
                    .gesture(DragGesture().onChanged { value in
                        let raw = bounds.lowerBound + Double(min(max(0, value.location.x - thumb / 2), width) / width) * span
                        upper = max(raw.rounded(), lower + 1)
                    })
                    .accessibilityElement()
                    .accessibilityLabel("Maximum price")
                    .accessibilityValue("BHD \(Int(upper))")
                    .accessibilityAdjustableAction { direction in
                        upper = direction == .increment ? min(upper + 1, bounds.upperBound) : max(upper - 1, lower + 1)
                    }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 36)
    }

    private var handle: some View {
        Circle()
            .fill(Color.phSurface)
            .overlay(Circle().strokeBorder(Color.phBrand, lineWidth: 2.5))
            .frame(width: thumb, height: thumb)
            .contentShape(Circle().inset(by: -8))
    }
}
