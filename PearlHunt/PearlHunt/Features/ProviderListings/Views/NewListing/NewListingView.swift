import SwiftUI

/// The four-step New listing form: Basics → Price, place & photos → Dates & time slots → Submit.
/// Each step is validated before Next is enabled. Submitting saves the listing as Pending
/// so it goes to the admin queue (F10).
struct NewListingView: View {
    @Environment(ProviderStore.self) private var store

    /// The form is kept in the store while it's being filled in, so going Back and opening
    /// New listing again carries on where the provider left off instead of losing it.
    var body: some View {
        NewListingForm(model: store.newListingDraft())
    }
}

struct NewListingForm: View {
    @Environment(ProviderStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Bindable var model: NewListingViewModel

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    StepProgressBar(step: model.step)

                    switch model.step {
                    case 1: ListingBasicsStep(model: model)
                    case 2: ListingPlaceStep(model: model)
                    case 3: ListingDatesStep(model: model)
                    default: ListingSubmittedStep(title: model.title)
                    }

                    if let error = model.errorMessage {
                        MessageBanner(text: error)
                    }
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.bottom, PHSpacing.xl)
                .animation(.snappy, value: model.step)
            }
            .scrollDismissesKeyboard(.interactively)

            BottomActionBar { bottomButtons }
        }
        .phScreenBackground()
        .navigationTitle("New listing")
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar(.hidden, for: .tabBar)
        // Once it's sent, the next New listing starts empty.
        .onChange(of: model.step) { _, step in
            if step == 4 { store.clearNewListingDraft() }
        }

    }

    @ViewBuilder
    private var bottomButtons: some View {
        switch model.step {
        case 1:
            FormNextButton(title: "Next", isEnabled: model.canContinue) { model.step = 2 }
        case 2, 3:
            HStack(spacing: PHSpacing.s) {
                PHButton("Back", kind: .secondary) { model.step -= 1 }
                FormNextButton(title: "Next", isEnabled: model.canContinue, isLoading: model.isSubmitting) {
                    if model.step == 2 {
                        model.step = 3
                    } else {
                        Task { await model.submit(store: store) }
                    }
                }
            }
        default:
            PHButton("Back to dashboard") {
                store.clearNewListingDraft()
                dismiss()
            }
        }
    }
}

/// The primary Next button. While the step is incomplete it turns sand-grey, as in the Figma.
struct FormNextButton: View {
    let title: String
    let isEnabled: Bool
    var isLoading = false
    let action: () -> Void

    var body: some View {
        if isEnabled || isLoading {
            PHButton(title, isLoading: isLoading, action: action)
        } else {
            Text(title)
                .font(.phButton)
                .foregroundStyle(Color.phInk3)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Color.phSand, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("\(title), complete the required fields first")
        }
    }
}

// MARK: - Step 1 · Basics

struct ListingBasicsStep: View {
    @Bindable var model: NewListingViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.m) {
            StepHeading(step: 1, title: "Basics")

            PHTextField("Title *", text: $model.title, prompt: "e.g. Glaze & Paint Night", error: model.titleError)
                .onChange(of: model.title) { model.titleTouched = true }

            PHDropdown(label: "Category *", selection: $model.category,
                       options: ActivityCategory.allCases, title: \.rawValue, prompt: "Choose a category")

            // Explorers filter by these, so they're asked for instead of defaulting to Beginner / Indoor.
            HStack(alignment: .top, spacing: PHSpacing.s) {
                PHDropdown(label: "Level *", selection: $model.level,
                           options: DifficultyLevel.allCases, title: \.rawValue, prompt: "Choose")
                PHDropdown(label: "Setting *", selection: $model.setting,
                           options: ActivitySetting.allCases, title: \.rawValue, prompt: "Choose")
            }

            PHTextArea(label: "Description *", text: $model.description,
                       prompt: "What will people do and learn?",
                       limit: NewListingViewModel.maxDescription, error: model.descriptionError)
                .onChange(of: model.description) { model.descriptionTouched = true }
        }
    }
}

#Preview {
    NavigationStack {
        NewListingView()
    }
    .environment(ProviderStore())
}
