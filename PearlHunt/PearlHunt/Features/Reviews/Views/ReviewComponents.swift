
import SwiftUI

// MARK: - Figma Icon

struct F7Icon: View {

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

struct F7Stars: View {

    let rating: Int
    var size: CGFloat = 12

    var body: some View {

        HStack(spacing: 2) {

            ForEach(1...5, id: \.self) { star in

                F7Icon(
                    name: star <= rating
                        ? "F7Star"
                        : "F7EmptyStar",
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

struct F7Avatar: View {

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
                .font(.phCaption)
                .foregroundStyle(textColor)
        }
        .frame(width: 36, height: 36)
    }
}

// MARK: - Pottery Thumbnail

struct F7PotteryThumbnail: View {

    var body: some View {

        ZStack {

            RoundedRectangle(cornerRadius: 12)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(hex: 0xF3D9C7),
                            Color(hex: 0xE2A988)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .fill(Color.white.opacity(0.45))
                .frame(width: 34, height: 34)

            F7Icon(
                name: "F7Vase",
                size: 14,
                color: Color(hex: 0x8A4127)
            )
        }
        .frame(width: 60, height: 60)
    }
}

// MARK: - Screen Header

struct F7Header: View {

    let title: String

    var isProvider = false
    var onBack: (() -> Void)? = nil

    var body: some View {

        HStack(spacing: 10) {

            if let onBack {

                Button(action: onBack) {

                    F7Icon(
                        name: "F7Back",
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
                .font(.phTitle2)
                .foregroundStyle(Color.phInk)

            Spacer()

            if isProvider {

                Text("Provider")
                    .font(.phCaption)
                    .foregroundStyle(Color.phBackground)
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
        .padding(.horizontal, PHSpacing.m)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }
}

// MARK: - Reviewer Information

struct F7ReviewerInfo: View {

    let review: F7Review

    var showDate = true
    var starSize: CGFloat = 12

    var body: some View {

        HStack(spacing: 10) {

            F7Avatar(initials: review.initials)

            VStack(alignment: .leading, spacing: 2) {

                Text(review.reviewerName)
                    .font(.phCallout)
                    .foregroundStyle(Color.phInk)

                HStack(spacing: 6) {

                    F7Stars(
                        rating: review.rating,
                        size: starSize
                    )

                    if showDate {

                        Text(review.date)
                            .font(.phCaption)
                            .foregroundStyle(Color.phInk2)
                    }
                }
            }

            Spacer()
        }
    }
}

// MARK: - Published Provider Reply

struct F7ProviderReply: View {

    let providerName: String
    let reply: String

    var body: some View {

        VStack(alignment: .leading, spacing: 4) {

            HStack(spacing: 6) {

                F7Icon(
                    name: "F7Store",
                    size: 12,
                    color: .phInk2
                )

                Text("\(providerName) · Provider")
                    .font(.phCaption)
                    .foregroundStyle(Color.phInk2)
            }

            Text(reply)
                .font(.phFootnote)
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
