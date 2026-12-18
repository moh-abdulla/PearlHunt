import SwiftUI
import UIKit

struct ReviewPhotoView: View {

    let data: Data

    var body: some View {

        if let image = UIImage(data: data) {

            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 160, height: 110)
                .clipped()
                .clipShape(
                    RoundedRectangle(cornerRadius: 12)
                )
        }
    }
}
