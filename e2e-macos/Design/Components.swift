import SwiftUI

// MARK: - Avatars

struct AvatarView: View {
    var initials: String?
    var symbol: String?
    var paletteIndex: Int
    var imageData: Data?
    var size: CGFloat
    var isOnline = false

    var body: some View {
        ZStack {
            if let imageData, let image = Platform.image(from: imageData) {
                Image(platformImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Theme.avatarTone(paletteIndex)
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: size * 0.4, weight: .medium))
                        .foregroundStyle(.white.opacity(0.92))
                } else if let initials {
                    Text(initials)
                        .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.92))
                        .minimumScaleFactor(0.5)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(alignment: .bottomTrailing) {
            if isOnline {
                Circle()
                    .fill(Theme.online)
                    .frame(width: size * 0.24, height: size * 0.24)
                    .overlay(Circle().stroke(Theme.canvas, lineWidth: max(2, size * 0.045)))
                    .offset(x: -size * 0.02, y: -size * 0.02)
            }
        }
        .accessibilityHidden(true)
    }
}

struct ContactAvatar: View {
    @Environment(ChatStore.self) private var store
    let contactID: String
    var size: CGFloat = 40
    var showsPresence = false

    var body: some View {
        if contactID == Me.id {
            MyAvatar(size: size)
        } else {
            let contact = store.contact(contactID)
            AvatarView(
                initials: contact?.initials,
                symbol: contact?.isBusiness == true ? "bubble.left.and.text.bubble.right.fill" : nil,
                paletteIndex: contact?.paletteIndex ?? 0,
                size: size,
                isOnline: showsPresence && (contact?.isOnline ?? false)
            )
        }
    }
}

struct ChatAvatar: View {
    @Environment(ChatStore.self) private var store
    let chat: Chat
    var size: CGFloat = 52
    var showsPresence = false

    var body: some View {
        switch chat.kind {
        case .group:
            AvatarView(symbol: chat.groupSymbol, paletteIndex: chat.groupPaletteIndex, size: size)
        case .direct:
            ContactAvatar(contactID: chat.participantIDs.first ?? "", size: size, showsPresence: showsPresence && !chat.isBlocked)
        }
    }
}

struct MyAvatar: View {
    @Environment(AppSettings.self) private var settings
    var size: CGFloat = 40

    var body: some View {
        AvatarView(
            initials: String(settings.profileName.prefix(1)).uppercased(),
            paletteIndex: settings.paletteIndex,
            imageData: settings.avatarData,
            size: size
        )
    }
}

struct StoryRing: View {
    var segments: Int
    var viewed: Int
    var lineWidth: CGFloat = 2.5

    var body: some View {
        let gap: CGFloat = segments > 1 ? 0.025 : 0
        ZStack {
            ForEach(0..<max(segments, 1), id: \.self) { index in
                let start = CGFloat(index) / CGFloat(max(segments, 1))
                let end = CGFloat(index + 1) / CGFloat(max(segments, 1))
                Circle()
                    .trim(from: start + gap, to: end - gap)
                    .stroke(index < viewed ? Color.white.opacity(0.25) : Theme.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            }
        }
        .rotationEffect(.degrees(-90))
    }
}

// MARK: - Floating controls (navigation layer, Liquid Glass)

/// A circular glass button for floating controls. Uses the system glass button style.
struct GlassIconButton: View {
    let symbol: String
    let label: String
    var prominent = false
    var tint: Color? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 22, height: 22)
        }
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .if(prominent) { $0.buttonStyle(.glassProminent).tint(tint ?? Theme.accent) }
        .if(!prominent) { $0.buttonStyle(.glass) }
        .accessibilityLabel(label)
        .help(label)
    }
}

/// A glass search field for bars that float over content (e.g. find-in-chat).
struct GlassSearchField: View {
    @Binding var text: String
    var prompt: String = "Search"

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .accessibilityLabel(prompt)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassEffect(.regular.interactive(), in: .capsule)
    }
}

struct GlassMenuLabel: View {
    let symbol: String
    var size: CGFloat = 44

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.primary)
            .frame(width: size, height: size)
            .contentShape(.circle)
            .glassEffect(.regular.interactive(), in: .circle)
    }
}

extension View {
    func glassMenuStyle() -> some View {
        self
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(.plain)
            .fixedSize()
    }
}

// MARK: - Content-layer controls (no glass)

/// Filter chips that live in scrolling content, so they use solid fills rather than glass.
struct FilterBar<Item: Hashable>: View {
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String
    var count: (Item) -> Int = { _ in 0 }
    @Namespace private var highlight

    var body: some View {
        HStack(spacing: 6) {
            ForEach(items, id: \.self) { item in
                let isSelected = item == selection
                Button {
                    withAnimation(.snappy(duration: 0.25)) { selection = item }
                } label: {
                    HStack(spacing: 5) {
                        Text(title(item))
                        if count(item) > 0 {
                            Text("\(count(item))")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(isSelected ? Color.black.opacity(0.6) : Theme.accent)
                        }
                    }
                    .font(.subheadline.weight(isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? Color.black : Color.primary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background {
                        if isSelected {
                            Capsule().fill(Color.white)
                                .matchedGeometryEffect(id: "selection", in: highlight)
                        } else {
                            Capsule().fill(Theme.surface)
                        }
                    }
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.vertical, 2)
    }
}

struct UnreadBadge: View {
    let count: Int
    var muted = false

    var body: some View {
        Text(count > 0 ? (count > 99 ? "99+" : "\(count)") : " ")
            .font(.caption2.weight(.bold).monospacedDigit())
            .foregroundStyle(muted ? Color.white : Color.black)
            .padding(.horizontal, count > 9 ? 6 : 0)
            .frame(minWidth: 20, minHeight: 20)
            .background(Capsule().fill(muted ? Theme.surfaceRaised : Theme.accent))
            .accessibilityLabel(count > 0 ? "\(count) unread" : "Marked unread")
    }
}

/// Delivery state as a single glyph: clock → check → ringed check → filled ring when read.
struct ReceiptTicks: View {
    let status: ReceiptStatus
    var size: CGFloat = 13
    var tint: Color = Theme.bubbleMeta
    var readTint: Color = Theme.readTick

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size - 1, weight: .semibold))
            .foregroundStyle(status == .read ? readTint : tint)
            .contentTransition(.symbolEffect(.replace))
            .accessibilityLabel(status == .read ? "Read" : status == .delivered ? "Delivered" : status == .sent ? "Sent" : "Sending")
    }

    private var symbol: String {
        switch status {
        case .sending: "clock"
        case .sent: "checkmark"
        case .delivered: "checkmark.circle"
        case .read: "checkmark.circle.fill"
        }
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            Text(message)
        }
    }
}

struct VerifiedBadge: View {
    var size: CGFloat = 14

    var body: some View {
        Image(systemName: "checkmark.seal.fill")
            .font(.system(size: size))
            .foregroundStyle(.black, Theme.accent)
            .accessibilityLabel("Verified")
    }
}

// MARK: - Backgrounds

struct ChatWallpaperView: View {
    @Environment(AppSettings.self) private var settings
    var wallpaper: ChatWallpaper?

    var body: some View {
        switch wallpaper ?? settings.wallpaper {
        case .black:
            Theme.canvas
        case .graphite:
            Color(hex: 0x111113)
        case .dots:
            ZStack {
                Theme.canvas
                DotGrid()
            }
        }
    }
}

struct DotGrid: View {
    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 22
            var y: CGFloat = spacing / 2
            while y < size.height {
                var x: CGFloat = spacing / 2
                while x < size.width {
                    context.fill(Path(ellipseIn: CGRect(x: x - 0.9, y: y - 0.9, width: 1.8, height: 1.8)), with: .color(.white.opacity(0.1)))
                    x += spacing
                }
                y += spacing
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct WallpaperSwatch: View {
    let wallpaper: ChatWallpaper

    var body: some View {
        ChatWallpaperView(wallpaper: wallpaper)
    }
}

// MARK: - Overlays (floating, Liquid Glass)

struct ToastView: View {
    let toast: Toast

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: toast.symbol)
                .foregroundStyle(Theme.accent)
            Text(toast.text)
                .font(.subheadline.weight(.medium))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .glassEffect(.regular, in: .capsule)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

struct BannerView: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    let banner: InAppBanner

    var body: some View {
        Button {
            store.dismissBanner()
            router.openChat(banner.chatID)
        } label: {
            HStack(spacing: 12) {
                if let chat = store.chat(banner.chatID) {
                    ChatAvatar(chat: chat, size: 40)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(banner.title)
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("now")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Text(banner.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .padding(12)
            .frame(maxWidth: 420)
            .contentShape(.rect(cornerRadius: 26))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 26))
        .gesture(DragGesture().onEnded { value in
            if value.translation.height < -10 { store.dismissBanner() }
        })
        .accessibilityLabel("New message from \(banner.title): \(banner.subtitle)")
    }
}
