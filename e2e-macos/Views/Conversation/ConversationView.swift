import SwiftUI

enum ConversationRow: Identifiable {
    case encryption
    case day(Date)
    case unread(Int)
    case system(Message)
    case message(Message, first: Bool, last: Bool)
    case typing([String])

    var id: String {
        switch self {
        case .encryption: "encryption"
        case .day(let date): "day-\(Int(date.timeIntervalSince1970))"
        case .unread: "unread"
        case .system(let message): message.id.uuidString
        case .message(let message, _, _): message.id.uuidString
        case .typing: "typing"
        }
    }
}

struct ConversationView: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(AppSettings.self) private var settings
    @Environment(\.layoutMode) private var layout
    let chatID: String

    @State private var draft = ""
    @State private var replyingTo: UUID?
    @State private var editing: UUID?
    @State private var isSearching = false
    @State private var searchQuery = ""
    @State private var searchIndex = 0
    @State private var unreadAnchorID: UUID?
    @State private var isNearBottom = true
    @State private var newMessagesBelow = 0
    @State private var flashingID: UUID?
    @State private var containerWidth: CGFloat = 400
    @State private var confirmation: ChatConfirmation?
    @FocusState private var composerFocused: Bool

    enum ChatConfirmation: Identifiable {
        case clear, delete, block, leave
        var id: Self { self }
    }

    var body: some View {
        if let chat = store.chat(chatID) {
            content(chat)
        } else {
            EmptyStateView(symbol: "bubble.left.and.exclamationmark.bubble.right", title: "Chat unavailable", message: "This chat was deleted.")
        }
    }

    private var maxBubbleWidth: CGFloat {
        min(containerWidth - 120, containerWidth * (layout == .compact ? 0.8 : 0.66), 560)
    }

    private var searchHits: [SearchHit] {
        store.searchMessages(searchQuery, in: chatID)
    }

    @ViewBuilder
    private func content(_ chat: Chat) -> some View {
        ScrollViewReader { proxy in
            messageList(chat, proxy: proxy)
                .safeAreaBar(edge: .top) {
                    if isSearching {
                        searchBar(proxy: proxy)
                    }
                }
                .safeAreaBar(edge: .bottom) {
                    bottomBar(chat, proxy: proxy)
                }
                .onChange(of: router.focusMessageID) { _, newValue in
                    if let newValue { focus(on: newValue, proxy: proxy) }
                }
                .onAppear {
                    if let focus = router.focusMessageID {
                        Task {
                            try? await Task.sleep(for: .milliseconds(250))
                            self.focus(on: focus, proxy: proxy)
                        }
                    }
                }
        }
        .background {
            ChatWallpaperView()
                .ignoresSafeArea()
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { containerWidth = $0 }
        .modifier(ConversationChrome(chat: chat, isSearching: $isSearching, menu: { chatMenu(chat) }))
        .onAppear {
            unreadAnchorID = chat.unreadCount > 0 ? chat.firstUnreadMessageID : nil
            draft = chat.draft
            store.markRead(chatID)
            store.clearUnreadMarker(chatID)
            if Platform.isMac { composerFocused = true }
        }
        .onDisappear {
            store.setDraft(editing == nil ? draft : "", for: chatID)
        }
        .confirmationDialog(confirmationTitle(chat), isPresented: Binding(get: { confirmation != nil }, set: { if !$0 { confirmation = nil } }), titleVisibility: .visible, presenting: confirmation) { kind in
            switch kind {
            case .clear:
                Button("Clear all messages", role: .destructive) { store.clearChat(chatID) }
            case .delete:
                Button("Delete chat", role: .destructive) { store.deleteChat(chatID) }
            case .block:
                Button(chat.isBlocked ? "Unblock" : "Block", role: chat.isBlocked ? nil : .destructive) { store.toggleBlock(chatID) }
            case .leave:
                Button("Exit group", role: .destructive) { store.leaveGroup(chatID) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { kind in
            switch kind {
            case .clear: Text("Saved messages will be kept.")
            case .delete: Text("This chat will be removed from all your devices.")
            case .block: Text(chat.isBlocked ? "You'll be able to send and receive messages again." : "Blocked contacts will no longer be able to call you or send you messages.")
            case .leave: Text("Only group admins will be notified that you left the group.")
            }
        }
    }

    private func confirmationTitle(_ chat: Chat) -> String {
        switch confirmation {
        case .clear: "Clear this chat?"
        case .delete: "Delete this chat?"
        case .block: chat.isBlocked ? "Unblock \(store.title(for: chat))?" : "Block \(store.title(for: chat))?"
        case .leave: "Exit \"\(store.title(for: chat))\"?"
        case nil: ""
        }
    }

    // MARK: - Messages

    private func rows(for chat: Chat) -> [ConversationRow] {
        var rows: [ConversationRow] = [.encryption]
        let calendar = Calendar.current
        let messages = chat.messages
        let unreadCount = unreadAnchorID.map { anchor in
            messages.drop { $0.id != anchor }.filter { !$0.isOutgoing }.count
        } ?? 0

        for (index, message) in messages.enumerated() {
            let previous = index > 0 ? messages[index - 1] : nil
            let next = index + 1 < messages.count ? messages[index + 1] : nil
            if previous == nil || !calendar.isDate(previous!.date, inSameDayAs: message.date) {
                rows.append(.day(message.date))
            }
            if message.id == unreadAnchorID, unreadCount > 0 {
                rows.append(.unread(unreadCount))
            }
            if message.content.isSystem {
                rows.append(.system(message))
                continue
            }
            let first = previous.map { !continues($0, into: message) } ?? true
            let last = next.map { !continues(message, into: $0) } ?? true
            rows.append(.message(message, first: first || message.id == unreadAnchorID, last: last))
        }
        if let typers = store.typing[chat.id], !typers.isEmpty {
            rows.append(.typing(typers))
        }
        return rows
    }

    private func continues(_ previous: Message, into message: Message) -> Bool {
        previous.senderID == message.senderID
            && !previous.content.isSystem
            && message.date.timeIntervalSince(previous.date) < 300
            && Calendar.current.isDate(previous.date, inSameDayAs: message.date)
    }

    private func messageList(_ chat: Chat, proxy: ScrollViewProxy) -> some View {
        let currentHit = searchHits.indices.contains(searchIndex) ? searchHits[searchIndex].message.id : nil
        return ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(rows(for: chat)) { row in
                    rowView(row, chat: chat, currentHit: currentHit, proxy: proxy)
                        .id(row.id)
                }
                Color.clear.frame(height: 4).id("bottom")
            }
            .padding(.vertical, 8)
            .frame(maxWidth: 980)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.bottom)
        .scrollDismissesKeyboard(.interactively)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.visibleRect.maxY >= geometry.contentSize.height - 120
        } action: { _, nearBottom in
            isNearBottom = nearBottom
            if nearBottom { newMessagesBelow = 0 }
        }
        .onChange(of: chat.messages.last?.id) { oldValue, _ in
            guard oldValue != nil, let last = chat.messages.last else { return }
            if last.isOutgoing || isNearBottom {
                withAnimation(.snappy) { proxy.scrollTo("bottom", anchor: .bottom) }
            } else {
                newMessagesBelow += 1
            }
        }
        .onChange(of: store.isTyping(in: chatID)) { _, typing in
            if typing, isNearBottom {
                withAnimation(.snappy) { proxy.scrollTo("bottom", anchor: .bottom) }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if !isNearBottom {
                Button {
                    withAnimation(.snappy) { proxy.scrollTo("bottom", anchor: .bottom) }
                    newMessagesBelow = 0
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 22, height: 22)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.large)
                .overlay(alignment: .topLeading) {
                    if newMessagesBelow > 0 {
                        UnreadBadge(count: newMessagesBelow)
                            .offset(x: -6, y: -8)
                    }
                }
                .padding(16)
                .transition(.scale.combined(with: .opacity))
                .accessibilityLabel("Scroll to latest message")
            }
        }
        .animation(.snappy, value: isNearBottom)
    }

    @ViewBuilder
    private func rowView(_ row: ConversationRow, chat: Chat, currentHit: UUID?, proxy: ScrollViewProxy) -> some View {
        switch row {
        case .encryption:
            EncryptionNotice(isGroup: chat.isGroup)
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
        case .day(let date):
            Text(Formatters.daySeparator(date))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Capsule().fill(Theme.surface))
                .padding(.vertical, 10)
                .accessibilityAddTraits(.isHeader)
        case .unread(let count):
            Text("\(count) unread message\(count == 1 ? "" : "s")")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 14)
                .padding(.vertical, 5)
                .background(Capsule().fill(Theme.surface))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(Theme.accent.opacity(0.06))
                .padding(.vertical, 6)
        case .system(let message):
            SystemMessageChip(message: message, chat: chat)
                .padding(.vertical, 6)
                .padding(.horizontal, 30)
        case .message(let message, let first, let last):
            MessageRow(
                message: message,
                chat: chat,
                isFirstInRun: first,
                isLastInRun: last,
                maxBubbleWidth: maxBubbleWidth,
                highlight: isSearching ? searchQuery : nil,
                isFlashing: flashingID == message.id || currentHit == message.id,
                actions: actions(for: chat, proxy: proxy)
            )
        case .typing(let typers):
            TypingIndicatorRow(chat: chat, userIDs: typers)
        }
    }

    private func actions(for chat: Chat, proxy: ScrollViewProxy) -> MessageActions {
        MessageActions(
            reply: { message in
                editing = nil
                replyingTo = message.id
                composerFocused = true
            },
            react: { message, emoji in
                store.react(emoji, to: message.id, in: chatID)
            },
            forward: { message in
                router.sheet = .forward(chatID: chatID, messageID: message.id)
            },
            edit: { message in
                replyingTo = nil
                editing = message.id
                draft = message.content.plainText
                composerFocused = true
            },
            info: { message in
                router.sheet = .messageInfo(chatID: chatID, messageID: message.id)
            },
            deleteForMe: { message in
                store.deleteForMe(message.id, in: chatID)
            },
            deleteForEveryone: { message in
                store.deleteForEveryone(message.id, in: chatID)
            },
            jumpTo: { id in
                focus(on: id, proxy: proxy)
            },
            openImage: { message in
                withAnimation(.smooth) {
                    router.imageViewer = ImageViewerItem(chatID: chatID, messageID: message.id)
                }
            }
        )
    }

    private func focus(on messageID: UUID, proxy: ScrollViewProxy) {
        withAnimation(.snappy) {
            proxy.scrollTo(messageID.uuidString, anchor: .center)
        }
        withAnimation(.easeIn(duration: 0.2)) { flashingID = messageID }
        router.focusMessageID = nil
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            withAnimation(.easeOut(duration: 0.4)) {
                if flashingID == messageID { flashingID = nil }
            }
        }
    }

    // MARK: - Bars

    private func searchBar(proxy: ScrollViewProxy) -> some View {
        HStack(spacing: 8) {
            GlassSearchField(text: $searchQuery, prompt: "Search in chat")
                .onChange(of: searchQuery) { _, _ in
                    searchIndex = 0
                    if let hit = searchHits.first {
                        withAnimation(.snappy) { proxy.scrollTo(hit.message.id.uuidString, anchor: .center) }
                    }
                }
            if !searchQuery.isEmpty {
                Text(searchHits.isEmpty ? "No results" : "\(searchIndex + 1) of \(searchHits.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
            GlassEffectContainer(spacing: 6) {
                HStack(spacing: 6) {
                    GlassIconButton(symbol: "chevron.up", label: "Older match") {
                        guard !searchHits.isEmpty else { return }
                        searchIndex = min(searchIndex + 1, searchHits.count - 1)
                        withAnimation(.snappy) { proxy.scrollTo(searchHits[searchIndex].message.id.uuidString, anchor: .center) }
                    }
                    .disabled(searchIndex + 1 >= searchHits.count)
                    GlassIconButton(symbol: "chevron.down", label: "Newer match") {
                        guard !searchHits.isEmpty else { return }
                        searchIndex = max(searchIndex - 1, 0)
                        withAnimation(.snappy) { proxy.scrollTo(searchHits[searchIndex].message.id.uuidString, anchor: .center) }
                    }
                    .disabled(searchIndex == 0)
                    GlassIconButton(symbol: "xmark", label: "Close search") {
                        withAnimation(.snappy) {
                            isSearching = false
                            searchQuery = ""
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private func bottomBar(_ chat: Chat, proxy: ScrollViewProxy) -> some View {
        if chat.isBlocked {
            Button {
                confirmation = .block
            } label: {
                Text("You blocked this contact. Tap to unblock.")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .capsule)
            .padding(12)
        } else if chat.hasLeft {
            Text("You can't send messages to this group because you're no longer a participant.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(16)
                .glassEffect(.regular, in: .rect(cornerRadius: 24))
                .padding(12)
        } else {
            ComposerBar(
                chat: chat,
                draft: $draft,
                replyingTo: $replyingTo,
                editing: $editing,
                focused: $composerFocused
            )
        }
    }

    @ViewBuilder
    private func chatMenu(_ chat: Chat) -> some View {
        Button {
            router.showInfo(for: chatID)
        } label: {
            Label(chat.isGroup ? "Group info" : "Contact info", systemImage: "info.circle")
        }
        Button {
            withAnimation(.snappy) { isSearching = true }
        } label: {
            Label("Search", systemImage: "magnifyingglass")
        }
        Button {
            router.sheet = .mediaGallery(chatID: chatID)
        } label: {
            Label("Media, links and docs", systemImage: "photo.on.rectangle")
        }
        Button {
            router.openStarred(chatID: chatID)
        } label: {
            Label("Saved messages", systemImage: "bookmark")
        }
        Divider()
        Button {
            store.toggleMute(chatID)
        } label: {
            Label(chat.isMuted ? "Unmute notifications" : "Mute notifications", systemImage: chat.isMuted ? "bell" : "bell.slash")
        }
        Menu {
            Picker("Disappearing messages", selection: Binding(get: { chat.disappearingTimer }, set: { store.setDisappearing($0, for: chatID) })) {
                ForEach(DisappearingTimer.allCases) { timer in
                    Text(timer.title).tag(timer)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Label("Disappearing messages", systemImage: "timer")
        }
        Button {
            store.toggleFavorite(chatID)
        } label: {
            Label(chat.isFavorite ? "Remove from Favorites" : "Add to Favorites", systemImage: chat.isFavorite ? "heart.slash" : "heart")
        }
        Divider()
        Button {
            confirmation = .clear
        } label: {
            Label("Clear chat", systemImage: "eraser")
        }
        if chat.isGroup {
            if !chat.hasLeft {
                Button(role: .destructive) {
                    confirmation = .leave
                } label: {
                    Label("Exit group", systemImage: "rectangle.portrait.and.arrow.right")
                }
            }
        } else {
            Button(role: chat.isBlocked ? nil : .destructive) {
                confirmation = .block
            } label: {
                Label(chat.isBlocked ? "Unblock" : "Block", systemImage: "nosign")
            }
        }
        Button(role: .destructive) {
            confirmation = .delete
        } label: {
            Label("Delete chat", systemImage: "trash")
        }
    }
}

/// Conversation chrome built from system toolbar items, which SwiftUI renders as Liquid Glass.
private struct ConversationChrome<MenuContent: View>: ViewModifier {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.layoutMode) private var layout
    let chat: Chat
    @Binding var isSearching: Bool
    @ViewBuilder var menu: () -> MenuContent

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .hideTabBar()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        menu()
                    } label: {
                        ConversationTitle(chat: chat, avatarSize: 34)
                            .frame(width: layout == .compact ? 150 : 220, alignment: .leading)
                    } primaryAction: {
                        router.showInfo(for: chat.id)
                    }
                    .menuIndicator(.hidden)
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(store.title(for: chat)), \(store.subtitle(for: chat))")
                    .accessibilityHint("Shows chat info. Touch and hold for more options.")
                }
                .sharedBackgroundVisibility(.hidden)
                ToolbarItemGroup(placement: .topBarTrailing) {
                    callButtons
                }
                if layout == .regular {
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        searchButton
                        Menu {
                            menu()
                        } label: {
                            Label("Chat options", systemImage: "ellipsis")
                        }
                    }
                }
            }
        #else
        content
            .navigationTitle(store.title(for: chat))
            .navigationSubtitle(store.subtitle(for: chat))
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    callButtons
                }
                ToolbarSpacer(.fixed, placement: .primaryAction)
                ToolbarItemGroup(placement: .primaryAction) {
                    searchButton
                    Button {
                        router.showInfo(for: chat.id)
                    } label: {
                        Label(chat.isGroup ? "Group info" : "Contact info", systemImage: "info.circle")
                    }
                    .help(chat.isGroup ? "Group info" : "Contact info")
                    Menu {
                        menu()
                    } label: {
                        Label("Chat options", systemImage: "ellipsis")
                    }
                    .help("Chat options")
                }
            }
        #endif
    }

    @ViewBuilder
    private var callButtons: some View {
        Button {
            store.startCall(in: chat.id, video: true)
        } label: {
            Label("Video call", systemImage: "video")
        }
        .help("Video call")
        Button {
            store.startCall(in: chat.id, video: false)
        } label: {
            Label("Voice call", systemImage: "phone")
        }
        .help("Voice call")
    }

    private var searchButton: some View {
        Button {
            withAnimation(.snappy) { isSearching.toggle() }
        } label: {
            Label("Search in chat", systemImage: "magnifyingglass")
        }
        .help("Search in chat")
    }
}

struct ConversationTitle: View {
    @Environment(ChatStore.self) private var store
    let chat: Chat
    var avatarSize: CGFloat = 38

    var body: some View {
        HStack(spacing: 10) {
            ChatAvatar(chat: chat, size: avatarSize)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(store.title(for: chat))
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    if store.directContact(of: chat)?.isVerified == true {
                        VerifiedBadge(size: 13)
                    }
                    if chat.disappearingTimer != .off {
                        Image(systemName: "timer")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(store.subtitle(for: chat))
                    .font(.caption)
                    .foregroundStyle(store.isTyping(in: chat.id) || store.subtitle(for: chat) == "online" ? Theme.online : .secondary)
                    .lineLimit(1)
                    .contentTransition(.opacity)
                    .animation(.easeInOut, value: store.subtitle(for: chat))
            }
        }
    }
}

struct EncryptionNotice: View {
    var isGroup: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.shield.fill")
                .foregroundStyle(Theme.accent)
            Text(isGroup ? "This group is end-to-end encrypted. Nobody outside it, not even wha2at, can read along." : "End-to-end encrypted. Nobody outside this chat, not even wha2at, can read along.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
        }
        .font(.caption)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .frame(maxWidth: 440)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .combine)
    }
}

struct SystemMessageChip: View {
    @Environment(ChatStore.self) private var store
    let message: Message
    let chat: Chat

    var body: some View {
        Text(message.content.previewText)
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
            .frame(maxWidth: .infinity)
    }
}

struct TypingIndicatorRow: View {
    let chat: Chat
    let userIDs: [String]

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            if chat.isGroup, let first = userIDs.first {
                ContactAvatar(contactID: first, size: 28)
            }
            TypingDots()
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .bubbleBackground(isOutgoing: false, shape: BubbleShape(isOutgoing: false))
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
        .accessibilityLabel("Typing")
    }
}

struct TypingDots: View {
    var body: some View {
        TimelineView(.animation) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: 4) {
                ForEach(0..<3) { index in
                    let phase = sin(time * 6 - Double(index) * 0.8)
                    Circle()
                        .fill(Color.secondary)
                        .frame(width: 7, height: 7)
                        .opacity(0.4 + 0.6 * max(0, phase))
                        .offset(y: -3 * max(0, phase))
                }
            }
        }
        .frame(height: 12)
    }
}

