import SwiftUI

/// Tail-less bubble. Consecutive messages from one sender read as a stack:
/// the corners facing the sender tighten where bubbles meet.
struct BubbleShape: Shape {
    var isOutgoing: Bool
    var isFirst: Bool = true
    var isLast: Bool = true
    var radius: CGFloat = 20
    var tight: CGFloat = 6

    func path(in rect: CGRect) -> Path {
        let top = isFirst ? radius : tight
        let bottom = isLast ? radius : tight
        return Path(roundedRect: rect, cornerRadii: RectangleCornerRadii(
            topLeading: isOutgoing ? radius : top,
            bottomLeading: isOutgoing ? radius : bottom,
            bottomTrailing: isOutgoing ? bottom : radius,
            topTrailing: isOutgoing ? top : radius
        ), style: .continuous)
    }
}

/// Bubbles are content, so they are solid; Liquid Glass is reserved for the controls floating above them.
struct BubbleBackground: ViewModifier {
    let isOutgoing: Bool
    let shape: BubbleShape

    func body(content: Content) -> some View {
        content
            .environment(\.colorScheme, isOutgoing ? .light : .dark)
            .background(shape.fill(isOutgoing ? Theme.outgoingBubble : Theme.incomingBubble))
    }
}

extension View {
    func bubbleBackground(isOutgoing: Bool, shape: BubbleShape) -> some View {
        modifier(BubbleBackground(isOutgoing: isOutgoing, shape: shape))
    }
}

/// Stacks bubble parts vertically; the bubble is as wide as its widest part's ideal width, capped at `maxWidth`.
struct BubbleStack: Layout {
    var spacing: CGFloat = 4
    var maxWidth: CGFloat

    private func width(for proposal: ProposedViewSize, subviews: Subviews) -> CGFloat {
        let cap = min(proposal.width ?? maxWidth, maxWidth)
        return subviews.map { min($0.sizeThatFits(.unspecified).width, cap) }.max() ?? 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = width(for: proposal, subviews: subviews)
        let heights = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        let total = heights.reduce(0, +) + spacing * CGFloat(max(subviews.count - 1, 0))
        return CGSize(width: width, height: total)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = width(for: proposal, subviews: subviews)
        var y = bounds.minY
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
            subview.place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading, proposal: ProposedViewSize(width: width, height: size.height))
            y += size.height + spacing
        }
    }
}

struct MessageActions {
    var reply: (Message) -> Void
    var react: (Message, String) -> Void
    var forward: (Message) -> Void
    var edit: (Message) -> Void
    var info: (Message) -> Void
    var deleteForMe: (Message) -> Void
    var deleteForEveryone: (Message) -> Void
    var jumpTo: (UUID) -> Void
    var openImage: (Message) -> Void
}

enum Reactions {
    static let quick = ["👍", "❤️", "😂", "😮", "😢", "🙏"]
    static let extended = ["🔥", "🎉", "👏", "😍", "🤯", "💯", "👀", "✅", "🙌", "😅"]
}

struct MessageRow: View {
    @Environment(ChatStore.self) private var store
    @Environment(\.layoutMode) private var layout
    let message: Message
    let chat: Chat
    let isFirstInRun: Bool
    let isLastInRun: Bool
    let maxBubbleWidth: CGFloat
    var highlight: String?
    var isFlashing = false
    let actions: MessageActions

    @State private var dragOffset: CGFloat = 0
    @State private var isHovering = false
    @State private var showReactionPicker = false

    private var showsSenderAvatar: Bool { chat.isGroup && !message.isOutgoing }

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            if message.isOutgoing { Spacer(minLength: 48) }

            if showsSenderAvatar {
                Group {
                    if isFirstInRun {
                        ContactAvatar(contactID: message.senderID, size: 28)
                    } else {
                        Color.clear.frame(width: 28, height: 1)
                    }
                }
                .padding(.top, 2)
            }

            if message.isOutgoing, isHovering, !message.content.isDeleted { hoverReactButton }

            bubble
                .offset(x: dragOffset)
                .background(alignment: .leading) {
                    if dragOffset > 8 {
                        Image(systemName: "arrowshape.turn.up.left.fill")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(width: 30, height: 30)
                            .glassEffect(.regular, in: .circle)
                            .opacity(Double(min(dragOffset / 60, 1)))
                            .offset(x: -36 + min(dragOffset, 60) * 0.4)
                    }
                }

            if !message.isOutgoing, isHovering, !message.content.isDeleted { hoverReactButton }

            if !message.isOutgoing { Spacer(minLength: 48) }
        }
        .padding(.top, isFirstInRun ? 6 : 1)
        .padding(.bottom, message.reactions.isEmpty ? 0 : 16)
        .padding(.horizontal, 12)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) { isHovering = hovering }
        }
        .simultaneousGesture(swipeToReply)
    }

    private var swipeToReply: some Gesture {
        DragGesture(minimumDistance: 18)
            .onChanged { value in
                guard !message.content.isDeleted, value.translation.width > 0,
                      abs(value.translation.width) > abs(value.translation.height) * 1.6 else { return }
                dragOffset = min(value.translation.width * 0.6, 72)
            }
            .onEnded { _ in
                if dragOffset > 48 {
                    actions.reply(message)
                    Platform.haptic()
                }
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { dragOffset = 0 }
            }
    }

    private var hoverReactButton: some View {
        Button {
            showReactionPicker = true
        } label: {
            Image(systemName: "face.smiling")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .frame(width: 28, height: 28)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .padding(.top, 4)
        .accessibilityLabel("React")
        .popover(isPresented: $showReactionPicker) {
            ReactionPickerBar(selected: message.reactions[Me.id]) { emoji in
                showReactionPicker = false
                actions.react(message, emoji)
            }
            .padding(6)
            .presentationCompactAdaptation(.popover)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.8)))
    }

    private var bubble: some View {
        BubbleStack(maxWidth: maxBubbleWidth - (isMedia ? 0 : 20)) {
            if chat.isGroup, !message.isOutgoing, isFirstInRun {
                Text(store.name(for: message.senderID))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.senderColor(for: message.senderID))
                    .padding(.horizontal, contentHorizontalPadding)
                    .padding(.top, isMedia ? 4 : 0)
            }
            if message.isForwarded, !message.content.isDeleted {
                Label("Forwarded", systemImage: "arrowshape.turn.up.right")
                    .font(.caption.italic())
                    .foregroundStyle(message.isOutgoing ? Theme.outgoingMeta : Theme.bubbleMeta)
                    .padding(.horizontal, contentHorizontalPadding)
                    .padding(.top, isMedia ? 4 : 0)
            }
            if let replyID = message.replyToID, let quoted = store.message(replyID, in: chat.id) {
                QuotedMessageView(message: quoted, isOutgoingBubble: message.isOutgoing)
                    .onTapGesture { actions.jumpTo(replyID) }
                    .padding(.horizontal, isMedia ? 3 : 0)
                    .padding(.top, isMedia ? 3 : 0)
            }
            MessageContentView(message: message, chat: chat, maxWidth: maxBubbleWidth, highlight: highlight, openImage: { actions.openImage(message) })
        }
        .padding(.horizontal, isMedia ? 0 : 10)
        .padding(.vertical, isMedia ? 0 : 6)
        .bubbleBackground(isOutgoing: message.isOutgoing, shape: bubbleShape)
        .overlay {
            if isFlashing {
                bubbleShape
                    .stroke(Theme.accent, lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: message.isOutgoing ? .bottomTrailing : .bottomLeading) {
            if !message.reactions.isEmpty {
                ReactionSummary(message: message) { emoji in actions.react(message, emoji) }
                    .offset(x: message.isOutgoing ? -10 : 10, y: 18)
            }
        }
        #if os(iOS)
        .contentShape(.contextMenuPreview, bubbleShape)
        #endif
        .contextMenu { contextMenu }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
        .accessibilityIdentifier("message-\(message.id.uuidString)")
    }

    private var accessibilityText: String {
        var parts: [String] = [message.isOutgoing ? "You" : store.name(for: message.senderID)]
        if message.isForwarded { parts.append("Forwarded") }
        if !kindName.isEmpty { parts.append(kindName) }
        let body = message.content.previewText
        if !body.isEmpty { parts.append(body) }
        parts.append(Formatters.time(message.date))
        if message.isEdited { parts.append("Edited") }
        if message.isStarred { parts.append("Saved") }
        if message.isOutgoing, !message.content.isDeleted {
            parts.append(message.status == .read ? "Read" : message.status == .delivered ? "Delivered" : message.status == .sent ? "Sent" : "Sending")
        }
        if !message.reactions.isEmpty {
            parts.append("Reactions " + message.groupedReactions.map { "\($0.emoji) \($0.count)" }.joined(separator: " "))
        }
        return parts.joined(separator: ", ")
    }

    private var kindName: String {
        switch message.content {
        case .image: "Photo"
        case .voice: "Voice message"
        case .document: "Document"
        case .location: "Location"
        case .contact: "Contact"
        case .poll: "Poll"
        default: ""
        }
    }

    private var contentHorizontalPadding: CGFloat { isMedia ? 8 : 0 }

    private var bubbleShape: BubbleShape {
        BubbleShape(isOutgoing: message.isOutgoing, isFirst: isFirstInRun, isLast: isLastInRun)
    }

    private var isMedia: Bool {
        if case .image = message.content { return true }
        return false
    }

    @ViewBuilder
    private var contextMenu: some View {
        if !message.content.isDeleted {
            Picker("React", selection: Binding(
                get: { message.reactions[Me.id] ?? "" },
                set: { actions.react(message, $0) }
            )) {
                ForEach(Reactions.quick, id: \.self) { emoji in
                    Text(emoji).tag(emoji)
                }
            }
            .pickerStyle(.palette)
            .paletteSelectionEffect(.custom)

            Button {
                actions.reply(message)
            } label: {
                Label("Reply", systemImage: "arrowshape.turn.up.left")
            }
            Button {
                actions.forward(message)
            } label: {
                Label("Forward", systemImage: "arrowshape.turn.up.right")
            }
            if !message.content.plainText.isEmpty {
                Button {
                    Platform.copyToPasteboard(message.content.plainText)
                    store.showToast("doc.on.doc.fill", "Message copied")
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                }
            }
            Button {
                store.toggleStar(message.id, in: chat.id)
            } label: {
                Label(message.isStarred ? "Remove from saved" : "Save", systemImage: message.isStarred ? "bookmark.slash" : "bookmark")
            }
            if store.canEdit(message) {
                Button {
                    actions.edit(message)
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
            }
            if message.isOutgoing {
                Button {
                    actions.info(message)
                } label: {
                    Label("Info", systemImage: "info.circle")
                }
            }
            Menu {
                ForEach(Reactions.extended, id: \.self) { emoji in
                    Button(emoji) { actions.react(message, emoji) }
                }
            } label: {
                Label("More reactions", systemImage: "face.smiling")
            }
            Divider()
        }
        Button(role: .destructive) {
            actions.deleteForMe(message)
        } label: {
            Label("Delete for me", systemImage: "trash")
        }
        if message.isOutgoing, !message.content.isDeleted {
            Button(role: .destructive) {
                actions.deleteForEveryone(message)
            } label: {
                Label("Delete for everyone", systemImage: "trash.slash")
            }
        }
    }
}

struct ReactionPickerBar: View {
    var selected: String?
    let onPick: (String) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Reactions.quick + ["🔥", "🎉"], id: \.self) { emoji in
                Button {
                    onPick(emoji)
                } label: {
                    Text(emoji)
                        .font(.system(size: 26))
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(selected == emoji ? Theme.brand.opacity(0.22) : .clear))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("React with \(emoji)")
            }
        }
    }
}

struct ReactionSummary: View {
    let message: Message
    let onTap: (String) -> Void

    var body: some View {
        let grouped = message.groupedReactions
        Button {
            if let mine = message.reactions[Me.id] {
                onTap(mine)
            }
        } label: {
            HStack(spacing: 1) {
                ForEach(grouped.prefix(3), id: \.emoji) { item in
                    Text(item.emoji).font(.system(size: 14))
                }
                if message.reactions.count > 1 {
                    Text("\(message.reactions.count)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 2)
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(Theme.surfaceRaised))
            .overlay(Capsule().stroke(Theme.canvas, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Reactions: \(grouped.map { "\($0.emoji) \($0.count)" }.joined(separator: ", "))")
    }
}

struct QuotedMessageView: View {
    @Environment(ChatStore.self) private var store
    let message: Message
    var isOutgoingBubble = false
    var compact = false

    var body: some View {
        let color = message.isOutgoing ? (isOutgoingBubble ? Color.black : Theme.accent) : (isOutgoingBubble ? Color(hex: 0x6B4E00) : Theme.senderColor(for: message.senderID))
        HStack(spacing: 0) {
            Rectangle()
                .fill(color)
                .frame(width: 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(message.isOutgoing ? "You" : store.name(for: message.senderID))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(color)
                HStack(spacing: 4) {
                    if let symbol = message.content.previewSymbol {
                        Image(systemName: symbol)
                    }
                    Text(message.content.previewText)
                        .lineLimit(compact ? 1 : 2)
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            Spacer(minLength: 0)
            if case .image(let media, _) = message.content {
                MediaView(media: media)
                    .frame(width: 44, height: 44)
                    .clipShape(.rect(cornerRadius: 6))
                    .padding(4)
            }
        }
        .background(isOutgoingBubble ? Color.black.opacity(0.06) : Theme.quoteBackground)
        .clipShape(.rect(cornerRadius: 10))
        .frame(minWidth: 140)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Reply to \(message.isOutgoing ? "you" : store.name(for: message.senderID)): \(message.content.previewText)")
    }
}

struct MessageMeta: View {
    let message: Message
    var onMedia = false

    private var metaColor: Color { message.isOutgoing ? Theme.outgoingMeta : Theme.bubbleMeta }

    var body: some View {
        HStack(spacing: 3) {
            if message.isStarred {
                Image(systemName: "bookmark.fill")
                    .font(.system(size: 9))
            }
            if message.isEdited {
                Text("Edited")
            }
            Text(Formatters.time(message.date))
            if message.isOutgoing, !message.content.isDeleted {
                ReceiptTicks(status: message.status, size: 13, tint: onMedia ? .white : metaColor, readTint: onMedia ? Theme.accent : Color(hex: 0xC77700))
            }
        }
        .font(.caption2)
        .foregroundStyle(onMedia ? .white : metaColor)
        .padding(.horizontal, onMedia ? 6 : 0)
        .padding(.vertical, onMedia ? 2 : 0)
        .background {
            if onMedia { Capsule().fill(.black.opacity(0.35)) }
        }
    }
}

/// Text plus an invisible spacer sized like the meta so the timestamp can sit on the last line.
struct TextWithMeta: View {
    let text: String
    let message: Message
    var highlight: String?

    var body: some View {
        Text(attributed)
            .font(.body)
            .frame(minWidth: 40, alignment: .leading)
            .overlay(alignment: .bottomTrailing) {
                MessageMeta(message: message)
                    .offset(y: 2)
            }
            .tint(message.isOutgoing ? Color(hex: 0x9A5B00) : Theme.link)
    }

    private var attributed: AttributedString {
        var result = RichText.make(text, highlight: highlight)
        // A clear copy of the meta reserves room for the timestamp; non-whitespace glyphs keep it from hanging past the line end.
        var reserved = "\u{00A0}\u{00A0}\u{00A0}"
        if message.isStarred { reserved += "▮\u{00A0}" }
        if message.isEdited { reserved += "Edited\u{00A0}" }
        reserved += Formatters.time(message.date)
        if message.isOutgoing { reserved += "\u{00A0}✓✓\u{00A0}" }
        var spacer = AttributedString(reserved)
        spacer.foregroundColor = .clear
        spacer.font = .caption2
        result.append(spacer)
        return result
    }
}

struct MessageContentView: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    let message: Message
    let chat: Chat
    let maxWidth: CGFloat
    var highlight: String?
    var openImage: () -> Void = {}

    var body: some View {
        switch message.content {
        case .text(let text):
            if text.count <= 8, text.allSatisfy({ $0.isEmoji }), !text.isEmpty {
                VStack(alignment: .trailing, spacing: 0) {
                    Text(text)
                        .font(.system(size: 44))
                    MessageMeta(message: message)
                }
            } else {
                TextWithMeta(text: text, message: message, highlight: highlight)
            }

        case .deleted:
            HStack(spacing: 6) {
                Image(systemName: "nosign")
                Text(message.isOutgoing ? "You deleted this message" : "This message was deleted")
                    .italic()
                MessageMeta(message: message)
                    .padding(.leading, 6)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

        case .image(let media, let caption):
            let width = min(maxWidth, 320) - 6
            let height = min(max(width / max(media.aspectRatio, 0.3), 140), 420)
            VStack(alignment: .leading, spacing: 4) {
                Button(action: openImage) {
                    MediaView(media: media)
                        .frame(width: width, height: height)
                        .clipShape(.rect(cornerRadius: 14))
                        .overlay(alignment: .bottomTrailing) {
                            if caption?.isEmpty ?? true {
                                MessageMeta(message: message, onMedia: true)
                                    .padding(8)
                            }
                        }
                        .contentShape(.rect(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Photo\(caption.map { ", \($0)" } ?? "")")
                .accessibilityHint("Opens the photo")
                if let caption, !caption.isEmpty {
                    TextWithMeta(text: caption, message: message, highlight: highlight)
                        .padding(.horizontal, 7)
                        .padding(.bottom, 6)
                        .frame(width: width, alignment: .leading)
                }
            }
            .padding(3)

        case .voice(let note):
            VoiceNoteView(note: note, message: message)

        case .document(let doc):
            DocumentBubble(document: doc, message: message, width: min(260, maxWidth - 20))

        case .location(let location):
            LocationBubble(location: location, message: message, width: min(maxWidth - 20, 290))

        case .contact(let card):
            ContactCardBubble(card: card, message: message, width: min(240, maxWidth - 20))

        case .poll(let poll):
            PollBubble(poll: poll, message: message, chat: chat, width: min(280, maxWidth - 20))

        case .system(let text):
            Text(text).font(.footnote)
        }
    }
}

extension Character {
    var isEmoji: Bool {
        guard let scalar = unicodeScalars.first else { return false }
        return scalar.properties.isEmojiPresentation || (scalar.properties.isEmoji && unicodeScalars.count > 1)
    }
}

// MARK: - Content types

struct VoiceNoteView: View {
    @Environment(ChatStore.self) private var store
    let note: VoiceNote
    let message: Message

    @State private var progress: Double = 0
    @State private var isPlaying = false
    @State private var speed: Double = 1
    @State private var playback: Task<Void, Never>?

    var body: some View {
        HStack(spacing: 10) {
            ZStack(alignment: .bottomTrailing) {
                ContactAvatar(contactID: message.senderID, size: 42)
                Image(systemName: "mic.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Theme.accent)
                    .offset(x: 3, y: 2)
            }
            Button(action: toggle) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(Color.primary)
                    .frame(width: 30, height: 30)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPlaying ? "Pause voice message" : "Play voice message")

            VStack(alignment: .leading, spacing: 4) {
                WaveformView(samples: note.waveform, progress: progress, tint: message.isOutgoing ? Color.black : Theme.accent)
                    .frame(width: 150, height: 26)
                    .contentShape(.rect)
                    .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                        progress = min(max(value.location.x / 150, 0), 1)
                    })
                HStack {
                    Text(Formatters.duration(isPlaying || progress > 0 ? note.duration * progress : note.duration))
                        .monospacedDigit()
                    Spacer()
                    MessageMeta(message: message)
                }
                .font(.caption2)
                .foregroundStyle(message.isOutgoing ? Theme.outgoingMeta : Theme.bubbleMeta)
            }
            if isPlaying {
                Button {
                    speed = speed == 1 ? 1.5 : speed == 1.5 ? 2 : 1
                } label: {
                    Text(speed == 1 ? "1×" : speed == 1.5 ? "1.5×" : "2×")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.secondary))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Playback speed")
            }
        }
        .padding(.vertical, 2)
        .frame(minWidth: 250)
        .onDisappear { playback?.cancel() }
    }

    private func toggle() {
        if isPlaying {
            playback?.cancel()
            isPlaying = false
            return
        }
        if progress >= 1 { progress = 0 }
        isPlaying = true
        playback = Task {
            while !Task.isCancelled, progress < 1 {
                try? await Task.sleep(for: .milliseconds(50))
                progress = min(1, progress + 0.05 * speed / max(note.duration, 1))
            }
            if progress >= 1 {
                isPlaying = false
                try? await Task.sleep(for: .milliseconds(400))
                withAnimation { progress = 0 }
            }
        }
    }
}

struct WaveformView: View {
    let samples: [Float]
    var progress: Double
    var tint: Color

    var body: some View {
        Canvas { context, size in
            let count = samples.count
            guard count > 0 else { return }
            let barWidth: CGFloat = 2.6
            let gap = (size.width - CGFloat(count) * barWidth) / CGFloat(max(count - 1, 1))
            for (index, sample) in samples.enumerated() {
                let height = max(3, CGFloat(sample) * size.height)
                let x = CGFloat(index) * (barWidth + gap)
                let rect = CGRect(x: x, y: (size.height - height) / 2, width: barWidth, height: height)
                let played = Double(index) / Double(count) < progress
                context.fill(Path(roundedRect: rect, cornerRadius: barWidth / 2), with: .color(played ? tint : tint.opacity(0.35)))
            }
            let knobX = CGFloat(progress) * size.width
            context.fill(Path(ellipseIn: CGRect(x: knobX - 6, y: size.height / 2 - 6, width: 12, height: 12)), with: .color(tint))
        }
        .accessibilityHidden(true)
    }
}

struct DocumentBubble: View {
    @Environment(ChatStore.self) private var store
    let document: DocumentAttachment
    let message: Message
    var width: CGFloat = 260

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            Button {
                store.showToast("doc.text.magnifyingglass", "Opening \(document.name)…")
            } label: {
                HStack(spacing: 10) {
                    DocumentIcon(fileExtension: document.fileExtension)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(document.name)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Text([document.pages.map { "\($0) pages" }, document.formattedSize, document.fileExtension].compactMap { $0 }.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(message.isOutgoing ? Theme.outgoingMeta : Color.secondary)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "arrow.down.circle")
                        .font(.title3)
                        .foregroundStyle(message.isOutgoing ? Theme.outgoingMeta : Color.secondary)
                }
                .padding(10)
                .background(message.isOutgoing ? Color.black.opacity(0.06) : Theme.quoteBackground, in: .rect(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .frame(width: width)
            .accessibilityLabel("Document \(document.name), \(document.formattedSize)")
            MessageMeta(message: message)
        }
    }
}

struct DocumentIcon: View {
    let fileExtension: String

    var body: some View {
        let color: Color = switch fileExtension {
        case "PDF": Color(hex: 0xE5484D)
        case "FIG", "SKETCH": Color(hex: 0x7F66FF)
        case "XLSX", "CSV", "NUMBERS": Color(hex: 0x1DAA61)
        case "DOCX", "PAGES", "TXT": Color(hex: 0x1F7AEC)
        case "ZIP": Color(hex: 0xD3810F)
        default: Color.gray
        }
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 6)
                .fill(color.gradient)
                .frame(width: 34, height: 42)
            Text(fileExtension.prefix(4))
                .font(.system(size: 9, weight: .heavy))
                .foregroundStyle(.white)
                .padding(.bottom, 5)
        }
        .accessibilityHidden(true)
    }
}

struct MapSketch: View {
    var seed: UInt64 = 1

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0x17171A)))
            var generator = SeededGenerator(seed: seed)
            for _ in 0..<3 {
                let rect = CGRect(x: CGFloat.random(in: 0...size.width * 0.8, using: &generator), y: CGFloat.random(in: 0...size.height * 0.8, using: &generator), width: size.width * 0.28, height: size.height * 0.22)
                context.fill(Path(roundedRect: rect, cornerRadius: 10), with: .color(Color(hex: 0x1F2420)))
            }
            var river = Path()
            river.move(to: CGPoint(x: -10, y: size.height * 0.75))
            river.addCurve(to: CGPoint(x: size.width + 10, y: size.height * 0.6), control1: CGPoint(x: size.width * 0.3, y: size.height * 0.95), control2: CGPoint(x: size.width * 0.6, y: size.height * 0.35))
            context.stroke(river, with: .color(Color(hex: 0x2A2F38)), lineWidth: 14)
            for index in 0..<7 {
                var road = Path()
                if index % 2 == 0 {
                    let y = CGFloat.random(in: 0...size.height, using: &generator)
                    road.move(to: CGPoint(x: 0, y: y))
                    road.addLine(to: CGPoint(x: size.width, y: y + CGFloat.random(in: -30...30, using: &generator)))
                } else {
                    let x = CGFloat.random(in: 0...size.width, using: &generator)
                    road.move(to: CGPoint(x: x, y: 0))
                    road.addLine(to: CGPoint(x: x + CGFloat.random(in: -30...30, using: &generator), y: size.height))
                }
                context.stroke(road, with: .color(index == 3 ? Theme.accent.opacity(0.6) : Color.white.opacity(0.16)), lineWidth: index == 3 ? 5 : 3)
            }
        }
    }
}

struct LocationBubble: View {
    @Environment(ChatStore.self) private var store
    let location: LocationAttachment
    let message: Message
    let width: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                MapSketch(seed: UInt64(abs(Int(location.latitude * 1000))))
                Image(systemName: "mappin.circle.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(.white, Theme.danger)
                    .shadow(radius: 3, y: 2)
                    .offset(y: -10)
                if location.isLive {
                    VStack {
                        Spacer()
                        Label("Live location", systemImage: "location.fill")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(.black.opacity(0.65)))
                            .padding(8)
                    }
                }
            }
            .frame(width: width, height: 140)
            .clipShape(.rect(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(location.name)
                    .font(.subheadline.weight(.semibold))
                Text(location.address)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)
            HStack {
                Spacer()
                MessageMeta(message: message)
            }
        }
        .frame(width: width)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Location: \(location.name), \(location.address)")
    }
}

struct ContactCardBubble: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    let card: ContactCard
    let message: Message
    var width: CGFloat = 240

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                if let id = card.contactID, store.contact(id) != nil {
                    ContactAvatar(contactID: id, size: 42)
                } else {
                    AvatarView(initials: String(card.name.prefix(1)), paletteIndex: 2, size: 42)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(card.name).font(.subheadline.weight(.semibold))
                    Text(card.phone).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 20)
                MessageMeta(message: message)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .padding(.bottom, 8)
            Divider()
            Button {
                if let id = card.contactID, store.contact(id) != nil {
                    router.openChat(store.chatID(forContact: id))
                } else {
                    let id = store.addContact(name: card.name, phone: card.phone)
                    router.openChat(store.chatID(forContact: id))
                }
            } label: {
                Text(card.contactID.flatMap { store.contact($0) } != nil ? "Message" : "Add contact")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(message.isOutgoing ? Color.black : Theme.accent)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
            }
            .buttonStyle(.plain)
        }
        .frame(width: width)
    }
}

struct PollBubble: View {
    @Environment(ChatStore.self) private var store
    let poll: Poll
    let message: Message
    let chat: Chat
    var width: CGFloat = 280
    @State private var showingVotes = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(poll.question)
                    .font(.headline)
                Label(poll.allowsMultipleAnswers ? "Select one or more" : "Select one", systemImage: poll.allowsMultipleAnswers ? "checklist" : "checkmark.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(poll.options) { option in
                let voted = option.voterIDs.contains(Me.id)
                let fraction = poll.totalVotes == 0 ? 0 : Double(option.voterIDs.count) / Double(poll.totalVotes)
                Button {
                    store.vote(option: option.id, in: message.id, chatID: chat.id)
                    Platform.haptic()
                } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: voted ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(voted ? (message.isOutgoing ? Color.black : Theme.accent) : .secondary)
                            .contentTransition(.symbolEffect(.replace))
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(option.text)
                                    .font(.subheadline)
                                    .multilineTextAlignment(.leading)
                                Spacer()
                                HStack(spacing: -6) {
                                    ForEach(option.voterIDs.prefix(3), id: \.self) { voter in
                                        ContactAvatar(contactID: voter, size: 18)
                                            .overlay(Circle().stroke(message.isOutgoing ? Theme.outgoingBubble : Theme.incomingBubble, lineWidth: 1.5))
                                    }
                                }
                                Text("\(option.voterIDs.count)")
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.secondary.opacity(0.2))
                                    Capsule().fill(message.isOutgoing ? Color.black : Theme.accent)
                                        .frame(width: max(0, proxy.size.width * fraction))
                                }
                            }
                            .frame(height: 6)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(option.text), \(option.voterIDs.count) votes\(voted ? ", selected" : "")")
            }
            HStack {
                Spacer()
                MessageMeta(message: message)
            }
            Divider()
            Button {
                showingVotes = true
            } label: {
                Text("View votes")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(message.isOutgoing ? Color.black : Theme.accent)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showingVotes) {
                PollVotesView(poll: poll)
                    .presentationCompactAdaptation(.sheet)
                    .presentationDetents([.medium, .large])
            }
        }
        .frame(width: width)
        .padding(.vertical, 2)
    }
}

struct PollVotesView: View {
    @Environment(ChatStore.self) private var store
    let poll: Poll

    var body: some View {
        List {
            Section {
                Text(poll.question).font(.headline)
            }
            ForEach(poll.options) { option in
                Section {
                    if option.voterIDs.isEmpty {
                        Text("No votes").foregroundStyle(.secondary)
                    }
                    ForEach(option.voterIDs, id: \.self) { voter in
                        HStack(spacing: 10) {
                            ContactAvatar(contactID: voter, size: 30)
                            Text(store.name(for: voter))
                        }
                    }
                } header: {
                    HStack {
                        Text(option.text)
                        Spacer()
                        Text("\(option.voterIDs.count) vote\(option.voterIDs.count == 1 ? "" : "s")")
                    }
                }
            }
        }
        .frame(minWidth: 320, minHeight: 360)
    }
}
