import SwiftUI

/// One help article (FAQ question + full answer).
struct HelpArticle: Identifiable, Hashable {
    enum Topic: String, CaseIterable, Identifiable {
        case discover = "Discover"
        case bookings = "Bookings"
        case account = "Account"
        case messages = "Messages"
        case community = "Friends & feed"
        case hobbyLog = "Hobby Log & badges"
        case reviews = "Reviews"
        case providers = "Providers"
        case hosts = "Community hosts"
        case safety = "Safety & privacy"
        var id: String { rawValue }
    }

    let id: String
    let topic: Topic
    let question: String
    let summary: String
    let body: [String]      // paragraphs
}

/// The help content. Plain, real answers that match how the app works today.
enum HelpContent {
    static let articles: [HelpArticle] = [

        // MARK: Discover
        HelpArticle(id: "find", topic: .discover, question: "How do I find activities?",
                    summary: "Browse Discover, search, or use the Map.",
                    body: ["Discover shows categories and what's popular this week. Tap the magnifying glass to search, and use Filters to narrow by date, distance and price, or change how results are sorted.",
                           "The Map tab shows activities near you. If location is off, you can set your area on the Map instead."]),
        HelpArticle(id: "saved", topic: .discover, question: "How do I save an activity or plan a day out?",
                    summary: "Tap the heart to save; plan a day from the Map.",
                    body: ["Tap the heart on any activity to save it. Find them again with View saved activities on Discover.",
                           "On the Map, open Plan a day out to put a few activities in order for one day, starting with ones you saved. Open an activity and tap Directions to see how long it takes to get there."]),

        // MARK: Bookings
        HelpArticle(id: "book", topic: .bookings, question: "How do I book an activity?",
                    summary: "Open an activity, tap Book now, pick a time and confirm.",
                    body: ["Open an activity and tap Book now. Choose a date and time, set how many people are coming, check the booking summary and confirm.",
                           "You get a receipt with your booking reference. All your bookings are in My bookings (the calendar button at the top of Discover, or from your Hobby Log), under Upcoming, Waitlist, Past and Cancelled."]),
        HelpArticle(id: "receipt", topic: .bookings, question: "Where can I find my receipt?",
                    summary: "My bookings → View.",
                    body: ["Open My bookings and tap View on the booking to see the receipt: the reference, activity, provider, location, date, number of people and what you paid.",
                           "The provider checks you in with your booking reference when you arrive."]),
        HelpArticle(id: "cancel", topic: .bookings, question: "What is the cancellation policy?",
                    summary: "Free in your first hour, 50% back until 2 days before, then no cancelling.",
                    body: ["In My bookings, tap Cancel on an upcoming booking. What you get back depends on when you cancel:",
                           "• Your first hour after booking: full refund. You only get this free hour if the activity is at least 24 hours away.\n• After that, until 2 days (48 hours) before the start: 50% refund.\n• In the last 2 days: you can't cancel or reschedule.",
                           "No refund if you don't show up. If you book less than 24 hours before the start, the booking can't be cancelled. If you come off the waitlist, your free hour starts when you're booked.",
                           "Before you confirm a booking, its summary shows the exact dates and times for each step, and the cancel popup tells you how much you'll get back."]),
        HelpArticle(id: "reschedule", topic: .bookings, question: "Can I change the time of my booking?",
                    summary: "Yes, until 2 days before the start.",
                    body: ["In My bookings, tap Reschedule on an upcoming booking and choose another time for the same activity. You can do this until 2 days before the start.",
                           "If the provider moves a session, you'll be told and your booking shows the new time."]),
        HelpArticle(id: "waitlist", topic: .bookings, question: "How does the waitlist work?",
                    summary: "Join when it's full, and you're booked automatically if a spot opens.",
                    body: ["If a time is full, you can join the waitlist instead. Nothing is charged while you wait.",
                           "When someone cancels, the first person in line whose group fits gets the spot and is booked automatically, and you're charged then. Your place in line is under Waitlist in My bookings, where you can also leave the waitlist."]),
        HelpArticle(id: "booklog", topic: .bookings, question: "What can I do after an activity?",
                    summary: "Rate it, add it to your Hobby Log, or book again.",
                    body: ["Your finished bookings move to Past in My bookings. From there you can tap Rate to review the activity, Add to log to put it in your Hobby Log, or Book again."]),

        // MARK: Account
        HelpArticle(id: "signup", topic: .account, question: "How do I create an account?",
                    summary: "Tap Create account, then pick your role.",
                    body: ["On the first screen, tap Create account and enter your name, email, username and password. Then pick the account that fits you: Explorer, Activity Provider or Community Host, and set up your profile.",
                           "If you sign up with email, we send you a verification link. Open it once to activate your account. You won't be asked again when you log in later."]),
        HelpArticle(id: "login", topic: .account, question: "Can I log in with my username?",
                    summary: "Yes, use your email or your username.",
                    body: ["On the log in screen, type either your email or your username, plus your password."]),
        HelpArticle(id: "password", topic: .account, question: "I forgot my password",
                    summary: "Tap “Forgot password?” on the log in screen.",
                    body: ["On the log in screen, tap Forgot password? and enter your email. We'll send a link to set a new password.",
                           "Didn't get it? Check your spam folder, or ask for it again after a minute. If you're logged in, you can change your password in Settings → Account management → Change password."]),
        HelpArticle(id: "profile", topic: .account, question: "How do I change my name, photo or bio?",
                    summary: "Profile → gear → Edit profile.",
                    body: ["Tap the gear at the top of your Profile, then Edit profile. You can change your name, username, photo, bio and favourite hobby categories.",
                           "Your new name and photo show everywhere, including your chats and your public profile."]),
        HelpArticle(id: "email", topic: .account, question: "How do I change my email?",
                    summary: "Settings → Account management → Edit email.",
                    body: ["Go to Settings → Account management → Edit email. Enter the new address and your password, then open the link we send to the new address.",
                           "Your email only changes once the new address is verified. Until then, keep using your current email to log in."]),
        HelpArticle(id: "delete", topic: .account, question: "How do I delete my account?",
                    summary: "Settings → Account management → Delete account.",
                    body: ["Go to Settings → Account management → Delete account. This permanently removes your profile and photo, Hobby Log entries and badges, friends, messages and posts, and bookings and reviews. It can't be undone.",
                           "If you'd like a copy first, use Download my personal data on the same screen."]),

        // MARK: Messages
        HelpArticle(id: "chat", topic: .messages, question: "How do I message someone?",
                    summary: "Feed → Messages → new message.",
                    body: ["Open the Feed tab and switch to Messages. Tap the new message button, pick a person and start typing. You can also message someone from their profile, or tap Message provider on an activity shared in a chat.",
                           "You can send text and photos, and share an activity straight into a chat."]),
        HelpArticle(id: "groups", topic: .messages, question: "How do group chats work?",
                    summary: "Create a group, then manage it in Group info.",
                    body: ["Tap the new message button and choose Create group, add people and give it a name. Tap the group's name at the top of the chat to open Group info, where you can see members, change the photo, mute or leave.",
                           "The person who made the group is always an admin and can make others admins. Admins can remove members and, in Group settings, choose whether only admins can send messages, edit the name and photo, add members, create polls or mention @everyone."]),
        HelpArticle(id: "polls", topic: .messages, question: "How do I create a poll or mention someone?",
                    summary: "Tap + for a poll; type @ to mention.",
                    body: ["In a group chat, tap + next to the message box and choose Poll. Add a question and 2 to 6 options, and choose whether people can pick more than one. Tap an option to vote, and View votes to see who picked what.",
                           "Type @ to mention someone in a group, or @everyone to notify the whole group (admins may limit this). Mentioned people get a notification even if they muted the chat."]),
        HelpArticle(id: "msgactions", topic: .messages, question: "Can I edit, delete or react to a message?",
                    summary: "Touch and hold a message.",
                    body: ["Touch and hold a message to react, reply, copy, forward, star, pin it at the top of the chat, or report it. On your own messages you can also edit (text only), delete, and see message info.",
                           "Swipe a message to the right to reply, or double-tap it to send a ❤️. Edited messages are marked Edited."]),
        HelpArticle(id: "mute", topic: .messages, question: "How do I mute, pin or archive a chat?",
                    summary: "Swipe or touch and hold the chat in your list.",
                    body: ["In your list of chats, touch and hold a chat (or swipe it) to pin it to the top (up to 3), mark it as unread, archive it or delete it. Archived chats are in Archived at the top of the list.",
                           "To mute, touch and hold the chat or open its info and choose Mute: 8 hours, 1 day, 1 week or Always. You can unmute at any time."]),
        HelpArticle(id: "seen", topic: .messages, question: "What do Seen and “last seen” mean?",
                    summary: "Seen shows who read your message.",
                    body: ["Under your last message, Seen tells you it was read. In 1-to-1 chats the top of the chat shows when the other person is online or was last seen.",
                           "Touch and hold one of your messages and choose Info to see exactly who read it and when."]),

        // MARK: Friends & feed
        HelpArticle(id: "friends", topic: .community, question: "How do I add friends?",
                    summary: "Profile → Friends → Find Friends.",
                    body: ["Go to your Profile, open Friends and tap Find Friends to search by name and send a request. Requests you get and send are under Requests.",
                           "Tap a friend to see their profile, Hobby Log and badges. You can remove a friend from the ••• menu on their profile."]),
        HelpArticle(id: "post", topic: .community, question: "How do I share a post in the Feed?",
                    summary: "Tap + in the Feed and pick a Hobby Log entry.",
                    body: ["In the Feed tab, tap + at the top and pick an activity from your Hobby Log, add a caption and choose who can see it: Everyone, Friends only or Only me.",
                           "Friends can like and comment. You can edit a comment for 5 minutes after posting it."]),

        // MARK: Hobby Log & badges
        HelpArticle(id: "hobbylog", topic: .hobbyLog, question: "What is the Hobby Log?",
                    summary: "Your personal diary of activities you've done.",
                    body: ["Your Hobby Log, on your Profile, keeps track of the activities you've done, with a photo, notes, date and category. Add one with the + button, or add a past booking straight from My bookings.",
                           "Touch and hold an entry to edit or delete it. Each entry can be shared with Everyone, Friends only or Only me."]),
        HelpArticle(id: "badges", topic: .hobbyLog, question: "How do badges work?",
                    summary: "Earn badges by logging activities.",
                    body: ["Badges unlock as you log activities: First Pearl (your first), Five Pearls, Ten Pearls, Explorer (3 categories), Voyager (5 categories), On a Roll (4 weeks in a row) and Been There (log a past booking).",
                           "New badges show on your profile and in Notifications. Tap a badge to see how to earn it."]),

        // MARK: Reviews
        HelpArticle(id: "review", topic: .reviews, question: "How do I review an activity?",
                    summary: "After you've attended, tap Rate in My bookings.",
                    body: ["Once you've attended an activity, tap Rate on it under Past in My bookings, or Write a review on the activity's reviews. Give a star rating, write what others should know and add a photo if you like. You can review each activity once, and edit or delete it later.",
                           "Providers can reply to reviews. Replies are public and appear under the review."]),

        // MARK: Providers
        HelpArticle(id: "become", topic: .providers, question: "How do I become a provider?",
                    summary: "Sign up as an Activity Provider and send your business details.",
                    body: ["Choose Activity Provider when you create your account, then add your business name, commercial registration (CR) number and a photo of your CR certificate or licence.",
                           "An admin checks every provider before they can publish, so Explorers know they're booking with a real business. Verified providers show a Verified provider tag."]),
        HelpArticle(id: "listing", topic: .providers, question: "How do I add an activity and its times?",
                    summary: "Dashboard → new listing, then add sessions in Calendar.",
                    body: ["From your Dashboard, create a new listing with a title, description, price, photos and location, and send it for review. You'll get a notification when it's approved or if changes are needed.",
                           "Add sessions in the Calendar tab, and repeat them weekly if you like. Open a session to see who booked, check people in with their booking QR code, or move the session. Spots freed up are offered to the waitlist automatically."]),
        HelpArticle(id: "rejected", topic: .providers, question: "Why was my listing not approved?",
                    summary: "The admin's note explains what to fix.",
                    body: ["Open the listing from your Dashboard to see the admin's note and the items to fix. Make the changes and resubmit, and it goes back into the review queue.",
                           "Later changes to the title, price or photos are checked again before going live. Existing bookings keep their original price."]),

        // MARK: Community hosts
        HelpArticle(id: "hosts", topic: .hosts, question: "What can Community Hosts do?",
                    summary: "Create free community events and bring people together.",
                    body: ["Community Hosts organise free group activities like beach clean-ups and meetups. Choose Community Host when you create your account.",
                           "Hosts tap + in the Feed to share an event highlight with 1 to 3 photos. They appear in the Feed with an Event highlight tag."]),
        HelpArticle(id: "createEvent", topic: .hosts, question: "How do I create a community event?",
                    summary: "Events tab → Create community event.",
                    body: ["In the Events tab, tap Create community event. Add a name, date and time, a public meeting point, how many people can come and a description. Community events are always free.",
                           "An admin checks every event before it appears in the community calendar. You'll get a notification when it's verified, or if the admin asks for changes. Then edit it and it goes back for checking."]),
        HelpArticle(id: "manageEvent", topic: .hosts, question: "How do I see who's coming and message them?",
                    summary: "Open the event from My events.",
                    body: ["Open the event from My events to see everyone who joined and how many spots are left. Tap the message icon next to someone to chat with them, or tap Event chat to message everyone at once.",
                           "From the ⋯ menu you can edit, share or cancel the event. If you cancel, everyone who joined is notified. Your host badges unlock as your events grow."]),
        HelpArticle(id: "joinEvent", topic: .hosts, question: "How do I join a community event?",
                    summary: "Discover → Community events.",
                    body: ["On Discover, tap Community events to see the calendar. Pick a day, open an event and tap Join event. It's free.",
                           "Joining adds you to the event chat when the host opens it. To change your mind, tap You're going and choose Leave event."]),

        // MARK: Safety & privacy
        HelpArticle(id: "report", topic: .safety, question: "How do I report something?",
                    summary: "Use ⋯ or touch and hold, then Report.",
                    body: ["Tap ⋯ on a listing, post or review and choose Report. In a chat, touch and hold the message and choose Report. Reports are private and checked by our team.",
                           "Reported content may be hidden while it's being checked."]),
        HelpArticle(id: "block", topic: .safety, question: "How do I block someone?",
                    summary: "From their profile or a chat.",
                    body: ["Open the person's profile and tap Block, or touch and hold one of their messages. They won't be able to message you, and their chats are hidden from your list.",
                           "To unblock, go to Profile → Friends → Blocked users (Settings → Blocked users for providers and hosts). Your chat with them comes back when you unblock."]),
        HelpArticle(id: "privacy", topic: .safety, question: "Who can see my activity?",
                    summary: "You choose: Everyone, Friends only or Only me.",
                    body: ["Every Hobby Log entry and post has its own visibility: Everyone, Friends only or Only me. Set the starting choice in Settings → Privacy & visibility.",
                           "Choose which notifications you get in Settings → Notifications."]),
        HelpArticle(id: "notifications", topic: .account, question: "Where are my notifications?",
                    summary: "Tap the bell at the top of your Profile.",
                    body: ["Tap the bell at the top of your Profile to see friend requests, new badges, booking updates and mentions. Turn each kind on or off in Settings → Notifications."])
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
