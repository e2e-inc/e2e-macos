import SwiftUI

struct StatusViewer: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(AppSettings.self) private var settings
    let startUserID: String

    @State private var userIDs: [String] = []
    @State private var userIndex = 0
    @State private var itemIndex = 0
    @State private var progress: Double = 0
    @State private var isPaused = false
    @State private var reply = ""
    @State private var showViewers = false
    @FocusState private var replyFocused: Bool

    private let itemDuration: Double = 5

    private var currentUserID: String? { userIDs.indices.contains(userIndex) ? userIDs[userIndex] : nil }

    private var items: [StatusItem] {
        guard let id = currentUserID else { return [] }
        if id == Me.id { return store.myStatusItems }
        return store.stories.first { $0.userID == id }?.items ?? []
    }

    private var currentItem: StatusItem? { items.indices.contains(itemIndex) ? items[itemIndex] : nil }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let item = currentItem {
                StatusContent(item: item)
                    .id(item.id)
                    .transition(.opacity)
                    .ignoresSafeArea()
            }
            HStack(spacing: 0) {
                Color.clear
                    .contentShape(.rect)
                    .onTapGesture { previous() }
                Color.clear
                    .contentShape(.rect)
                    .onTapGesture { next() }
                    .frame(maxWidth: .infinity)
            }
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.2).onChanged { _ in isPaused = true }.onEnded { _ in isPaused = false })
            .gesture(DragGesture().onEnded { value in if value.translation.height > 100 { close() } })
        }
        .overlay(alignment: .top) { topBar }
        .overlay(alignment: .bottom) { bottomBar }
        .environment(\.colorScheme, .dark)
        .task(id: "\(userIndex)-\(itemIndex)") { await run() }
        .onAppear(perform: setup)
        .onKeyPress(.escape) { close(); return .handled }
        .onKeyPress(.rightArrow) { next(); return .handled }
        .onKeyPress(.leftArrow) { previous(); return .handled }
        .sheet(isPresented: $showViewers, onDismiss: { isPaused = false }) {
            NavigationStack {
                List {
                    let viewers = currentItem?.viewerIDs ?? []
                    if viewers.isEmpty {
                        Text("No views yet").foregroundStyle(.secondary)
                    }
                    ForEach(viewers, id: \.self) { id in
                        HStack(spacing: 12) {
                            ContactAvatar(contactID: id, size: 36)
                            Text(store.name(for: id))
                        }
                    }
                }
                .navigationTitle("Viewed by \(currentItem?.viewerIDs.count ?? 0)")
                .inlineNavigationTitle()
            }
            .presentationDetents([.medium])
            #if os(macOS)
            .frame(minWidth: 360, minHeight: 400)
            #endif
        }
    }

    private var topBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(items.indices, id: \.self) { index in
                    GeometryReader { proxy in
                        Capsule()
                            .fill(.white.opacity(0.3))
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .fill(.white)
                                    .frame(width: proxy.size.width * (index < itemIndex ? 1 : index == itemIndex ? progress : 0))
                            }
                    }
                    .frame(height: 3)
                }
            }
            HStack(spacing: 10) {
                if let id = currentUserID {
                    ContactAvatar(contactID: id, size: 38)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(id == Me.id ? "My story" : store.name(for: id))
                            .font(.subheadline.weight(.semibold))
                        if let item = currentItem {
                            Text(Formatters.relative(item.date))
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.7))
                        }
                    }
                }
                Spacer()
                GlassEffectContainer(spacing: 8) {
                    HStack(spacing: 8) {
                        GlassIconButton(symbol: isPaused ? "play.fill" : "pause.fill", label: isPaused ? "Resume" : "Pause") {
                            isPaused.toggle()
                        }
                        if let id = currentUserID, id != Me.id {
                            Menu {
                                Button {
                                    store.toggleStatusMute(id)
                                    close()
                                } label: {
                                    Label("Mute \(store.name(for: id, short: true))", systemImage: "speaker.slash")
                                }
                                Button {
                                    close()
                                    router.openChat(store.chatID(forContact: id))
                                } label: {
                                    Label("Message", systemImage: "message")
                                }
                            } label: {
                                GlassMenuLabel(symbol: "ellipsis")
                            }
                            .glassMenuStyle()
                        }
                        GlassIconButton(symbol: "xmark", label: "Close story") { close() }
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.top, Platform.isMac ? 20 : 8)
        .frame(maxWidth: 640)
    }

    @ViewBuilder
    private var bottomBar: some View {
        if currentUserID == Me.id {
            HStack(spacing: 12) {
                Button {
                    isPaused = true
                    showViewers = true
                } label: {
                    Label("\(currentItem?.viewerIDs.count ?? 0)", systemImage: "eye")
                        .font(.headline)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .capsule)
                .accessibilityLabel("Viewers")
                Spacer()
                GlassIconButton(symbol: "trash", label: "Delete story") {
                    guard let item = currentItem else { return }
                    store.deleteMyStatus(item.id)
                    if store.myStatusItems.isEmpty { close() } else { itemIndex = min(itemIndex, store.myStatusItems.count - 1) }
                }
            }
            .padding(16)
            .frame(maxWidth: 640)
        } else if let id = currentUserID, let item = currentItem {
            VStack(spacing: 10) {
                if case .photo(_, let caption) = item.kind, let caption {
                    Text(caption)
                        .font(.body)
                        .foregroundStyle(.white)
                        .shadow(radius: 4)
                }
                HStack(spacing: 10) {
                    TextField("Reply…", text: $reply)
                        .textFieldStyle(.plain)
                        .focused($replyFocused)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .onChange(of: replyFocused) { _, focused in isPaused = focused }
                        .onSubmit { sendReply(to: id, item: item) }
                    if reply.isEmpty {
                        Button {
                            store.replyToStatus(userID: id, item: item, text: "❤️")
                        } label: {
                            Text("❤️").font(.system(size: 22)).frame(width: 30, height: 30)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .accessibilityLabel("Like story")
                    } else {
                        Button {
                            sendReply(to: id, item: item)
                        } label: {
                            Image(systemName: "paperplane.fill").frame(width: 24, height: 24)
                        }
                        .buttonStyle(.glassProminent)
                        .buttonBorderShape(.circle)
                        .controlSize(.large)
                        .tint(Theme.brand)
                        .accessibilityLabel("Send reply")
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: 640)
        }
    }

    private func setup() {
        if startUserID == Me.id {
            userIDs = [Me.id]
        } else {
            let active = store.stories.filter { !$0.isMuted || $0.userID == startUserID }
            let ordered = active.filter { !$0.isFullyViewed }.sorted { $0.latestDate > $1.latestDate } + active.filter(\.isFullyViewed).sorted { $0.latestDate > $1.latestDate }
            userIDs = ordered.map(\.userID)
            userIndex = userIDs.firstIndex(of: startUserID) ?? 0
            if let story = store.stories.first(where: { $0.userID == startUserID }) {
                itemIndex = story.items.firstIndex { !story.viewedItemIDs.contains($0.id) } ?? 0
            }
        }
    }

    private func run() async {
        progress = 0
        if let id = currentUserID, id != Me.id, let item = currentItem {
            store.markStatusViewed(userID: id, itemID: item.id)
        }
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(40))
            guard !Task.isCancelled else { return }
            if isPaused || showViewers { continue }
            progress += 0.04 / itemDuration
            if progress >= 1 {
                next()
                return
            }
        }
    }

    private func next() {
        if itemIndex + 1 < items.count {
            withAnimation(.easeInOut(duration: 0.2)) { itemIndex += 1 }
        } else if userIndex + 1 < userIDs.count {
            withAnimation(.easeInOut(duration: 0.25)) {
                userIndex += 1
                itemIndex = 0
            }
        } else {
            close()
        }
    }

    private func previous() {
        if progress > 0.25 || (itemIndex == 0 && userIndex == 0) {
            progress = 0
            let current = itemIndex
            itemIndex = current
            Task { await run() }
            return
        }
        if itemIndex > 0 {
            withAnimation { itemIndex -= 1 }
        } else if userIndex > 0 {
            withAnimation {
                userIndex -= 1
                itemIndex = max(0, items.count - 1)
            }
        }
    }

    private func sendReply(to userID: String, item: StatusItem) {
        let text = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        store.replyToStatus(userID: userID, item: item, text: text)
        reply = ""
        replyFocused = false
    }

    private func close() {
        withAnimation(.smooth) { router.viewingStatusUserID = nil }
    }
}

struct StatusContent: View {
    let item: StatusItem

    var body: some View {
        switch item.kind {
        case .text(let text, let background):
            ZStack {
                Theme.statusBackground(background)
                Text(text)
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(40)
                    .frame(maxWidth: 640)
            }
        case .photo(let media, _):
            ZStack {
                MediaView(media: media)
                    .blur(radius: 40)
                    .opacity(0.6)
                MediaView(media: media)
                    .aspectRatio(media.aspectRatio, contentMode: .fit)
                    .clipped()
            }
        }
    }
}

struct StatusComposer: View {
    @Environment(ChatStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var background = 0
    @State private var photo: MockArtwork?
    @State private var caption = ""
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            if let photo {
                Color.black.ignoresSafeArea()
                ArtworkView(artwork: photo)
                    .aspectRatio(3 / 4, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: 16))
                    .padding(.vertical, 80)
            } else {
                Theme.statusBackground(background)
                    .ignoresSafeArea()
                    .animation(.smooth, value: background)
                TextField("Share a thought", text: $text, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                    .focused($focused)
                    .padding(40)
            }
        }
        .overlay(alignment: .top) {
            HStack {
                GlassIconButton(symbol: "xmark", label: "Cancel") { dismiss() }
                Spacer()
                GlassEffectContainer(spacing: 8) {
                    HStack(spacing: 8) {
                        if photo == nil {
                            GlassIconButton(symbol: "paintpalette", label: "Change color") {
                                background = (background + 1) % Theme.statusBackgrounds.count
                            }
                        }
                        GlassIconButton(symbol: photo == nil ? "photo" : "textformat", label: photo == nil ? "Photo story" : "Text status") {
                            withAnimation(.smooth) {
                                photo = photo == nil ? MockArtwork.allCases.randomElement() : nil
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .overlay(alignment: .bottom) {
            HStack(spacing: 10) {
                if photo != nil {
                    TextField("Add a caption…", text: $caption)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .glassEffect(.regular, in: .capsule)
                } else {
                    Label("Visible to contacts · 24h", systemImage: "person.2.fill")
                        .font(.footnote.weight(.medium))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .glassEffect(.clear, in: .capsule)
                    Spacer()
                }
                Button {
                    if let photo {
                        store.postStatus(.photo(MediaAttachment(artwork: photo, aspectRatio: 3 / 4), caption: caption.isEmpty ? nil : caption))
                    } else {
                        store.postStatus(.text(text.trimmingCharacters(in: .whitespacesAndNewlines), background: background))
                    }
                    dismiss()
                } label: {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .controlSize(.large)
                .tint(Theme.brand)
                .disabled(photo == nil && text.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityLabel("Share story")
            }
            .padding(16)
        }
        .environment(\.colorScheme, .dark)
        .onAppear { focused = true }
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 640)
        #endif
    }
}
