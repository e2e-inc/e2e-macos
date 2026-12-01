import SwiftUI

@main
struct E2EMacOSApp: App {
    @State private var settings: AppSettings
    @State private var router: Router
    @State private var store: ChatStore

    init() {
        let settings = AppSettings()
        let router = Router()
        _settings = State(initialValue: settings)
        _router = State(initialValue: router)
        _store = State(initialValue: ChatStore(settings: settings, router: router))
    }

    var body: some Scene {
        WindowGroup("e2e-macos") {
            RootView()
                .environment(store)
                .environment(router)
                .environment(settings)
                .preferredColorScheme(.dark)
                .tint(Theme.brand)
                .dynamicTypeSize(settings.fontSize.dynamicTypeSize)
                #if os(macOS)
                .frame(minWidth: 940, minHeight: 620)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 1320, height: 860)
        #endif
        .commands {
            AppCommands(router: router)
        }
    }
}

struct AppCommands: Commands {
    let router: Router

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Chat") { router.sheet = .newChat }
                .keyboardShortcut("n")
            Button("New Group") { router.sheet = .newGroup }
                .keyboardShortcut("n", modifiers: [.command, .shift])
        }
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") { router.section = .settings }
                .keyboardShortcut(",")
        }
        CommandMenu("Go") {
            ForEach(Array(AppSection.allCases.enumerated()), id: \.element) { index, section in
                Button(section.title) { router.section = section }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")))
            }
            Divider()
            Button("Archived Chats") {
                router.section = .chats
                router.openArchived()
            }
            Button("Saved Messages") { router.openStarred() }
        }
    }
}
