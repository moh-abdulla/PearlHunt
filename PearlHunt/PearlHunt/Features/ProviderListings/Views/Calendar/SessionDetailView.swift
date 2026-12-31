import SwiftUI

/// One session (e.g. "Sat 14 Nov • 10:00"): who's booked, ticking people off as attended,
/// accepting or declining booking requests, and moving the session to another time.
struct SessionDetailView: View {
    let slotId: String

    @Environment(ProviderStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var showMoveDialog = false
    @State private var showScanner = false
    @State private var newStart = Date.now
    @State private var isMoving = false
    @State private var showMovedSummary = false
    @State private var toast: String?
    @State private var errorMessage: String?

    /// Check-in opens this long before a session starts.
    static let checkInWindow: TimeInterval = 30 * 60
    /// Booked explorers need at least this much warning when a session moves.
    static let moveNotice: TimeInterval = 2 * 60 * 60

    var body: some View {
        Group {
            if let slot = store.slot(id: slotId) {
                if showMovedSummary {
                    SessionMovedSummary(slot: slot, bookings: store.bookings(forSlot: slotId)) { dismiss() }
                } else {
                    content(slot)
                }
            } else {
                EmptyStateView(systemImage: "calendar", title: "Session not found", message: "It may have been removed.")
            }
        }
        .phScreenBackground()
        .navigationTitle(store.slot(id: slotId).map { ProviderDateFormat.session($0.startDate) } ?? "Session")
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            if !showMovedSummary {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: ProviderRoute.messages) {
                        Image(systemName: "bubble.left")
                    }
                    .accessibilityLabel("Message attendees")
                }
            }
        }
        .task { await store.loadSessionDetails(slotId: slotId) }
    }

    private func content(_ slot: ListingSlot) -> some View {
        let bookings = store.bookings(forSlot: slotId)
        let requests = store.requests(forSlot: slotId)

        return VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    VStack(alignment: .leading, spacing: PHSpacing.xs) {
                        Text("\(slot.activityTitle) • \(slot.bookedCount) of \(slot.capacity) spots booked")
                        Text(summaryLine(slot: slot, requests: requests.count))
                    }
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)

                    if bookings.isEmpty {
                        Text("No one has booked this session yet.")
                            .font(.phSubhead)
                            .foregroundStyle(Color.phInk2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .phCard()
                    } else {
                        let canMark = slot.startDate.addingTimeInterval(-Self.checkInWindow) <= .now
                        VStack(spacing: 0) {
                            ForEach(Array(bookings.enumerated()), id: \.element.id) { index, booking in
                                AttendeeRow(booking: booking, colorIndex: index, canMark: canMark) { attended in
                                    Task { await setAttended(booking, attended) }
                                }
                            }
                        }
                        .phCard(padding: PHSpacing.xxs)
                        if !canMark {
                            Label("You can mark people as attended from 30 minutes before the start.", systemImage: "clock")
                                .font(.phFootnote)
                                .foregroundStyle(Color.phInk2)
                        }
                    }

                    if !requests.isEmpty {
                        Text("Booking requests")
                            .font(.phHeadline)
                            .foregroundStyle(Color.phInk)
                            .padding(.top, PHSpacing.xs)

                        ForEach(requests) { request in
                            RequestRow(request: request) {
                                Task { await decline(request) }
                            } onAccept: {
                                Task { await accept(request) }
                            }
                        }
                    }

                    if let errorMessage {
                        MessageBanner(text: errorMessage)
                    }
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.bottom, PHSpacing.xl)
            }
            .overlay(alignment: .bottom) {
                if let toast {
                    ToastView(text: toast)
                        .padding(.horizontal, PHSpacing.l)
                        .padding(.bottom, PHSpacing.s)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }

            BottomActionBar {
                PHButton("Scan a code", kind: .dark) { showScanner = true }
                    .fullScreenCover(isPresented: $showScanner) {
                        QRCheckInView(slotId: slotId)
                    }
                PHButton("Change time slot", kind: .secondary) {
                    newStart = moveOptions(for: slot).first ?? slot.startDate.addingTimeInterval(24 * 3600)
                    showMoveDialog = true
                }
            }
        }
        .phDialog(isPresented: $showMoveDialog) {
            moveDialog(slot, bookedPeople: bookings.count)
        }
    }

    private func summaryLine(slot: ListingSlot, requests: Int) -> String {
        var parts = ["\(slot.bookedCount) booked", requests == 1 ? "1 request" : "\(requests) requests"]
        if slot.waitlistCount > 0 { parts.append("\(slot.waitlistCount) on waitlist") }
        return parts.joined(separator: " • ")
    }

    // MARK: Change time slot

    private func moveDialog(_ slot: ListingSlot, bookedPeople: Int) -> some View {
        PHDialogCard(systemImage: "exclamationmark.triangle", iconTint: .phWarning, iconBackground: .phWarningTint,
                     title: "Move this session to \(moveTargetText(from: slot))?",
                     message: "\(bookedPeople) booked explorers will get an in-app alert. They can accept the new time, pick another slot, or cancel for a full refund. Waitlisted people keep their place.",
                     alignment: .leading) {
            VStack(alignment: .leading, spacing: 6) {
                Text("New time")
                    .font(.phCaption)
                    .foregroundStyle(Color.phInk2)
                DatePicker("New time", selection: $newStart,
                           in: Date.now.addingTimeInterval(Self.moveNotice)...Date.now.addingTimeInterval(60 * 24 * 3600))
                    .labelsHidden()
                    .environment(\.locale, Locale(identifier: "en_GB"))
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))
                if let problem = moveProblem(slot) {
                    Label(problem, systemImage: "exclamationmark.triangle")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phBrand)
                }
            }
            .padding(.top, PHSpacing.xxs)
        } buttons: {
            HStack(spacing: PHSpacing.s) {
                PHButton("Cancel", kind: .secondary) { dismissDialog($showMoveDialog) }
                PHButton("Notify & move", isLoading: isMoving) {
                    Task { await move(slot) }
                }
                .disabled(moveProblem(slot) != nil)
            }
        }
    }

    /// "16:00" for the same day, or "Sun 6 Dec • 07:00" when the new time is on another day.
    private func moveTargetText(from slot: ListingSlot) -> String {
        Calendar.current.isDate(newStart, inSameDayAs: slot.startDate)
            ? ProviderDateFormat.time(newStart)
            : ProviderDateFormat.session(newStart)
    }

    /// The first half-hour from 2 hours from now (07:00–21:00, up to two weeks ahead) that doesn't
    /// clash with this listing's other sessions, offered as the starting choice.
    private func moveOptions(for slot: ListingSlot) -> [Date] {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: max(slot.startDate, .now))
        return (0..<14).flatMap { dayOffset in
            stride(from: 7 * 60, through: 21 * 60, by: 30).compactMap { minutes in
                calendar.date(byAdding: .minute, value: dayOffset * 24 * 60 + minutes, to: day)
            }
        }
        .filter { clash(for: slot, at: $0) == nil && $0 != slot.startDate && $0 >= .now.addingTimeInterval(Self.moveNotice) }
    }

    /// Another session of the same listing that the moved one would overlap.
    private func clash(for slot: ListingSlot, at start: Date) -> ListingSlot? {
        let end = start.addingTimeInterval(slot.endDate.timeIntervalSince(slot.startDate))
        return store.slots.first {
            $0.activityId == slot.activityId && $0.id != slot.id && $0.startDate < end && start < $0.endDate
        }
    }

    /// Why the chosen time can't be used, shown under the picker.
    private func moveProblem(_ slot: ListingSlot) -> String? {
        if newStart == slot.startDate { return "That's the current time. Pick a different one." }
        if newStart < .now.addingTimeInterval(Self.moveNotice) {
            return "Pick a time at least 2 hours from now so explorers can see the change."
        }
        if let other = clash(for: slot, at: newStart) {
            return "Clashes with the \(ProviderDateFormat.session(other.startDate)) session."
        }
        return nil
    }

    // MARK: Actions

    private func setAttended(_ booking: SlotBooking, _ attended: Bool) async {
        do {
            try await store.setAttended(booking, attended)
        } catch {
            errorMessage = "Couldn't update attendance. \(error.localizedDescription)"
        }
    }

    private func accept(_ request: SlotBookingRequest) async {
        do {
            try await store.accept(request)
            let left = store.slot(id: slotId)?.spotsLeft ?? 0
            showToast("\(request.userName) accepted — they've been notified. \(left == 1 ? "1 spot" : "\(left) spots") left.")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func decline(_ request: SlotBookingRequest) async {
        do {
            try await store.decline(request)
            let firstName = request.userName.split(separator: " ").first.map(String.init) ?? request.userName
            showToast("Request declined. \(firstName) was offered other dates.")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func move(_ slot: ListingSlot) async {
        isMoving = true
        defer { isMoving = false }
        do {
            try await store.move(slot, to: newStart)
            dismissDialog($showMoveDialog)
            withAnimation(.snappy) { showMovedSummary = true }
        } catch {
            dismissDialog($showMoveDialog)
            errorMessage = "Couldn't move the session. \(error.localizedDescription)"
        }
    }

    private func showToast(_ text: String) {
        withAnimation(.snappy) { toast = text }
        Task {
            try? await Task.sleep(for: .seconds(3))
            withAnimation(.snappy) { if toast == text { toast = nil } }
        }
    }
}

// MARK: - Rows

/// An attendee with their spots and booking reference, and a checkbox for attendance.
struct AttendeeRow: View {
    let booking: SlotBooking
    let colorIndex: Int
    /// Attendance can only be ticked once the session is about to start.
    var canMark = true
    let onToggle: (Bool) -> Void

    var body: some View {
        HStack(spacing: PHSpacing.s) {
            InitialsAvatar(initials: booking.initials, colorIndex: colorIndex)
            VStack(alignment: .leading, spacing: 2) {
                Text(booking.displayName)
                    .font(.phBody)
                    .foregroundStyle(Color.phInk)
                Text("\(booking.spotsText) • \(booking.reference)")
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)
            }
            Spacer()
            Button {
                onToggle(!booking.isAttended)
            } label: {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(booking.isAttended ? Color.phBrand : Color.phSurface)
                    .frame(width: 26, height: 26)
                    .overlay {
                        if booking.isAttended {
                            Image(systemName: "checkmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                        } else {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(Color.phInk3, lineWidth: 1.5)
                        }
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canMark)
            .opacity(canMark ? 1 : 0.4)
            .accessibilityLabel(booking.isAttended ? "Attended" : "Mark as attended")
            .accessibilityAddTraits(booking.isAttended ? .isSelected : [])
        }
        .padding(.horizontal, PHSpacing.s)
        .padding(.vertical, PHSpacing.xs)
        .animation(.snappy(duration: 0.15), value: booking.isAttended)
    }
}

/// A booking request with Decline and Accept.
struct RequestRow: View {
    let request: SlotBookingRequest
    let onDecline: () -> Void
    let onAccept: () -> Void

    var body: some View {
        HStack(spacing: PHSpacing.s) {
            InitialsAvatar(initials: request.initials, colorIndex: 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(request.userName)
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(request.spotsText)
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)
                    .lineLimit(1)
            }
            Spacer(minLength: PHSpacing.xs)
            smallButton("Decline", filled: false, action: onDecline)
            smallButton("Accept", filled: true, action: onAccept)
        }
        .phCard(padding: PHSpacing.s)
    }

    private func smallButton(_ title: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.phCallout)
                .foregroundStyle(filled ? Color.white : Color.phInk)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(filled ? Color.phBrand : Color.phSurface,
                            in: RoundedRectangle(cornerRadius: PHRadius.s, style: .continuous))
                .overlay {
                    if !filled {
                        RoundedRectangle(cornerRadius: PHRadius.s, style: .continuous)
                            .strokeBorder(Color.phInk, lineWidth: 1.5)
                    }
                }
        }
        .buttonStyle(.plain)
    }
}

/// A round avatar with initials, in one of four soft colors.
struct InitialsAvatar: View {
    let initials: String
    let colorIndex: Int

    private var colors: (Color, Color) {
        switch colorIndex % 5 {
        case 0: (.phBrand, .phBrandTint)
        case 1: (.phTeal, .phTealTint)
        case 2: (.phWarning, .phWarningTint)
        case 3: (.phSuccess, .phSuccessTint)
        default: (.phInk2, .phSand)
        }
    }

    var body: some View {
        Text(initials)
            .font(.system(.caption, design: .rounded, weight: .bold))
            .foregroundStyle(colors.0)
            .frame(width: 40, height: 40)
            .background(colors.1, in: Circle())
            .accessibilityHidden(true)
    }
}

/// The dark message that slides up after an action, e.g. "Request declined."
struct ToastView: View {
    let text: String

    var body: some View {
        HStack(spacing: PHSpacing.s) {
            Image(systemName: "checkmark.circle")
            Text(text)
                .font(.phSubhead)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(.white)
        .padding(PHSpacing.m)
        .background(Color(hex: 0x1E1A18), in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Session moved

/// Shown after "Notify & move": how many explorers confirmed, are still deciding, or cancelled.
struct SessionMovedSummary: View {
    let slot: ListingSlot
    let bookings: [SlotBooking]
    let onDone: () -> Void

    private func count(_ response: MoveResponse) -> Int {
        bookings.filter { ($0.moveResponse ?? .waiting) == response }.count
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    VStack(alignment: .leading, spacing: PHSpacing.xxs) {
                        Label("Session moved to \(ProviderDateFormat.time(slot.startDate))", systemImage: "checkmark.circle")
                            .font(.phHeadline)
                            .foregroundStyle(Color.phSuccess)
                        Text("\(bookings.count) explorers notified. We'll show you who confirms.")
                            .font(.phSubhead)
                            .foregroundStyle(Color.phInk2)
                    }
                    .padding(PHSpacing.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.phSuccessTint, in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))

                    VStack(spacing: 0) {
                        responseRow("Confirmed new time", icon: "checkmark.circle", tint: .phSuccess,
                                    background: .phSuccessTint, value: count(.confirmed))
                        responseRow("Waiting for reply", icon: "clock", tint: .phWarning,
                                    background: .phWarningTint, value: count(.waiting))
                        responseRow("Cancelled • refunded", icon: "xmark", tint: .phBrand,
                                    background: .phBrandTint, value: count(.cancelled))
                    }
                    .phCard(padding: PHSpacing.xxs)

                    Label("Freed spots are offered to the waitlist automatically.", systemImage: "person.2")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                        .padding(PHSpacing.s)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.phSand, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
                                .strokeBorder(Color.phLine, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        )
                }
                .padding(.horizontal, PHSpacing.l)
            }
            BottomActionBar {
                PHButton("Back to calendar", action: onDone)
            }
        }
    }

    private func responseRow(_ title: String, icon: String, tint: Color, background: Color, value: Int) -> some View {
        HStack(spacing: PHSpacing.s) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(background, in: Circle())
            Text(title)
                .font(.phBody)
                .foregroundStyle(Color.phInk)
            Spacer()
            Text("\(value)")
                .font(.phSubhead)
                .foregroundStyle(Color.phInk2)
        }
        .padding(PHSpacing.s)
        .accessibilityElement(children: .combine)
    }
}
