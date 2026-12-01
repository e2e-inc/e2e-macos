import SwiftUI
import PhotosUI

struct SettingsScreen: View {
    @Environment(Router.self) private var router
    @Environment(AppSettings.self) private var settings
    @Environment(\.layoutMode) private var layout
    @State private var showQR = false

    private let groups: [[SettingsPage]] = [
        [.account, .privacy, .chats, .notifications, .storage],
        [.linkedDevices, .mockBackend],
        [.help],
    ]

    var body: some View {
        list
            .navigationTitle("Settings")
            .largeNavigationTitle()
            .sheet(isPresented: $showQR) {
            QRCodeSheet()
        }
    }

    private var list: some View {
        List {
            Section {
                pageLink(.profile) {
                    HStack(spacing: 14) {
                        MyAvatar(size: 62)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(settings.profileName)
                                .font(.title3.weight(.semibold))
                            Text(settings.about)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button {
                            showQR = true
                        } label: {
                            Image(systemName: "qrcode")
                                .font(.title3)
                                .foregroundStyle(Theme.brandDeep)
                                .frame(width: 40, height: 40)
                        }
                        .buttonStyle(.plain)
                        .background(Circle().fill(Theme.surfaceRaised))
                        .accessibilityLabel("QR code")
                    }
                    .padding(.vertical, 4)
                }
            }
            ForEach(groups.indices, id: \.self) { index in
                Section {
                    ForEach(groups[index]) { page in
                        pageLink(page) { SettingsRowLabel(page: page) }
                    }
                }
            }
            Section {
                ShareLink(item: URL(string: "https://example.com")!, message: Text("Let's chat on e2e-macos! It's a fast, simple and secure app we can use to message and call each other for free.")) {
                    HStack(spacing: 12) {
                        SettingsIcon(symbol: "heart.fill", tint: Color(hex: 0xF15C6D))
                        Text("Tell a friend")
                            .foregroundStyle(.primary)
                    }
                }
            } footer: {
                VStack(spacing: 4) {
                    Text("from")
                        .font(.caption2)
                    Text("e2e")
                        .font(.system(.headline, design: .rounded).weight(.heavy))
                        .foregroundStyle(Theme.brand)
                    Text("e2e-macos 1.0 (1)")
                        .font(.caption2)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 12)
            }
        }
        #if os(iOS)
        .listStyle(.insetGrouped)
        #else
        .listStyle(.sidebar)
        #endif

    }

    @ViewBuilder
    private func pageLink<Label: View>(_ page: SettingsPage, @ViewBuilder label: () -> Label) -> some View {
        if layout == .compact {
            NavigationLink(value: ChatRoute.settings(page), label: label)
        } else {
            Button {
                router.selectedSettingsPage = page
            } label: {
                HStack {
                    label()
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .listRowBackground(
                RoundedRectangle(cornerRadius: 12)
                    .fill(router.selectedSettingsPage == page ? Color.white.opacity(0.1) : Color.clear)
            )
            .accessibilityAddTraits(router.selectedSettingsPage == page ? .isSelected : [])
        }
    }
}

struct SettingsIcon: View {
    let symbol: String
    let tint: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(RoundedRectangle(cornerRadius: 8).fill(tint.gradient))
    }
}

struct SettingsRowLabel: View {
    let page: SettingsPage

    var body: some View {
        HStack(spacing: 12) {
            SettingsIcon(symbol: page.symbol, tint: page.tint)
            Text(page.title)
        }
        .padding(.vertical, 2)
    }
}

struct SettingsPageView: View {
    @Environment(\.layoutMode) private var layout
    let page: SettingsPage

    var body: some View {
        pageContent
            .navigationTitle(page.title)
            .inlineNavigationTitle()
    }

    @ViewBuilder
    private var pageContent: some View {
        switch page {
        case .profile: ProfileEditorView(isSheet: false)
        case .account: AccountSettings()
        case .privacy: PrivacySettings()
        case .chats: ChatSettings()
        case .notifications: NotificationSettings()
        case .storage: StorageSettings()
        case .linkedDevices: LinkedDevicesSettings()
        case .mockBackend: MockBackendSettings()
        case .help: HelpSettings()
        }
    }
}

// MARK: - Pages

struct ProfileEditorView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    var isSheet: Bool
    @State private var photoItem: PhotosPickerItem?
    @State private var showQR = false

    private let aboutSuggestions = ["Available", "Busy", "At work", "In a meeting", "Battery about to die", "Can't talk, e2e-macos only", "Shipping with e2e ✨", "Sleeping 😴"]

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                VStack(spacing: 12) {
                    MyAvatar(size: 120)
                    HStack(spacing: 10) {
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Text("Edit photo")
                        }
                        .buttonStyle(.glass)
                        if settings.avatarData != nil {
                            Button("Remove", role: .destructive) { settings.avatarData = nil }
                                .buttonStyle(.glass)
                        }
                    }
                    if settings.avatarData == nil {
                        HStack(spacing: 8) {
                            ForEach(0..<8, id: \.self) { index in
                                Button {
                                    settings.paletteIndex = index
                                } label: {
                                    Circle()
                                        .fill(Theme.avatarTone(index))
                                        .frame(width: 26, height: 26)
                                        .overlay(Circle().stroke(Color.primary, lineWidth: settings.paletteIndex == index ? 2 : 0).padding(-3))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Avatar color \(index + 1)")
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
            Section {
                TextField("Name", text: $settings.profileName)
            } header: {
                Text("Name")
            } footer: {
                Text("This is not your username or PIN. This name will be visible to your e2e-macos contacts.")
            }
            Section("About") {
                TextField("About", text: $settings.about)
                Menu("Choose from suggestions") {
                    ForEach(aboutSuggestions, id: \.self) { suggestion in
                        Button(suggestion) { settings.about = suggestion }
                    }
                }
            }
            Section("Contact") {
                LabeledContent("Phone", value: settings.phone)
                LabeledContent("Username", value: settings.username)
                Button("Show my QR code") { showQR = true }
            }
        }
        .formStyle(.grouped)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) { settings.avatarData = data }
                photoItem = nil
            }
        }
        .sheet(isPresented: $showQR) { QRCodeSheet() }
        .toolbar {
            if isSheet {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .navigationTitle("Profile")
    }
}

struct AccountSettings: View {
    @Environment(ChatStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @State private var securityNotifications = true
    @State private var confirmDelete = false

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                Toggle("Security notifications", isOn: $securityNotifications)
                Toggle("Two-step verification", isOn: $settings.twoStepVerification)
                LabeledContent("Email address", value: "kacper@e2e.dev")
                LabeledContent("Passkeys", value: "1")
            } footer: {
                Text("Get notified when your security code changes for a contact's phone in an end-to-end encrypted chat.")
            }
            Section {
                Button("Change number") { store.showToast("phone.arrow.right", "Verification code sent (mock)") }
                Button("Request account info") { store.showToast("doc.text.fill", "Report requested. Ready in ~3 days.") }
                Button("Add account") { store.showToast("person.crop.circle.badge.plus", "Multiple accounts coming soon") }
            }
            Section {
                Button("Delete my account", role: .destructive) { confirmDelete = true }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Delete your account?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete account", role: .destructive) { store.showToast("hand.raised.fill", "Nice try — this is a demo 😄") }
        } message: {
            Text("This will delete your message history and remove you from all groups.")
        }
    }
}

struct PrivacySettings: View {
    @Environment(ChatStore.self) private var store
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        let blocked = store.chats.filter(\.isBlocked)
        Form {
            Section {
                Picker("Last seen & online", selection: $settings.lastSeen) {
                    ForEach(PrivacyAudience.allCases) { Text($0.title).tag($0) }
                }
                Picker("Profile photo", selection: $settings.profilePhoto) {
                    ForEach(PrivacyAudience.allCases) { Text($0.title).tag($0) }
                }
                Picker("About", selection: $settings.aboutVisibility) {
                    ForEach(PrivacyAudience.allCases) { Text($0.title).tag($0) }
                }
            } header: {
                Text("Who can see my personal info")
            }
            .pickerStyle(.menu)
            Section {
                Toggle("Read receipts", isOn: $settings.readReceipts)
            } footer: {
                Text("If turned off, you won't send or receive read receipts. Read receipts are always sent for group chats.")
            }
            Section {
                Picker("Default message timer", selection: $settings.defaultTimer) {
                    ForEach(DisappearingTimer.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
            } header: {
                Text("Disappearing messages")
            }
            Section("Blocked contacts: \(blocked.count)") {
                if blocked.isEmpty {
                    Text("Blocked contacts will appear here.").foregroundStyle(.secondary)
                }
                ForEach(blocked) { chat in
                    HStack {
                        ChatAvatar(chat: chat, size: 32)
                        Text(store.title(for: chat))
                        Spacer()
                        Button("Unblock") { store.toggleBlock(chat.id) }
                            .buttonStyle(.glass)
                    }
                }
            }
            Section {
                Toggle("App lock", isOn: $settings.appLock)
                Toggle("Silence unknown callers", isOn: $settings.silenceUnknownCallers)
            } footer: {
                Text("Require Face ID or Touch ID to unlock e2e-macos.")
            }
        }
        .formStyle(.grouped)
    }
}

struct ChatSettings: View {
    @Environment(ChatStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @State private var confirmArchive = false

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section("Display") {
                Picker("Font size", selection: $settings.fontSize) {
                    ForEach(ChatFontSize.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
            }
            Section("Chat wallpaper") {
                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        ForEach(ChatWallpaper.allCases) { wallpaper in
                            Button {
                                withAnimation(.snappy) { settings.wallpaper = wallpaper }
                            } label: {
                                VStack(spacing: 6) {
                                    WallpaperSwatch(wallpaper: wallpaper)
                                        .frame(width: 72, height: 120)
                                        .clipShape(.rect(cornerRadius: 14))
                                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(settings.wallpaper == wallpaper ? Theme.brand : Color.secondary.opacity(0.3), lineWidth: settings.wallpaper == wallpaper ? 3 : 1))
                                    Text(wallpaper.title)
                                        .font(.caption)
                                        .lineLimit(1)
                                        .frame(width: 80)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(wallpaper.title) wallpaper")
                            .accessibilityAddTraits(settings.wallpaper == wallpaper ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 6)
                }
                .scrollIndicators(.hidden)
                ChatWallpaperView()
                    .frame(height: 150)
                    .overlay {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Ooh, new backdrop? 👀")
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .bubbleBackground(isOutgoing: false, shape: BubbleShape(isOutgoing: false))
                            HStack {
                                Spacer()
                                Text("Glassy 💜")
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .bubbleBackground(isOutgoing: true, shape: BubbleShape(isOutgoing: true))
                            }
                        }
                        .font(.subheadline)
                        .padding()
                    }
                    .clipShape(.rect(cornerRadius: 12))
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
            }
            Section("Chat settings") {
                Toggle("Enter is send", isOn: $settings.enterToSend)
                Toggle("Media visibility", isOn: $settings.mediaVisibility)
                Toggle("Keep chats archived", isOn: $settings.keepChatsArchived)
            }
            Section {
                Button("Archive all chats") { confirmArchive = true }
                Button("Mark all chats as read") {
                    for chat in store.chats { store.markRead(chat.id) }
                    store.showToast("checkmark.message.fill", "All chats marked as read")
                }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Archive all chats?", isPresented: $confirmArchive, titleVisibility: .visible) {
            Button("Archive all") {
                for chat in store.chats where !chat.isArchived { store.toggleArchive(chat.id) }
            }
        }
    }
}

struct NotificationSettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section("Messages") {
                Toggle("Show notifications", isOn: $settings.messageNotifications)
                Toggle("Reaction notifications", isOn: $settings.reactionNotifications)
            }
            Section("Groups") {
                Toggle("Show notifications", isOn: $settings.groupNotifications)
            }
            Section("Calls") {
                Toggle("Show notifications", isOn: $settings.callNotifications)
            }
            Section {
                Toggle("In-app notifications", isOn: $settings.inAppBanners)
                Toggle("Show preview", isOn: $settings.showPreviews)
            } footer: {
                Text("Preview message text inside new message notifications.")
            }
        }
        .formStyle(.grouped)
    }
}

struct StorageSettings: View {
    @Environment(ChatStore.self) private var store
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section("Manage storage") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("2.4 GB").font(.title2.weight(.bold))
                        Text("used").foregroundStyle(.secondary)
                        Spacer()
                        Text("41.6 GB free").foregroundStyle(.secondary)
                    }
                    GeometryReader { proxy in
                        HStack(spacing: 2) {
                            Capsule().fill(Theme.brand).frame(width: proxy.size.width * 0.04)
                            Capsule().fill(Color.orange).frame(width: proxy.size.width * 0.02)
                            Capsule().fill(Color.secondary.opacity(0.2))
                        }
                    }
                    .frame(height: 10)
                    HStack(spacing: 14) {
                        Label("e2e-macos", systemImage: "circle.fill").foregroundStyle(Theme.brand)
                        Label("Apps", systemImage: "circle.fill").foregroundStyle(.orange)
                    }
                    .font(.caption)
                }
                .padding(.vertical, 6)
                ForEach(store.chats.sorted { $0.messages.count > $1.messages.count }.prefix(4)) { chat in
                    HStack {
                        ChatAvatar(chat: chat, size: 30)
                        Text(store.title(for: chat))
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: Int64(chat.messages.count) * 2_400_000, countStyle: .file))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section("Network usage") {
                LabeledContent("Sent", value: "182 MB")
                LabeledContent("Received", value: "1.1 GB")
            }
            Section {
                Toggle("Photos", isOn: $settings.autoDownloadPhotos)
                Toggle("Documents", isOn: $settings.autoDownloadDocuments)
            } header: {
                Text("Media auto-download")
            } footer: {
                Text("Voice messages are always automatically downloaded.")
            }
            Section {
                Toggle("Use less data for calls", isOn: $settings.useLessDataForCalls)
            }
        }
        .formStyle(.grouped)
    }
}

struct LinkedDevicesSettings: View {
    @Environment(ChatStore.self) private var store
    @State private var showQR = false

    var body: some View {
        Form {
            Section {
                VStack(spacing: 14) {
                    HStack(spacing: -8) {
                        Image(systemName: "laptopcomputer")
                            .font(.system(size: 54, weight: .light))
                        Image(systemName: "ipad.landscape")
                            .font(.system(size: 40, weight: .light))
                            .offset(y: 8)
                        Image(systemName: "iphone")
                            .font(.system(size: 32, weight: .light))
                            .offset(y: 12)
                    }
                    .foregroundStyle(Theme.brand)
                    Text("Use e2e-macos on other devices")
                        .font(.headline)
                    Button("Link a device") { showQR = true }
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }
            Section {
                deviceRow("MacBook Pro", symbol: "laptopcomputer", status: "Active now")
                deviceRow("iPad Pro", symbol: "ipad", status: "Last active today at 09:14")
                deviceRow("Chrome (Linux)", symbol: "globe", status: "Last active yesterday")
            } header: {
                Text("Device status")
            } footer: {
                Label("Every chat stays end-to-end encrypted on all your devices.", systemImage: "lock.shield.fill")
            }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $showQR) { QRCodeSheet(scanning: true) }
    }

    private func deviceRow(_ name: String, symbol: String, status: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Theme.brand.gradient))
            VStack(alignment: .leading) {
                Text(name)
                Text(status).font(.caption).foregroundStyle(.secondary)
            }
        }
        .contextMenu {
            Button("Log out", role: .destructive) { store.showToast("rectangle.portrait.and.arrow.right", "\(name) logged out") }
        }
    }
}

struct MockBackendSettings: View {
    @Environment(ChatStore.self) private var store
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section {
                Label {
                    Text("e2e-macos runs on a fully mocked backend: delivery receipts, typing indicators, replies, presence, calls and status views are simulated on-device.")
                        .font(.subheadline)
                } icon: {
                    Image(systemName: "server.rack").foregroundStyle(Theme.brand)
                }
            }
            Section("Simulation") {
                Toggle("Auto replies", isOn: $settings.autoReplies)
                Toggle("Random incoming messages", isOn: $settings.randomIncomingMessages)
                Toggle("Simulate offline", isOn: $settings.simulateOffline)
                VStack(alignment: .leading) {
                    HStack {
                        Text("Network latency")
                        Spacer()
                        Text("\(Int(settings.networkLatency * 1000)) ms").foregroundStyle(.secondary).monospacedDigit()
                    }
                    Slider(value: $settings.networkLatency, in: 0.1...3, step: 0.1)
                }
            }
            Section("Trigger events") {
                Button {
                    store.backend.simulateIncomingMessage()
                } label: {
                    Label("Receive a message", systemImage: "bubble.left.fill")
                }
                Button {
                    store.backend.simulateIncomingCall(video: false)
                } label: {
                    Label("Incoming voice call", systemImage: "phone.arrow.down.left.fill")
                }
                Button {
                    store.backend.simulateIncomingCall(video: true)
                } label: {
                    Label("Incoming video call", systemImage: "video.fill")
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct HelpSettings: View {
    @Environment(ChatStore.self) private var store

    var body: some View {
        Form {
            Section {
                Button("Help Center") { store.showToast("questionmark.circle.fill", "Opening help.example.com") }
                Button("Contact us") { store.showToast("envelope.fill", "Support ticket created") }
                Button("Terms and Privacy Policy") { store.showToast("doc.text.fill", "Opening terms") }
                Button("Stream reports") { store.showToast("flag.fill", "No reports") }
            }
            Section {
                VStack(spacing: 8) {
                    AppLogo(size: 64)
                    Text("e2e-macos").font(.title3.weight(.bold))
                    Text("Version 1.0 (1)").font(.caption).foregroundStyle(.secondary)
                    Text("© 2026 e2e Inc.").font(.caption2).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
        }
        .formStyle(.grouped)
    }
}

struct QRCodeSheet: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    var scanning = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                VStack(spacing: 14) {
                    MyAvatar(size: 64)
                    Text(settings.profileName).font(.title3.weight(.semibold))
                    Text("e2e-macos contact").font(.caption).foregroundStyle(.secondary)
                    QRCodeView(seed: UInt64(abs(settings.phone.hashValue % 100_000)))
                        .frame(width: 220, height: 220)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 18).fill(.white))
                }
                .padding(24)
                .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(Theme.surface))
                Text(scanning ? "Open e2e-macos on your other device and point this phone at the screen to link it." : "Your QR code is private. If you share it with someone, they can scan it with their e2e-macos camera to add you as a contact.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.canvas)
            .navigationTitle(scanning ? "Link a device" : "QR code")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 560)
        #endif
    }
}

struct QRCodeView: View {
    var seed: UInt64

    var body: some View {
        Canvas { context, size in
            let modules = 29
            let cell = size.width / CGFloat(modules)
            var generator = SeededGenerator(seed: seed)
            func finder(_ x: Int, _ y: Int) -> Bool {
                let inX = (x < 7 && y < 7) || (x >= modules - 7 && y < 7) || (x < 7 && y >= modules - 7)
                return inX
            }
            for y in 0..<modules {
                for x in 0..<modules where !finder(x, y) {
                    if Bool.random(using: &generator) {
                        context.fill(Path(roundedRect: CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell), cornerRadius: cell * 0.3), with: .color(.black))
                    }
                }
            }
            for (ox, oy) in [(0, 0), (modules - 7, 0), (0, modules - 7)] {
                let origin = CGPoint(x: CGFloat(ox) * cell, y: CGFloat(oy) * cell)
                context.fill(Path(roundedRect: CGRect(x: origin.x, y: origin.y, width: cell * 7, height: cell * 7), cornerRadius: cell * 1.5), with: .color(.black))
                context.fill(Path(roundedRect: CGRect(x: origin.x + cell, y: origin.y + cell, width: cell * 5, height: cell * 5), cornerRadius: cell), with: .color(.white))
                context.fill(Path(roundedRect: CGRect(x: origin.x + cell * 2, y: origin.y + cell * 2, width: cell * 3, height: cell * 3), cornerRadius: cell * 0.8), with: .color(Color(hex: 0x14A95B)))
            }
        }
        .overlay {
            AppLogo(size: 44)
        }
        .accessibilityLabel("QR code")
    }
}
