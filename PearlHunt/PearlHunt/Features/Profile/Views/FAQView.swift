import SwiftUI

/// One help article (FAQ question + full answer).
struct HelpArticle: Identifiable, Hashable {
    enum Topic: String, CaseIterable, Identifiable {
        case bookings = "Bookings"
        case account = "Account"
        case providers = "Providers"
        case events = "Community events"
        case safety = "Safety"
        case badges = "Badges"
        var id: String { rawValue }
    }

    let id: String
    let topic: Topic
    let question: String
    let summary: String
    let body: [String]      // paragraphs
}

/// The help content. Plain, real answers — no prototype or demo notes.
enum HelpContent {
    static let articles: [HelpArticle] = [
        HelpArticle(id: "pay", topic: .bookings, question: "How do I pay for a booking?",
                    summary: "Pay at the venue (cash or BenefitPay) or by card when you book.",
                    body: ["You can pay at the venue with cash or BenefitPay, or by card when you confirm the booking.",
                           "PearlHunt never stores your full card details. You'll find the receipt in My bookings."]),
        HelpArticle(id: "cancel", topic: .bookings, question: "Can I cancel or reschedule?",
                    summary: "Yes — free up to 48 hours before the start.",
                    body: ["Yes. Open My bookings, pick the booking and tap Reschedule or Cancel. Cancelling is free until 48 hours before the start. After that, the provider's own policy applies, shown on the booking summary.",
                           "If the provider moves a session, you'll get an in-app alert and can accept the new time, choose another slot, or cancel for a full refund."]),
        HelpArticle(id: "waitlist", topic: .bookings, question: "What happens if I'm on the waitlist?",
                    summary: "We'll alert you when a spot opens — you have 15 minutes to confirm.",
                    body: ["When someone cancels, the first person on the waitlist gets a notification. You have 15 minutes to confirm the spot before it's offered to the next person.",
                           "You can leave the waitlist at any time from My bookings."]),
        HelpArticle(id: "login", topic: .account, question: "I forgot my password",
                    summary: "Use “Forgot password?” on the log in screen.",
                    body: ["On the log in screen, tap Forgot password? and enter your email. We'll send a link to set a new password — it expires in 30 minutes.",
                           "Didn't get it? Check your spam folder, or request it again after a minute."]),
        HelpArticle(id: "email", topic: .account, question: "How do I change my email?",
                    summary: "Settings → Account management → Edit email.",
                    body: ["Go to Settings → Account management → Edit email. Enter the new address and your password, then open the link we send to the new address.",
                           "Your email only changes once the new address is verified."]),
        HelpArticle(id: "delete", topic: .account, question: "How do I delete my account?",
                    summary: "Settings → Account management → Delete account.",
                    body: ["Go to Settings → Account management → Delete account. This permanently removes your profile, Hobby Log, friends, messages, posts, bookings and reviews.",
                           "If you'd like a copy first, use Download my personal data on the same screen."]),
        HelpArticle(id: "become", topic: .providers, question: "How do I become a provider?",
                    summary: "Sign up as an Activity Provider and send your business details.",
                    body: ["Choose Activity Provider when you create your account, then add your business name, commercial registration (CR) number and a photo of your CR certificate or licence.",
                           "An admin checks every provider before they can publish. This usually takes 1–2 business days, and you can browse as an Explorer meanwhile."]),
        HelpArticle(id: "listing", topic: .providers, question: "Why was my listing rejected?",
                    summary: "The admin's note explains what to fix.",
                    body: ["Open the listing from your Dashboard to see the admin's note and the items to fix. Make the changes and resubmit — it goes back into the review queue."]),
        HelpArticle(id: "events", topic: .events, question: "How do community events work?",
                    summary: "Hosts publish free events; join to get the event chat.",
                    body: ["Community Hosts publish events like beach clean-ups and meetups. When you join, you're added to the event's group chat, where the host pins important updates."]),
        HelpArticle(id: "report", topic: .safety, question: "How do I report a listing, post or message?",
                    summary: "Use the ⋯ menu, or long-press a message.",
                    body: ["Tap ⋯ on a listing or post and choose Report. In a chat, long-press the message and choose Report message. Reports are anonymous.",
                           "You can also block someone so they can't message you. Manage blocked people in Profile → Friends → Blocked users (or Account settings for non-explorers)."]),
        HelpArticle(id: "badges", topic: .badges, question: "How do badges work?",
                    summary: "Earn badges by logging activities in your Hobby Log.",
                    body: ["Each activity you log in your Hobby Log counts towards badges — for example, “Ten Pearls” for ten activities. New badges show on your profile and in Notifications."])
    ]
}

/// Prototype: FAQ_Hadi_202402220
struct FAQView: View {
    var initialTopic: HelpArticle.Topic? = nil
    @State private var topic: HelpArticle.Topic?
    @State private var hasSetTopic = false

    private var filtered: [HelpArticle] {
        guard let topic else { return HelpContent.articles }
        return HelpContent.articles.filter { $0.topic == topic }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: PHSpacing.xs) {
                        ChipView("All", isSelected: topic == nil) { topic = nil }
                        ForEach(HelpArticle.Topic.allCases) { item in
                            ChipView(item.rawValue, isSelected: topic == item) { topic = item }
                        }
                    }
                    .padding(.horizontal, PHSpacing.l)
                }
                .padding(.horizontal, -PHSpacing.l)

                VStack(spacing: 0) {
                    ForEach(Array(filtered.enumerated()), id: \.element.id) { index, article in
                        if index > 0 { Divider().padding(.leading, PHSpacing.m) }
                        NavigationLink(value: article) {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(article.question)
                                        .font(.phCallout)
                                        .foregroundStyle(Color.phInk)
                                    Text(article.summary)
                                        .font(.phFootnote)
                                        .foregroundStyle(Color.phInk2)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Color.phInk3)
                            }
                            .padding(PHSpacing.m)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle("FAQ")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: HelpArticle.self) { HelpArticleView(article: $0) }
        .onAppear {
            if !hasSetTopic { topic = initialTopic; hasSetTopic = true }
        }
    }
}

/// Prototype: HelpArticle_Hadi_202402220
struct HelpArticleView: View {
    let article: HelpArticle
    @State private var answer: Bool?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                Text(article.topic.rawValue.uppercased())
                    .font(.phCaption)
                    .foregroundStyle(Color.phInk3)
                Text(article.question)
                    .font(.phTitle1)
                    .foregroundStyle(Color.phInk)
                ForEach(article.body, id: \.self) { paragraph in
                    Text(paragraph)
                        .font(.phBody)
                        .foregroundStyle(Color.phInk2)
                }

                VStack(alignment: .leading, spacing: PHSpacing.s) {
                    if let answer {
                        Label(answer ? "Thanks for letting us know!" : "Sorry about that. Contact support and we'll help.",
                              systemImage: answer ? "hand.thumbsup" : "bubble.left")
                            .font(.phCallout)
                            .foregroundStyle(Color.phInk)
                        if !answer {
                            Link("Contact support", destination: URL(string: "mailto:support@pearlhunt.com")!)
                                .font(.phCallout)
                                .foregroundStyle(Color.phBrand)
                                .frame(minHeight: 44)
                        }
                    } else {
                        Text("Was this helpful?").font(.phHeadline)
                        HStack(spacing: PHSpacing.s) {
                            PHButton("Yes", kind: .secondary) { answer = true }
                            PHButton("No", kind: .secondary) { answer = false }
                        }
                    }
                }
                .padding(PHSpacing.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))
                .padding(.top, PHSpacing.s)
                .animation(.snappy, value: answer)
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle("Help")
        .navigationBarTitleDisplayMode(.inline)
    }
}
