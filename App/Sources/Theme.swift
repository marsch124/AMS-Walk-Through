import SwiftUI
import WalkCore

// The look: full of colour, tight, a large icon on everything. Every app keeps ONE colour (from `AppCatalog`),
// every part of this app has its own colour for its headings, buttons and marks. No teal. No grey main buttons.

extension Color {
    /// "E8604C" → colour.
    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

enum Theme {
    // The parts of the app.
    static let today = Color(hex: "6A4FC4")       // violet
    static let board = Color(hex: "D9821F")       // amber
    static let plan = Color(hex: "4F5BD5")        // indigo
    static let history = Color(hex: "B8336A")     // raspberry
    static let settings = Color(hex: "2F6FB7")    // blue
    /// The tick: a step that is done. Nothing else uses a tick in a green circle.
    static let done = Color(hex: "2E9E5B")
    /// Skipped: a grey mark, in the month view and in a finished list.
    static let skipped = Color(hex: "8A8794")
    static let part = Color(hex: "E0A21A")        // some steps ticked (month view)
    static let warn = Color(hex: "D64545")

    // Tight spacing everywhere.
    static let edge: CGFloat = 8
    static let gap: CGFloat = 6
    static let corner: CGFloat = 16

    static func page(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(hex: "14121B") : Color(hex: "F4F1EA") }
    static func card(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(hex: "211E2B") : .white }
    /// A card washed in a colour: a light tint by day, a deeper one at night.
    static func wash(_ c: Color, _ scheme: ColorScheme) -> Color { c.opacity(scheme == .dark ? 0.28 : 0.14) }
    /// Words in a colour on the page: brighter at night so they stay readable.
    static func ink(_ c: Color, _ scheme: ColorScheme) -> Color { scheme == .dark ? c.mix(with: .white, by: 0.45) : c }
}

/// "iPad" on an iPad, "iPhone" on an iPhone — for every sentence that names the thing in the hand.
enum Device {
    @MainActor static var name: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone" }
}

/// A large symbol in a full-colour rounded square — the start of every row and field.
struct IconBadge: View {
    var symbol: String
    var colour: Color
    var size: CGFloat = 36
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(colour, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// The main button: always full colour, full width.
struct MainButtonStyle: ButtonStyle {
    var colour: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(colour.opacity(configuration.isPressed ? 0.75 : 1), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }
}

/// A small heading in the part's colour.
struct PartHeading: View {
    var text: String
    var colour: Color
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Text(text).font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(colour, scheme))
            .frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
    }
}

extension Step {
    var shownColour: Color { Color(hex: shownHex) }
}
extension TileEntry { var colour: Color { Color(hex: hex) } }
extension AppEntry { var colour: Color { Color(hex: hex) } }
