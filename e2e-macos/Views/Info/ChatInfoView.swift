import SwiftUI

struct ChatInfoView: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.layoutMode) private var layout
    let chatID: String
    @State private var confirmation: Confirmation?

    enum Confirmation: Identifiable {
        case block, clear, delete, leave, report
        var id: Self { self }
    }

    var body: some View {
        if let chat = store.chat(chatID) {
            form(chat)
                .navigationTitle(chat.isGroup ? "Group info" : "Contact info")
                .inlineNavigationTitle()
                .toolbar {
                    if chat.isGroup && !chat.hasLeft {
                        ToolbarItem(placement: .primaryAction) {
                            Button("Edit") { router.sheet = .editGroup(chatID: chatID) }
                        }
                    }
                }
            .confirmationDialog(dialogTitle(chat), isPresented: Binding(get: { confirmation != nil }, set: { if !$0 { confirmation = nil } }), titleVisibility: .visible, presenting: confirmation) { kind in
                switch kind {
                case .block: Button(chat.isBlocked ? "Unblock" : "Block", role: chat.isBlocked ? nil : .destructive) { store.toggleBlock(chatID) }
                case .clear: Button("Clear chat", role: .destructive) { store.clearChat(chatID) }
                case .delete: Button("Delete chat", role: .destructive) { store.deleteChat(chatID) }
                case .leave: Button("Exit group", role: .destructive) { store.leaveGroup(chatID) }
                case .report: Button("Report", role: .destructive) { store.showToast("exclamationmark.bubble.fill", "Report sent. Thanks for keeping e2e-macos safe.") }
                }
                Button("Cancel", role: .cancel) {}
            }
        } else {
            EmptyStateView(symbol: "person.crop.circle.badge.questionmark", title: "Chat unavailable", message: "This chat no longer exists.")
        }
    }

    private func dialogTitle(_ chat: Chat) -> String {
        let name = store.title(for: chat)
        switch confirmation {
        case .block: return chat.isBlocked ? "Unblock \(name)?" : "Block \(name)?"
        case .clear: return "Clear this chat?"
        case .delete: return "Delete this chat?"
        case .leave: return "Exit \(name)?"
        case .report: return "Report \(name)?"
        case nil: return ""
        }
    }

    private func form(_ chat: Chat) -> some View {
        let contact = store.directContact(of: chat)
        let media = store.mediaMessages(in: chatID)
        return Form {
            Section {
                VStack(spacing: 10) {
                    if layout == .regular {
                        HStack {
                            Spacer()
                            Button {
                                router.infoChatID = nil
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.title2)
                                    .symbolRenderingMode(.hierarchical)
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Close info")
                        }
                    }
                    ChatAvatar(chat: chat, size: 110)
                    HStack(spacing: 6) {
                        Text(store.title(for: chat))
                            .font(.title2.weight(.bold))
                            .multilineTextAlignment(.center)
                        if contact?.isVerified == true { VerifiedBadge(size: 18) }
                    }
                    Text(chat.isGroup ? "Group · \(chat.participantIDs.count + 1) members" : contact?.phone ?? "")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if let contact, !contact.isBusiness {
                        Text(contact.isOnline ? "online" : Formatters.lastSeen(contact.lastSeen))
                            .font(.caption)
                            .foregroundStyle(contact.isOnline ? Theme.brand : .secondary)
                    }
                    Group {
                        HStack(spacing: 10) {
                            actionTile("Audio", symbol: "phone.fill") { store.startCall(in: chatID, video: false) }
                            actionTile("Video", symbol: "video.fill") { store.startCall(in: chatID, video: true) }
                            if chat.isGroup {
                                actionTile("Add", symbol: "person.badge.plus") { router.sheet = .addParticipants(chatID: chatID) }
                                    .disabled(chat.hasLeft)
                            } else {
                                actionTile(chat.isFavorite ? "Favorited" : "Favorite", symbol: chat.isFavorite ? "heart.fill" : "heart") { store.toggleFavorite(chatID) }
                            }
                            actionTile(chat.isMuted ? "Unmute" : "Mute", symbol: chat.isMuted ? "bell.slash.fill" : "bell.fill") { store.toggleMute(chatID) }
                        }
                    }
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .listRowBackground(Color.clear)
            }

            if chat.isGroup {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(chat.groupDescription.isEmpty ? "Add group description" : chat.groupDescription)
                            .foregroundStyle(chat.groupDescription.isEmpty ? Theme.brandDeep : .primary)
                        Text("Created \(chat.createdAt.formatted(date: .abbreviated, time: .omitted))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .onTapGesture { if !chat.hasLeft { router.sheet = .editGroup(chatID: chatID) } }
                }
            } else if let contact {
                Section("About") {
                    Text(contact.about)
                    if contact.isBusiness {
                        Label("This is an official business account", systemImage: "checkmark.seal.fill")
                            .font(.footnote)
                            .foregroundStyle(Theme.brandDeep)
                    }
                }
            }

            Section {
                Button {
                    router.sheet = .mediaGallery(chatID: chatID)
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Media, links and docs", systemImage: "photo.on.rectangle")
                            Spacer()
                            Text("\(media.count + store.documentMessages(in: chatID).count + store.linkMessages(in: chatID).count)")
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        if !media.isEmpty {
                            HStack(spacing: 6) {
                                ForEach(media.suffix(4)) { message in
                                    if case .image(let attachment, _) = message.content {
                                        MediaView(media: attachment)
                                            .frame(width: 66, height: 66)
                                            .clipShape(.rect(cornerRadius: 10))
                                    }
                                }
                            }
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                Button {
                    router.openStarred(chatID: chatID)
                } label: {
                    HStack {
                        Label("Saved messages", systemImage: "bookmark")
                        Spacer()
                        Text("\(store.starredMessages(in: chatID).count)")
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }

            Section {
                Toggle(isOn: Binding(get: { chat.isMuted }, set: { _ in store.toggleMute(chatID) })) {
                    Label("Mute notifications", systemImage: "bell.slash")
                }
                Picker(selection: Binding(get: { chat.disappearingTimer }, set: { store.setDisappearing($0, for: chatID) })) {
                    ForEach(DisappearingTimer.allCases) { Text($0.title).tag($0) }
                } label: {
                    Label("Disappearing messages", systemImage: "timer")
                }
                .pickerStyle(.menu)
                Toggle(isOn: Binding(get: { chat.isFavorite }, set: { _ in store.toggleFavorite(chatID) })) {
                    Label("Favorite", systemImage: "heart")
                }
                Button {
                    store.showToast("lock.shield.fill", "Security code verified ✓")
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Label("Encryption", systemImage: "lock.fill")
                        Text("Messages and calls are end-to-end encrypted. Tap to verify.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }

            if chat.isGroup {
                Section("\(chat.participantIDs.count + 1) members") {
                    if !chat.hasLeft {
                        Button {
                            router.sheet = .addParticipants(chatID: chatID)
                        } label: {
                            Label("Add members", systemImage: "person.badge.plus")
                                .foregroundStyle(Theme.brandDeep)
                        }
                        .buttonStyle(.plain)
                        Button {
                            Platform.copyToPasteboard("https://chat.example.com/\(chatID)")
                            store.showToast("link", "Invite link copied")
                        } label: {
                            Label("Invite via link", systemImage: "link")
                                .foregroundStyle(Theme.brandDeep)
                        }
                        .buttonStyle(.plain)
                    }
                    if !chat.hasLeft {
                        memberRow(id: Me.id, chat: chat)
                    }
                    ForEach(chat.participantIDs, id: \.self) { id in
                        memberRow(id: id, chat: chat)
                    }
                }
            } else if let contact {
                let groups = store.commonGroups(with: contact.id)
                if !groups.isEmpty {
                    Section("\(groups.count) group\(groups.count == 1 ? "" : "s") in common") {
                        ForEach(groups) { group in
                            Button {
                                router.openChat(group.id)
                            } label: {
                                HStack(spacing: 12) {
                                    ChatAvatar(chat: group, size: 36)
                                    VStack(alignment: .leading) {
                                        Text(store.title(for: group))
                                        Text(store.subtitle(for: group)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    Spacer()
                                }
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            Section {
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
                        Label(chat.isBlocked ? "Unblock \(store.title(for: chat))" : "Block \(store.title(for: chat))", systemImage: "nosign")
                    }
                }
                Button(role: .destructive) {
                    confirmation = .report
                } label: {
                    Label("Report \(chat.isGroup ? "group" : store.title(for: chat))", systemImage: "hand.thumbsdown")
                }
                Button(role: .destructive) {
                    confirmation = .delete
                } label: {
                    Label("Delete chat", systemImage: "trash")
                }
            }
            .foregroundStyle(Theme.danger)
        }
        .formStyle(.grouped)

    }

    private func actionTile(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.brandDeep)
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
            }
            .frame(width: 70, height: 58)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.surfaceRaised))
            .contentShape(.rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    @ViewBuilder
    private func memberRow(id: String, chat: Chat) -> some View {
        let isAdmin = chat.adminIDs.contains(id)
        HStack(spacing: 12) {
            ContactAvatar(contactID: id, size: 38)
            VStack(alignment: .leading, spacing: 1) {
                Text(id == Me.id ? "You" : store.name(for: id))
                    .font(.body.weight(.medium))
                Text(id == Me.id ? "Available" : store.contact(id)?.about ?? "")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if isAdmin {
                Text("Admin")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.brandDeep)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.accent.opacity(0.15)))
            }
        }
        .contentShape(.rect)
        .contextMenu {
            if id != Me.id {
                Button {
                    router.openChat(store.chatID(forContact: id))
                } label: {
                    Label("Message \(store.name(for: id, short: true))", systemImage: "message")
                }
                Button {
                    store.startCall(with: [id], video: false)
                } label: {
                    Label("Call", systemImage: "phone")
                }
                if chat.adminIDs.contains(Me.id) && !chat.hasLeft {
                    Button {
                        store.toggleAdmin(id, in: chatID)
                    } label: {
                        Label(isAdmin ? "Dismiss as admin" : "Make group admin", systemImage: "person.badge.shield.checkmark")
                    }
                    Button(role: .destructive) {
                        store.removeParticipant(id, from: chatID)
                    } label: {
                        Label("Remove from group", systemImage: "person.badge.minus")
                    }
                }
            }
        }
    }
}

struct ImageViewer: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    let item: ImageViewerItem
    @State private var currentID: UUID?
    @State private var scale: CGFloat = 1
    @State private var dragOffset: CGSize = .zero

    var body: some View {
        let media = store.mediaMessages(in: item.chatID)
        let selected = currentID ?? item.messageID
        ZStack {
            Color.black
                .opacity(1 - min(abs(dragOffset.height) / 400, 0.6))
                .ignoresSafeArea()
            if let index = media.firstIndex(where: { $0.id == selected }), case .image(let attachment, _) = media[index].content {
                MediaView(media: attachment)
                    .aspectRatio(attachment.aspectRatio, contentMode: .fit)
                    .clipped()
                    .scaleEffect(scale)
                    .offset(dragOffset)
                    .padding(.vertical, 70)
                    .id(media[index].id)
                    .transition(.opacity)
                    .gesture(MagnifyGesture().onChanged { scale = max(1, $0.magnification) }.onEnded { _ in withAnimation(.spring) { scale = 1 } })
                    .simultaneousGesture(DragGesture().onChanged { value in
                        if scale == 1 { dragOffset = value.translation }
                    }.onEnded { value in
                        if abs(value.translation.height) > 140, abs(value.translation.height) > abs(value.translation.width) {
                            close()
                        } else if value.translation.width < -80 {
                            step(media, from: index, by: 1)
                        } else if value.translation.width > 80 {
                            step(media, from: index, by: -1)
                        } else {
                            withAnimation(.spring) { dragOffset = .zero }
                        }
                    })
                HStack {
                    if index > 0 {
                        GlassIconButton(symbol: "chevron.left", label: "Previous photo") { step(media, from: index, by: -1) }
                    }
                    Spacer()
                    if index < media.count - 1 {
                        GlassIconButton(symbol: "chevron.right", label: "Next photo") { step(media, from: index, by: 1) }
                    }
                }
                .padding(.horizontal, 16)
                .environment(\.colorScheme, .dark)
            }
        }
        .overlay(alignment: .top) {
            if let message = media.first(where: { $0.id == selected }) {
                HStack(spacing: 12) {
                    GlassIconButton(symbol: "xmark", label: "Close") { close() }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(store.name(for: message.senderID))
                            .font(.headline)
                        Text(Formatters.relative(message.date))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    GlassEffectContainer(spacing: 8) {
                        HStack(spacing: 8) {
                            GlassIconButton(symbol: message.isStarred ? "bookmark.fill" : "bookmark", label: message.isStarred ? "Remove from saved" : "Save") {
                                store.toggleStar(message.id, in: item.chatID)
                            }
                            GlassIconButton(symbol: "arrowshape.turn.up.right", label: "Forward") {
                                close()
                                router.sheet = .forward(chatID: item.chatID, messageID: message.id)
                            }
                            GlassIconButton(symbol: "square.and.arrow.down", label: "Save") {
                                store.showToast("checkmark.circle.fill", "Saved to Photos")
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, Platform.isMac ? 18 : 8)
                .environment(\.colorScheme, .dark)
            }
        }
        .overlay(alignment: .bottom) {
            if let message = media.first(where: { $0.id == selected }), case .image(_, let caption) = message.content, let caption, !caption.isEmpty {
                Text(caption)
                    .font(.body)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .glassEffect(.regular, in: .rect(cornerRadius: 20))
                    .padding(24)
                    .environment(\.colorScheme, .dark)
            }
        }
        .onKeyPress(.escape) {
            close()
            return .handled
        }
    }

    private func close() {
        withAnimation(.smooth) { router.imageViewer = nil }
    }

    private func step(_ media: [Message], from index: Int, by delta: Int) {
        let target = index + delta
        guard media.indices.contains(target) else {
            withAnimation(.spring) { dragOffset = .zero }
            return
        }
        withAnimation(.smooth) {
            dragOffset = .zero
            currentID = media[target].id
        }
    }
}
