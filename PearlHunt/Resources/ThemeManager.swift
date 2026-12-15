import SwiftUI
import Combine

@Observable
class ThemeManager {
    @ObservationIgnored @AppStorage("appTheme") var appTheme: String = "System"
    
    var preferredColorScheme: ColorScheme? {
        switch appTheme {
        case "Light": return .light
        case "Dark": return .dark
        default: return nil // Follows system
        }
    }
}
