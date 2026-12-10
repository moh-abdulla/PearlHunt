import SwiftUI

struct AppearanceView: View {
    @Environment(ThemeManager.self) private var themeManager
    
    var body: some View {
        Form {
            Section(header: Text("THEME")) {
                ThemeRow(title: "Light", isSelected: themeManager.appTheme == "Light") {
                    themeManager.appTheme = "Light"
                }
                ThemeRow(title: "Dark", isSelected: themeManager.appTheme == "Dark") {
                    themeManager.appTheme = "Dark"
                }
                ThemeRow(title: "Use system settings", subtitle: "Default", isSelected: themeManager.appTheme == "System") {
                    themeManager.appTheme = "System"
                }
            }
            
            Section(header: Text("PREVIEW")) {
                HStack(spacing: 20) {
                    PreviewCard(isDark: false, label: "Light")
                    PreviewCard(isDark: true, label: "Dark")
                }
                .padding(.vertical, 8)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color("AppBackground").ignoresSafeArea())
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ThemeRow: View {
    let title: String
    var subtitle: String? = nil
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundColor(isSelected ? .red : .secondary)
                VStack(alignment: .leading) {
                    Text(title).foregroundColor(.primary)
                    if let subtitle = subtitle {
                        Text(subtitle).font(.caption).foregroundColor(.secondary)
                    }
                }
                Spacer()
            }
        }
    }
}

struct PreviewCard: View {
    let isDark: Bool
    let label: String
    
    var body: some View {
        VStack {
            VStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(isDark ? Color(white: 0.2) : Color(white: 0.9))
                    .frame(height: 40)
                
                RoundedRectangle(cornerRadius: 6)
                    .fill(isDark ? Color(white: 0.2) : Color(white: 0.9))
                    .frame(height: 40)
                
                RoundedRectangle(cornerRadius: 3)
                    .fill(isDark ? Color(white: 0.4) : Color(white: 0.8))
                    .frame(height: 10)
                    .padding(.horizontal, 20)
                
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.red)
                    .frame(height: 20)
            }
            .padding(16)
            .background(isDark ? Color.black : Color.white)
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.gray.opacity(0.2), lineWidth: 1)
            )
            
            Text(label)
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }
}
