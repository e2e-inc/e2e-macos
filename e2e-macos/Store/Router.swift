import SwiftUI
import Observation

enum AppSection: String, CaseIterable, Identifiable, Hashable {
    case chats, updates, calls, settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .chats: "Chats"
        case .updates: "Moments"
        case .calls: "Calls"
        case .settings: "Settings"
        }
    }

    var symbol: String {
        switch self {
        case .chats: "bubble.left.and.bubble.right"
        case .updates: "sparkles"
        case .calls: "phone"
        case .settings: "gearshape"
        }
    }

    var selectedSymbol: String {
        switch self {
        case .chats: "bubble.left.and.bubble.right.fill"
        case .updates: "sparkles"
        case .calls: "phone.fill"
        case .settings: "gearshape.fill"
        }
    }
}

enum SidebarItem: Hashable {
    case chats, archived, saved, moments, calls, settings
}

enum ChatRoute: Hashable {
    case chat(String)
    case info(String)
    case archived
    case starred(String?)
    case channel(String)
    case settings(SettingsPage)
}

enum SettingsPage: String, CaseIterable, Identifiable, Hashable {
    case profile, account, privacy, chats, notifications, storage, linkedDevices, mockBackend, help

    var id: String { rawValue }

    var title: String {
        switch self {
        case .profile: "Profile"
        case .account: "Account"
        case .privacy: "Privacy"
        case .chats: "Chats"
        case .notifications: "Notifications"
        case .storage: "Storage and data"
        case .linkedDevices: "Linked devices"
        case .mockBackend: "Mock backend"
        case .help: "Help"
        }
    }

    var symbol: String {
        switch self {
        case .profile: "person.crop.circle"
        case .account: "key.fill"
        case .privacy: "lock.fill"
        case .chats: "message.fill"
        case .notifications: "bell.badge.fill"
        case .storage: "arrow.up.arrow.down"
        case .linkedDevices: "laptopcomputer.and.iphone"
        case .mockBackend: "server.rack"
        case .help: "info.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .profile: Theme.accent
        case .account: Color(hex: 0x1F7AEC)
        case .privacy: Color(hex: 0x00A5F4)
        case .chats: Theme.accent
        case .notifications: Color(hex: 0xF15C6D)
        case .storage: Color(hex: 0x34C759)
        case .linkedDevices: Color(hex: 0x7F66FF)
        case .mockBackend: Color(hex: 0xFC6A3B)
        case .help: Color(hex: 0x1F7AEC)
        }
    }
}

enum ChatListFilter: String, CaseIterable, Identifiable {
    case all, unread, favorites, groups

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum AppSheet: Identifiable {
    case newChat
    case newGroup
    case newContact
    case forward(chatID: String, messageID: UUID)
    case messageInfo(chatID: String, messageID: UUID)
    case mediaGallery(chatID: String)
    case starred(chatID: String?)
    case statusComposer
    case pollComposer(chatID: String)
    case locationPicker(chatID: String)
    case contactPicker(chatID: String)
    case addParticipants(chatID: String)
    case editGroup(chatID: String)
    case profileEditor
    case newCall

    var id: String {
        switch self {
        case .newChat: "newChat"
        case .newGroup: "newGroup"
        case .newContact: "newContact"
        case .forward(let chat, let message): "forward-\(chat)-\(message)"
        case .messageInfo(let chat, let message): "info-\(chat)-\(message)"
        case .mediaGallery(let chat): "media-\(chat)"
        case .starred(let chat): "starred-\(chat ?? "all")"
        case .statusComposer: "statusComposer"
        case .pollComposer(let chat): "poll-\(chat)"
        case .locationPicker(let chat): "location-\(chat)"
        case .contactPicker(let chat): "contact-\(chat)"
        case .addParticipants(let chat): "addParticipants-\(chat)"
        case .editGroup(let chat): "editGroup-\(chat)"
        case .profileEditor: "profileEditor"
        case .newCall: "newCall"
        }
    }
}

struct ImageViewerItem: Identifiable, Equatable {
    let id = UUID()
    var chatID: String
    var messageID: UUID
}

@Observable
final class Router {
    var section: AppSection = .chats
    var layout: LayoutMode = .compact

    var chatsPath: [ChatRoute] = []
    var updatesPath: [ChatRoute] = []
    var callsPath: [ChatRoute] = []
    var settingsPath: [ChatRoute] = []

    var selectedChatID: String?
    var infoChatID: String?
    var showingArchived = false
    var showingSaved = false
    var selectedChannelID: String?
    var selectedSettingsPage: SettingsPage = .profile
    var selectedCallID: UUID?

    var sheet: AppSheet?
    var viewingStatusUserID: String?
    var imageViewer: ImageViewerItem?
    var focusMessageID: UUID?
    var chatFilter: ChatListFilter = .all

    /// Sidebar selection on tablet and desktop, mapped onto sections.
    var sidebarItem: SidebarItem? {
        get {
            switch section {
            case .chats: showingSaved ? .saved : showingArchived ? .archived : .chats
            case .updates: .moments
            case .calls: .calls
            case .settings: .settings
            }
        }
        set {
            guard let newValue else { return }
            showingArchived = newValue == .archived
            showingSaved = newValue == .saved
            switch newValue {
            case .chats, .archived, .saved: section = .chats
            case .moments: section = .updates
            case .calls: section = .calls
            case .settings: section = .settings
            }
        }
    }

    var currentChatID: String? {
        guard section == .chats else { return nil }
        switch layout {
        case .regular:
            return selectedChatID
        case .compact:
            for route in chatsPath.reversed() {
                if case .chat(let id) = route { return id }
            }
            return nil
        }
    }

    func openChat(_ id: String, focusing messageID: UUID? = nil) {
        section = .chats
        focusMessageID = messageID
        switch layout {
        case .regular:
            if selectedChatID != id { infoChatID = nil }
            selectedChatID = id
            if showingSaved { showingSaved = false }
        case .compact:
            if case .chat(let current) = chatsPath.last, current == id { return }
            chatsPath = [.chat(id)]
        }
    }

    func showInfo(for chatID: String) {
        switch layout {
        case .regular:
            infoChatID = infoChatID == chatID ? nil : chatID
        case .compact:
            chatsPath.append(.info(chatID))
        }
    }

    func closeChat(_ id: String) {
        if selectedChatID == id { selectedChatID = nil }
        if infoChatID == id { infoChatID = nil }
        chatsPath.removeAll { route in
            switch route {
            case .chat(let chat), .info(let chat): chat == id
            default: false
            }
        }
    }

    func openArchived() {
        switch layout {
        case .regular: sidebarItem = .archived
        case .compact: chatsPath.append(.archived)
        }
    }

    func openStarred(chatID: String? = nil) {
        if chatID == nil, layout == .regular {
            sidebarItem = .saved
        } else {
            sheet = .starred(chatID: chatID)
        }
    }

    func openSettings(_ page: SettingsPage) {
        switch layout {
        case .regular:
            section = .settings
            selectedSettingsPage = page
        case .compact:
            section = .settings
            settingsPath = [.settings(page)]
        }
    }
}
