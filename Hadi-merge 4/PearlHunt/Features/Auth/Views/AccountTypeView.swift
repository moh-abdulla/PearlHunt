import SwiftUI

/// Prototype: AccountType_Hadi_202402220
struct AccountTypeView: View {
    @Binding var path: [AuthRoute]
    @Bindable var draft: SignUpDraft

    private let options: [(role: UserRole, icon: String, title: String, detail: String)] = [
        (.explorer, "safari", "Explorer", "Discover, book and log activities, earn badges and share with friends."),
        (.provider, "storefront", "Activity Provider", "Create listings, publish time slots and see your bookings and reviews."),
        (.host, "person.3", "Community Host", "Publish event highlights and bring people together for group activities.")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("How will you use PearlHunt?").font(.phTitle1).foregroundStyle(Color.phInk)
                    Text("Choose the account that fits you best. Each role gets its own home screen.")
                        .font(.phSubhead).foregroundStyle(Color.phInk2)
                }

                ForEach(options, id: \.role) { option in
                    let isOn = draft.role == option.role
                    Button {
                        draft.role = option.role
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: option.icon)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(isOn ? Color.phBrand : Color.phInk2)
                                .frame(width: 40, height: 40)
                                .background(isOn ? Color.phBrandTint : Color.phSand, in: Circle())
                            VStack(alignment: .leading, spacing: 3) {
                                Text(option.title).font(.phHeadline).foregroundStyle(Color.phInk)
                                Text(option.detail).font(.phFootnote).foregroundStyle(Color.phInk2)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer()
                            Image(systemName: isOn ? "largecircle.fill.circle" : "circle")
                                .font(.system(size: 22))
                                .foregroundStyle(isOn ? Color.phBrand : Color.phInk3)
                        }
                        .padding(PHSpacing.m)
                        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
                            .strokeBorder(isOn ? Color.phBrand : Color.phLine, lineWidth: isOn ? 1.5 : 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }

                if draft.role == .provider {
                    Label("Providers are checked by an admin before they can publish. You'll add your business details on the next screen.",
                          systemImage: "checkmark.shield")
                        .font(.phFootnote).foregroundStyle(Color.phInk2)
                }

                Label("Admin accounts are created by the PearlHunt team and can't be chosen here.",
                      systemImage: "info.circle")
                    .font(.phFootnote).foregroundStyle(Color.phInk3)
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .safeAreaInset(edge: .bottom) {
            PHButton("Continue") { path.append(.profileSetup) }
                .padding(.horizontal, PHSpacing.l)
                .padding(.vertical, PHSpacing.xs)
        }
        .navigationTitle("Account type")
        .navigationBarTitleDisplayMode(.inline)
    }
}
