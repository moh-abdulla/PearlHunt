import SwiftUI

// first step of the booking process: pick a day and a time. opened from Book now on the activity page (F1).
// full times can be picked too, to join their waitlist
struct BookingFlowView: View {
    @State private var viewModel: BookingFlowViewModel
    @State private var showSummary = false
    @Environment(\.dismiss) private var dismiss

    init(listingId: String) {
        _viewModel = State(initialValue: BookingFlowViewModel(activityId: listingId))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.l) {
                if let activity = viewModel.activity {
                    ActivitySummaryCard(activity: activity)
                }

                if let error = viewModel.errorMessage {
                    MessageBanner(text: error)
                }

                if viewModel.isLoading && viewModel.slots.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.top, PHSpacing.xxl)
                } else if viewModel.slots.isEmpty {
                    EmptyStateView(systemImage: "calendar.badge.exclamationmark",
                                   title: "No upcoming times",
                                   message: "The provider hasn't added any dates yet. Check back soon.")
                } else {
                    Text("Choose a date").phOverline()
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: PHSpacing.xs) {
                            ForEach(viewModel.days, id: \.self) { day in
                                ChipView(day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)),
                                         isSelected: viewModel.selectedDay == day) {
                                    viewModel.selectDay(day)
                                }
                            }
                        }
                    }
