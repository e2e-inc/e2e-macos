import SwiftUI

#if os(macOS)
import AppKit
typealias PlatformImage = NSImage
#else
import UIKit
typealias PlatformImage = UIImage
#endif

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    init(light: Color, dark: Color) {
        #if os(macOS)
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(dark) : NSColor(light)
        })
        #else
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
        #endif
    }
}

extension Image {
    init(platformImage: PlatformImage) {
        #if os(macOS)
        self.init(nsImage: platformImage)
        #else
        self.init(uiImage: platformImage)
        #endif
    }
}

/// The app's look: a black canvas, graphite surfaces, white emphasis and a single amber accent.
/// Color comes from people's photos and stories; the chrome stays neutral so Liquid Glass reads cleanly.
enum Theme {
    static let accent = Color(hex: 0xFFA930)
    static let brand = accent
    static let brandDeep = Color(hex: 0xFFC266)
    static let success = Color(hex: 0x30D158)
    static let online = success

    static let canvas = Color.black
    static let surface = Color(hex: 0x1C1C1E)
    static let surfaceRaised = Color(hex: 0x2C2C2E)
    static let hairline = Color.white.opacity(0.1)

    static let outgoingBubble = Color(hex: 0xF2F2F2)
    static let incomingBubble = Color(hex: 0x1F1F21)
    static let outgoingMeta = Color.black.opacity(0.45)
    static let bubbleMeta = Color.white.opacity(0.45)
    static let readTick = accent
    static let quoteBackground = Color.white.opacity(0.07)
    static let link = accent

    static let danger = Color(hex: 0xFF453A)
    static let missed = Color(hex: 0xFF6961)

    static let senderNameColors: [Color] = [
        Color(hex: 0xFF9F8A), Color(hex: 0x8FD3FF), Color(hex: 0xFFD166), Color(hex: 0x7EE0B5),
        Color(hex: 0xE2B4FF), Color(hex: 0xFFB37A), Color(hex: 0xB5E48C), Color(hex: 0xFF8FAB),
    ]

    /// Muted, solid avatar tones — no gradients.
    static let avatarTones: [Color] = [
        Color(hex: 0x3A3A3C), Color(hex: 0x4A4F57), Color(hex: 0x5B4E44), Color(hex: 0x48524A),
        Color(hex: 0x57474F), Color(hex: 0x44505A), Color(hex: 0x5A5340), Color(hex: 0x4E4A5C),
    ]

    static let statusBackgrounds: [Color] = [
        Color(hex: 0x1C1C1E), Color(hex: 0x3B2A14), Color(hex: 0x16332A), Color(hex: 0x3A1C22),
        Color(hex: 0x2B2B2E), Color(hex: 0x1E2A36),
    ]

    static func avatarTone(_ index: Int) -> Color {
        avatarTones[abs(index) % avatarTones.count]
    }

    static func statusBackground(_ index: Int) -> Color {
        statusBackgrounds[abs(index) % statusBackgrounds.count]
    }

    static func senderColor(for id: String) -> Color {
        let hash = id.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0x7FFFFFFF }
        return senderNameColors[hash % senderNameColors.count]
    }
}

enum LayoutMode {
    case compact
    case regular
}

private struct LayoutModeKey: EnvironmentKey {
    static let defaultValue: LayoutMode = .regular
}

extension EnvironmentValues {
    var layoutMode: LayoutMode {
        get { self[LayoutModeKey.self] }
        set { self[LayoutModeKey.self] = newValue }
    }
}

enum Platform {
    #if os(macOS)
    static let isMac = true
    #else
    static let isMac = false
    #endif

    static func copyToPasteboard(_ string: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(string, forType: .string)
        #else
        UIPasteboard.general.string = string
        #endif
    }

    static func image(from data: Data) -> PlatformImage? {
        PlatformImage(data: data)
    }

    static func haptic() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }
}

extension View {
    @ViewBuilder
    func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition { transform(self) } else { self }
    }

    @ViewBuilder
    func inlineNavigationTitle() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }

    @ViewBuilder
    func largeNavigationTitle() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.large)
        #else
        self
        #endif
    }

    @ViewBuilder
    func hideTabBar() -> some View {
        #if os(iOS)
        self.toolbar(.hidden, for: .tabBar)
        #else
        self
        #endif
    }
}

