import SwiftUI
import PhotosUI

struct SheetHost: View {
    let sheet: AppSheet

    var body: some View {
        Group {
            switch sheet {
            case .newChat: NewChatSheet()
            case .newGroup: NavigationStack { NewGroupParticipantsView() }
            case .newContact: NavigationStack { NewContactView() }
            case .forward(let chatID, let messageID): ForwardSheet(sourceChatID: chatID, messageID: messageID)
            case .messageInfo(let chatID, let messageID): MessageInfoSheet(chatID: chatID, messageID: messageID)
            case .mediaGallery(let chatID): MediaGallerySheet(chatID: chatID)
            case .starred(let chatID): NavigationStack { StarredMessagesView(chatID: chatID, isSheet: true) }
            case .statusComposer: StatusComposer()
            case .pollComposer(let chatID): PollComposer(chatID: chatID)
            case .locationPicker(let chatID): LocationPicker(chatID: chatID)
            case .contactPicker(let chatID): ShareContactSheet(chatID: chatID)
            case .addParticipants(let chatID): AddParticipantsSheet(chatID: chatID)
            case .editGroup(let chatID): EditGroupSheet(chatID: chatID)
            case .profileEditor: NavigationStack { ProfileEditorView(isSheet: true) }
            case .newCall: NewCallSheet()
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, idealWidth: 520, minHeight: 600, idealHeight: 680)
        #endif
    }
}

// MARK: - Contact selection

struct ContactSelectionList: View {
    @Environment(ChatStore.self) private var store
    var excluded: Set<String> = []
    var multiSelect: Bool
    @Binding var selection: Set<String>
    var query: String
    var onSelect: (String) -> Void = { _ in }
    var trailing: ((Contact) -> AnyView)? = nil

    private var grouped: [(String, [Contact])] {
        let filtered = store.sortedContacts.filter {
            !excluded.contains($0.id) && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) || $0.phone.contains(query))
        }
        let groups = Dictionary(grouping: filtered) { String($0.name.prefix(1)).uppercased() }
        return groups.keys.sorted().map { ($0, groups[$0] ?? []) }
    }

    var body: some View {
        ForEach(grouped, id: \.0) { letter, contacts in
            Section(letter) {
                ForEach(contacts) { contact in
                    Button {
                        if multiSelect {
                            if selection.contains(contact.id) { selection.remove(contact.id) } else { selection.insert(contact.id) }
                        } else {
                            onSelect(contact.id)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            if multiSelect {
                                Image(systemName: selection.contains(contact.id) ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(selection.contains(contact.id) ? Theme.brand : .secondary)
                                    .contentTransition(.symbolEffect(.replace))
                            }
                            ContactRow(contact: contact)
                            if let trailing { trailing(contact) }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selection.contains(contact.id) ? .isSelected : [])
                }
            }
        }
    }
}

struct SelectedChips: View {
    @Environment(ChatStore.self) private var store
    @Binding var selection: Set<String>

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                ForEach(store.sortedContacts.filter { selection.contains($0.id) }) { contact in
                    Button {
                        withAnimation(.snappy) { _ = selection.remove(contact.id) }
                    } label: {
                        VStack(spacing: 4) {
                            ContactAvatar(contactID: contact.id, size: 48)
                                .overlay(alignment: .bottomTrailing) {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.white, .gray)
                                        .font(.system(size: 17))
                                }
                            Text(contact.firstName)
                                .font(.caption)
                                .lineLimit(1)
                                .frame(width: 60)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove \(contact.name)")
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
    }
}

// MARK: - New chat

struct NewChatSheet: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                if query.isEmpty {
                    Section {
                        NavigationLink {
                            NewGroupParticipantsView(onFinish: { dismiss() })
                        } label: {
                            actionRow("New group", symbol: "person.2.fill")
                        }
                        NavigationLink {
                            NewContactView(onFinish: { dismiss() })
                        } label: {
                            actionRow("New contact", symbol: "person.crop.circle.badge.plus")
                        }
                        Button {
                            dismiss()
                            router.section = .updates
                        } label: {
                            actionRow("Discover streams", symbol: "dot.radiowaves.left.and.right")
                        }
                        .buttonStyle(.plain)
                    }
                }
                Section {
                    Text("People on e2e-macos")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                ContactSelectionList(multiSelect: false, selection: .constant([]), query: query) { contactID in
                    dismiss()
                    router.openChat(store.chatID(forContact: contactID))
                }
            }
            #if os(iOS)
            .listStyle(.insetGrouped)
            #endif
            .searchable(text: $query, prompt: "Search name or number")
            .navigationTitle("New chat")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func actionRow(_ title: String, symbol: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.brandDeep)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.brand.opacity(0.15)))
            Text(title)
                .font(.body.weight(.medium))
        }
        .contentShape(.rect)
    }
}

struct NewContactView: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    var onFinish: (() -> Void)? = nil
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var phone = "+1 "

    var body: some View {
        Form {
            Section {
                TextField("First name", text: $firstName)
                TextField("Last name", text: $lastName)
            }
            Section {
                TextField("Phone", text: $phone)
                    #if os(iOS)
                    .keyboardType(.phonePad)
                    #endif
            } footer: {
                if isValid {
                    Label("This phone number is on e2e-macos.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Theme.brand)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("New contact")
        .inlineNavigationTitle()
        .toolbar {
            if onFinish == nil {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    let name = [firstName, lastName].filter { !$0.isEmpty }.joined(separator: " ")
                    let id = store.addContact(name: name, phone: phone)
                    if let onFinish { onFinish() } else { dismiss() }
                    router.openChat(store.chatID(forContact: id))
                }
                .disabled(!isValid)
            }
        }
    }

    private var isValid: Bool {
        !firstName.trimmingCharacters(in: .whitespaces).isEmpty && phone.filter(\.isNumber).count >= 7
    }
}

// MARK: - New group

struct NewGroupParticipantsView: View {
    @Environment(\.dismiss) private var dismiss
    var onFinish: (() -> Void)? = nil
    @State private var selection: Set<String> = []
    @State private var query = ""

    var body: some View {
        List {
            ContactSelectionList(excluded: ["team"], multiSelect: true, selection: $selection, query: query)
        }
        .safeAreaInset(edge: .top) {
            if !selection.isEmpty {
                SelectedChips(selection: $selection)
                    .background(.bar)
            }
        }
        .animation(.snappy, value: selection)
        .searchable(text: $query, prompt: "Search name or number")
        .navigationTitle("Add members")
        .inlineNavigationTitle()
        .toolbar {
            if onFinish == nil {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                NavigationLink("Next") {
                    NewGroupDetailsView(participantIDs: Array(selection), onFinish: onFinish)
                }
                .disabled(selection.isEmpty)
            }
        }
    }
}

struct NewGroupDetailsView: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    let participantIDs: [String]
    var onFinish: (() -> Void)?
    @State private var name = ""
    @State private var palette = 0
    @State private var symbol = "person.3.fill"
    @State private var disappearing: DisappearingTimer = .off

    private let symbols = ["person.3.fill", "house.fill", "briefcase.fill", "gamecontroller.fill", "airplane", "book.fill", "music.note", "sportscourt.fill", "fork.knife", "heart.fill", "graduationcap.fill", "paintpalette.fill"]

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    AvatarView(symbol: symbol, paletteIndex: palette, size: 64)
                    TextField("Group name (required)", text: $name)
                        .font(.title3)
                }
                .padding(.vertical, 6)
            }
            Section("Icon") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                    ForEach(symbols, id: \.self) { item in
                        Button {
                            symbol = item
                        } label: {
                            Image(systemName: item)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(symbol == item ? Theme.brand.opacity(0.2) : Color.secondary.opacity(0.1)))
                                .foregroundStyle(symbol == item ? Theme.brandDeep : .primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                    ForEach(0..<Theme.avatarTones.count, id: \.self) { index in
                        Button {
                            palette = index
                        } label: {
                            Circle()
                                .fill(Theme.avatarTone(index))
                                .frame(width: 32, height: 32)
                                .overlay(Circle().stroke(Color.primary, lineWidth: palette == index ? 2 : 0).padding(-3))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Color \(index + 1)")
                    }
                }
            }
            Section {
                Picker("Disappearing messages", selection: $disappearing) {
                    ForEach(DisappearingTimer.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
            }
            Section("Members: \(participantIDs.count)") {
                ForEach(participantIDs, id: \.self) { id in
                    if let contact = store.contact(id) {
                        ContactRow(contact: contact)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("New group")
        .inlineNavigationTitle()
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Create") {
                    let id = store.createGroup(name: name.trimmingCharacters(in: .whitespaces), participantIDs: participantIDs, paletteIndex: palette, symbol: symbol)
                    if disappearing != .off { store.setDisappearing(disappearing, for: id) }
                    if let onFinish { onFinish() } else { dismiss() }
                    router.openChat(id)
                }
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }
}

// MARK: - Forward

struct ForwardSheet: View {
    @Environment(ChatStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let sourceChatID: String
    let messageID: UUID
    @State private var selection: Set<String> = []
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                if let message = store.message(messageID, in: sourceChatID) {
                    Section {
                        HStack(spacing: 8) {
                            if let symbol = message.content.previewSymbol { Image(systemName: symbol) }
                            Text(message.content.previewText).lineLimit(2)
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }
                }
                Section("Recent chats") {
                    ForEach(store.inboxChats.filter { !$0.isBlocked && !$0.hasLeft && (query.isEmpty || store.title(for: $0).localizedCaseInsensitiveContains(query)) }) { chat in
                        Button {
                            if selection.contains(chat.id) { selection.remove(chat.id) } else { selection.insert(chat.id) }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: selection.contains(chat.id) ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(selection.contains(chat.id) ? Theme.brand : .secondary)
                                ChatAvatar(chat: chat, size: 40)
                                Text(store.title(for: chat))
                                Spacer()
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .searchable(text: $query)
            .navigationTitle("Forward to…")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(selection.isEmpty ? "Send" : "Send (\(selection.count))") {
                        store.forward(messageID, from: sourceChatID, to: Array(selection))
                        dismiss()
                    }
                    .disabled(selection.isEmpty)
                }
            }
        }
    }
}

// MARK: - Message info

struct MessageInfoSheet: View {
    @Environment(ChatStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let chatID: String
    let messageID: UUID

    var body: some View {
        NavigationStack {
            Group {
                if let message = store.message(messageID, in: chatID), let chat = store.chat(chatID) {
                    List {
                        Section {
                            HStack {
                                Spacer()
                                MessageContentView(message: message, chat: chat, maxWidth: 300)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .bubbleBackground(isOutgoing: true, shape: BubbleShape(isOutgoing: true))
                                    .allowsHitTesting(false)
                            }
                            .padding(.vertical, 8)
                            .listRowBackground(ChatWallpaperView())
                        }
                        Section {
                            receiptRow("Read", symbol: "checkmark", color: Theme.readTick, date: message.readAt, double: true)
                            receiptRow("Delivered", symbol: "checkmark", color: .secondary, date: message.deliveredAt, double: true)
                            receiptRow("Sent", symbol: "checkmark", color: .secondary, date: message.status >= .sent ? message.date : nil, double: false)
                        }
                        if chat.isGroup {
                            Section("Read by") {
                                ForEach(chat.participantIDs.prefix(message.status == .read ? chat.participantIDs.count : 0), id: \.self) { id in
                                    HStack {
                                        ContactAvatar(contactID: id, size: 30)
                                        Text(store.name(for: id))
                                        Spacer()
                                        Text(Formatters.time(message.readAt ?? message.date))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                if message.status != .read {
                                    Text("Not read yet").foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                } else {
                    EmptyStateView(symbol: "info.circle", title: "Message unavailable", message: "This message no longer exists.")
                }
            }
            .navigationTitle("Message info")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func receiptRow(_ title: String, symbol: String, color: Color, date: Date?, double: Bool) -> some View {
        HStack {
            ReceiptTicks(status: double ? (title == "Read" ? .read : .delivered) : .sent)
            Text(title)
                .font(.body.weight(.medium))
            Spacer()
            Text(date.map { Formatters.relative($0) } ?? "—")
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Media gallery

struct MediaGallerySheet: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    let chatID: String
    @State private var tab = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Type", selection: $tab) {
                    Text("Media").tag(0)
                    Text("Docs").tag(1)
                    Text("Links").tag(2)
                }
                .pickerStyle(.segmented)
                .padding()
                ScrollView {
                    switch tab {
                    case 0: mediaGrid
                    case 1: docsList
                    default: linksList
                    }
                }
            }
            .navigationTitle(store.chat(chatID).map { store.title(for: $0) } ?? "Media")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var mediaGrid: some View {
        let media = store.mediaMessages(in: chatID)
        return Group {
            if media.isEmpty {
                EmptyStateView(symbol: "photo.on.rectangle", title: "No media", message: "Photos you share in this chat will appear here.")
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 2)], spacing: 2) {
                    ForEach(media) { message in
                        if case .image(let attachment, _) = message.content {
                            Button {
                                dismiss()
                                router.imageViewer = ImageViewerItem(chatID: chatID, messageID: message.id)
                            } label: {
                                Color.clear
                                    .aspectRatio(1, contentMode: .fit)
                                    .overlay { MediaView(media: attachment) }
                                    .clipped()
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Photo from \(Formatters.chatListStamp(message.date))")
                        }
                    }
                }
            }
        }
    }

    private var docsList: some View {
        let docs = store.documentMessages(in: chatID)
        return VStack(spacing: 10) {
            if docs.isEmpty {
                EmptyStateView(symbol: "doc", title: "No documents", message: "Documents you share will appear here.")
            }
            ForEach(docs) { message in
                if case .document(let doc) = message.content {
                    HStack(spacing: 12) {
                        DocumentIcon(fileExtension: doc.fileExtension)
                        VStack(alignment: .leading) {
                            Text(doc.name).font(.subheadline.weight(.medium))
                            Text("\(doc.formattedSize) · \(Formatters.chatListStamp(message.date))").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(12)
                    .background(Theme.quoteBackground, in: .rect(cornerRadius: 12))
                }
            }
        }
        .padding()
    }

    private var linksList: some View {
        let links = store.linkMessages(in: chatID)
        return VStack(alignment: .leading, spacing: 10) {
            if links.isEmpty {
                EmptyStateView(symbol: "link", title: "No links", message: "Links you share will appear here.")
            }
            ForEach(links) { message in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "link")
                        .frame(width: 40, height: 40)
                        .background(Theme.brand.opacity(0.15), in: .rect(cornerRadius: 8))
                    Text(RichText.make(message.content.plainText))
                        .font(.subheadline)
                    Spacer()
                }
                .padding(12)
                .background(Theme.quoteBackground, in: .rect(cornerRadius: 12))
            }
        }
        .padding()
    }
}

// MARK: - Starred

struct StarredMessagesView: View {
    @Environment(ChatStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss
    let chatID: String?
    var isSheet = false

    var body: some View {
        let hits = store.starredMessages(in: chatID)
        List {
            if hits.isEmpty {
                EmptyStateView(symbol: "bookmark", title: "Nothing saved yet", message: "Touch and hold any message and choose Save to keep it here.")
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            ForEach(hits) { hit in
                Button {
                    if isSheet { dismiss() }
                    router.openChat(hit.chatID, focusing: hit.message.id)
                } label: {
                    MessageHitRow(hit: hit)
                }
                .buttonStyle(.plain)
                .swipeActions {
                    Button {
                        store.toggleStar(hit.message.id, in: hit.chatID)
                    } label: {
                        Label("Remove", systemImage: "bookmark.slash")
                    }
                    .tint(.orange)
                }
                .contextMenu {
                    Button {
                        store.toggleStar(hit.message.id, in: hit.chatID)
                    } label: {
                        Label("Remove", systemImage: "bookmark.slash")
                    }
                }
            }
        }
        .navigationTitle("Saved messages")
        .inlineNavigationTitle()
        .toolbar {
            if isSheet {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Poll composer

struct PollComposer: View {
    @Environment(ChatStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let chatID: String
    @State private var question = ""
    @State private var options: [String] = ["", ""]
    @State private var allowsMultiple = true

    private var validOptions: [String] {
        options.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Question") {
                    TextField("Ask question", text: $question, axis: .vertical)
                }
                Section("Options") {
                    ForEach(options.indices, id: \.self) { index in
                        HStack {
                            TextField("+ Add option", text: Binding(
                                get: { options.indices.contains(index) ? options[index] : "" },
                                set: { value in
                                    guard options.indices.contains(index) else { return }
                                    options[index] = value
                                    if index == options.count - 1, !value.isEmpty, options.count < 12 { options.append("") }
                                }
                            ))
                            if options.count > 2, !options[index].isEmpty {
                                Button {
                                    options.remove(at: index)
                                } label: {
                                    Image(systemName: "minus.circle.fill").foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Remove option")
                            }
                        }
                    }
                }
                Section {
                    Toggle("Allow multiple answers", isOn: $allowsMultiple)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Create poll")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") {
                        store.send(.poll(Poll(question: question.trimmingCharacters(in: .whitespacesAndNewlines), options: validOptions.map { PollOption(text: $0) }, allowsMultipleAnswers: allowsMultiple)), to: chatID)
                        dismiss()
                    }
                    .disabled(question.trimmingCharacters(in: .whitespaces).isEmpty || validOptions.count < 2)
                }
            }
        }
    }
}

// MARK: - Location

struct LocationPicker: View {
    @Environment(ChatStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let chatID: String

    private let places: [LocationAttachment] = [
        LocationAttachment(name: "Blue Bottle Coffee", address: "66 Mint St, San Francisco", latitude: 37.78, longitude: -122.40),
        LocationAttachment(name: "Golden Gate Park", address: "501 Stanyan St, San Francisco", latitude: 37.77, longitude: -122.45),
        LocationAttachment(name: "Ferry Building", address: "1 Ferry Building, San Francisco", latitude: 37.79, longitude: -122.39),
        LocationAttachment(name: "Tartine Bakery", address: "600 Guerrero St, San Francisco", latitude: 37.76, longitude: -122.42),
        LocationAttachment(name: "Dolores Park", address: "Dolores St & 19th St, San Francisco", latitude: 37.759, longitude: -122.427),
    ]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ZStack {
                        MapSketch(seed: 42)
                        Image(systemName: "location.circle.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(.white, Color(hex: 0x1F7AEC))
                            .background(Circle().fill(Color(hex: 0x1F7AEC).opacity(0.2)).frame(width: 80, height: 80))
                    }
                    .frame(height: 220)
                    .listRowInsets(EdgeInsets())
                }
                Section {
                    Button {
                        send(LocationAttachment(name: "Current location", address: "Accurate to 12 metres", latitude: 37.7749, longitude: -122.4194, isLive: true))
                    } label: {
                        row("Share live location", subtitle: "Updates in real time as you move", symbol: "location.fill.viewfinder", tint: Theme.brand)
                    }
                    Button {
                        send(LocationAttachment(name: "Current location", address: "Accurate to 12 metres", latitude: 37.7749, longitude: -122.4194))
                    } label: {
                        row("Send your current location", subtitle: "Accurate to 12 metres", symbol: "location.fill", tint: Color(hex: 0x1F7AEC))
                    }
                }
                Section("Nearby places") {
                    ForEach(places, id: \.name) { place in
                        Button {
                            send(place)
                        } label: {
                            row(place.name, subtitle: place.address, symbol: "mappin", tint: Theme.danger)
                        }
                    }
                }
            }
            .buttonStyle(.plain)
            .navigationTitle("Send location")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func row(_ title: String, subtitle: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Circle().fill(tint))
            VStack(alignment: .leading) {
                Text(title).font(.body.weight(.medium))
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .contentShape(.rect)
    }

    private func send(_ location: LocationAttachment) {
        store.send(.location(location), to: chatID)
        dismiss()
    }
}

// MARK: - Share contact

struct ShareContactSheet: View {
    @Environment(ChatStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let chatID: String
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                ContactSelectionList(multiSelect: false, selection: .constant([]), query: query) { id in
                    if let contact = store.contact(id) {
                        store.send(.contact(ContactCard(name: contact.name, phone: contact.phone, contactID: id)), to: chatID)
                    }
                    dismiss()
                }
            }
            .searchable(text: $query)
            .navigationTitle("Share contact")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Group management

struct AddParticipantsSheet: View {
    @Environment(ChatStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let chatID: String
    @State private var selection: Set<String> = []
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                ContactSelectionList(excluded: Set(store.chat(chatID)?.participantIDs ?? []).union(["team"]), multiSelect: true, selection: $selection, query: query)
            }
            .searchable(text: $query)
            .navigationTitle("Add members")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        store.addParticipants(Array(selection), to: chatID)
                        dismiss()
                    }
                    .disabled(selection.isEmpty)
                }
            }
        }
    }
}

struct EditGroupSheet: View {
    @Environment(ChatStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let chatID: String
    @State private var name = ""
    @State private var details = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Group name") {
                    TextField("Group name", text: $name)
                }
                Section("Description") {
                    TextField("Add group description", text: $details, axis: .vertical)
                        .lineLimit(3...8)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Edit group")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.updateGroup(chatID, name: name, description: details)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                name = store.chat(chatID)?.groupName ?? ""
                details = store.chat(chatID)?.groupDescription ?? ""
            }
        }
    }
}

// MARK: - New call

struct NewCallSheet: View {
    @Environment(ChatStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        Platform.copyToPasteboard("https://call.example.com/\(UUID().uuidString.prefix(10).lowercased())")
                        store.showToast("link", "Call link copied")
                        dismiss()
                    } label: {
                        Label("New call link", systemImage: "link")
                            .foregroundStyle(Theme.brandDeep)
                    }
                }
                ContactSelectionList(excluded: ["team"], multiSelect: false, selection: .constant([]), query: query, onSelect: { _ in }, trailing: { contact in
                    AnyView(
                        HStack(spacing: 14) {
                            Button {
                                dismiss()
                                store.startCall(with: [contact.id], video: false)
                            } label: {
                                Image(systemName: "phone").foregroundStyle(Theme.brandDeep)
                            }
                            .accessibilityLabel("Voice call \(contact.name)")
                            Button {
                                dismiss()
                                store.startCall(with: [contact.id], video: true)
                            } label: {
                                Image(systemName: "video").foregroundStyle(Theme.brandDeep)
                            }
                            .accessibilityLabel("Video call \(contact.name)")
                        }
                        .buttonStyle(.plain)
                        .font(.title3)
                    )
                })
            }
            .searchable(text: $query)
            .navigationTitle("New call")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}
