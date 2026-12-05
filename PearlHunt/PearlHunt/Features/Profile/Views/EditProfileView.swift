import SwiftUI
import PhotosUI

struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    
    // Save the name and image permanently
    @AppStorage("savedProfileImage") private var savedProfileImage: Data?
    @AppStorage("savedName") private var savedName: String = "Sara Ahmed"
    
    // Local state for the form
    @State private var fullName = ""
    @State private var bio = "Potter in the making. Love Bahrain's sea and crafts."
    
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var profileImage: UIImage? = nil
    
    @State private var selectedHobbies: Set<String> = ["Pottery", "Kayaking"]
    
    var body: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    if let profileImage = profileImage {
                        Image(uiImage: profileImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 70, height: 70)
                            .clipShape(Circle())
                    } else {
                        Text(getInitials(from: fullName.isEmpty ? "Sara Ahmed" : fullName))
                            .font(.title).bold()
                            .foregroundColor(.red)
                            .frame(width: 70, height: 70)
                            .background(Color.red.opacity(0.1))
                            .clipShape(Circle())
                    }
                    
                    VStack(alignment: .leading) {
                        Text(fullName.isEmpty ? "Sara Ahmed" : fullName).font(.headline)
                        
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Text("Change photo")
                                .foregroundColor(.red)
                                .font(.subheadline)
                        }
                    }
                }
                .padding(.vertical, 8)
            }
            
            Section(header: Text("Full name")) {
                TextField("Full name", text: $fullName)
            }
            
            Section(header: Text("Bio")) {
                TextEditor(text: $bio)
                    .frame(height: 80)
                HStack {
                    Spacer()
                    Text("\(bio.count) / 150")
                        .font(.caption).foregroundColor(.secondary)
                }
            }
            
            Section(header: Text("Hobby Categories")) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(["Pottery", "Kayaking", "Cooking", "Crafts"], id: \.self) { hobby in
                            HobbyTag(
                                title: hobby,
                                isSelected: selectedHobbies.contains(hobby)
                            )
                            .onTapGesture {
                                if selectedHobbies.contains(hobby) {
                                    selectedHobbies.remove(hobby)
                                } else {
                                    selectedHobbies.insert(hobby)
                                }
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            
            // MARK: - Save Button
            Section {
                Button(action: {
                    // 1. Save the name permanently
                    if !fullName.isEmpty {
                        savedName = fullName
                    }
                    
                    // 2. Save the image permanently
                    if let newImage = profileImage {
                        savedProfileImage = newImage.jpegData(compressionQuality: 0.8)
                    }
                    
                    // 3. Dismiss the view
                    dismiss()
                }) {
                    Text("Save changes")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.red)
                        .cornerRadius(12)
                }
            }
            .listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden)
        .background(Color(red: 0.97, green: 0.96, blue: 0.94).ignoresSafeArea())
        .navigationTitle("Edit profile")
        .navigationBarTitleDisplayMode(.inline)
        
        // When the screen opens, load the currently saved name and image
        .onAppear {
            fullName = savedName
            
            if let data = savedProfileImage, let uiImage = UIImage(data: data) {
                profileImage = uiImage
            }
        }
        
        // Handle photo selection
        .onChange(of: selectedPhotoItem) { newItem in
            Task {
                if let data = try? await newItem?.loadTransferable(type: Data.self),
                   let uiImage = UIImage(data: data) {
                    profileImage = uiImage
                }
            }
        }
    }
    
    // Helper to get initials
    private func getInitials(from name: String) -> String {
        let parts = name.split(separator: " ")
        let initials = parts.prefix(2).map { String($0.prefix(1)) }
        return initials.joined().uppercased()
    }
}

// Hobby Tag Component
struct HobbyTag: View {
    let title: String
    let isSelected: Bool
    var body: some View {
        Text(title)
            .font(.subheadline)
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(isSelected ? Color.primary : Color(UIColor.secondarySystemGroupedBackground))
            .foregroundColor(isSelected ? Color(UIColor.systemBackground) : .primary)
            .cornerRadius(20)
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.secondary.opacity(0.3), lineWidth: 1))
    }
}
