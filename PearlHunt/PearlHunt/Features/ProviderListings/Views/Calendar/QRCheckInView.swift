import SwiftUI
import Vision
import VisionKit

/// Scan booking QR: the provider points the camera at an explorer's booking QR code
/// (it contains the booking reference, e.g. "PH-48213") and the explorer is marked attended.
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
                Text("Point the camera at the explorer's booking QR code.")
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
                    Image(systemName: "qrcode.viewfinder")
                        .font(.system(size: 80, weight: .regular))
                        .foregroundStyle(.white)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: PHRadius.xl, style: .continuous).strokeBorder(.white, lineWidth: 4))
            .frame(width: 290, height: 290)
            .accessibilityLabel("QR scanner")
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

/// The live camera QR scanner from VisionKit.
struct QRScannerView: UIViewControllerRepresentable {
    let onScan: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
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

        init(onScan: @escaping (String) -> Void) {
            self.onScan = onScan
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            for item in addedItems {
                if case .barcode(let barcode) = item, let code = barcode.payloadStringValue {
                    onScan(code)
                    return
                }
            }
        }
    }
}
