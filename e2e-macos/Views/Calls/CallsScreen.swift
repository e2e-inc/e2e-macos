import SwiftUI

struct CallsScreen: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.layoutMode) private var layout
    @State private var showMissedOnly = false
    @State private var query = ""

    private var records: [CallRecord] {
        store.calls.filter { record in
            (!showMissedOnly || record.direction == .missed)
                && (query.isEmpty || record.participantIDs.contains { store.name(for: $0).localizedCaseInsensitiveContains(query) })
        }
    }

    private var favorites: [Contact] {
        store.chats.filter { $0.isFavorite && !$0.isGroup }.compactMap { store.directContact(of: $0) }.filter { !$0.isBusiness }
    }

    var body: some View {
        list
            .navigationTitle("Calls")
            .largeNavigationTitle()
            .searchable(text: $query, prompt: "Search")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        router.sheet = .newCall
                    } label: {
                        Label("New call", systemImage: "phone.badge.plus")
                    }
                    .help("New call")
                }
            }
    }

    private var list: some View {
        List {
            HStack {
                FilterBar(
                    items: [false, true],
                    selection: $showMissedOnly,
                    title: { $0 ? "Missed" : "All" },
                    count: { $0 ? store.calls.filter { $0.direction == .missed }.count : 0 }
                )
                Spacer()
            }
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            if !favorites.isEmpty && query.isEmpty {
                Section {
                    ForEach(favorites) { contact in
                        HStack(spacing: 12) {
                            ContactAvatar(contactID: contact.id, size: 44)
                            Text(contact.name)
                                .font(.body.weight(.medium))
                            Spacer()
                            callButtons(for: [contact.id])
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                } header: {
                    Text("Favorites")
                }
            }

            Section {
                if records.isEmpty {
                    EmptyStateView(symbol: showMissedOnly ? "phone.arrow.down.left" : "phone", title: showMissedOnly ? "No missed calls" : "No calls yet", message: "Start a call with the button above.")
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                ForEach(records) { record in
                    Button {
                        if layout == .regular {
                            router.selectedCallID = record.id
                        } else {
                            store.startCall(with: record.participantIDs, video: record.isVideo)
                        }
                    } label: {
                        CallRecordRow(record: record)
                    }
                    .buttonStyle(.plain)
                    .listRowSeparator(.hidden)
                    .listRowBackground(
                        RoundedRectangle(cornerRadius: 18)
                            .fill(layout == .regular && router.selectedCallID == record.id ? Theme.brand.opacity(0.16) : .clear)
                            .padding(.horizontal, 8)
                    )
                    .swipeActions {
                        Button(role: .destructive) {
                            store.deleteCallRecords([record.id])
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                    .contextMenu {
                        Button {
                            store.startCall(with: record.participantIDs, video: false)
                        } label: {
                            Label("Voice call", systemImage: "phone")
                        }
                        Button {
                            store.startCall(with: record.participantIDs, video: true)
                        } label: {
                            Label("Video call", systemImage: "video")
                        }
                        if record.participantIDs.count == 1, let id = record.participantIDs.first {
                            Button {
                                router.openChat(store.chatID(forContact: id))
                            } label: {
                                Label("Message", systemImage: "message")
                            }
                        }
                        Divider()
                        Button(role: .destructive) {
                            store.deleteCallRecords([record.id])
                        } label: {
                            Label("Delete from call log", systemImage: "trash")
                        }
                    }
                }
            } header: {
                Text("Recent")
            }

            Label("Your personal calls are end-to-end encrypted", systemImage: "lock.fill")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private func callButtons(for ids: [String]) -> some View {
        HStack(spacing: 16) {
            Button {
                store.startCall(with: ids, video: false)
            } label: {
                Image(systemName: "phone")
            }
            .accessibilityLabel("Voice call")
            Button {
                store.startCall(with: ids, video: true)
            } label: {
                Image(systemName: "video")
            }
            .accessibilityLabel("Video call")
        }
        .buttonStyle(.plain)
        .font(.title3)
        .foregroundStyle(Theme.brandDeep)
    }
}

struct CallRecordRow: View {
    @Environment(ChatStore.self) private var store
    let record: CallRecord

    var body: some View {
        HStack(spacing: 12) {
            if record.participantIDs.count > 1 {
                AvatarView(symbol: "person.3.fill", paletteIndex: 0, size: 48)
            } else {
                ContactAvatar(contactID: record.participantIDs.first ?? "", size: 48)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(record.participantIDs.map { store.name(for: $0, short: record.participantIDs.count > 1) }.joined(separator: ", "))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(record.direction == .missed ? Theme.missed : .primary)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Image(systemName: directionSymbol)
                        .foregroundStyle(record.direction == .missed ? Theme.missed : Theme.brand)
                    Text(directionLabel)
                    if record.duration > 0 {
                        Text("· \(Formatters.callDuration(record.duration))")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(Formatters.chatListStamp(record.date))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Image(systemName: record.isVideo ? "video" : "phone")
                    .foregroundStyle(Theme.brandDeep)
            }
        }
        .padding(.vertical, 6)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var directionSymbol: String {
        switch record.direction {
        case .incoming: "arrow.down.left"
        case .outgoing: "arrow.up.right"
        case .missed: "arrow.down.left"
        }
    }

    private var directionLabel: String {
        switch record.direction {
        case .incoming: "Incoming"
        case .outgoing: "Outgoing"
        case .missed: "Missed"
        }
    }
}

struct CallsDetailView: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router

    var body: some View {
        if let id = router.selectedCallID, let record = store.calls.first(where: { $0.id == id }) {
            Form {
                Section {
                    VStack(spacing: 12) {
                        if record.participantIDs.count > 1 {
                            AvatarView(symbol: "person.3.fill", paletteIndex: 0, size: 96)
                        } else {
                            ContactAvatar(contactID: record.participantIDs.first ?? "", size: 96)
                        }
                        Text(record.participantIDs.map { store.name(for: $0) }.joined(separator: ", "))
                            .font(.title2.weight(.bold))
                            .multilineTextAlignment(.center)
                        HStack(spacing: 12) {
                            if record.participantIDs.count == 1, let contactID = record.participantIDs.first {
                                Button("Message", systemImage: "message.fill") {
                                    router.openChat(store.chatID(forContact: contactID))
                                }
                            }
                            Button("Voice", systemImage: "phone.fill") {
                                store.startCall(with: record.participantIDs, video: false)
                            }
                            Button("Video", systemImage: "video.fill") {
                                store.startCall(with: record.participantIDs, video: true)
                            }
                        }
                        .buttonStyle(.glass)
                        .controlSize(.large)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                Section(record.date.formatted(date: .complete, time: .omitted)) {
                    LabeledContent {
                        Text(record.duration > 0 ? Formatters.callDuration(record.duration) : record.direction == .missed ? "Missed" : "Not answered")
                    } label: {
                        Label {
                            VStack(alignment: .leading) {
                                Text("\(record.direction == .missed ? "Missed" : record.direction == .incoming ? "Incoming" : "Outgoing") \(record.isVideo ? "video" : "voice") call")
                                Text(Formatters.time(record.date)).font(.caption).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: record.isVideo ? "video.fill" : "phone.fill")
                                .foregroundStyle(record.direction == .missed ? Theme.missed : Theme.accent)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Call info")
        } else {
            ContentUnavailableView {
                Label("Calls", systemImage: "phone")
            } description: {
                Text("Make end-to-end encrypted voice and video calls to anyone on e2e-macos.")
            } actions: {
                Button("Start a new call", systemImage: "phone.badge.plus") { router.sheet = .newCall }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
            }
        }
    }
}

// MARK: - Active call

struct CallScreen: View {
    @Environment(ChatStore.self) private var store
    let call: CallSession
    @State private var selfViewOffset: CGSize = .zero

    private var title: String {
        call.participantIDs.map { store.name(for: $0, short: call.participantIDs.count > 1) }.joined(separator: ", ")
    }

    private var palette: [Color] {
        [Theme.avatarTone(store.contact(call.participantIDs.first ?? "")?.paletteIndex ?? 0), Theme.surface]
    }

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()
            CallBackdrop(colors: palette, isVideo: call.isVideo && call.phase == .connected)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                Spacer()
                if !(call.isVideo && call.phase == .connected) {
                    ZStack {
                        if call.phase == .calling || call.phase == .ringing || call.phase == .incoming {
                            PulseRings(color: .white)
                                .frame(width: 220, height: 220)
                        }
                        if call.participantIDs.count > 1 {
                            AvatarView(symbol: "person.3.fill", paletteIndex: 0, size: 128)
                        } else {
                            ContactAvatar(contactID: call.participantIDs.first ?? "", size: 128)
                        }
                    }
                }
                Text(title)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .shadow(color: .black.opacity(0.3), radius: 6)
                statusLine
                Spacer()
                Spacer()
            }
            .padding(.horizontal, 24)

            if call.isVideo, call.phase == .connected {
                SelfViewTile(isCameraOn: call.isCameraOn)
                    .offset(selfViewOffset)
                    .gesture(DragGesture().onChanged { selfViewOffset = $0.translation }.onEnded { _ in })
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, 90)
                    .padding(.trailing, 20)
            }
        }
        .overlay(alignment: .top) {
            HStack {
                GlassIconButton(symbol: "arrow.down.right.and.arrow.up.left", label: "Minimize call") {
                    withAnimation(.smooth) { call.isMinimized = true }
                }
                Spacer()
                Label("End-to-end encrypted", systemImage: "lock.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .glassEffect(.clear, in: .capsule)
                Spacer()
                GlassIconButton(symbol: "person.badge.plus", label: "Add participant") {
                    store.showToast("person.badge.plus", "Group calls support up to 32 people")
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, Platform.isMac ? 20 : 8)
        }
        .overlay(alignment: .bottom) {
            controls
                .padding(.bottom, 30)
                .padding(.horizontal, 16)
        }
        .environment(\.colorScheme, .dark)
        .onKeyPress(.escape) {
            withAnimation(.smooth) { call.isMinimized = true }
            return .handled
        }
    }

    @ViewBuilder
    private var statusLine: some View {
        Group {
            switch call.phase {
            case .incoming:
                Text("Incoming \(call.isVideo ? "video" : "voice") call…")
            case .calling:
                Text("Calling…")
            case .ringing:
                Text("Ringing…")
            case .connected:
                if let connectedAt = call.connectedAt {
                    Text(connectedAt, style: .timer).monospacedDigit()
                }
            case .ended(let reason):
                Text(reason)
            }
        }
        .font(.headline)
        .foregroundStyle(.white.opacity(0.85))
        .contentTransition(.opacity)
        .accessibilityIdentifier("call-status")
    }

    @ViewBuilder
    private var controls: some View {
        if call.phase == .incoming {
            HStack(spacing: 70) {
                VStack(spacing: 8) {
                    Button {
                        store.endCall(reason: "Call declined")
                    } label: {
                        Image(systemName: "phone.down.fill")
                            .font(.system(size: 26))
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.circle)
                    .tint(Theme.danger)
                    .controlSize(.extraLarge)
                    .accessibilityLabel("Decline")
                    Text("Decline").font(.caption).foregroundStyle(.white)
                }
                VStack(spacing: 8) {
                    Button {
                        withAnimation(.smooth) { store.acceptIncomingCall() }
                    } label: {
                        Image(systemName: call.isVideo ? "video.fill" : "phone.fill")
                            .font(.system(size: 26))
                            .frame(width: 44, height: 44)
                            .symbolEffect(.wiggle, options: .repeating)
                    }
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.circle)
                    .tint(Theme.success)
                    .controlSize(.extraLarge)
                    .accessibilityLabel("Accept")
                    Text("Accept").font(.caption).foregroundStyle(.white)
                }
            }
        } else {
            GlassEffectContainer(spacing: 14) {
                HStack(spacing: 14) {
                    toggleButton(call.isSpeakerOn ? "speaker.wave.3.fill" : "speaker.fill", label: "Speaker", isOn: call.isSpeakerOn) { call.isSpeakerOn.toggle() }
                    toggleButton(call.isCameraOn ? "video.fill" : "video.slash.fill", label: call.isCameraOn ? "Turn camera off" : "Turn camera on", isOn: call.isCameraOn) {
                        call.isCameraOn.toggle()
                        if call.isCameraOn { call.isVideo = true }
                    }
                    toggleButton(call.isMuted ? "mic.slash.fill" : "mic.fill", label: call.isMuted ? "Unmute" : "Mute", isOn: call.isMuted) { call.isMuted.toggle() }
                    if call.isVideo {
                        toggleButton("arrow.triangle.2.circlepath.camera", label: "Flip camera", isOn: false) { call.isUsingFrontCamera.toggle() }
                    }
                    Button {
                        store.endCall()
                    } label: {
                        Image(systemName: "phone.down.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 58, height: 58)
                            .background(Circle().fill(Theme.danger))
                            .contentShape(.circle)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.tint(Theme.danger).interactive(), in: .circle)
                    .accessibilityLabel("End call")
                    .accessibilityIdentifier("end-call")
                }
                .padding(10)
            }
            .disabled({ if case .ended = call.phase { return true } else { return false } }())
        }
    }

    private func toggleButton(_ symbol: String, label: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .frame(width: 34, height: 34)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.extraLarge)
        .tint(isOn ? .white : nil)
        .foregroundStyle(isOn ? .black : .white)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Behind a call: the (mock) remote camera feed for video, a quiet graphite field for voice.
/// The glass call controls float over it.
struct CallBackdrop: View {
    let colors: [Color]
    var isVideo: Bool

    var body: some View {
        if isVideo {
            ArtworkView(artwork: .lake)
                .overlay(Color.black.opacity(0.15))
        } else {
            ZStack {
                Color.black
                RadialGradient(colors: [(colors.first ?? Theme.surface).opacity(0.9), .clear], center: .top, startRadius: 0, endRadius: 700)
            }
        }
    }
}

struct PulseRings: View {
    let color: Color

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<3) { index in
                    let phase = (t / 2.4 + Double(index) / 3).truncatingRemainder(dividingBy: 1)
                    Circle()
                        .stroke(color.opacity(0.5 * (1 - phase)), lineWidth: 2)
                        .scaleEffect(0.6 + phase * 0.6)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct SelfViewTile: View {
    @Environment(AppSettings.self) private var settings
    var isCameraOn: Bool

    var body: some View {
        ZStack {
            if isCameraOn {
                Theme.avatarTone(settings.paletteIndex)
                Image(systemName: "person.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(.white.opacity(0.85))
                    .offset(y: 16)
            } else {
                Color.black.opacity(0.6)
                Image(systemName: "video.slash.fill")
                    .foregroundStyle(.white)
            }
        }
        .frame(width: 112, height: 160)
        .clipShape(.rect(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(.white.opacity(0.4), lineWidth: 1))
        .shadow(radius: 10)
        .accessibilityLabel("Your camera preview")
    }
}
