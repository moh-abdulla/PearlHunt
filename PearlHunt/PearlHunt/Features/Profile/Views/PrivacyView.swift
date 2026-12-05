import SwiftUI

struct PrivacyView: View {
    @State private var hobbyVisibility = "Friends only"
    @State private var postVisibility = "Public"
    
    var body: some View {
        Form {
            Section(header: Text("DEFAULT VISIBILITY")) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("New Hobby Log entries").font(.subheadline)
                    Picker("Visibility", selection: $hobbyVisibility) {
                        Text("Public").tag("Public")
                        Text("Friends only").tag("Friends only")
                        Text("Private").tag("Private")
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 4)
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("New posts").font(.subheadline)
                    Picker("Visibility", selection: $postVisibility) {
                        Text("Public").tag("Public")
                        Text("Friends only").tag("Friends only")
                        Text("Private").tag("Private")
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.vertical, 4)
            }
            
            Section {
                Text("You can still change visibility on each entry or post when you share it.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        // THIS FIXES THE BACKGROUND COLOR
        .scrollContentBackground(.hidden)
        .background(Color(red: 0.97, green: 0.96, blue: 0.94).ignoresSafeArea())
        .navigationTitle("Privacy & visibility")
        .navigationBarTitleDisplayMode(.inline)
    }
}
