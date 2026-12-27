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
    static let part = Color(hex: "E07A2E")        // some steps ticked (month view)
    static let warn = Color(hex: "D64545")

    // Morning is yellow, evening is lilac (0.4, his wish) — on Today, the step card, Plan and the Board switch.
    /// The strong mark colour of a part of the day (borders, filled day letters).
    static func strong(_ p: PartOfDay) -> Color { p == .morning ? Color(hex: "E0A800") : Color(hex: "8E6FE0") }
    /// The big card's fill: warm yellow / soft lilac by day, deep versions at night.
    static func fill(_ p: PartOfDay, _ s: ColorScheme) -> Color {
        switch (p, s) {
        case (.morning, .dark): return Color(hex: "5E4C0E")
        case (.morning, _): return Color(hex: "FFDC5C")
        case (.evening, .dark): return Color(hex: "43327A")
        case (.evening, _): return Color(hex: "D9CBFA")
        }
    }
    /// Words on that fill.
    static func onFill(_ p: PartOfDay, _ s: ColorScheme) -> Color {
        switch (p, s) {
        case (.morning, .dark): return Color(hex: "FFE58A")
        case (.morning, _): return Color(hex: "4F3900")
        case (.evening, .dark): return Color(hex: "ECE4FF")
        case (.evening, _): return Color(hex: "35206F")
        }
    }
    /// A light wash of the part's colour, for chips and list cards.
    static func soft(_ p: PartOfDay, _ s: ColorScheme) -> Color { fill(p, s).opacity(s == .dark ? 0.75 : 0.55) }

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

/// An app's real icon (0.4, his wish: "the same as the actual app"), or its symbol in its colour when there is
/// no icon in the app (Apple's apps, Fantastical, Garmin Connect, a step of his own).
struct AppIconView: View {
    /// Is the real icon of this app in Walk Through?
    static func has(_ app: String) -> Bool { !app.isEmpty && UIImage(named: "appicon-\(app)") != nil }
    var app: String
    var symbol: String
    var colour: Color
    var size: CGFloat = 36
    var body: some View {
        // A walked step of a replaced app shows the new app's icon (0.6.4).
        if !app.isEmpty, let img = UIImage(named: "appicon-\(AppCatalog.replaced[app] ?? app)") {
            Image(uiImage: img).resizable().interpolation(.high)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous).strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
                .accessibilityHidden(true)
        } else {
            IconBadge(symbol: symbol, colour: colour, size: size)
        }
    }
}
extension Step {
    /// The step's icon: the app's real icon unless the step has its own symbol.
    func icon(size: CGFloat = 36) -> AppIconView { AppIconView(app: symbol.isEmpty ? app : "", symbol: shownSymbol, colour: shownColour, size: size) }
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
