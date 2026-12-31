import SwiftUI
import Vision
import VisionKit

/// Scan a code: the provider points the camera at the booking reference on the explorer's
/// booking (e.g. "PH-48213", read as text) or at a QR code holding it, and the explorer is
/// marked attended.
/// The simulator has no camera, so there a "Simulate scan" button checks in the next explorer.
struct QRCheckInView: View {
    let slotId: String

    @Environment(ProviderStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var result: CheckInResult?
    @State private var isChecking = false

    enum CheckInResult: Equatable {
        case success(SlotBooking)
        case notFound(String)
    }

    private var canUseCamera: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    var body: some View {
        VStack(spacing: PHSpacing.m) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x1E1A18))
                        .frame(width: 44, height: 44)
                        .background(.white, in: Circle())
                }
                .accessibilityLabel("Back")
                Spacer()
            }

            scannerFrame
                .padding(.top, PHSpacing.xl)

            if let result {
                resultCard(result)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                PHButton("Done") { dismiss() }
            } else {
                Text("Point the camera at the explorer's booking code.")
                    .font(.phSubhead)
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                if !canUseCamera {
                    PHButton("Simulate scan", kind: .secondary, isLoading: isChecking) {
                        Task { await simulateScan() }
                    }
                }
            }
            Spacer()
        }
        .padding(.horizontal, PHSpacing.l)
        .background(Color(hex: 0x1E1A18).ignoresSafeArea())
        .animation(.snappy, value: result)
        .sensoryFeedback(.success, trigger: result) { _, new in
            if case .success = new { return true }
            return false
        }
    }

    private var scannerFrame: some View {
        RoundedRectangle(cornerRadius: PHRadius.xl, style: .continuous)
            .fill(Color(hex: 0x2A2623))
            .overlay {
                if canUseCamera && result == nil {
                    QRScannerView { code in
                        Task { await checkIn(code) }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: PHRadius.xl, style: .continuous))
                } else {
                    Image(systemName: "text.viewfinder")
                        .font(.system(size: 80, weight: .regular))
                        .foregroundStyle(.white)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: PHRadius.xl, style: .continuous).strokeBorder(.white, lineWidth: 4))
            .frame(width: 290, height: 290)
            .accessibilityLabel("Booking code scanner")
    }

    @ViewBuilder
    private func resultCard(_ result: CheckInResult) -> some View {
        switch result {
        case .success(let booking):
            HStack(spacing: PHSpacing.s) {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.phSuccess)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(booking.displayName) • \(booking.spotsText)")
                        .font(.phHeadline)
                        .foregroundStyle(Color(hex: 0x1E1A18))
                    Text("\(booking.reference) • checked in, marked attended")
                        .font(.phFootnote)
                        .foregroundStyle(Color(hex: 0x1E7A4C))
                }
                Spacer()
            }
            .padding(PHSpacing.m)
            .background(Color(hex: 0xE3F3EA), in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
            .accessibilityElement(children: .combine)
        case .notFound(let code):
            HStack(spacing: PHSpacing.s) {
                Image(systemName: "xmark.circle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color(hex: 0xC8102E))
                Text("No booking “\(code)” for this session.")
                    .font(.phHeadline)
                    .foregroundStyle(Color(hex: 0x1E1A18))
                Spacer()
            }
            .padding(PHSpacing.m)
            .background(Color(hex: 0xFBE8EB), in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
        }
    }

    private func checkIn(_ code: String) async {
        guard !isChecking, result == nil else { return }
        isChecking = true
        defer { isChecking = false }
        if let booking = try? await store.checkIn(reference: code, slotId: slotId) {
            result = .success(booking)
        } else {
            result = .notFound(code)
        }
    }

    /// Simulator only: checks in the first explorer who isn't marked attended yet.
    private func simulateScan() async {
        let next = store.bookings(forSlot: slotId).first { !$0.isAttended } ?? store.bookings(forSlot: slotId).first
        await checkIn(next?.reference ?? "PH-00000")
    }
}

/// The live camera scanner from VisionKit. It reads the booking reference printed on the
/// explorer's booking screen ("PH-48213") and also accepts a QR code that holds it.
struct QRScannerView: UIViewControllerRepresentable {
    let onScan: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr]), .text()],
            qualityLevel: .balanced,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onScan: onScan) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onScan: (String) -> Void
        private var hasScanned = false

        init(onScan: @escaping (String) -> Void) {
            self.onScan = onScan
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            handle(addedItems)
        }

        // Text is often read in pieces first ("PH-4…"), then refined, so updates are checked too.
        func dataScanner(_ dataScanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            handle(updatedItems)
        }

        private func handle(_ items: [RecognizedItem]) {
            guard !hasScanned else { return }
            for item in items {
                let code: String?
                switch item {
                case .barcode(let barcode): code = barcode.payloadStringValue.flatMap(Self.reference)
                case .text(let text): code = Self.reference(in: text.transcript)
                @unknown default: code = nil
                }
                if let code {
                    hasScanned = true
                    onScan(code)
                    return
                }
            }
        }

        /// Finds a booking reference like "PH-48213" in scanned text. The camera can read the
        /// dash as a space or another dash, so those are accepted and written back as "PH-48213".
        static func reference(in text: String) -> String? {
            guard let match = text.uppercased().firstMatch(of: /PH\s*[-–—\s]?\s*(\d{5})/) else { return nil }
            return "PH-\(match.1)"
        }
    }
}
