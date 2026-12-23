import SwiftUI
extension Color {
    /// The page is drawn in light mode.
    public init(light: UInt32, dark: UInt32) { self.init(light) }
}
public enum Theme {
    public static let line = Color(0xE9EBE6), line2 = Color(0xD4D8D1), ink = Color(0x111411), ink2 = Color(0x4F554F), ink3 = Color(0x868C85)
    public static let card = Color(0xFFFFFF), fill = Color(0xF1F2EF), accent = Color(0x5A3E8A)
}
