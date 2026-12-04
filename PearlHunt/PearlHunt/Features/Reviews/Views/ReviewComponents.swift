import SwiftUI

// MARK: - Review Icon

struct ReviewIcon: View {

    let name: String
    let size: CGFloat
    let color: Color

    var body: some View {

        Image(name)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(color)
    }
}

// MARK: - Rating Stars

struct ReviewStars: View {

    let rating: Int
    var size: CGFloat = 12

    var body: some View {

        HStack(spacing: 2) {

            ForEach(1...5, id: \.self) { star in

                ReviewIcon(
                    name: star <= rating
                        ? "ReviewStar"
                        : "ReviewEmptyStar",
                    size: size * 0.83,
                    color: star <= rating
                        ? .phStar
                        : .phLine
                )
                .frame(width: size, height: size)
            }
        }
        .accessibilityLabel(
            "\(rating) out of 5 stars"
        )
    }
}

// MARK: - Reviewer Avatar

struct ReviewAvatar: View {

    let initials: String

    private var backgroundColor: Color {

        switch initials {

        case "NA":
            return .phSuccessTint

        case "YH":
            return .phWarningTint

        default:
            return .phTealTint
        }
    }

    private var textColor: Color {

        switch initials {

        case "NA":
            return .phSuccess

        case "YH":
            return .phWarning

        default:
            return .phTeal
        }
    }

    var body: some View {

        ZStack {

            Circle()
                .fill(backgroundColor)

            Text(initials)
                .font(.system(
                    size: 12,
                    weight: .medium,
                    design: .rounded
                ))
                .foregroundStyle(textColor)
        }
        .frame(width: 36, height: 36)
    }
}

// MARK: - Pottery Thumbnail

struct ReviewPotteryThumbnail: View {

    var body: some View {

        ZStack {

            RoundedRectangle(cornerRadius: 12)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(
                                color: Color(hex: 0xF3D9C7),
                                location: 0
                            ),
                            .init(
                                color: Color(hex: 0xE2A988),
                                location: 0.71429
                            )
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .fill(Color.white.opacity(0.45))
                .frame(width: 34, height: 34)

            ReviewIcon(
                name: "ReviewVase",
                size: 14,
                color: Color(hex: 0x8A4127)
            )
        }
        .frame(width: 60, height: 60)
    }
}

// MARK: - Screen Header

struct ReviewHeader: View {

    let title: String

    var isProvider = false
    var onBack: (() -> Void)? = nil

    var body: some View {

        HStack(spacing: 10) {

            if let onBack {

                Button(action: onBack) {

                    ReviewIcon(
                        name: "ReviewBack",
                        size: 12,
                        color: .phInk
                    )
                    .frame(width: 44, height: 44)
                    .background(
                        Color.phSurface,
                        in: Circle()
                    )
                    .overlay {

                        Circle()
                            .strokeBorder(
                                Color.phLine,
                                lineWidth: 1
                            )
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
            }

            Text(title)
                .font(.system(
                    size: 20,
                    weight: .semibold,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk)

            Spacer()

            if isProvider {

                Text("Provider")
                    .font(.system(
                        size: 12,
                        weight: .medium,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phSurface)
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .background(
                        Color.phInk,
                        in: RoundedRectangle(
                            cornerRadius: 6
                        )
                    )
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }
}

// MARK: - Reviewer Information

struct ReviewReviewerInfo: View {

    let review: Review

    var showDate = true
    var starSize: CGFloat = 12

    var body: some View {

        HStack(spacing: 10) {

            ReviewAvatar(initials: review.initials)

            VStack(alignment: .leading, spacing: 2) {

                Text(review.reviewerName)
                    .font(.system(
                        size: 15,
                        weight: .medium,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk)

                HStack(spacing: 6) {

                    ReviewStars(
                        rating: review.rating,
                        size: starSize
                    )

                    if showDate {

                        Text(review.date)
                            .font(.system(
                                size: 12,
                                weight: .medium,
                                design: .rounded
                            ))
                            .foregroundStyle(Color.phInk2)
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }
}

// MARK: - Provider Reply

struct ReviewProviderReply: View {

    let providerName: String
    let reply: String

    var body: some View {

        VStack(alignment: .leading, spacing: 4) {

            HStack(spacing: 6) {

                ReviewIcon(
                    name: "ReviewStore",
                    size: 12,
                    color: .phInk2
                )

                Text("\(providerName) · Provider")
                    .font(.system(
                        size: 12,
                        weight: .medium,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk2)
            }

            Text(reply)
                .font(.system(
                    size: 13,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk)
        }
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            Color.phSand,
            in: RoundedRectangle(cornerRadius: 12)
        )
    }
}

// MARK: - Filter Chip

struct ReviewFilterChip: View {

    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {

        Button(action: action) {

            Text(title)
                .font(.system(
                    size: 14,
                    weight: .medium,
                    design: .rounded
                ))
                .foregroundStyle(
                    isSelected
                    ? Color.phSurface
                    : Color.phInk
                )
                .padding(.horizontal, 16)
                .frame(height: 36)
                .background(
                    isSelected
                    ? Color.phInk
                    : Color.phSurface,
                    in: Capsule()
                )
                .overlay {

                    Capsule()
                        .strokeBorder(
                            isSelected
                            ? Color.clear
                            : Color.phLine,
                            lineWidth: 1
                        )
                }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(
            isSelected ? .isSelected : []
        )
    }
}

// MARK: - Review Card Style

extension View {

    func reviewCardStyle(
        padding: CGFloat = 14
    ) -> some View {

        self
            .padding(padding)
            .background(
                Color.phSurface,
                in: RoundedRectangle(cornerRadius: 18)
            )
            .overlay {

                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(
                        Color.phLine,
                        lineWidth: 1
                    )
            }
            .shadow(
                color: Color(
                    hex: 0x1F1A17,
                    opacity: 0.07
                ),
                radius: 10,
                y: 2
            )
    }
}
