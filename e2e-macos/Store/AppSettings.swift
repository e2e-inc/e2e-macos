import SwiftUI
import Observation

enum ChatWallpaper: String, CaseIterable, Identifiable {
    case black, graphite, dots

    var id: String { rawValue }

    var title: String {
        switch self {
        case .black: "Black"
        case .graphite: "Graphite"
        case .dots: "Dots"
        }
    }
}

enum ChatFontSize: String, CaseIterable, Identifiable {
    case small, medium, large

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var dynamicTypeSize: DynamicTypeSize {
        switch self {
        case .small: .medium
        case .medium: .large
        case .large: .xLarge
        }
    }
}

enum PrivacyAudience: String, CaseIterable, Identifiable {
    case everyone, contacts, nobody

    var id: String { rawValue }

    var title: String {
        switch self {
        case .everyone: "Everyone"
        case .contacts: "My contacts"
        case .nobody: "Nobody"
        }
    }
}

@Observable
final class AppSettings {
    var profileName = "Kacper"
    var about = "Shipping with e2e ✨"
    var phone = "+1 202 555 0147"
    var username = "@kacper"
    var paletteIndex = 1
    var avatarData: Data?

    var wallpaper: ChatWallpaper = .dots
    var fontSize: ChatFontSize = .medium
    var enterToSend = true
    var keepChatsArchived = true
    var mediaVisibility = true

    var lastSeen: PrivacyAudience = .everyone
    var profilePhoto: PrivacyAudience = .contacts
    var aboutVisibility: PrivacyAudience = .everyone
    var readReceipts = true
    var defaultTimer: DisappearingTimer = .off
    var appLock = false
    var silenceUnknownCallers = false
    var twoStepVerification = true

    var messageNotifications = true
    var groupNotifications = true
    var callNotifications = true
    var showPreviews = true
    var reactionNotifications = true
    var inAppBanners = true

    var autoDownloadPhotos = true
    var autoDownloadDocuments = false
    var useLessDataForCalls = false

    var autoReplies = true
    var randomIncomingMessages = true
    var networkLatency: Double = 0.5
    var simulateOffline = false

    init() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: "mockAutoReplies") != nil {
            autoReplies = defaults.bool(forKey: "mockAutoReplies")
        }
        if defaults.object(forKey: "mockRandomIncoming") != nil {
            randomIncomingMessages = defaults.bool(forKey: "mockRandomIncoming")
        }
    }
}
