import SwiftUI
import Observation

struct InAppBanner: Identifiable, Equatable {
    let id = UUID()
    var chatID: String
    var senderID: String
    var title: String
    var subtitle: String
}

struct Toast: Identifiable, Equatable {
    let id = UUID()
    var symbol: String
    var text: String
}

@Observable
final class CallSession: Identifiable {
    enum Phase: Equatable {
        case incoming
        case calling
        case ringing
        case connected
        case ended(String)
    }

    let id = UUID()
    let participantIDs: [String]
    var isVideo: Bool
    var direction: CallDirection
    var phase: Phase
    var connectedAt: Date?
    var isMuted = false
    var isSpeakerOn = false
    var isCameraOn: Bool
    var isMinimized = false
    var isUsingFrontCamera = true

    init(participantIDs: [String], isVideo: Bool, direction: CallDirection) {
        self.participantIDs = participantIDs
        self.isVideo = isVideo
        self.direction = direction
        self.isCameraOn = isVideo
        self.phase = direction == .incoming ? .incoming : .calling
        self.isSpeakerOn = isVideo
    }

    var isActive: Bool {
        if case .ended = phase { return false }
        return true
    }
}

struct SearchHit: Identifiable, Hashable {
    var id: UUID { message.id }
    var chatID: String
    var message: Message
}

@Observable
final class ChatStore {
    var contacts: [String: Contact]
    var chats: [Chat]
    var stories: [StatusStory]
    var myStatusItems: [StatusItem] = []
    var channels: [Channel]
    var calls: [CallRecord]

    var typing: [String: [String]] = [:]
    var banner: InAppBanner?
    var toast: Toast?
    var activeCall: CallSession?
    var isConnected = true

    @ObservationIgnored let settings: AppSettings
    @ObservationIgnored let router: Router
    @ObservationIgnored private(set) var backend: MockBackend!
    @ObservationIgnored private var bannerTask: Task<Void, Never>?
    @ObservationIgnored private var toastTask: Task<Void, Never>?

    init(settings: AppSettings, router: Router) {
        self.settings = settings
        self.router = router
        let seed = SeedData.make()
        contacts = Dictionary(uniqueKeysWithValues: seed.contacts.map { ($0.id, $0) })
        chats = seed.chats
        stories = seed.stories
        channels = seed.channels
        calls = seed.calls
        myStatusItems = seed.myStatus
        backend = MockBackend(store: self)
    }

    func start() {
        backend.start()
    }

    // MARK: - Lookup

    func contact(_ id: String) -> Contact? { contacts[id] }

    var sortedContacts: [Contact] {
        contacts.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func chat(_ id: String) -> Chat? { chats.first { $0.id == id } }

    func chatIndex(_ id: String) -> Int? { chats.firstIndex { $0.id == id } }

    func name(for userID: String, short: Bool = false) -> String {
        if userID == Me.id { return "You" }
        guard let contact = contacts[userID] else { return "Unknown" }
        return short ? contact.firstName : contact.name
    }

    func title(for chat: Chat) -> String {
        switch chat.kind {
        case .group: chat.groupName ?? "Group"
        case .direct: chat.participantIDs.first.flatMap { contacts[$0]?.name } ?? "Unknown"
        }
    }

    func directContact(of chat: Chat) -> Contact? {
        guard chat.kind == .direct, let id = chat.participantIDs.first else { return nil }
        return contacts[id]
    }

    func message(_ id: UUID?, in chatID: String) -> Message? {
        guard let id, let chat = chat(chatID) else { return nil }
        return chat.messages.first { $0.id == id }
    }

    var inboxChats: [Chat] {
        chats.filter { !$0.isArchived }.sorted { Self.chatOrder($0, $1) }
    }

    var archivedChats: [Chat] {
        chats.filter(\.isArchived).sorted { $0.lastActivity > $1.lastActivity }
    }

    var archivedUnreadCount: Int {
        archivedChats.filter(\.hasUnread).count
    }

    var unreadChatsCount: Int {
        chats.filter { !$0.isArchived && $0.hasUnread }.count
    }

    var unseenStoriesCount: Int {
        stories.filter { !$0.isFullyViewed && !$0.isMuted }.count
    }

    var missedCallsCount: Int {
        calls.prefix(6).filter { $0.direction == .missed && Date.now.timeIntervalSince($0.date) < 86_400 }.count
    }

    static func chatOrder(_ lhs: Chat, _ rhs: Chat) -> Bool {
        if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
        return lhs.lastActivity > rhs.lastActivity
    }

    func subtitle(for chat: Chat) -> String {
        if let typers = typing[chat.id], !typers.isEmpty {
            if chat.isGroup {
                return "\(name(for: typers[0], short: true)) is typing…"
            }
            return "typing…"
        }
        switch chat.kind {
        case .group:
            if chat.hasLeft { return "You're no longer a participant" }
            let names = chat.participantIDs.compactMap { contacts[$0]?.firstName }
            return (names + ["You"]).joined(separator: ", ")
        case .direct:
            guard let contact = directContact(of: chat) else { return "" }
            if chat.isBlocked { return "Blocked" }
            if contact.isBusiness { return "Business account" }
            if contact.isOnline { return "online" }
            return Formatters.lastSeen(contact.lastSeen)
        }
    }

    func isTyping(in chatID: String) -> Bool {
        !(typing[chatID] ?? []).isEmpty
    }

    // MARK: - Messaging

    @discardableResult
    func send(_ content: MessageContent, to chatID: String, replyTo: UUID? = nil, forwarded: Bool = false) -> UUID? {
        guard let index = chatIndex(chatID) else { return nil }
        guard !chats[index].isBlocked, !chats[index].hasLeft else {
            showToast("nosign", chats[index].isBlocked ? "Unblock this contact to send a message" : "You can't send messages to this group")
            return nil
        }
        let message = Message(
            senderID: Me.id,
            date: .now,
            content: content,
            status: .sending,
            replyToID: replyTo,
            isForwarded: forwarded
        )
        withAnimation(.snappy) {
            chats[index].messages.append(message)
            chats[index].draft = ""
            chats[index].markedUnread = false
            if !settings.keepChatsArchived { chats[index].isArchived = false }
        }
        backend.deliver(messageID: message.id, in: chatID)
        return message.id
    }

    func sendText(_ text: String, to chatID: String, replyTo: UUID? = nil) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        send(.text(trimmed), to: chatID, replyTo: replyTo)
    }

    func updateMessage(_ messageID: UUID, in chatID: String, _ update: (inout Message) -> Void) {
        guard let chatIndex = chatIndex(chatID),
              let messageIndex = chats[chatIndex].messages.firstIndex(where: { $0.id == messageID }) else { return }
        update(&chats[chatIndex].messages[messageIndex])
    }

    func canEdit(_ message: Message) -> Bool {
        guard message.isOutgoing, Date.now.timeIntervalSince(message.date) < 15 * 60 else { return false }
        if case .text = message.content { return true }
        return false
    }

    func edit(_ messageID: UUID, in chatID: String, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        updateMessage(messageID, in: chatID) { message in
            message.content = .text(trimmed)
            message.isEdited = true
        }
    }

    func deleteForMe(_ messageID: UUID, in chatID: String) {
        guard let index = chatIndex(chatID) else { return }
        withAnimation(.snappy) {
            chats[index].messages.removeAll { $0.id == messageID }
        }
    }

    func deleteForEveryone(_ messageID: UUID, in chatID: String) {
        withAnimation(.snappy) {
            updateMessage(messageID, in: chatID) { message in
                message.content = .deleted
                message.reactions = [:]
                message.isStarred = false
                message.replyToID = nil
            }
        }
    }

    func toggleStar(_ messageID: UUID, in chatID: String) {
        var starred = false
        updateMessage(messageID, in: chatID) { message in
            message.isStarred.toggle()
            starred = message.isStarred
        }
        showToast(starred ? "bookmark.fill" : "bookmark.slash", starred ? "Message saved" : "Removed from saved")
    }

    func react(_ emoji: String, to messageID: UUID, in chatID: String, from userID: String = Me.id) {
        withAnimation(.bouncy) {
            updateMessage(messageID, in: chatID) { message in
                if message.reactions[userID] == emoji {
                    message.reactions[userID] = nil
                } else {
                    message.reactions[userID] = emoji
                }
            }
        }
        if userID == Me.id { Platform.haptic() }
    }

    func forward(_ messageID: UUID, from sourceChatID: String, to chatIDs: [String]) {
        guard let message = message(messageID, in: sourceChatID) else { return }
        for chatID in chatIDs {
            send(message.content, to: chatID, forwarded: true)
        }
        showToast("arrowshape.turn.up.right.fill", chatIDs.count == 1 ? "Message forwarded" : "Forwarded to \(chatIDs.count) chats")
    }

    func vote(option optionID: UUID, in messageID: UUID, chatID: String, voter: String = Me.id) {
        withAnimation(.snappy) {
            updateMessage(messageID, in: chatID) { message in
                guard case .poll(var poll) = message.content else { return }
                for index in poll.options.indices {
                    let isTarget = poll.options[index].id == optionID
                    if isTarget {
                        if poll.options[index].voterIDs.contains(voter) {
                            poll.options[index].voterIDs.removeAll { $0 == voter }
                        } else {
                            poll.options[index].voterIDs.append(voter)
                        }
                    } else if !poll.allowsMultipleAnswers {
                        poll.options[index].voterIDs.removeAll { $0 == voter }
                    }
                }
                message.content = .poll(poll)
            }
        }
    }

    func receive(_ message: Message, in chatID: String) {
        guard let index = chatIndex(chatID) else { return }
        let isOpen = router.currentChatID == chatID
        withAnimation(.snappy) {
            chats[index].messages.append(message)
            if !isOpen {
                if chats[index].unreadCount == 0 { chats[index].firstUnreadMessageID = message.id }
                chats[index].unreadCount += 1
                if chats[index].isArchived && !chats[index].isMuted && !settings.keepChatsArchived {
                    chats[index].isArchived = false
                }
            }
        }
        if !isOpen, !chats[index].isMuted, settings.inAppBanners, settings.messageNotifications {
            let chat = chats[index]
            let preview = settings.showPreviews ? message.content.previewText : "New message"
            let subtitle = chat.isGroup ? "\(name(for: message.senderID, short: true)): \(preview)" : preview
            showBanner(InAppBanner(chatID: chatID, senderID: message.senderID, title: title(for: chat), subtitle: subtitle))
        }
    }

    func setTyping(_ isTyping: Bool, userID: String, in chatID: String) {
        var current = typing[chatID] ?? []
        if isTyping {
            if !current.contains(userID) { current.append(userID) }
        } else {
            current.removeAll { $0 == userID }
        }
        withAnimation(.snappy) { typing[chatID] = current }
    }

    func setDraft(_ draft: String, for chatID: String) {
        guard let index = chatIndex(chatID), chats[index].draft != draft else { return }
        chats[index].draft = draft
    }

    // MARK: - Chat management

    func markRead(_ chatID: String) {
        guard let index = chatIndex(chatID) else { return }
        if chats[index].unreadCount != 0 || chats[index].markedUnread {
            chats[index].unreadCount = 0
            chats[index].markedUnread = false
        }
    }

    func clearUnreadMarker(_ chatID: String) {
        guard let index = chatIndex(chatID), chats[index].firstUnreadMessageID != nil else { return }
        chats[index].firstUnreadMessageID = nil
    }

    func toggleRead(_ chatID: String) {
        guard let index = chatIndex(chatID) else { return }
        if chats[index].hasUnread {
            chats[index].unreadCount = 0
            chats[index].markedUnread = false
        } else {
            chats[index].markedUnread = true
        }
    }

    func togglePin(_ chatID: String) {
        guard let index = chatIndex(chatID) else { return }
        if !chats[index].isPinned, chats.filter({ $0.isPinned && !$0.isArchived }).count >= 3 {
            showToast("pin.slash.fill", "You can only pin up to 3 chats")
            return
        }
        withAnimation(.snappy) { chats[index].isPinned.toggle() }
    }

    func toggleMute(_ chatID: String) {
        guard let index = chatIndex(chatID) else { return }
        chats[index].isMuted.toggle()
        showToast(chats[index].isMuted ? "bell.slash.fill" : "bell.fill", chats[index].isMuted ? "Chat muted" : "Chat unmuted")
    }

    func toggleArchive(_ chatID: String) {
        guard let index = chatIndex(chatID) else { return }
        withAnimation(.snappy) {
            chats[index].isArchived.toggle()
            if chats[index].isArchived { chats[index].isPinned = false }
        }
        showToast("archivebox.fill", chats[index].isArchived ? "Chat archived" : "Chat unarchived")
    }

    func toggleFavorite(_ chatID: String) {
        guard let index = chatIndex(chatID) else { return }
        chats[index].isFavorite.toggle()
        showToast(chats[index].isFavorite ? "heart.fill" : "heart.slash", chats[index].isFavorite ? "Added to Favorites" : "Removed from Favorites")
    }

    func toggleBlock(_ chatID: String) {
        guard let index = chatIndex(chatID) else { return }
        chats[index].isBlocked.toggle()
        let name = title(for: chats[index])
        chats[index].messages.append(Message(senderID: Me.id, date: .now, content: .system(chats[index].isBlocked ? "You blocked this contact. Tap to unblock." : "You unblocked this contact.")))
        showToast("nosign", chats[index].isBlocked ? "\(name) blocked" : "\(name) unblocked")
    }

    func clearChat(_ chatID: String) {
        guard let index = chatIndex(chatID) else { return }
        withAnimation(.snappy) {
            chats[index].messages.removeAll { !$0.isStarred }
            chats[index].unreadCount = 0
        }
        showToast("trash.fill", "Chat cleared")
    }

    func deleteChat(_ chatID: String) {
        router.closeChat(chatID)
        withAnimation(.snappy) { chats.removeAll { $0.id == chatID } }
        showToast("trash.fill", "Chat deleted")
    }

    func setDisappearing(_ timer: DisappearingTimer, for chatID: String) {
        guard let index = chatIndex(chatID), chats[index].disappearingTimer != timer else { return }
        chats[index].disappearingTimer = timer
        let text = timer == .off
            ? "You turned off disappearing messages."
            : "You turned on disappearing messages. New messages will disappear from this chat \(timer.title) after they're sent."
        withAnimation(.snappy) {
            chats[index].messages.append(Message(senderID: Me.id, date: .now, content: .system(text)))
        }
    }

    func leaveGroup(_ chatID: String) {
        guard let index = chatIndex(chatID) else { return }
        chats[index].hasLeft = true
        chats[index].messages.append(Message(senderID: Me.id, date: .now, content: .system("You left")))
        showToast("rectangle.portrait.and.arrow.right", "You left \(title(for: chats[index]))")
    }

    func updateGroup(_ chatID: String, name: String, description: String) {
        guard let index = chatIndex(chatID) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, trimmed != chats[index].groupName {
            chats[index].groupName = trimmed
            chats[index].messages.append(Message(senderID: Me.id, date: .now, content: .system("You changed the group name to \"\(trimmed)\"")))
        }
        if description != chats[index].groupDescription {
            chats[index].groupDescription = description
            chats[index].messages.append(Message(senderID: Me.id, date: .now, content: .system("You changed the group description")))
        }
    }

    func addParticipants(_ ids: [String], to chatID: String) {
        guard let index = chatIndex(chatID) else { return }
        let new = ids.filter { !chats[index].participantIDs.contains($0) }
        guard !new.isEmpty else { return }
        chats[index].participantIDs.append(contentsOf: new)
        let names = new.map { name(for: $0, short: true) }.joined(separator: ", ")
        chats[index].messages.append(Message(senderID: Me.id, date: .now, content: .system("You added \(names)")))
    }

    func removeParticipant(_ id: String, from chatID: String) {
        guard let index = chatIndex(chatID) else { return }
        chats[index].participantIDs.removeAll { $0 == id }
        chats[index].adminIDs.remove(id)
        chats[index].messages.append(Message(senderID: Me.id, date: .now, content: .system("You removed \(name(for: id, short: true))")))
    }

    func toggleAdmin(_ id: String, in chatID: String) {
        guard let index = chatIndex(chatID) else { return }
        if chats[index].adminIDs.contains(id) {
            chats[index].adminIDs.remove(id)
        } else {
            chats[index].adminIDs.insert(id)
        }
    }

    @discardableResult
    func createGroup(name: String, participantIDs: [String], paletteIndex: Int, symbol: String) -> String {
        let id = "group-\(UUID().uuidString.prefix(8))"
        var chat = Chat(id: id, kind: .group, participantIDs: participantIDs, groupName: name, groupPaletteIndex: paletteIndex, groupSymbol: symbol, adminIDs: [Me.id], createdAt: .now)
        chat.messages = [
            Message(senderID: Me.id, date: .now, content: .system("You created group \"\(name)\"")),
            Message(senderID: Me.id, date: .now, content: .system("You added \(participantIDs.map { self.name(for: $0, short: true) }.joined(separator: ", "))")),
        ]
        withAnimation(.snappy) { chats.append(chat) }
        backend.welcomeGroup(chatID: id)
        return id
    }

    func chatID(forContact contactID: String) -> String {
        if let existing = chats.first(where: { $0.kind == .direct && $0.participantIDs.first == contactID }) {
            if existing.isArchived, let index = chatIndex(existing.id) { chats[index].isArchived = false }
            return existing.id
        }
        let chat = Chat(id: "chat-\(contactID)", kind: .direct, participantIDs: [contactID], createdAt: .now)
        chats.append(chat)
        return chat.id
    }

    @discardableResult
    func addContact(name: String, phone: String) -> String {
        let id = "contact-\(UUID().uuidString.prefix(8))"
        contacts[id] = Contact(id: id, name: name, phone: phone, about: "New here 👋", paletteIndex: Int.random(in: 0..<Theme.avatarTones.count), isOnline: Bool.random(), lastSeen: .now.addingTimeInterval(-Double.random(in: 300...20_000)))
        showToast("person.crop.circle.badge.checkmark", "\(name) added to contacts")
        return id
    }

    func commonGroups(with contactID: String) -> [Chat] {
        chats.filter { $0.isGroup && $0.participantIDs.contains(contactID) }
    }

    // MARK: - Search

    func searchMessages(_ query: String, in chatID: String? = nil) -> [SearchHit] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard trimmed.count >= 2 else { return [] }
        var hits: [SearchHit] = []
        for chat in chats where chatID == nil || chat.id == chatID {
            for message in chat.messages where !message.content.isSystem {
                if message.content.plainText.localizedCaseInsensitiveContains(trimmed) {
                    hits.append(SearchHit(chatID: chat.id, message: message))
                }
            }
        }
        return hits.sorted { $0.message.date > $1.message.date }
    }

    func starredMessages(in chatID: String? = nil) -> [SearchHit] {
        chats
            .filter { chatID == nil || $0.id == chatID }
            .flatMap { chat in chat.messages.filter(\.isStarred).map { SearchHit(chatID: chat.id, message: $0) } }
            .sorted { $0.message.date > $1.message.date }
    }

    func mediaMessages(in chatID: String) -> [Message] {
        chat(chatID)?.messages.filter {
            if case .image = $0.content { return true }
            return false
        } ?? []
    }

    func documentMessages(in chatID: String) -> [Message] {
        chat(chatID)?.messages.filter {
            if case .document = $0.content { return true }
            return false
        } ?? []
    }

    func linkMessages(in chatID: String) -> [Message] {
        chat(chatID)?.messages.filter {
            if case .text(let text) = $0.content { return text.contains("http") || text.contains("www.") }
            return false
        } ?? []
    }

    // MARK: - Status

    func postStatus(_ kind: StatusItem.Kind) {
        withAnimation(.snappy) {
            myStatusItems.append(StatusItem(date: .now, kind: kind))
        }
        showToast("sparkles", "Story shared")
        backend.collectStatusViews()
    }

    func deleteMyStatus(_ itemID: UUID) {
        myStatusItems.removeAll { $0.id == itemID }
    }

    func markStatusViewed(userID: String, itemID: UUID) {
        guard let index = stories.firstIndex(where: { $0.userID == userID }) else { return }
        stories[index].viewedItemIDs.insert(itemID)
    }

    func toggleStatusMute(_ userID: String) {
        guard let index = stories.firstIndex(where: { $0.userID == userID }) else { return }
        withAnimation(.snappy) { stories[index].isMuted.toggle() }
    }

    func replyToStatus(userID: String, item: StatusItem, text: String) {
        let chatID = chatID(forContact: userID)
        let preview: String
        switch item.kind {
        case .text(let text, _): preview = text
        case .photo(_, let caption): preview = caption ?? "Photo"
        }
        send(.text("↩︎ Story: \"\(preview.prefix(40))\"\n\(text)"), to: chatID)
        showToast("paperplane.fill", "Reply sent")
    }

    // MARK: - Channels

    func toggleFollow(_ channelID: String) {
        guard let index = channels.firstIndex(where: { $0.id == channelID }) else { return }
        withAnimation(.snappy) {
            channels[index].isFollowing.toggle()
            channels[index].followers += channels[index].isFollowing ? 1 : -1
        }
    }

    func toggleChannelMute(_ channelID: String) {
        guard let index = channels.firstIndex(where: { $0.id == channelID }) else { return }
        channels[index].isMuted.toggle()
    }

    func reactToPost(_ postID: UUID, in channelID: String, emoji: String) {
        guard let index = channels.firstIndex(where: { $0.id == channelID }),
              let postIndex = channels[index].posts.firstIndex(where: { $0.id == postID }) else { return }
        withAnimation(.bouncy) {
            if let previous = channels[index].myReactions[postID] {
                channels[index].posts[postIndex].reactions[previous, default: 1] -= 1
                if previous == emoji {
                    channels[index].myReactions[postID] = nil
                    return
                }
            }
            channels[index].myReactions[postID] = emoji
            channels[index].posts[postIndex].reactions[emoji, default: 0] += 1
        }
    }

    // MARK: - Calls

    func startCall(with participantIDs: [String], video: Bool) {
        guard activeCall == nil else { return }
        let session = CallSession(participantIDs: participantIDs, isVideo: video, direction: .outgoing)
        withAnimation(.smooth) { activeCall = session }
        backend.connect(call: session)
    }

    func startCall(in chatID: String, video: Bool) {
        guard let chat = chat(chatID) else { return }
        if chat.isBlocked {
            showToast("nosign", "Unblock this contact to call")
            return
        }
        startCall(with: chat.participantIDs, video: video)
    }

    func acceptIncomingCall() {
        guard let call = activeCall, call.phase == .incoming else { return }
        call.phase = .connected
        call.connectedAt = .now
    }

    func endCall(reason: String = "Call ended") {
        guard let call = activeCall else { return }
        let duration = call.connectedAt.map { Date.now.timeIntervalSince($0) } ?? 0
        let direction: CallDirection
        switch call.direction {
        case .incoming: direction = call.connectedAt == nil ? .missed : .incoming
        default: direction = .outgoing
        }
        call.phase = .ended(call.connectedAt == nil && call.direction == .incoming ? "Call declined" : reason)
        withAnimation(.snappy) {
            calls.insert(CallRecord(participantIDs: call.participantIDs, date: .now, isVideo: call.isVideo, direction: direction, duration: duration), at: 0)
        }
        Task {
            try? await Task.sleep(for: .seconds(1.1))
            withAnimation(.smooth) {
                if self.activeCall?.id == call.id { self.activeCall = nil }
            }
        }
    }

    func deleteCallRecords(_ ids: Set<UUID>) {
        withAnimation(.snappy) { calls.removeAll { ids.contains($0.id) } }
    }

    // MARK: - Feedback

    func showBanner(_ banner: InAppBanner) {
        bannerTask?.cancel()
        withAnimation(.bouncy) { self.banner = banner }
        bannerTask = Task {
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation(.smooth) { self.banner = nil }
        }
    }

    func dismissBanner() {
        bannerTask?.cancel()
        withAnimation(.smooth) { banner = nil }
    }

    func showToast(_ symbol: String, _ text: String) {
        toastTask?.cancel()
        withAnimation(.bouncy) { toast = Toast(symbol: symbol, text: text) }
        toastTask = Task {
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            withAnimation(.smooth) { self.toast = nil }
        }
    }
}
