import SwiftUI

struct RootView: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var layout: LayoutMode {
        #if os(macOS)
        .regular
        #else
        horizontalSizeClass == .compact ? .compact : .regular
        #endif
    }

    var body: some View {
        @Bindable var router = router
        ZStack {
            Group {
                switch layout {
                case .compact: CompactRootView()
                case .regular: RegularRootView()
                }
            }
            .environment(\.layoutMode, layout)

            if let call = store.activeCall, !call.isMinimized {
                CallScreen(call: call)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(30)
            }

            if let userID = router.viewingStatusUserID {
                StatusViewer(startUserID: userID)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    .zIndex(20)
            }

            if let item = router.imageViewer {
                ImageViewer(item: item)
                    .transition(.opacity)
                    .zIndex(25)
            }
        }
        .overlay(alignment: .top) {
            VStack(spacing: 8) {
                if let call = store.activeCall, call.isMinimized {
                    MinimizedCallPill(call: call)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                if let banner = store.banner {
                    BannerView(banner: banner)
                        .padding(.horizontal, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .padding(.top, Platform.isMac ? 12 : 4)
        }
        .overlay(alignment: .bottom) {
            if let toast = store.toast {
                ToastView(toast: toast)
                    .padding(.bottom, layout == .compact ? 110 : 40)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .sheet(item: $router.sheet) { sheet in
            SheetHost(sheet: sheet)
                .environment(\.layoutMode, layout)
        }
        .onAppear { adopt(layout) }
        .onChange(of: layout) { _, newValue in adopt(newValue) }
        .task {
            store.start()
            applyLaunchArguments()
        }
        .onChange(of: router.currentChatID) { _, newValue in
            if let newValue { store.markRead(newValue) }
        }
    }

    private func adopt(_ layout: LayoutMode) {
        guard router.layout != layout else { return }
        let previous = router.layout
        router.layout = layout
        if previous == .regular, layout == .compact {
            router.chatsPath = router.selectedChatID.map { [.chat($0)] } ?? []
            if router.section == .settings {
                router.settingsPath = []
            }
        } else if previous == .compact, layout == .regular {
            if let chatID = router.chatsPath.compactMap({ route -> String? in
                if case .chat(let id) = route { return id }
                return nil
            }).last {
                router.selectedChatID = chatID
            }
            router.chatsPath = []
        }
    }

    private func applyLaunchArguments() {
        let defaults = UserDefaults.standard
        if let section = defaults.string(forKey: "section").flatMap(AppSection.init(rawValue:)) {
            router.section = section
        }
        if let chatID = defaults.string(forKey: "openChat"), store.chat(chatID) != nil {
            router.openChat(chatID)
        }
        if let page = defaults.string(forKey: "settingsPage").flatMap(SettingsPage.init(rawValue:)) {
            router.openSettings(page)
        }
    }
}

// MARK: - Compact (iPhone)

struct CompactRootView: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.section) {
            Tab(AppSection.chats.title, systemImage: AppSection.chats.symbol, value: AppSection.chats) {
                NavigationStack(path: $router.chatsPath) {
                    ChatListScreen()
                        .navigationDestination(for: ChatRoute.self) { RouteView(route: $0) }
                }
            }
            .badge(store.unreadChatsCount)

            Tab(AppSection.updates.title, systemImage: AppSection.updates.symbol, value: AppSection.updates) {
                NavigationStack(path: $router.updatesPath) {
                    UpdatesScreen()
                        .navigationDestination(for: ChatRoute.self) { RouteView(route: $0) }
                }
            }
            .badge(store.unseenStoriesCount)

            Tab(AppSection.calls.title, systemImage: AppSection.calls.symbol, value: AppSection.calls) {
                NavigationStack(path: $router.callsPath) {
                    CallsScreen()
                        .navigationDestination(for: ChatRoute.self) { RouteView(route: $0) }
                }
            }
            .badge(store.missedCallsCount)

            Tab(AppSection.settings.title, systemImage: AppSection.settings.symbol, value: AppSection.settings) {
                NavigationStack(path: $router.settingsPath) {
                    SettingsScreen()
                        .navigationDestination(for: ChatRoute.self) { RouteView(route: $0) }
                }
            }
        }
        #if os(iOS)
        .tabBarMinimizeBehavior(.onScrollDown)
        #endif
    }
}

struct RouteView: View {
    let route: ChatRoute

    var body: some View {
        switch route {
        case .chat(let id): ConversationView(chatID: id)
        case .info(let id): ChatInfoView(chatID: id)
        case .archived: ArchivedChatsScreen()
        case .starred(let id): StarredMessagesView(chatID: id)
        case .channel(let id): ChannelView(channelID: id)
        case .settings(let page): SettingsPageView(page: page)
        }
    }
}

// MARK: - Regular (iPad + Mac)

/// Tablet and desktop use the system split view, so the sidebar, toolbars, search fields and
/// inspector all get Liquid Glass from SwiftUI itself.
struct RegularRootView: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 190, ideal: 220, max: 280)
        } content: {
            contentColumn
                .navigationSplitViewColumnWidth(min: 320, ideal: 370, max: 460)
        } detail: {
            detailColumn
        }
        .navigationSplitViewStyle(.balanced)
        .onAppear(perform: selectFirstChatIfNeeded)
        .onChange(of: router.selectedChatID) { selectFirstChatIfNeeded() }
        .onChange(of: store.chats.count) { selectFirstChatIfNeeded() }
    }

    /// The detail column has no empty state: with nothing picked, the top chat opens.
    private func selectFirstChatIfNeeded() {
        if let chatID = router.selectedChatID, store.chat(chatID) != nil { return }
        router.infoChatID = nil
        router.selectedChatID = store.inboxChats.first?.id
    }

    @ViewBuilder
    private var contentColumn: some View {
        switch router.section {
        case .chats:
            if router.showingSaved {
                StarredMessagesView(chatID: nil)
            } else if router.showingArchived {
                ArchivedChatsScreen()
            } else {
                ChatListScreen()
            }
        case .updates: UpdatesScreen()
        case .calls: CallsScreen()
        case .settings: SettingsScreen()
        }
    }

    @ViewBuilder
    private var detailColumn: some View {
        @Bindable var router = router
        switch router.section {
        case .chats:
            if let chatID = router.selectedChatID, store.chat(chatID) != nil {
                ConversationView(chatID: chatID)
                    .id(chatID)
                    .inspector(isPresented: Binding(
                        get: { router.infoChatID == chatID },
                        set: { if !$0 { router.infoChatID = nil } }
                    )) {
                        ChatInfoView(chatID: chatID)
                            .inspectorColumnWidth(min: 300, ideal: 340, max: 420)
                    }
            } else {
                Theme.canvas.ignoresSafeArea()
            }
        case .updates:
            if let channelID = router.selectedChannelID {
                ChannelView(channelID: channelID)
                    .id(channelID)
            } else {
                ContentUnavailableView("Moments", systemImage: "sparkles", description: Text("Pick a story to see what friends are up to, or open a stream to catch up."))
            }
        case .calls:
            CallsDetailView()
        case .settings:
            SettingsPageView(page: router.selectedSettingsPage)
                .id(router.selectedSettingsPage)
        }
    }
}

struct SidebarView: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var router = router
        List(selection: $router.sidebarItem) {
            Section {
                SidebarRow(title: "Chats", symbol: "bubble.left.and.bubble.right", count: store.unreadChatsCount, id: "sidebar-chats") { router.sidebarItem = .chats }
                    .tag(SidebarItem.chats)
                SidebarRow(title: "Archived", symbol: "archivebox", count: store.archivedUnreadCount, id: "sidebar-archived") { router.sidebarItem = .archived }
                    .tag(SidebarItem.archived)
                SidebarRow(title: "Saved", symbol: "bookmark", id: "sidebar-saved") { router.sidebarItem = .saved }
                    .tag(SidebarItem.saved)
            }
            Section {
                SidebarRow(title: "Moments", symbol: "sparkles", count: store.unseenStoriesCount, id: "sidebar-moments") { router.sidebarItem = .moments }
                    .tag(SidebarItem.moments)
                SidebarRow(title: "Calls", symbol: "phone", count: store.missedCallsCount, id: "sidebar-calls") { router.sidebarItem = .calls }
                    .tag(SidebarItem.calls)
            }
            Section {
                SidebarRow(title: "Settings", symbol: "gearshape", id: "sidebar-settings") { router.sidebarItem = .settings }
                    .tag(SidebarItem.settings)
            }
        }
        .navigationTitle("e2e-macos")
        .safeAreaInset(edge: .bottom) {
            Button {
                router.sidebarItem = .settings
                router.selectedSettingsPage = .profile
            } label: {
                HStack(spacing: 10) {
                    MyAvatar(size: 32)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(settings.profileName)
                            .font(.subheadline.weight(.semibold))
                        Text(settings.phone)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profile")
        }
    }
}

/// A sidebar row with its count drawn in place of `.badge`, which replaces the row's
/// accessible name with the number on macOS.
struct SidebarRow: View {
    let title: String
    let symbol: String
    var count = 0
    let id: String
    let select: () -> Void

    var body: some View {
        HStack {
            Label(title, systemImage: symbol)
            Spacer(minLength: 4)
            if count > 0 {
                Text("\(count)")
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(count > 0 ? "\(title), \(count)" : title)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, select)
    }
}

/// The app mark: two interlocking rings on a graphite squircle.
struct AppLogo: View {
    var size: CGFloat = 64

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(Theme.surfaceRaised)
            Circle()
                .stroke(.white, lineWidth: size * 0.07)
                .frame(width: size * 0.38, height: size * 0.38)
                .offset(x: -size * 0.1)
            Circle()
                .stroke(Theme.accent, lineWidth: size * 0.07)
                .frame(width: size * 0.38, height: size * 0.38)
                .offset(x: size * 0.1)
        }
        .frame(width: size, height: size)
        .overlay(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
        .accessibilityLabel("e2e-macos")
    }
}

struct MinimizedCallPill: View {
    @Environment(ChatStore.self) private var store
    let call: CallSession

    var body: some View {
        Button {
            withAnimation(.smooth) { call.isMinimized = false }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: call.isVideo ? "video.fill" : "phone.fill")
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Theme.success))
                Text(call.participantIDs.map { store.name(for: $0, short: true) }.joined(separator: ", "))
                    .font(.subheadline.weight(.semibold))
                if let connectedAt = call.connectedAt {
                    Text(connectedAt, style: .timer)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Theme.brand)
                } else {
                    Text("Calling…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Text("Tap to return")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityLabel("Return to call")
    }
}
