import SwiftUI

// one badge as a round icon with its name. earned badges are in color, the locked ones are grey
struct BadgeTile: View {
    let badge: AchievementBadge
    let isEarned: Bool

    var body: some View {
        VStack(spacing: PHSpacing.xs) {
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: badge.systemImage)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(isEarned ? Color.white : Color.phInk3)
                    .frame(width: 60, height: 60)
                    .background(
                        Circle().fill(isEarned
                                      ? AnyShapeStyle(LinearGradient(colors: [Color.phBrand, Color(hex: 0xE8667A)],
                                                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                                      : AnyShapeStyle(Color.phSand))
                    )
                if !isEarned {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.phInk3)
                        .padding(5)
                        .background(Circle().fill(Color.phSurface))
                        .overlay(Circle().strokeBorder(Color.phLine))
                }
            }
            Text(badge.name)
                .font(.phCaption)
                .foregroundStyle(isEarned ? Color.phInk : Color.phInk3)
                .lineLimit(1)
        }
        .frame(width: 76)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(badge.name), \(isEarned ? "earned" : "locked")")
    }
}

// opens when a badge is tapped: what it is, how to earn it and how far along you are
struct BadgeDetailSheet: View {
    let badge: AchievementBadge
    let isEarned: Bool
    let stats: HobbyStats

    var body: some View {
        let progress = badge.progress(stats)
        VStack(spacing: PHSpacing.m) {
            BadgeTile(badge: badge, isEarned: isEarned)
                .scaleEffect(1.3)
                .padding(.top, PHSpacing.l)
            Text(badge.name)
                .font(.phTitle2)
                .foregroundStyle(Color.phInk)
            Text(badge.howToEarn)
                .font(.phBody)
                .foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)
            if isEarned {
                TagView("Earned", tone: .success)
            } else {
                VStack(spacing: PHSpacing.xs) {
                    ProgressView(value: Double(progress.current), total: Double(progress.goal))
                        .tint(Color.phBrand)
                    Text("\(progress.current) of \(progress.goal)")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                }
                .padding(.horizontal, PHSpacing.xl)
            }
            Spacer(minLength: 0)
        }
        .padding(PHSpacing.l)
        .frame(maxWidth: .infinity)
        .presentationDetents([.height(320)])
        .presentationBackground(Color.phBackground)
    }
}

// this is shown right after saving an entry that earns one or more badges
struct NewBadgesSheet: View {
    let badges: [AchievementBadge]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: PHSpacing.m) {
            Text(badges.count == 1 ? "New badge!" : "\(badges.count) new badges!")
                .font(.phTitle1)
                .foregroundStyle(Color.phInk)
                .padding(.top, PHSpacing.l)

            HStack(spacing: PHSpacing.s) {
                ForEach(badges) { badge in
                    BadgeTile(badge: badge, isEarned: true)
                }
            }

            Text(badges.count == 1 ? badges[0].howToEarn : "Keep logging to unlock the rest.")
                .font(.phBody)
                .foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)

            Spacer(minLength: 0)

            PHButton("Nice!") { dismiss() }
        }
        .padding(PHSpacing.l)
        .presentationDetents([.height(340)])
        .presentationBackground(Color.phBackground)
    }
}
