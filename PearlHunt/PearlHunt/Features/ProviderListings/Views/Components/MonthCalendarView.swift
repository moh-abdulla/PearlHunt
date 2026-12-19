import SwiftUI

/// A month grid for picking event dates (New listing step 3, Manage dates & slots)
/// and for the Calendar tab's month view.
/// - Days in `selectedDays` get a soft red fill; `currentDay` gets the solid red fill.
/// - Days in `eventDays` show a small dot underneath.
struct MonthCalendarView: View {
    @Binding var month: Date
    var selectedDays: Set<Date> = []
    var currentDay: Date?
    var eventDays: Set<Date> = []
    var allowsPastDays = false
    let onTap: (Date) -> Void

    private let calendar = Calendar.current
    private let weekdaySymbols = ["S", "M", "T", "W", "T", "F", "S"]

    var body: some View {
        VStack(spacing: PHSpacing.xs) {
            HStack {
                Text(ProviderDateFormat.month(month))
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                Spacer()
                monthButton("chevron.left", label: "Previous month", offset: -1)
                    .disabled(!allowsPastDays && isCurrentMonth)
                monthButton("chevron.right", label: "Next month", offset: 1)
            }

            HStack(spacing: 0) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.phCaption)
                        .foregroundStyle(Color.phInk2)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(Array(gridDays.enumerated()), id: \.offset) { _, day in
                    if let day {
                        dayCell(day)
                    } else {
                        Color.clear.frame(height: 44)
                    }
                }
            }
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let isPast = day < calendar.startOfDay(for: .now)
        let isCurrent = currentDay.map { calendar.isDate($0, inSameDayAs: day) } ?? false
        let isSelected = selectedDays.contains(day)
        let isDisabled = isPast && !allowsPastDays

        return Button {
            onTap(day)
        } label: {
            VStack(spacing: 2) {
                Text("\(calendar.component(.day, from: day))")
                    .font(.phCallout)
                    .foregroundStyle(isCurrent ? Color.white : (isSelected ? Color.phBrand : (isDisabled ? Color.phInk3 : Color.phInk)))
                Circle()
                    .fill(eventDays.contains(day) ? (isCurrent ? Color.white : Color.phBrand) : Color.clear)
                    .frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: PHRadius.s, style: .continuous)
                    .fill(isCurrent ? Color.phBrand : (isSelected ? Color.phBrandTint : Color.clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .accessibilityLabel(ProviderDateFormat.weekdayDate(day))
        .accessibilityAddTraits(isSelected || isCurrent ? .isSelected : [])
    }

    private func monthButton(_ symbol: String, label: String, offset: Int) -> some View {
        Button {
            withAnimation(.snappy) {
                month = calendar.date(byAdding: .month, value: offset, to: month) ?? month
            }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.phInk)
                .frame(width: 36, height: 36)
                .background(Color.phSurface, in: Circle())
                .overlay(Circle().strokeBorder(Color.phLine))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var isCurrentMonth: Bool {
        calendar.isDate(month, equalTo: .now, toGranularity: .month)
    }

    /// The days of the month, padded with nils so the first day lands under its weekday (Sunday first).
    private var gridDays: [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let count = calendar.range(of: .day, in: .month, for: month)?.count else { return [] }
        let leading = calendar.component(.weekday, from: interval.start) - 1
        let days = (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: interval.start) }
        return Array(repeating: nil, count: leading) + days.map { Optional($0) }
    }
}

#Preview {
    @Previewable @State var month = Date.now
    MonthCalendarView(month: $month,
                      selectedDays: [Calendar.current.startOfDay(for: .now.addingTimeInterval(86_400))],
                      currentDay: Calendar.current.startOfDay(for: .now)) { _ in }
        .padding()
        .phScreenBackground()
}
