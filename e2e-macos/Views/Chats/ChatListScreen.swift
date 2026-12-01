import SwiftUI

struct ChatListScreen: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.layoutMode) private var layout
    @State private var query = ""
    @State private var pendingDeletion: Chat?

    var body: some View {
        list
            .navigationTitle("Chats")
            .largeNavigationTitle()
            #if os(iOS)
            .searchable(text: $query, placement: layout == .compact ? .navigationBarDrawer(displayMode: .always) : .automatic, prompt: "Search chats and messages")
            #else
            .searchable(text: $query, prompt: "Search chats and messages")
            #endif
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    moreMenu
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        router.sheet = .newChat
                    } label: {
                        Label("New chat", systemImage: "square.and.pencil")
                    }
                    .help("New chat")
                }
            }
        .confirmationDialog(
            "Delete this chat?",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            titleVisibility: .visible,
            presenting: pendingDeletion
        ) { chat in
            Button("Delete chat", role: .destructive) { store.deleteChat(chat.id) }
            Button("Cancel", role: .cancel) {}
        } message: { chat in
            Text("Messages with \(store.title(for: chat)) will be removed from this device.")
        }
    }

    private var moreMenu: some View {
        Menu {
            Button {
                router.sheet = .newGroup
            } label: {
                Label("New group", systemImage: "person.2")
            }
            Button {
                router.sheet = .newContact
            } label: {
                Label("New contact", systemImage: "person.crop.circle.badge.plus")
            }
            Divider()
            Button {
                for chat in store.chats where chat.hasUnread { store.markRead(chat.id) }
            } label: {
                Label("Read all", systemImage: "checkmark.message")
            }
            Button {
                router.openStarred()
            } label: {
                Label("Saved messages", systemImage: "bookmark")
            }
            Button {
                router.openArchived()
            } label: {
                Label("Archived chats", systemImage: "archivebox")
            }
        } label: {
            Label("More options", systemImage: "ellipsis")
        }
        .help("More options")
    }

    private var filteredChats: [Chat] {
        store.inboxChats.filter { chat in
            switch router.chatFilter {
            case .all: true
            case .unread: chat.hasUnread
            case .favorites: chat.isFavorite
            case .groups: chat.isGroup
            }
        }
    }

    @ViewBuilder
    private var list: some View {
        @Bindable var router = router
        List {
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                filterBar
                    .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 8, trailing: 12))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)

                if !store.archivedChats.isEmpty, router.chatFilter == .all {
                    ArchivedRow(count: store.archivedChats.count, unread: store.archivedUnreadCount) {
                        router.openArchived()
                    }
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                }

                if filteredChats.isEmpty {
                    emptyFilterState
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }

                ForEach(filteredChats) { chat in
                    chatRow(chat)
                }

                encryptionFooter
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            } else {
                SearchResultsSection(query: query)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 10)
        .animation(.snappy, value: filteredChats.map(\.id))
    }

    private var filterBar: some View {
        @Bindable var router = router
        return ScrollView(.horizontal) {
            FilterBar(
                items: ChatListFilter.allCases,
                selection: $router.chatFilter,
                title: \.title,
                count: { $0 == .unread ? store.unreadChatsCount : 0 }
            )
        }
        .scrollIndicators(.hidden)
    }

    private var emptyFilterState: some View {
        VStack(spacing: 8) {
            Image(systemName: router.chatFilter == .favorites ? "heart" : router.chatFilter == .groups ? "person.3" : "checkmark.message")
                .font(.system(size: 30))
                .foregroundStyle(Theme.brand)
            Text(router.chatFilter == .unread ? "You're all caught up" : "No \(router.chatFilter.title.lowercased()) chats yet")
                .font(.headline)
            Button("View all chats") { withAnimation { router.chatFilter = .all } }
                .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    private var encryptionFooter: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.shield.fill")
            Text("Every chat is end-to-end encrypted")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
    }

    private func chatRow(_ chat: Chat) -> some View {
        let isSelected = layout == .regular && router.selectedChatID == chat.id
        return Button {
            router.openChat(chat.id)
        } label: {
            ChatRow(chat: chat)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets(top: 0, leading: layout == .regular ? 18 : 16, bottom: 0, trailing: layout == .regular ? 18 : 16))
        .listRowSeparator(.hidden)
        .listRowBackground(
            RoundedRectangle(cornerRadius: 18)
                .fill(isSelected ? Color.white.opacity(0.1) : .clear)
                .padding(.horizontal, 8)
        )
        .accessibilityIdentifier("chat-row-\(chat.id)")
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                store.toggleRead(chat.id)
            } label: {
                Label(chat.hasUnread ? "Read" : "Unread", systemImage: chat.hasUnread ? "checkmark.message.fill" : "message.badge.fill")
            }
            .tint(Color(hex: 0x1F7AEC))
            Button {
                store.togglePin(chat.id)
            } label: {
                Label(chat.isPinned ? "Unpin" : "Pin", systemImage: chat.isPinned ? "pin.slash.fill" : "pin.fill")
            }
            .tint(.gray)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button {
                store.toggleArchive(chat.id)
            } label: {
                Label("Archive", systemImage: "archivebox.fill")
            }
            .tint(Theme.brandDeep)
            Button {
                store.toggleMute(chat.id)
            } label: {
                Label(chat.isMuted ? "Unmute" : "Mute", systemImage: chat.isMuted ? "bell.fill" : "bell.slash.fill")
            }
            .tint(.orange)
        }
        .contextMenu {
            ChatContextMenu(chat: chat) { pendingDeletion = chat }
        }
    }
}

struct ChatContextMenu: View {
    @Environment(ChatStore.self) private var store
    let chat: Chat
    let onDelete: () -> Void

    var body: some View {
        Button {
            store.togglePin(chat.id)
        } label: {
            Label(chat.isPinned ? "Unpin" : "Pin", systemImage: chat.isPinned ? "pin.slash" : "pin")
        }
        Button {
            store.toggleRead(chat.id)
        } label: {
            Label(chat.hasUnread ? "Mark as read" : "Mark as unread", systemImage: chat.hasUnread ? "checkmark.message" : "message.badge")
        }
        Button {
            store.toggleMute(chat.id)
        } label: {
            Label(chat.isMuted ? "Unmute" : "Mute", systemImage: chat.isMuted ? "bell" : "bell.slash")
        }
        Button {
            store.toggleFavorite(chat.id)
        } label: {
            Label(chat.isFavorite ? "Remove from Favorites" : "Add to Favorites", systemImage: chat.isFavorite ? "heart.slash" : "heart")
        }
        Button {
            store.toggleArchive(chat.id)
        } label: {
            Label(chat.isArchived ? "Unarchive" : "Archive", systemImage: "archivebox")
        }
        Divider()
        Button {
            store.clearChat(chat.id)
        } label: {
            Label("Clear chat", systemImage: "eraser")
        }
        Button(role: .destructive, action: onDelete) {
            Label("Delete chat", systemImage: "trash")
        }
    }
}

struct ArchivedRow: View {
    let count: Int
    let unread: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: "archivebox.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 54)
                Text("Archived")
                    .font(.body.weight(.semibold))
                Spacer()
                if unread > 0 {
                    Text("\(unread)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.brand)
                } else {
                    Text("\(count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 6)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Archived, \(count) chats")
    }
}

struct ChatRow: View {
    @Environment(ChatStore.self) private var store
    @Environment(\.layoutMode) private var layout
    let chat: Chat

    var body: some View {
        HStack(spacing: 12) {
            ChatAvatar(chat: chat, size: 54, showsPresence: true)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(store.title(for: chat))
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                    if store.directContact(of: chat)?.isVerified == true {
                        VerifiedBadge(size: 13)
                    }
                    Spacer(minLength: 6)
                    Text(Formatters.chatListStamp(chat.lastActivity))
                        .font(.caption)
                        .foregroundStyle(chat.hasUnread && !chat.isMuted ? Theme.brand : .secondary)
                }
                HStack(alignment: .top, spacing: 6) {
                    preview
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 6) {
                        if chat.isMuted {
                            Image(systemName: "bell.slash.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if chat.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .rotationEffect(.degrees(45))
                        }
                        if chat.hasUnread {
                            UnreadBadge(count: chat.unreadCount, muted: chat.isMuted)
                        }
                    }
                    .padding(.top, 2)
                }
            }
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var preview: some View {
        let lines = layout == .compact ? 2 : 1
        if let typers = store.typing[chat.id], let first = typers.first {
            Text(chat.isGroup ? "\(store.name(for: first, short: true)) is typing…" : "typing…")
                .font(.subheadline)
                .foregroundStyle(Theme.brand)
                .lineLimit(1)
        } else if !chat.draft.isEmpty {
            Text("\(Text("Draft: ").foregroundStyle(Theme.danger))\(Text(chat.draft).foregroundStyle(.secondary))")
                .font(.subheadline)
                .lineLimit(lines)
        } else if let message = chat.lastMessage {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                if message.isOutgoing, !message.content.isSystem, !message.content.isDeleted {
                    ReceiptTicks(status: message.status, size: 14)
                }
                if let symbol = message.content.previewSymbol {
                    Image(systemName: symbol)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Group {
                    if chat.isGroup, !message.isOutgoing, !message.content.isSystem {
                        Text("\(Text("\(store.name(for: message.senderID, short: true)): ").foregroundStyle(.primary.opacity(0.8)))\(message.content.previewText)")
                    } else {
                        Text(message.content.previewText)
                    }
                }
                .italic(message.content.isDeleted)
                .lineLimit(lines)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        } else {
            Text(chat.isGroup ? "Group created" : "Tap to start chatting")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

struct SearchResultsSection: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    let query: String

    var body: some View {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let chats = store.chats.filter { store.title(for: $0).localizedCaseInsensitiveContains(trimmed) }
        let existingContactIDs = Set(store.chats.filter { !$0.isGroup }.compactMap(\.participantIDs.first))
        let contacts = store.sortedContacts.filter { $0.name.localizedCaseInsensitiveContains(trimmed) && !existingContactIDs.contains($0.id) }
        let hits = store.searchMessages(trimmed)

        if chats.isEmpty && contacts.isEmpty && hits.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                Text("No results for “\(trimmed)”")
                    .font(.headline)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 48)
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
        }

        if !chats.isEmpty {
            Section {
                ForEach(chats) { chat in
                    Button {
                        router.openChat(chat.id)
                    } label: {
                        ChatRow(chat: chat).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.clear)
                }
            } header: {
                Text("Chats")
            }
        }

        if !contacts.isEmpty {
            Section {
                ForEach(contacts) { contact in
                    Button {
                        router.openChat(store.chatID(forContact: contact.id))
                    } label: {
                        ContactRow(contact: contact)
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.clear)
                }
            } header: {
                Text("Contacts")
            }
        }

        if !hits.isEmpty {
            Section {
                ForEach(hits.prefix(40)) { hit in
                    Button {
                        router.openChat(hit.chatID, focusing: hit.message.id)
                    } label: {
                        MessageHitRow(hit: hit, query: trimmed)
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.clear)
                }
            } header: {
                Text("Messages")
            }
        }
    }
}

struct MessageHitRow: View {
    @Environment(ChatStore.self) private var store
    let hit: SearchHit
    var query: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                if let chat = store.chat(hit.chatID) {
                    Text(store.title(for: chat))
                        .font(.subheadline.weight(.semibold))
                    if chat.isGroup {
                        Text("· \(store.name(for: hit.message.senderID, short: true))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Text(Formatters.chatListStamp(hit.message.date))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if hit.message.isOutgoing { ReceiptTicks(status: hit.message.status, size: 13) }
                if let symbol = hit.message.content.previewSymbol {
                    Image(systemName: symbol).font(.caption).foregroundStyle(.secondary)
                }
                Text(RichText.make(hit.message.content.previewText, highlight: query))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
    }
}

struct ContactRow: View {
    let contact: Contact
    var subtitle: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            ContactAvatar(contactID: contact.id, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(contact.name)
                        .font(.body.weight(.medium))
                    if contact.isVerified { VerifiedBadge(size: 12) }
                }
                Text(subtitle ?? contact.about)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
    }
}

struct ArchivedChatsScreen: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.layoutMode) private var layout

    var body: some View {
        content
            .navigationTitle("Archived")
            .inlineNavigationTitle()
    }

    private var content: some View {
        List {
            Text("These chats stay archived when new messages are received.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            if store.archivedChats.isEmpty {
                EmptyStateView(symbol: "archivebox", title: "No archived chats", message: "Swipe left on a chat or use its menu to archive it.")
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            ForEach(store.archivedChats) { chat in
                Button {
                    router.openChat(chat.id)
                } label: {
                    ChatRow(chat: chat).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .listRowSeparator(.hidden)
                .listRowBackground(
                    RoundedRectangle(cornerRadius: 18)
                        .fill(layout == .regular && router.selectedChatID == chat.id ? Color.white.opacity(0.1) : .clear)
                        .padding(.horizontal, 8)
                )
                .swipeActions {
                    Button {
                        store.toggleArchive(chat.id)
                    } label: {
                        Label("Unarchive", systemImage: "tray.and.arrow.up.fill")
                    }
                    .tint(Theme.brandDeep)
                }
                .contextMenu {
                    ChatContextMenu(chat: chat) { store.deleteChat(chat.id) }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }
}
