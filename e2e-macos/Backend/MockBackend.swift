import Foundation
import SwiftUI

/// A fake server. It acknowledges outgoing messages with realistic receipt timing,
/// produces typing indicators and replies, flips presence, sends unsolicited messages and rings for calls.
final class MockBackend {
    private unowned let store: ChatStore
    private var settings: AppSettings { store.settings }
    private var loops: [Task<Void, Never>] = []
    private var replyTasks: [String: Task<Void, Never>] = [:]
    private var started = false

    init(store: ChatStore) {
        self.store = store
    }

    func start() {
        guard !started else { return }
        started = true
        loops.append(Task { await presenceLoop() })
        loops.append(Task { await incomingLoop() })
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(for: .seconds(max(0.05, seconds)))
    }

    private func waitForNetwork() async {
        while settings.simulateOffline {
            await pause(0.4)
        }
    }

    // MARK: - Outgoing pipeline

    func deliver(messageID: UUID, in chatID: String) {
        Task {
            await waitForNetwork()
            await pause(settings.networkLatency * Double.random(in: 0.6...1.2))
            store.updateMessage(messageID, in: chatID) { $0.status = .sent }

            guard let chat = store.chat(chatID), !chat.isBlocked else { return }
            await pause(settings.networkLatency * 1.4 + Double.random(in: 0.2...0.8))
            await waitForNetwork()
            store.updateMessage(messageID, in: chatID) {
                $0.status = .delivered
                $0.deliveredAt = .now
            }

            if case .poll = store.message(messageID, in: chatID)?.content {
                scheduleVotes(for: messageID, in: chatID)
            }

            guard settings.autoReplies else { return }
            scheduleReply(to: messageID, in: chatID)
        }
    }

    private func markRead(_ messageID: UUID, in chatID: String) {
        guard settings.readReceipts || store.chat(chatID)?.isGroup == true else { return }
        store.updateMessage(messageID, in: chatID) {
            if $0.status < .read {
                $0.status = .read
                $0.readAt = .now
            }
        }
    }

    private func markAllRead(in chatID: String) {
        guard let chat = store.chat(chatID) else { return }
        for message in chat.messages where message.isOutgoing && message.status >= .sent && message.status < .read {
            markRead(message.id, in: chatID)
        }
    }

    private func scheduleReply(to messageID: UUID, in chatID: String) {
        replyTasks[chatID]?.cancel()
        replyTasks[chatID] = Task {
            guard let chat = store.chat(chatID), let message = store.message(messageID, in: chatID) else { return }
            guard let responderID = responder(for: chat), var responder = store.contact(responderID) else { return }

            await pause(Double.random(in: 0.8...1.8))
            guard !Task.isCancelled else { return }
            setOnline(responderID, true)
            markAllRead(in: chatID)

            if case .image = message.content, Bool.random() {
                await pause(0.6)
                store.react("😍", to: messageID, in: chatID, from: responderID)
            }

            let reply = ReplyBrain.reply(to: message.content, from: responder, in: chat, store: store)
            await pause(Double.random(in: 0.4...1.0))
            guard !Task.isCancelled else { return }
            store.setTyping(true, userID: responderID, in: chatID)
            await pause(min(4.5, 1.2 + Double(reply.plainText.count) * 0.03))
            store.setTyping(false, userID: responderID, in: chatID)
            guard !Task.isCancelled else { return }

            store.receive(Message(senderID: responderID, date: .now, content: reply, replyToID: Int.random(in: 0..<4) == 0 ? messageID : nil), in: chatID)
            if store.router.currentChatID == chatID { store.markRead(chatID) }

            await pause(Double.random(in: 6...14))
            responder = store.contact(responderID) ?? responder
            setOnline(responderID, false)
        }
    }

    private func responder(for chat: Chat) -> String? {
        if chat.isGroup {
            return chat.participantIDs.randomElement()
        }
        guard let id = chat.participantIDs.first else { return nil }
        return id
    }

    private func setOnline(_ userID: String, _ online: Bool) {
        guard var contact = store.contacts[userID] else { return }
        contact.isOnline = online
        if !online { contact.lastSeen = .now }
        store.contacts[userID] = contact
    }

    private func scheduleVotes(for messageID: UUID, in chatID: String) {
        Task {
            guard let chat = store.chat(chatID) else { return }
            for voter in chat.participantIDs.shuffled().prefix(4) {
                await pause(Double.random(in: 1.5...4))
                guard case .poll(let poll) = store.message(messageID, in: chatID)?.content,
                      let option = poll.options.randomElement() else { return }
                store.vote(option: option.id, in: messageID, chatID: chatID, voter: voter)
            }
        }
    }

    func welcomeGroup(chatID: String) {
        guard settings.autoReplies else { return }
        Task {
            await pause(2.5)
            guard let chat = store.chat(chatID), let member = chat.participantIDs.randomElement() else { return }
            store.setTyping(true, userID: member, in: chatID)
            await pause(2)
            store.setTyping(false, userID: member, in: chatID)
            store.receive(Message(senderID: member, date: .now, content: .text(["Ooh a new group 🎉", "Hi everyone! 👋", "Love this idea, count me in!", "Finally a group for this 😄"].randomElement()!)), in: chatID)
        }
    }

    // MARK: - Ambient activity

    private func presenceLoop() async {
        while !Task.isCancelled {
            await pause(Double.random(in: 8...16))
            guard let id = store.contacts.keys.filter({ !(store.contacts[$0]?.isBusiness ?? true) }).randomElement() else { continue }
            let isTalking = store.typing.values.contains { $0.contains(id) }
            guard !isTalking else { continue }
            setOnline(id, !(store.contacts[id]?.isOnline ?? false))
        }
    }

    private func incomingLoop() async {
        await pause(Double.random(in: 18...28))
        while !Task.isCancelled {
            if settings.randomIncomingMessages, !settings.simulateOffline {
                await deliverAmbientMessage()
            }
            await pause(Double.random(in: 40...75))
        }
    }

    private func deliverAmbientMessage() async {
        let candidates = store.chats.filter { !$0.isBlocked && !$0.hasLeft && !$0.isArchived && !(store.directContact(of: $0)?.isBusiness ?? false) }
        guard let chat = candidates.randomElement(), let senderID = responder(for: chat), let sender = store.contact(senderID) else { return }
        let content = ReplyBrain.ambient(from: sender, in: chat)
        setOnline(senderID, true)
        if store.router.currentChatID == chat.id {
            store.setTyping(true, userID: senderID, in: chat.id)
            await pause(2.2)
            store.setTyping(false, userID: senderID, in: chat.id)
        }
        store.receive(Message(senderID: senderID, date: .now, content: content), in: chat.id)
        if store.router.currentChatID == chat.id { store.markRead(chat.id) }
        await pause(10)
        setOnline(senderID, false)
    }

    func collectStatusViews() {
        Task {
            let viewers = store.sortedContacts.filter { !$0.isBusiness }.shuffled().prefix(6)
            for viewer in viewers {
                await pause(Double.random(in: 1.5...5))
                guard let index = store.myStatusItems.indices.last else { return }
                if !store.myStatusItems[index].viewerIDs.contains(viewer.id) {
                    store.myStatusItems[index].viewerIDs.append(viewer.id)
                }
            }
        }
    }

    // MARK: - Calls

    func connect(call: CallSession) {
        Task {
            await pause(1.2)
            guard store.activeCall?.id == call.id, call.isActive else { return }
            call.phase = .ringing
            await pause(Double.random(in: 2.5...4.0))
            guard store.activeCall?.id == call.id, call.isActive else { return }
            if let contact = call.participantIDs.first.flatMap({ store.contact($0) }), contact.isBusiness {
                store.endCall(reason: "Unavailable")
                return
            }
            withAnimation(.smooth) {
                call.phase = .connected
                call.connectedAt = .now
            }
        }
    }

    func simulateIncomingCall(video: Bool) {
        guard store.activeCall == nil else { return }
        guard let caller = store.sortedContacts.filter({ !$0.isBusiness }).randomElement() else { return }
        let session = CallSession(participantIDs: [caller.id], isVideo: video, direction: .incoming)
        withAnimation(.smooth) { store.activeCall = session }
        Task {
            await pause(25)
            if store.activeCall?.id == session.id, session.phase == .incoming {
                store.endCall(reason: "Missed call")
            }
        }
    }

    func simulateIncomingMessage() {
        Task { await deliverAmbientMessage() }
    }
}

enum ReplyBrain {
    static func reply(to content: MessageContent, from contact: Contact, in chat: Chat, store: ChatStore) -> MessageContent {
        if contact.isBusiness {
            return .text(businessReply(for: content.plainText))
        }
        switch content {
        case .image:
            return .text(["Wow, that's gorgeous 😍", "Where is this?!", "Send me the full res please 🙏", "Okay now I'm jealous", "Frame-worthy 🖼️"].randomElement()!)
        case .voice:
            return .text(["Haha just listened 😂", "Got it, thanks for the voice note!", "Can't listen right now, text me? 🙈", "Agreed with everything you said"].randomElement()!)
        case .document(let doc):
            return .text(["Thanks! I'll go through \(doc.name) tonight 📄", "Got the file 👍", "Perfect, that's exactly what I needed"].randomElement()!)
        case .location:
            return .text(["On my way! 🚗", "See you there in 15", "Ooh I know that place 👌"].randomElement()!)
        case .contact(let card):
            return .text("Thanks, I'll message \(card.name.split(separator: " ").first ?? "them") 🙌")
        case .poll:
            return .text(["Voted! 🗳️", "Tough one… voted", "Done ✅"].randomElement()!)
        case .text(let text):
            return .text(textReply(to: text.lowercased(), persona: contact.persona))
        default:
            return .text("👍")
        }
    }

    private static func textReply(to text: String, persona: Persona) -> String {
        if text.contains("hello") || text.contains("hi ") || text == "hi" || text.contains("hey") {
            return ["Heyy 👋 what's up?", "Hi! How are you doing?", "Hello hello 😄", "Hey! Long time no talk"].randomElement()!
        }
        if text.contains("thank") {
            return ["Anytime! 🙌", "No worries at all", "Of course ❤️", "You're welcome!"].randomElement()!
        }
        if text.contains("lunch") || text.contains("dinner") || text.contains("food") || text.contains("eat") {
            return ["I'm always down for food 🍜", "Yes!! Sushi?", "Only if we get dessert too 🍰"].randomElement()!
        }
        if text.contains("call") {
            return ["Sure, give me 5 min 📞", "Can we call later tonight?", "Calling you now"].randomElement()!
        }
        if text.contains("test") || text.contains("e2e") || text.contains("bug") {
            return ["Did the e2e suite pass? 🟢", "Ship it 🚀", "Works on my machine 😅", "Let the agent find the bugs 🤖"].randomElement()!
        }
        if text.contains("love") || text.contains("❤️") || text.contains("miss") {
            return ["❤️❤️", "Aww 🥹", "Miss you too!"].randomElement()!
        }
        if text.hasSuffix("?") {
            return ["Hmm good question 🤔", "Yes, definitely!", "Not sure yet, let me check and get back to you", "I think so? 😅", "Absolutely 💯"].randomElement()!
        }
        switch persona {
        case .family:
            return ["Did you eat yet? 🍲", "Call me when you're free ❤️", "Proud of you!", "Don't forget your jacket 😄"].randomElement()!
        case .colleague:
            return ["Sounds good, I'll update the ticket", "LGTM 👍", "Let's sync after standup", "On it!"].randomElement()!
        case .hiker:
            return ["Trail check: weather looks perfect ⛰️", "I'll bring the snacks 🥾", "Sunrise start?"].randomElement()!
        case .foodie:
            return ["That reminds me, I found the best ramen spot 🍜", "Haha yes", "Brunch this weekend?"].randomElement()!
        case .business:
            return businessReply(for: text)
        case .friendly:
            return ["Haha true 😂", "Totally!", "Oh nice", "Wait really? 😮", "Love that", "Okay okay 👀", "Same tbh"].randomElement()!
        }
    }

    private static func businessReply(for text: String) -> String {
        "Thanks for reaching out to e2e-macos Support 💚 Your message has been received and is end-to-end encrypted. A team member will reply shortly. Meanwhile, check out our Help Center: https://example.com/help"
    }

    static func ambient(from contact: Contact, in chat: Chat) -> MessageContent {
        if Int.random(in: 0..<6) == 0 {
            return .image(MediaAttachment(artwork: MockArtwork.allCases.randomElement()!, aspectRatio: [4 / 3, 3 / 4, 1].randomElement()!), caption: ["Look at this 👀", "Today's view", nil].randomElement()!)
        }
        if Int.random(in: 0..<7) == 0 {
            return .voice(.random(duration: Double.random(in: 4...38)))
        }
        let pool: [String]
        switch contact.persona {
        case .family: pool = ["Are you coming for Sunday lunch?", "Grandma says hi 👵❤️", "Did you see the photos I sent?", "Call me back when you can"]
        case .colleague: pool = ["Quick q: is the build green?", "Can you review my PR when you get a sec?", "Standup moved to 10:15", "The e2e run caught a regression 🎯"]
        case .hiker: pool = ["Forecast says clear skies Saturday ☀️", "Who's bringing the stove?", "Found a new trail, 14km loop 🥾"]
        case .foodie: pool = ["New taco place opened near the office 🌮", "I made that pasta again 🍝", "Coffee later?"]
        case .business: pool = ["Tip: long-press any message to react, reply, star or forward it ✨"]
        case .friendly: pool = ["Hey are you free later?", "lol just saw this 😂", "Movie night this week? 🍿", "Did you finish that show?", "Guess what happened today"]
        }
        return .text(pool.randomElement()!)
    }
}
