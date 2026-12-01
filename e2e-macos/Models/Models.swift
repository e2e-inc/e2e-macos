import Foundation
import SwiftUI

enum Me {
    static let id = "me"
}

struct Contact: Identifiable, Hashable {
    let id: String
    var name: String
    var phone: String
    var about: String
    var paletteIndex: Int
    var isOnline: Bool = false
    var lastSeen: Date = .now.addingTimeInterval(-3600)
    var isBusiness: Bool = false
    var isVerified: Bool = false
    var persona: Persona = .friendly

    var firstName: String {
        name.split(separator: " ").first.map(String.init) ?? name
    }

    var initials: String {
        let letters = name
            .split(separator: " ")
            .compactMap { $0.first(where: { $0.isLetter }) }
            .prefix(2)
        let result = String(letters).uppercased()
        return result.isEmpty ? "#" : result
    }
}

enum Persona: Hashable {
    case friendly
    case family
    case colleague
    case hiker
    case business
    case foodie
}

enum ReceiptStatus: Int, Comparable, Hashable {
    case sending
    case sent
    case delivered
    case read

    static func < (lhs: ReceiptStatus, rhs: ReceiptStatus) -> Bool { lhs.rawValue < rhs.rawValue }
}

enum MockArtwork: String, CaseIterable, Hashable {
    case sunset, ocean, city, forest, dunes, aurora, lake, blossom

    var title: String {
        switch self {
        case .sunset: "Golden hour"
        case .ocean: "Ocean"
        case .city: "City lights"
        case .forest: "Pine forest"
        case .dunes: "Desert dunes"
        case .aurora: "Aurora"
        case .lake: "Mountain lake"
        case .blossom: "Blossom"
        }
    }
}

struct MediaAttachment: Hashable {
    var artwork: MockArtwork?
    var imageData: Data?
    var aspectRatio: CGFloat = 4 / 3
}

struct DocumentAttachment: Hashable {
    var name: String
    var sizeBytes: Int64
    var pages: Int?

    var fileExtension: String {
        (name as NSString).pathExtension.uppercased()
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

struct LocationAttachment: Hashable {
    var name: String
    var address: String
    var latitude: Double
    var longitude: Double
    var isLive: Bool = false
}

struct ContactCard: Hashable {
    var name: String
    var phone: String
    var contactID: String?
}

struct PollOption: Identifiable, Hashable {
    let id: UUID
    var text: String
    var voterIDs: [String]

    init(id: UUID = UUID(), text: String, voterIDs: [String] = []) {
        self.id = id
        self.text = text
        self.voterIDs = voterIDs
    }
}

struct Poll: Hashable {
    var question: String
    var options: [PollOption]
    var allowsMultipleAnswers: Bool

    var totalVotes: Int { options.reduce(0) { $0 + $1.voterIDs.count } }
}

struct VoiceNote: Hashable {
    var duration: TimeInterval
    var waveform: [Float]

    static func random(duration: TimeInterval, seed: Int = Int.random(in: 0...10_000)) -> VoiceNote {
        var generator = SeededGenerator(seed: UInt64(seed))
        let bars = (0..<36).map { index -> Float in
            let base = Float.random(in: 0.15...1.0, using: &generator)
            let envelope = Float(sin(Double(index) / 36 * .pi)) * 0.5 + 0.5
            return max(0.12, base * envelope)
        }
        return VoiceNote(duration: duration, waveform: bars)
    }
}

enum MessageContent: Hashable {
    case text(String)
    case image(MediaAttachment, caption: String?)
    case voice(VoiceNote)
    case document(DocumentAttachment)
    case location(LocationAttachment)
    case contact(ContactCard)
    case poll(Poll)
    case system(String)
    case deleted

    var isSystem: Bool {
        if case .system = self { return true }
        return false
    }

    var isDeleted: Bool {
        if case .deleted = self { return true }
        return false
    }

    var plainText: String {
        switch self {
        case .text(let text): text
        case .image(_, let caption): caption ?? ""
        case .document(let doc): doc.name
        case .location(let loc): "\(loc.name) \(loc.address)"
        case .contact(let card): card.name
        case .poll(let poll): poll.question + " " + poll.options.map(\.text).joined(separator: " ")
        case .system(let text): text
        case .voice, .deleted: ""
        }
    }

    var previewText: String {
        switch self {
        case .text(let text): text
        case .image(_, let caption): caption.flatMap { $0.isEmpty ? nil : $0 } ?? "Photo"
        case .voice(let note): Formatters.duration(note.duration)
        case .document(let doc): doc.name
        case .location(let loc): loc.isLive ? "Live location" : "Location"
        case .contact(let card): card.name
        case .poll(let poll): poll.question
        case .system(let text): text
        case .deleted: "This message was deleted"
        }
    }

    var previewSymbol: String? {
        switch self {
        case .image: "camera.fill"
        case .voice: "mic.fill"
        case .document: "doc.fill"
        case .location: "mappin.and.ellipse"
        case .contact: "person.crop.circle.fill"
        case .poll: "chart.bar.xaxis"
        case .deleted: "nosign"
        default: nil
        }
    }
}

struct Message: Identifiable, Hashable {
    let id: UUID
    var senderID: String
    var date: Date
    var content: MessageContent
    var status: ReceiptStatus = .read
    var replyToID: UUID?
    var reactions: [String: String] = [:]
    var isStarred = false
    var isEdited = false
    var isForwarded = false
    var deliveredAt: Date?
    var readAt: Date?

    init(
        id: UUID = UUID(),
        senderID: String,
        date: Date,
        content: MessageContent,
        status: ReceiptStatus = .read,
        replyToID: UUID? = nil,
        reactions: [String: String] = [:],
        isStarred: Bool = false,
        isEdited: Bool = false,
        isForwarded: Bool = false
    ) {
        self.id = id
        self.senderID = senderID
        self.date = date
        self.content = content
        self.status = status
        self.replyToID = replyToID
        self.reactions = reactions
        self.isStarred = isStarred
        self.isEdited = isEdited
        self.isForwarded = isForwarded
        if senderID == Me.id {
            if status >= .delivered { deliveredAt = date.addingTimeInterval(2) }
            if status >= .read { readAt = date.addingTimeInterval(40) }
        }
    }

    var isOutgoing: Bool { senderID == Me.id }

    var groupedReactions: [(emoji: String, count: Int)] {
        var counts: [String: Int] = [:]
        var order: [String] = []
        for emoji in reactions.values.sorted() {
            if counts[emoji] == nil { order.append(emoji) }
            counts[emoji, default: 0] += 1
        }
        return order.map { ($0, counts[$0] ?? 0) }.sorted { $0.count > $1.count }
    }
}

enum ChatKind: Hashable {
    case direct
    case group
}

enum DisappearingTimer: String, CaseIterable, Identifiable, Hashable {
    case off, day, week, quarter

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: "Off"
        case .day: "24 hours"
        case .week: "7 days"
        case .quarter: "90 days"
        }
    }
}

struct Chat: Identifiable, Hashable {
    let id: String
    var kind: ChatKind
    var participantIDs: [String]
    var groupName: String?
    var groupDescription: String = ""
    var groupPaletteIndex: Int = 0
    var groupSymbol: String = "person.3.fill"
    var adminIDs: Set<String> = []
    var createdAt: Date = .now.addingTimeInterval(-86_400 * 120)
    var isPinned = false
    var isMuted = false
    var isArchived = false
    var isFavorite = false
    var isBlocked = false
    var markedUnread = false
    var hasLeft = false
    var unreadCount = 0
    var firstUnreadMessageID: UUID?
    var draft = ""
    var disappearingTimer: DisappearingTimer = .off
    var messages: [Message] = []

    var isGroup: Bool { kind == .group }

    var lastMessage: Message? {
        messages.last
    }

    var lastActivity: Date {
        messages.last?.date ?? createdAt
    }

    var hasUnread: Bool { unreadCount > 0 || markedUnread }
}

struct StatusItem: Identifiable, Hashable {
    enum Kind: Hashable {
        case text(String, background: Int)
        case photo(MediaAttachment, caption: String?)
    }

    let id: UUID
    var date: Date
    var kind: Kind
    var viewerIDs: [String] = []

    init(id: UUID = UUID(), date: Date, kind: Kind, viewerIDs: [String] = []) {
        self.id = id
        self.date = date
        self.kind = kind
        self.viewerIDs = viewerIDs
    }
}

struct StatusStory: Identifiable, Hashable {
    var id: String { userID }
    var userID: String
    var items: [StatusItem]
    var viewedItemIDs: Set<UUID> = []
    var isMuted = false

    var isFullyViewed: Bool { items.allSatisfy { viewedItemIDs.contains($0.id) } }
    var latestDate: Date { items.last?.date ?? .distantPast }
}

struct ChannelPost: Identifiable, Hashable {
    let id = UUID()
    var date: Date
    var text: String
    var artwork: MockArtwork?
    var reactions: [String: Int]
    var views: Int
}

struct Channel: Identifiable, Hashable {
    let id: String
    var name: String
    var handle: String
    var description: String
    var followers: Int
    var isVerified: Bool
    var paletteIndex: Int
    var symbol: String
    var isFollowing: Bool
    var isMuted = false
    var posts: [ChannelPost]
    var myReactions: [UUID: String] = [:]
}

enum CallDirection: Hashable {
    case incoming
    case outgoing
    case missed
}

struct CallRecord: Identifiable, Hashable {
    let id: UUID
    var participantIDs: [String]
    var date: Date
    var isVideo: Bool
    var direction: CallDirection
    var duration: TimeInterval

    init(id: UUID = UUID(), participantIDs: [String], date: Date, isVideo: Bool, direction: CallDirection, duration: TimeInterval) {
        self.id = id
        self.participantIDs = participantIDs
        self.date = date
        self.isVideo = isVideo
        self.direction = direction
        self.duration = duration
    }
}

struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed &+ 0x9E37_79B9_7F4A_7C15
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
