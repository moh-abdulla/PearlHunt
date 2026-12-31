import SwiftUI
import CoreImage.CIFilterBuiltins

// the booking reference (ex: PH-48213) as a QR code, so the provider can check the explorer in
struct BookingQRCode: View {
    let reference: String
    var size: CGFloat = 160

    var body: some View {
        if let image = makeImage() {
            Image(uiImage: image)
                .interpolation(.none)      // keeps the squares sharp when it's made bigger
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
                .padding(PHSpacing.s)
                // always black on white, so it also scans in dark mode
                .background(Color.white, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                .accessibilityLabel("Check-in QR code for booking \(reference)")
        } else {
            Text(reference)
                .font(.phTitle2)
                .foregroundStyle(Color.phInk)
        }
    }

    private func makeImage() -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(reference.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,
              let image = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: image)
    }
}

#Preview {
    BookingQRCode(reference: "PH-48213")
        .padding()
}
