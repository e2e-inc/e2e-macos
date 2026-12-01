import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct PendingMedia: Identifiable {
    let id = UUID()
    var media: MediaAttachment
}

struct ComposerBar: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(AppSettings.self) private var settings
    @Environment(\.layoutMode) private var layout
    let chat: Chat
    @Binding var draft: String
    @Binding var replyingTo: UUID?
    @Binding var editing: UUID?
    var focused: FocusState<Bool>.Binding

    @State private var showEmoji = false
    @State private var showPhotoPicker = false
    @State private var photoItem: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var pendingMedia: PendingMedia?
    @State private var recordingStartedAt: Date?
    @Namespace private var glass

    private var hasText: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        GlassEffectContainer(spacing: 14) {
            VStack(spacing: 8) {
                if let editing, let message = store.message(editing, in: chat.id) {
                    contextCard(title: "Edit message", symbol: "pencil", message: message) {
                        self.editing = nil
                        draft = ""
                    }
                } else if let replyingTo, let message = store.message(replyingTo, in: chat.id) {
                    contextCard(title: nil, symbol: "arrowshape.turn.up.left.fill", message: message) {
                        self.replyingTo = nil
                    }
                }

                HStack(alignment: .bottom, spacing: 10) {
                    if let started = recordingStartedAt {
                        recordingBar(started: started)
                    } else {
                        attachMenu
                        inputField
                        if !hasText && editing == nil && layout == .compact {
                            cameraButton
                        }
                    }
                    actionButton
                }
            }
        }
        .animation(.bouncy(duration: 0.4), value: hasText)
        .animation(.bouncy(duration: 0.4), value: recordingStartedAt == nil)
        .animation(.bouncy(duration: 0.4), value: replyingTo)
        .animation(.bouncy(duration: 0.4), value: editing)
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, layout == .compact ? 6 : 12)
        .frame(maxWidth: 980)
        .frame(maxWidth: .infinity)
        .photosPicker(isPresented: $showPhotoPicker, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task { await loadPhoto(item) }
        }
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.item]) { result in
            if case .success(let url) = result { sendDocument(at: url) }
        }
        .sheet(item: $pendingMedia) { pending in
            MediaSendSheet(media: pending.media, recipient: store.title(for: chat)) { caption in
                store.send(.image(pending.media, caption: caption.isEmpty ? nil : caption), to: chat.id, replyTo: replyingTo)
                replyingTo = nil
            }
        }
    }

    // MARK: Pieces

    private func contextCard(title: String?, symbol: String, message: Message, onClose: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(Theme.brand)
                .frame(width: 20)
            if let title {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.brand)
                    Text(message.content.previewText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            } else {
                QuotedMessageView(message: message, compact: true)
            }
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title == nil ? "Cancel reply" : "Cancel editing")
        }
        .padding(8)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
        .glassEffectID("context", in: glass)
        .glassEffectTransition(.matchedGeometry)
    }

    private var attachMenu: some View {
        Menu {
            Button {
                showPhotoPicker = true
            } label: {
                Label("Photos", systemImage: "photo.on.rectangle.angled")
            }
            Button {
                pendingMedia = PendingMedia(media: MediaAttachment(artwork: MockArtwork.allCases.randomElement()!, aspectRatio: [4 / 3, 3 / 4, 1].randomElement()!))
            } label: {
                Label("Camera", systemImage: "camera")
            }
            Button {
                showFileImporter = true
            } label: {
                Label("Document", systemImage: "doc")
            }
            Button {
                router.sheet = .locationPicker(chatID: chat.id)
            } label: {
                Label("Location", systemImage: "mappin.and.ellipse")
            }
            Button {
                router.sheet = .contactPicker(chatID: chat.id)
            } label: {
                Label("Contact", systemImage: "person.crop.circle")
            }
            Button {
                router.sheet = .pollComposer(chatID: chat.id)
            } label: {
                Label("Poll", systemImage: "chart.bar.xaxis")
            }
        } label: {
            GlassMenuLabel(symbol: "plus")
        }
        .glassMenuStyle()
        .glassEffectID("attach", in: glass)
        .accessibilityLabel("Attach")
        .help("Attach")
    }

    private var inputField: some View {
        HStack(alignment: .bottom, spacing: 6) {
            TextField("Message", text: $draft, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...6)
                .focused(focused)
                .padding(.vertical, 11)
                .padding(.leading, 16)
                .onSubmit {
                    if settings.enterToSend || Platform.isMac { send() }
                }
                .accessibilityLabel("Message")
                .accessibilityIdentifier("composer")
            Button {
                showEmoji.toggle()
            } label: {
                Image(systemName: "face.smiling")
                    .font(.system(size: 19))
                    .foregroundStyle(.secondary)
                    .frame(width: 34, height: 42)
            }
            .buttonStyle(.plain)
            .padding(.trailing, 6)
            .accessibilityLabel("Emoji")
            .popover(isPresented: $showEmoji, arrowEdge: .bottom) {
                EmojiPicker { emoji in draft.append(emoji) }
                    .presentationCompactAdaptation(.popover)
            }
        }
        .frame(minHeight: 44)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
        .glassEffectID("input", in: glass)
    }

    private var cameraButton: some View {
        Button {
            pendingMedia = PendingMedia(media: MediaAttachment(artwork: MockArtwork.allCases.randomElement()!, aspectRatio: 3 / 4))
        } label: {
            Image(systemName: "camera")
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 44, height: 44)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .glassEffectID("camera", in: glass)
        .glassEffectTransition(.matchedGeometry)
        .accessibilityLabel("Camera")
    }

    private var actionButton: some View {
        let mode: String = recordingStartedAt != nil ? "record" : (hasText || editing != nil ? "send" : "mic")
        return Button {
            switch mode {
            case "send": send()
            case "record": finishRecording()
            default: startRecording()
            }
        } label: {
            Image(systemName: mode == "mic" ? "mic.fill" : editing != nil ? "checkmark" : "paperplane.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(mode == "record" ? Color.white : Color.black)
                .frame(width: 46, height: 46)
                .contentTransition(.symbolEffect(.replace))
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(mode == "record" ? Theme.danger : Theme.accent).interactive(), in: .circle)
        .glassEffectID("action", in: glass)
        .keyboardShortcut(mode == "send" ? KeyboardShortcut(.return, modifiers: .command) : nil)
        .accessibilityLabel(mode == "mic" ? "Record voice message" : mode == "record" ? "Send voice message" : editing != nil ? "Save edit" : "Send")
        .accessibilityIdentifier("composer-action")
    }

    private func recordingBar(started: Date) -> some View {
        HStack(spacing: 12) {
            Button {
                withAnimation(.snappy) { recordingStartedAt = nil }
                store.showToast("trash", "Recording discarded")
            } label: {
                Image(systemName: "trash")
                    .foregroundStyle(Theme.danger)
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Discard recording")

            Circle()
                .fill(Theme.danger)
                .frame(width: 10, height: 10)
                .phaseAnimator([1.0, 0.3]) { view, phase in view.opacity(phase) } animation: { _ in .easeInOut(duration: 0.6) }
            Text(started, style: .timer)
                .font(.body.monospacedDigit())
                .accessibilityLabel("Recording")
            TimelineView(.animation(minimumInterval: 0.08)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                HStack(spacing: 2.5) {
                    ForEach(0..<28, id: \.self) { index in
                        let value = abs(sin(t * 3 + Double(index) * 0.7) * cos(t * 1.3 + Double(index) * 0.3))
                        Capsule()
                            .fill(Theme.brand.opacity(0.8))
                            .frame(width: 2.5, height: 4 + value * 18)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipped()
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 44)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
        .glassEffectID("input", in: glass)
    }

    // MARK: Actions

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if let editing {
            if !text.isEmpty { store.edit(editing, in: chat.id, text: text) }
            self.editing = nil
            draft = ""
            return
        }
        guard !text.isEmpty else { return }
        store.sendText(text, to: chat.id, replyTo: replyingTo)
        withAnimation(.snappy) { replyingTo = nil }
        draft = ""
        store.setDraft("", for: chat.id)
    }

    private func startRecording() {
        Platform.haptic()
        withAnimation(.snappy) { recordingStartedAt = .now }
    }

    private func finishRecording() {
        guard let started = recordingStartedAt else { return }
        let duration = max(1, Date.now.timeIntervalSince(started))
        withAnimation(.snappy) { recordingStartedAt = nil }
        store.send(.voice(.random(duration: duration)), to: chat.id, replyTo: replyingTo)
        replyingTo = nil
    }

    private func loadPhoto(_ item: PhotosPickerItem) async {
        defer { photoItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self), let image = Platform.image(from: data) else {
            store.showToast("exclamationmark.triangle", "Couldn't load that photo")
            return
        }
        let ratio = image.size.height > 0 ? image.size.width / image.size.height : 1
        pendingMedia = PendingMedia(media: MediaAttachment(imageData: data, aspectRatio: ratio))
    }

    private func sendDocument(at url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).flatMap { $0 } ?? Int.random(in: 40_000...4_000_000)
        store.send(.document(DocumentAttachment(name: url.lastPathComponent, sizeBytes: Int64(size), pages: url.pathExtension.lowercased() == "pdf" ? Int.random(in: 1...30) : nil)), to: chat.id, replyTo: replyingTo)
        replyingTo = nil
    }
}

struct MediaSendSheet: View {
    @Environment(\.dismiss) private var dismiss
    let media: MediaAttachment
    let recipient: String
    let onSend: (String) -> Void
    @State private var caption = ""

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            MediaView(media: media)
                .aspectRatio(media.aspectRatio, contentMode: .fit)
                .clipShape(.rect(cornerRadius: 12))
                .padding(.vertical, 70)
                .padding(.horizontal, 12)
        }
        .overlay(alignment: .top) {
            HStack {
                GlassIconButton(symbol: "xmark", label: "Cancel") { dismiss() }
                Spacer()
                Text(recipient)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassEffect(.clear, in: .capsule)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(14)
        }
        .overlay(alignment: .bottom) {
            HStack(spacing: 10) {
                TextField("Add a caption…", text: $caption, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...4)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .glassEffect(.regular, in: .rect(cornerRadius: 22))
                    .onSubmit(send)
                Button(action: send) {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .controlSize(.large)
                .tint(Theme.brand)
                .accessibilityLabel("Send photo")
            }
            .padding(14)
        }
        .environment(\.colorScheme, .dark)
        .frame(minWidth: 520, minHeight: 620)
    }

    private func send() {
        onSend(caption.trimmingCharacters(in: .whitespacesAndNewlines))
        dismiss()
    }
}

struct EmojiPicker: View {
    let onPick: (String) -> Void
    @State private var category = 0

    private static let categories: [(String, [String])] = [
        ("face.smiling", ["😀", "😃", "😄", "😁", "😆", "🥹", "😅", "😂", "🤣", "🥲", "😊", "😇", "🙂", "😉", "😌", "😍", "🥰", "😘", "😋", "😛", "😜", "🤪", "🤨", "🧐", "🤓", "😎", "🥳", "😏", "😒", "😞", "😔", "😟", "😕", "🙁", "😣", "😖", "😫", "😩", "🥺", "😢", "😭", "😤", "😠", "😡", "🤯", "😳", "🥵", "🥶", "😱", "😨", "🤗", "🤔", "🫡", "🤭", "🤫", "😶", "😐", "😬", "🙄", "😴"]),
        ("hand.wave", ["👋", "🤚", "✋", "🖖", "👌", "🤌", "✌️", "🤞", "🫶", "🤟", "🤘", "👈", "👉", "👆", "👇", "👍", "👎", "✊", "👊", "👏", "🙌", "👐", "🤝", "🙏", "💪", "🫰", "✍️", "💅"]),
        ("heart", ["❤️", "🧡", "💛", "💚", "💙", "💜", "🖤", "🤍", "🤎", "💔", "❤️‍🔥", "💕", "💞", "💓", "💗", "💖", "💘", "💝", "✨", "⭐️", "🌟", "💫", "🔥", "💯", "✅", "❌", "‼️", "❓"]),
        ("leaf", ["🐶", "🐱", "🐭", "🐹", "🐰", "🦊", "🐻", "🐼", "🐨", "🐯", "🦁", "🐮", "🐷", "🐸", "🐵", "🐔", "🐧", "🐦", "🦋", "🌸", "🌻", "🌈", "☀️", "🌙", "⛰️", "🌊", "🌲", "🍀"]),
        ("fork.knife", ["🍏", "🍎", "🍐", "🍊", "🍋", "🍌", "🍉", "🍇", "🍓", "🫐", "🍒", "🍑", "🥭", "🍍", "🥥", "🥑", "🍕", "🍔", "🌮", "🍜", "🍣", "🍰", "🎂", "☕️", "🍵", "🍺", "🍷", "🥂"]),
        ("gamecontroller", ["⚽️", "🏀", "🏈", "⚾️", "🎾", "🏐", "🎱", "🏓", "🥾", "🧗", "🚴", "🏄", "🎮", "🎲", "🎯", "🎨", "🎬", "🎤", "🎧", "🎸", "🎉", "🎊", "🎁", "🏆", "🚀", "✈️", "🚗", "🏝️"]),
    ]

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(Self.categories.indices, id: \.self) { index in
                    Button {
                        category = index
                    } label: {
                        Image(systemName: Self.categories[index].0)
                            .frame(width: 34, height: 30)
                            .foregroundStyle(category == index ? Theme.brand : .secondary)
                            .background(Capsule().fill(category == index ? Theme.brand.opacity(0.15) : .clear))
                    }
                    .buttonStyle(.plain)
                }
            }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(38), spacing: 4), count: 8), spacing: 4) {
                    ForEach(Self.categories[category].1, id: \.self) { emoji in
                        Button {
                            onPick(emoji)
                        } label: {
                            Text(emoji)
                                .font(.system(size: 26))
                                .frame(width: 38, height: 38)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(height: 220)
        }
        .padding(10)
        .frame(width: 350)
    }
}
