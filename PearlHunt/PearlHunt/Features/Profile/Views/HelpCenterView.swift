import SwiftUI

/// Prototype: HelpCenter_Hadi_202402220
/// Search help articles, browse by topic, open the FAQ, or contact support.
struct HelpCenterView: View {
    @State private var search = ""

    let columns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    private let topics: [(icon: String, title: String, topic: HelpArticle.Topic)] = [
        ("safari", "Discover", .discover),
        ("ticket", "Bookings & refunds", .bookings),
        ("person", "Account & login", .account),
        ("bubble.left.and.bubble.right", "Messages & groups", .messages),
        ("person.2", "Friends & feed", .community),
        ("rosette", "Hobby Log & badges", .hobbyLog),
        ("star.bubble", "Reviews", .reviews),
        ("storefront", "For providers", .providers),
        ("person.3", "Community hosts", .hosts),
        ("shield", "Safety & privacy", .safety)
    ]

    private var results: [HelpArticle] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return [] }
        return HelpContent.articles.filter {
            $0.question.localizedCaseInsensitiveContains(query)
                || $0.summary.localizedCaseInsensitiveContains(query)
                || $0.body.contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                // Search
                HStack {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("Search help articles", text: $search)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                    if !search.isEmpty {
                        Button { search = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                        .accessibilityLabel("Clear search")
                    }
                }
                .padding(12)
                .frame(minHeight: 44)
                .background(Color(UIColor.secondarySystemGroupedBackground))
                .cornerRadius(10)
                .padding(.horizontal)

                if !search.trimmingCharacters(in: .whitespaces).isEmpty {
                    // Search results
                    if results.isEmpty {
                        EmptyStateView(systemImage: "magnifyingglass",
                                       title: "No articles found",
                                       message: "Try another word, or contact support below.")
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(results.enumerated()), id: \.element.id) { index, article in
                                if index > 0 { Divider().padding(.leading, 16) }
                                NavigationLink(destination: HelpArticleView(article: article)) {
                                    SupportRow(icon: "doc.text", title: article.question, subtitle: article.summary)
                                }
                            }
                        }
                        .background(Color(UIColor.secondarySystemGroupedBackground))
                        .cornerRadius(14)
                        .padding(.horizontal)
                    }
                } else {
                    // Topics
                    Text("TOPICS")
                        .font(.caption).bold()
                        .foregroundColor(.secondary)
                        .padding(.horizontal)

                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(topics, id: \.title) { item in
                            NavigationLink(destination: FAQView(initialTopic: item.topic)) {
                                TopicCard(icon: item.icon, title: item.title)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }

                // FAQ + support
                VStack(spacing: 0) {
                    NavigationLink(destination: FAQView()) {
                        SupportRow(icon: "questionmark.circle", title: "FAQ", subtitle: "Quick answers to common questions")
                    }
                    Divider().padding(.leading, 60)
                    Link(destination: URL(string: "mailto:support@pearlhunt.com")!) {
                        SupportRow(icon: "bubble.left", title: "Contact support", subtitle: "Replies within 24 hours")
                    }
                }
                .background(Color(UIColor.secondarySystemGroupedBackground))
                .cornerRadius(14)
                .padding(.horizontal)
            }
            .padding(.top, 10)
            .padding(.bottom, 40)
        }
        .background(Color("AppBackground").ignoresSafeArea())
        .navigationTitle("Help center")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct TopicCard: View {
    let icon: String
    let title: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(.red)
                .frame(width: 32, height: 32)
                .background(Color.red.opacity(0.1))
                .clipShape(Circle())
            
            Text(title)
                .font(.subheadline).bold()
                .foregroundColor(.primary)
                .multilineTextAlignment(.leading)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.gray.opacity(0.2), lineWidth: 1))
    }
}

struct SupportRow: View {
    let icon: String
    let title: String
    let subtitle: String
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .foregroundColor(.primary)
                .frame(width: 36, height: 36)
                .background(Color(UIColor.tertiarySystemGroupedBackground))
                .clipShape(Circle())
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundColor(.primary)
                Text(subtitle).font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundColor(.secondary)
                .font(.system(size: 14, weight: .semibold))
        }
        .padding()
    }
}
