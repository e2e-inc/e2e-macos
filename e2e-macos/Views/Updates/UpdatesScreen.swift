import SwiftUI

struct UpdatesScreen: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.layoutMode) private var layout
    @State private var query = ""
    @State private var showMuted = false

    var body: some View {
        content
            .navigationTitle("Moments")
            .largeNavigationTitle()
            .searchable(text: $query, prompt: "Search")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        router.sheet = .statusComposer
                    } label: {
                        Label("New story", systemImage: "camera")
                    }
                    .help("New story")
                }
            }
    }

    private var visibleStories: [StatusStory] {
        let filtered = store.stories.filter { !$0.isMuted && (query.isEmpty || store.name(for: $0.userID).localizedCaseInsensitiveContains(query)) }
        return filtered.filter { !$0.isFullyViewed }.sorted { $0.latestDate > $1.latestDate }
            + filtered.filter(\.isFullyViewed).sorted { $0.latestDate > $1.latestDate }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Stories")
                        .font(.title3.weight(.bold))
                    Spacer()
                }
                .padding(.horizontal, 18)
                .padding(.top, 6)

                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        MyStatusCard()
                        ForEach(visibleStories) { story in
                            StatusCard(story: story)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
                .scrollIndicators(.hidden)

                let muted = store.stories.filter(\.isMuted)
                if !muted.isEmpty {
                    Button {
                        withAnimation(.snappy) { showMuted.toggle() }
                    } label: {
                        HStack {
                            Text("Muted updates (\(muted.count))")
                            Spacer()
                            Image(systemName: "chevron.down")
                                .rotationEffect(.degrees(showMuted ? 180 : 0))
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 6)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    if showMuted {
                        ScrollView(.horizontal) {
                            HStack(spacing: 10) {
                                ForEach(muted) { StatusCard(story: $0).opacity(0.6) }
                            }
                            .padding(.horizontal, 16)
                        }
                        .scrollIndicators(.hidden)
                    }
                }

                ChannelsSection(query: query)
                    .padding(.top, 14)
            }
            .padding(.bottom, 30)
        }

    }
}

struct MyStatusCard: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(AppSettings.self) private var settings

    var body: some View {
        Button {
            if store.myStatusItems.isEmpty {
                router.sheet = .statusComposer
            } else {
                withAnimation(.smooth) { router.viewingStatusUserID = Me.id }
            }
        } label: {
            ZStack(alignment: .topLeading) {
                Group {
                    if let last = store.myStatusItems.last {
                        StatusThumbnail(item: last)
                    } else {
                        ZStack {
                            Theme.surface
                            MyAvatar(size: 56)
                        }
                    }
                }
                .frame(width: 104, height: 164)
                .clipShape(.rect(cornerRadius: 18))
                .overlay(alignment: .bottomLeading) {
                    Text(store.myStatusItems.isEmpty ? "Add story" : "My story")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(store.myStatusItems.isEmpty ? Color.primary : .white)
                        .padding(8)
                        .shadow(color: .black.opacity(store.myStatusItems.isEmpty ? 0 : 0.5), radius: 3)
                }
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(Theme.accent))
                    .overlay(Circle().stroke(Theme.canvas, lineWidth: 2))
                    .padding(8)
                    .onTapGesture { router.sheet = .statusComposer }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(store.myStatusItems.isEmpty ? "Add story" : "My story")
    }
}

struct StatusCard: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    let story: StatusStory

    var body: some View {
        Button {
            withAnimation(.smooth) { router.viewingStatusUserID = story.userID }
        } label: {
            ZStack(alignment: .topLeading) {
                if let item = story.items.last {
                    StatusThumbnail(item: item)
                        .frame(width: 104, height: 164)
                        .clipShape(.rect(cornerRadius: 18))
                }
                ZStack {
                    StoryRing(segments: story.items.count, viewed: story.viewedItemIDs.count, lineWidth: 2.5)
                        .frame(width: 40, height: 40)
                    ContactAvatar(contactID: story.userID, size: 33)
                }
                .padding(7)
            }
            .overlay(alignment: .bottomLeading) {
                Text(store.name(for: story.userID, short: true))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.6), radius: 3)
                    .padding(8)
            }
            .opacity(story.isFullyViewed ? 0.75 : 1)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                store.toggleStatusMute(story.userID)
            } label: {
                Label(story.isMuted ? "Unmute" : "Mute", systemImage: story.isMuted ? "speaker.wave.2" : "speaker.slash")
            }
        }
        .accessibilityLabel("\(store.name(for: story.userID)) story\(story.isFullyViewed ? ", viewed" : "")")
    }
}

struct StatusThumbnail: View {
    let item: StatusItem

    var body: some View {
        switch item.kind {
        case .text(let text, let background):
            ZStack {
                Theme.statusBackground(background)
                Text(text)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(10)
            }
        case .photo(let media, _):
            MediaView(media: media)
        }
    }
}

// MARK: - Channels

struct ChannelsSection: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.layoutMode) private var layout
    let query: String

    var body: some View {
        let followed = store.channels.filter { $0.isFollowing && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)) }
        let suggested = store.channels.filter { !$0.isFollowing && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)) }
        VStack(alignment: .leading, spacing: 6) {
            Text("Streams")
                .font(.title3.weight(.bold))
                .padding(.horizontal, 18)
            if followed.isEmpty {
                Text("Stay updated on topics that matter to you. Discover streams to follow below.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 18)
            }
            ForEach(followed) { channel in
                Button {
                    open(channel)
                } label: {
                    ChannelRow(channel: channel, isSelected: layout == .regular && router.selectedChannelID == channel.id)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button {
                        store.toggleChannelMute(channel.id)
                    } label: {
                        Label(channel.isMuted ? "Unmute" : "Mute", systemImage: channel.isMuted ? "bell" : "bell.slash")
                    }
                    Button(role: .destructive) {
                        store.toggleFollow(channel.id)
                    } label: {
                        Label("Unfollow", systemImage: "minus.circle")
                    }
                }
            }
            if !suggested.isEmpty {
                Text("Discover streams")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(suggested) { channel in
                            SuggestedChannelCard(channel: channel) { open(channel) }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func open(_ channel: Channel) {
        switch layout {
        case .compact: router.updatesPath.append(.channel(channel.id))
        case .regular: router.selectedChannelID = channel.id
        }
    }
}

struct ChannelAvatar: View {
    let channel: Channel
    var size: CGFloat = 52

    var body: some View {
        AvatarView(symbol: channel.symbol, paletteIndex: channel.paletteIndex, size: size)
    }
}

struct ChannelRow: View {
    let channel: Channel
    var isSelected = false

    var body: some View {
        HStack(spacing: 12) {
            ChannelAvatar(channel: channel)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Text(channel.name)
                        .font(.body.weight(.semibold))
                    if channel.isVerified { VerifiedBadge(size: 13) }
                    Spacer()
                    if let last = channel.posts.last {
                        Text(Formatters.chatListStamp(last.date))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                HStack {
                    Text(channel.posts.last?.text ?? channel.description)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    if channel.isMuted {
                        Image(systemName: "bell.slash.fill").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 18).fill(isSelected ? Color.white.opacity(0.1) : .clear))
        .padding(.horizontal, 6)
        .contentShape(.rect)
    }
}

struct SuggestedChannelCard: View {
    @Environment(ChatStore.self) private var store
    let channel: Channel
    let onOpen: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Button(action: onOpen) {
                VStack(spacing: 6) {
                    ChannelAvatar(channel: channel, size: 58)
                    HStack(spacing: 3) {
                        Text(channel.name)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        if channel.isVerified { VerifiedBadge(size: 12) }
                    }
                    Text("\(Formatters.compactNumber(channel.followers)) followers")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            Button("Follow") {
                store.toggleFollow(channel.id)
            }
            .buttonStyle(.glassProminent)
            .tint(Theme.brand)
            .controlSize(.small)
            .accessibilityLabel("Follow \(channel.name)")
        }
        .padding(12)
        .frame(width: 150)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.surface))
    }
}

struct ChannelView: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.layoutMode) private var layout
    let channelID: String

    var body: some View {
        if let channel = store.channels.first(where: { $0.id == channelID }) {
            ScrollView {
                LazyVStack(spacing: 14) {
                    VStack(spacing: 6) {
                        ChannelAvatar(channel: channel, size: 84)
                        HStack(spacing: 4) {
                            Text(channel.name).font(.title2.weight(.bold))
                            if channel.isVerified { VerifiedBadge(size: 17) }
                        }
                        Text("Stream · \(Formatters.compactNumber(channel.followers)) followers")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(channel.description)
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 420)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Theme.surface))
                    .padding(.top, 8)

                    ForEach(channel.posts) { post in
                        ChannelPostView(channel: channel, post: post)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .defaultScrollAnchor(.bottom)
            .background { ChatWallpaperView().ignoresSafeArea() }
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button {
                        store.toggleChannelMute(channel.id)
                    } label: {
                        Label(channel.isMuted ? "Unmute stream" : "Mute stream", systemImage: channel.isMuted ? "bell.slash" : "bell")
                    }
                    .disabled(!channel.isFollowing)
                    Button {
                        Platform.copyToPasteboard("https://example.com/stream/\(channel.handle)")
                        store.showToast("link", "Stream link copied")
                    } label: {
                        Label("Share stream", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .safeAreaBar(edge: .bottom) {
                Button {
                    store.toggleFollow(channel.id)
                } label: {
                    Label(channel.isFollowing ? "Following" : "Follow", systemImage: channel.isFollowing ? "checkmark" : "plus")
                        .font(.headline)
                        .frame(maxWidth: 320)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.glassProminent)
                .tint(channel.isFollowing ? Theme.surfaceRaised : Theme.accent)
                .controlSize(.large)
                .padding(14)
                .accessibilityLabel(channel.isFollowing ? "Unfollow \(channel.name)" : "Follow \(channel.name)")
            }
            .navigationTitle(channel.name)
            .inlineNavigationTitle()
            .hideTabBar()
        } else {
            EmptyStateView(symbol: "dot.radiowaves.left.and.right", title: "Stream unavailable", message: "")
        }
    }
}

struct ChannelPostView: View {
    @Environment(ChatStore.self) private var store
    let channel: Channel
    let post: ChannelPost
    @State private var showPicker = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let artwork = post.artwork {
                ArtworkView(artwork: artwork)
                    .frame(height: 260)
                    .clipShape(.rect(cornerRadius: 14))
            }
            Text(RichText.make(post.text))
                .font(.body)
                .padding(.horizontal, 4)
            HStack {
                Label(Formatters.compactNumber(post.views), systemImage: "eye")
                Spacer()
                Text(Formatters.relative(post.date))
            }
            .font(.caption2)
            .foregroundStyle(Theme.bubbleMeta)
            .padding(.horizontal, 4)
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.incomingBubble))
        .overlay(alignment: .bottomLeading) {
            Button {
                showPicker = true
            } label: {
                HStack(spacing: 4) {
                    ForEach(post.reactions.sorted { $0.value > $1.value }.prefix(3), id: \.key) { emoji, _ in
                        Text(emoji).font(.system(size: 13))
                    }
                    Text(Formatters.compactNumber(post.reactions.values.reduce(0, +)))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(channel.myReactions[post.id] != nil ? Theme.brand : .secondary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(Theme.surfaceRaised))
                .overlay(Capsule().stroke(Theme.canvas, lineWidth: 2))
            }
            .buttonStyle(.plain)
            .offset(x: 12, y: 16)
            .popover(isPresented: $showPicker) {
                ReactionPickerBar(selected: channel.myReactions[post.id]) { emoji in
                    showPicker = false
                    store.reactToPost(post.id, in: channel.id, emoji: emoji)
                }
                .padding(6)
                .presentationCompactAdaptation(.popover)
            }
            .accessibilityLabel("React to post")
        }
        .padding(.bottom, 16)
        .frame(maxWidth: 560, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
