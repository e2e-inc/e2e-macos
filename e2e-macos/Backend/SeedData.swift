import Foundation

struct SeedData {
    var contacts: [Contact]
    var chats: [Chat]
    var stories: [StatusStory]
    var myStatus: [StatusItem]
    var channels: [Channel]
    var calls: [CallRecord]

    private static func minutesAgo(_ minutes: Double) -> Date {
        Date.now.addingTimeInterval(-minutes * 60)
    }

    private static func day(_ daysAgo: Int, _ hour: Int, _ minute: Int) -> Date {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: .now)
        let base = calendar.date(byAdding: .day, value: -daysAgo, to: start) ?? start
        let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: base) ?? base
        return min(date, Date.now.addingTimeInterval(-90))
    }

    private static func msg(_ sender: String, _ date: Date, _ text: String, status: ReceiptStatus = .read, reactions: [String: String] = [:], starred: Bool = false, edited: Bool = false, replyTo: UUID? = nil, id: UUID = UUID()) -> Message {
        Message(id: id, senderID: sender, date: date, content: .text(text), status: status, replyToID: replyTo, reactions: reactions, isStarred: starred, isEdited: edited)
    }

    private static func content(_ sender: String, _ date: Date, _ content: MessageContent, status: ReceiptStatus = .read, reactions: [String: String] = [:], starred: Bool = false, forwarded: Bool = false) -> Message {
        Message(senderID: sender, date: date, content: content, status: status, reactions: reactions, isStarred: starred, isForwarded: forwarded)
    }

    static func make() -> SeedData {
        let me = Me.id
        let contacts: [Contact] = [
            Contact(id: "team", name: "e2e-macos Team", phone: "+1 555 0100", about: "Official account · Tips & updates", paletteIndex: 10, isOnline: false, isBusiness: true, isVerified: true, persona: .business),
            Contact(id: "mom", name: "Mom", phone: "+48 601 222 333", about: "Family first ❤️", paletteIndex: 3, isOnline: true, persona: .family),
            Contact(id: "alex", name: "Alex Rivera", phone: "+1 415 555 0142", about: "Building things on the internet", paletteIndex: 4, isOnline: true, persona: .colleague),
            Contact(id: "priya", name: "Priya Sharma", phone: "+44 7700 900123", about: "Coffee, code, climbing ☕️🧗‍♀️", paletteIndex: 9, lastSeen: minutesAgo(25), persona: .hiker),
            Contact(id: "jonas", name: "Jonas Weber", phone: "+49 151 2345 6789", about: "Available", paletteIndex: 7, lastSeen: minutesAgo(180), persona: .colleague),
            Contact(id: "sofia", name: "Sofia Martínez", phone: "+34 612 345 678", about: "🌊 Somewhere by the sea", paletteIndex: 6, isOnline: true, persona: .foodie),
            Contact(id: "kenji", name: "Kenji Tanaka", phone: "+81 90 1234 5678", about: "📷 Film photography", paletteIndex: 1, lastSeen: minutesAgo(8), persona: .friendly),
            Contact(id: "amara", name: "Amara Okafor", phone: "+234 803 123 4567", about: "Product @ somewhere cool", paletteIndex: 5, lastSeen: minutesAgo(65), persona: .colleague),
            Contact(id: "liam", name: "Liam O'Connor", phone: "+353 85 123 4567", about: "Sláinte 🍀", paletteIndex: 11, lastSeen: minutesAgo(1_400), persona: .hiker),
            Contact(id: "chloe", name: "Chloé Dubois", phone: "+33 6 12 34 56 78", about: "Paris · Design · Croissants", paletteIndex: 8, isOnline: true, persona: .foodie),
            Contact(id: "mateo", name: "Mateo Rossi", phone: "+39 312 345 6789", about: "Forza! ⚽️", paletteIndex: 2, lastSeen: minutesAgo(300), persona: .friendly),
            Contact(id: "hannah", name: "Hannah Kim", phone: "+82 10 1234 5678", about: "Busy, text me", paletteIndex: 0, lastSeen: minutesAgo(45), persona: .friendly),
            Contact(id: "noah", name: "Noah Fischer", phone: "+41 79 123 45 67", about: "At the gym 💪", paletteIndex: 4, lastSeen: minutesAgo(2_900), persona: .hiker),
            Contact(id: "zara", name: "Zara Ahmed", phone: "+971 50 123 4567", about: "Reading 📚", paletteIndex: 9, lastSeen: minutesAgo(15), persona: .friendly),
            Contact(id: "olivia", name: "Olivia Brown", phone: "+61 412 345 678", about: "New here 👋", paletteIndex: 6, lastSeen: minutesAgo(600), persona: .friendly),
            Contact(id: "ethan", name: "Ethan Nguyen", phone: "+1 206 555 0199", about: "QA all the things ✅", paletteIndex: 1, lastSeen: minutesAgo(95), persona: .colleague),
        ]

        // MARK: Direct chats

        let alexQuestion = UUID()
        let alex = Chat(id: "chat-alex", kind: .direct, participantIDs: ["alex"], isPinned: true, isFavorite: true, messages: [
            msg("alex", day(1, 18, 2), "Did you get a chance to look at the new onboarding flow?"),
            msg(me, day(1, 18, 10), "Yes! The welcome screen is *so* much cleaner now"),
            msg(me, day(1, 18, 10), "Left a few comments on the copy"),
            msg("alex", day(1, 18, 14), "Legend 🙌", reactions: [me: "❤️"]),
            content("alex", day(0, 9, 12), .document(DocumentAttachment(name: "Q4 Roadmap.pdf", sizeBytes: 2_480_000, pages: 14))),
            msg("alex", day(0, 9, 13), "Here's the roadmap draft. Can you check the e2e section before the review?", id: alexQuestion),
            msg(me, day(0, 9, 40), "On it. The agent-driven tests should go first, they caught 3 regressions last sprint", replyTo: alexQuestion),
            msg("alex", day(0, 9, 41), "Agreed 💯 let's lead with that"),
            content(me, day(0, 9, 45), .voice(.random(duration: 23, seed: 7))),
            msg("alex", minutesAgo(14), "Btw are we still on for lunch? 🍜", status: .read),
        ])

        var mom = Chat(id: "chat-mom", kind: .direct, participantIDs: ["mom"], isPinned: true, isFavorite: true, messages: [
            msg("mom", day(2, 19, 30), "Did you eat today? 🍲"),
            msg(me, day(2, 19, 45), "Yes mom 😄 made pierogi!"),
            content(me, day(2, 19, 46), .image(MediaAttachment(artwork: .blossom, aspectRatio: 1), caption: "Look at the cherry blossoms near my place 🌸"), reactions: ["mom": "😍"]),
            msg("mom", day(2, 20, 2), "Beautiful!! Send more pictures ❤️"),
            msg("mom", day(0, 8, 5), "Good morning sunshine ☀️"),
            msg("mom", minutesAgo(32), "Don't forget Sunday lunch at grandma's, 1pm"),
            msg("mom", minutesAgo(31), "And bring the cake 🎂"),
        ])
        mom.unreadCount = 2
        mom.firstUnreadMessageID = mom.messages[5].id

        var sofia = Chat(id: "chat-sofia", kind: .direct, participantIDs: ["sofia"], messages: [
            msg(me, day(3, 12, 0), "How was Lisbon??"),
            msg("sofia", day(3, 12, 30), "Unreal. I ate pastéis de nata every single day"),
            content("sofia", day(3, 12, 31), .image(MediaAttachment(artwork: .ocean, aspectRatio: 4 / 3), caption: "Cascais at sunset"), starred: true),
            content("sofia", day(3, 12, 31), .image(MediaAttachment(artwork: .sunset, aspectRatio: 3 / 4), caption: nil)),
            msg(me, day(3, 12, 40), "Okay I need to book a trip immediately"),
            content("sofia", minutesAgo(48), .location(LocationAttachment(name: "Taberna da Rua", address: "Rua das Flores 12, Lisboa", latitude: 38.71, longitude: -9.14))),
            msg("sofia", minutesAgo(47), "Put this place on your list. Best seafood rice ever 🦐"),
        ])
        sofia.unreadCount = 2
        sofia.firstUnreadMessageID = sofia.messages[5].id

        let priya = Chat(id: "chat-priya", kind: .direct, participantIDs: ["priya"], messages: [
            msg("priya", day(1, 7, 15), "Climbing gym tonight?"),
            msg(me, day(1, 7, 20), "Yesss 🧗 7pm?"),
            msg("priya", day(1, 7, 21), "Perfect, see you there"),
            msg(me, day(0, 10, 2), "That V4 is still haunting me", status: .read, reactions: ["priya": "😂"]),
            msg(me, minutesAgo(70), "Same time next week?", status: .delivered),
        ])

        let jonas = Chat(id: "chat-jonas", kind: .direct, participantIDs: ["jonas"], messages: [
            msg("jonas", day(4, 15, 0), "Pushed the fix for the flaky login test"),
            msg(me, day(4, 15, 5), "Nice, did you use the replay cache?"),
            msg("jonas", day(4, 15, 7), "Yep, runs in 4s now instead of 40 ⚡️", starred: true),
            content(me, day(1, 11, 30), .contact(ContactCard(name: "Ethan Nguyen", phone: "+1 206 555 0199", contactID: "ethan"))),
            msg(me, day(1, 11, 30), "Ethan can help with the Android emulator setup"),
            msg("jonas", day(1, 11, 45), "Thanks! 🙏"),
        ])

        let kenji = Chat(id: "chat-kenji", kind: .direct, participantIDs: ["kenji"], isMuted: true, messages: [
            content("kenji", day(5, 21, 0), .image(MediaAttachment(artwork: .city, aspectRatio: 3 / 4), caption: "Shinjuku on Portra 800")),
            msg(me, day(5, 21, 15), "The grain on this 🤌"),
            content("kenji", day(2, 22, 10), .image(MediaAttachment(artwork: .aurora, aspectRatio: 4 / 3), caption: "Hokkaido last winter")),
            msg("kenji", day(2, 22, 11), "Got the scans back finally"),
        ])

        let chloe = Chat(id: "chat-chloe", kind: .direct, participantIDs: ["chloe"], isFavorite: true, messages: [
            msg("chloe", day(6, 9, 0), "Can you send me the Figma link for the liquid glass explorations?"),
            msg(me, day(6, 9, 20), "Here you go: https://figma.com/file/e2e-macos-glass"),
            msg("chloe", day(6, 9, 22), "Merci ✨"),
            msg("chloe", day(1, 16, 40), "The new chat bubbles look _so_ good"),
            msg(me, day(1, 16, 41), "Right?? The glass composer is my favourite part", edited: true),
        ])

        let team = Chat(id: "chat-team", kind: .direct, participantIDs: ["team"], isArchived: false, messages: [
            content("team", day(7, 10, 0), .system("Messages and calls are end-to-end encrypted. Only people in this chat can read, listen to, or share them.")),
            msg("team", day(7, 10, 0), "Welcome to *e2e-macos* 💜\n\nHere are a few things to try:\n• Long-press a message to react, reply or forward\n• Tap the 📎 to share photos, documents, polls and more\n• Hold the mic to record a voice message\n• Check *Moments* for stories and streams"),
            msg("team", day(7, 10, 1), "Need help? Visit https://example.com/help"),
        ])

        var hannah = Chat(id: "chat-hannah", kind: .direct, participantIDs: ["hannah"], messages: [
            msg("hannah", day(0, 7, 50), "Are you coming to the meetup tonight?"),
            msg("hannah", day(0, 7, 51), "There's a talk about agentic testing 🤖"),
            content("hannah", minutesAgo(130), .voice(.random(duration: 41, seed: 21))),
        ])
        hannah.unreadCount = 3
        hannah.firstUnreadMessageID = hannah.messages[0].id

        let mateo = Chat(id: "chat-mateo", kind: .direct, participantIDs: ["mateo"], isArchived: true, messages: [
            msg("mateo", day(9, 20, 0), "Forza Italia!! ⚽️🇮🇹"),
            msg(me, day(9, 20, 30), "What a goal 😱"),
        ])

        var olivia = Chat(id: "chat-olivia", kind: .direct, participantIDs: ["olivia"], isArchived: true, messages: [
            msg("olivia", day(3, 23, 0), "Happy birthday!! 🎉🎂"),
        ])
        olivia.unreadCount = 1

        // MARK: Groups

        let pollID = UUID()
        var hiking = Chat(id: "group-hiking", kind: .group, participantIDs: ["priya", "liam", "noah", "sofia"], groupName: "Weekend Hiking 🏔️", groupDescription: "Trails, snacks and sunrise starts. Plans go in the pinned poll.", groupPaletteIndex: 0, groupSymbol: "mountain.2.fill", adminIDs: ["priya", me], isPinned: true, messages: [
            content(me, day(12, 9, 0), .system("Priya created group \"Weekend Hiking 🏔️\"")),
            msg("liam", day(1, 19, 0), "Saturday is looking clear ☀️"),
            msg("noah", day(1, 19, 4), "Finally! I'm in"),
            Message(id: pollID, senderID: "priya", date: day(1, 19, 10), content: .poll(Poll(question: "Which trail this weekend?", options: [
                PollOption(text: "Eagle Ridge loop (12 km)", voterIDs: ["liam", "noah"]),
                PollOption(text: "Lake trail + swim (8 km)", voterIDs: ["sofia"]),
                PollOption(text: "Summit sunrise (16 km)", voterIDs: []),
            ], allowsMultipleAnswers: false))),
            content("liam", day(1, 19, 30), .image(MediaAttachment(artwork: .lake, aspectRatio: 4 / 3), caption: "Last time at the lake 💦"), reactions: ["sofia": "🔥", "noah": "🔥", me: "❤️"]),
            content("noah", day(0, 8, 0), .image(MediaAttachment(artwork: .forest, aspectRatio: 3 / 4), caption: nil)),
            msg("priya", minutesAgo(22), "Vote in the poll pls, need to book the car 🚗"),
            msg("sofia", minutesAgo(20), "I'll bring sandwiches 🥪"),
            msg("liam", minutesAgo(5), "Who's got the first aid kit?"),
        ])
        hiking.unreadCount = 3
        hiking.firstUnreadMessageID = hiking.messages[6].id

        var design = Chat(id: "group-design", kind: .group, participantIDs: ["chloe", "amara", "alex", "ethan"], groupName: "Design Crit ✏️", groupDescription: "Weekly design review. Be kind, be specific.", groupPaletteIndex: 5, groupSymbol: "paintpalette.fill", adminIDs: ["chloe"], isFavorite: false, messages: [
            content(me, day(30, 9, 0), .system("Chloé added you")),
            msg("chloe", day(2, 14, 0), "Reminder: crit tomorrow at 11 🎨"),
            content("amara", day(2, 14, 5), .document(DocumentAttachment(name: "Glass UI Spec v3.fig", sizeBytes: 18_400_000, pages: nil))),
            msg("alex", day(2, 14, 10), "The composer morphing animation is chef's kiss 👨‍🍳💋"),
            msg("ethan", day(1, 10, 0), "Ran the e2e suite against the new bubbles, all green ✅", reactions: ["chloe": "🙏", "amara": "🎉", me: "🎉"]),
            msg("amara", minutesAgo(200), "Can someone share the latest screenshots?"),
        ])
        design.isMuted = false

        var family = Chat(id: "group-family", kind: .group, participantIDs: ["mom", "olivia", "noah"], groupName: "Family ❤️", groupDescription: "", groupPaletteIndex: 3, groupSymbol: "house.fill", adminIDs: ["mom"], isMuted: true, messages: [
            msg("mom", day(1, 20, 0), "Dinner photos from tonight!"),
            content("mom", day(1, 20, 1), .image(MediaAttachment(artwork: .dunes, aspectRatio: 4 / 3), caption: "Remember this trip? 🐪")),
            msg("olivia", day(1, 20, 20), "Morocco 2019!! Best trip"),
            content("noah", minutesAgo(400), .voice(.random(duration: 12, seed: 3))),
        ])
        family.unreadCount = 1

        let book = Chat(id: "group-book", kind: .group, participantIDs: ["zara", "hannah", "kenji"], groupName: "Book Club 📚", groupDescription: "One book a month. No spoilers before the 25th!", groupPaletteIndex: 7, groupSymbol: "book.fill", adminIDs: ["zara"], messages: [
            msg("zara", day(8, 18, 0), "November pick: *Project Hail Mary* 🚀"),
            msg("kenji", day(8, 18, 10), "Already halfway 👀"),
            msg("hannah", day(4, 21, 0), "NO SPOILERS KENJI"),
            msg(me, day(4, 21, 2), "😂😂"),
        ])

        let chats = [alex, mom, hiking, sofia, priya, hannah, design, jonas, kenji, chloe, family, book, team, mateo, olivia]

        // MARK: Status

        let stories: [StatusStory] = [
            StatusStory(userID: "sofia", items: [
                StatusItem(date: minutesAgo(50), kind: .photo(MediaAttachment(artwork: .ocean, aspectRatio: 3 / 4), caption: "Morning swim 🌊")),
                StatusItem(date: minutesAgo(45), kind: .text("Lisbon, I'll be back 💛", background: 2)),
            ]),
            StatusStory(userID: "kenji", items: [
                StatusItem(date: minutesAgo(130), kind: .photo(MediaAttachment(artwork: .city, aspectRatio: 3 / 4), caption: "Night walks")),
            ]),
            StatusStory(userID: "priya", items: [
                StatusItem(date: minutesAgo(220), kind: .text("Sent my first V5 today!! 🧗‍♀️", background: 1)),
                StatusItem(date: minutesAgo(210), kind: .photo(MediaAttachment(artwork: .forest, aspectRatio: 3 / 4), caption: nil)),
            ]),
            StatusStory(userID: "alex", items: [
                StatusItem(date: minutesAgo(400), kind: .text("Shipping day 🚢 tests green, coffee strong", background: 3)),
            ], viewedItemIDs: []),
            StatusStory(userID: "chloe", items: [
                StatusItem(date: minutesAgo(700), kind: .photo(MediaAttachment(artwork: .blossom, aspectRatio: 3 / 4), caption: "Spring vibes in November")),
            ]),
            StatusStory(userID: "liam", items: [
                StatusItem(date: minutesAgo(900), kind: .photo(MediaAttachment(artwork: .lake, aspectRatio: 3 / 4), caption: "Recon for Saturday ⛰️")),
            ]),
        ]
        var viewedStories = stories
        viewedStories[4].viewedItemIDs = Set(viewedStories[4].items.map(\.id))
        viewedStories[5].viewedItemIDs = Set(viewedStories[5].items.map(\.id))

        // MARK: Channels

        let channels: [Channel] = [
            Channel(id: "ch-e2e", name: "e2e", handle: "e2e.dev", description: "Agentic end-to-end testing for web and mobile. Release notes, tips and demos.", followers: 48_200, isVerified: true, paletteIndex: 10, symbol: "checkmark.seal.fill", isFollowing: true, posts: [
                ChannelPost(date: day(2, 16, 0), text: "🚀 e2e 0.25 is out! Desktop targets are now in preview: drive native macOS apps with the same API you use for web and mobile.", artwork: .aurora, reactions: ["🔥": 812, "❤️": 340, "🎉": 221], views: 21_400),
                ChannelPost(date: day(1, 11, 0), text: "Tip: mix `agent.act` goals with exact locator assertions. The agent drives, `expect` verifies. Replays are cached so reruns cost zero model calls.", artwork: nil, reactions: ["👍": 530, "🤯": 98], views: 15_100),
                ChannelPost(date: minutesAgo(90), text: "Bug bash Friday 🐛 Point `e2e explore` at your staging app and let the agents hunt. Every bug ships with a repro test.", artwork: .city, reactions: ["🐛": 120, "😂": 45, "🙌": 300], views: 6_800),
            ]),
            Channel(id: "ch-design", name: "Liquid Glass Gallery", handle: "glass.gallery", description: "Daily inspiration for translucent, layered interfaces.", followers: 312_000, isVerified: true, paletteIndex: 4, symbol: "drop.fill", isFollowing: true, posts: [
                ChannelPost(date: day(1, 9, 0), text: "Glass works best on navigation, not content. Keep it floating above, let content shine through.", artwork: .lake, reactions: ["💧": 1_900, "❤️": 870], views: 98_000),
                ChannelPost(date: minutesAgo(300), text: "Today's palette: aurora greens over midnight blue.", artwork: .aurora, reactions: ["😍": 2_300], views: 74_000),
            ]),
            Channel(id: "ch-travel", name: "Wanderlust Daily", handle: "wanderlust", description: "One breathtaking place, every day.", followers: 1_240_000, isVerified: false, paletteIndex: 2, symbol: "airplane", isFollowing: false, posts: [
                ChannelPost(date: minutesAgo(120), text: "Sahara at golden hour. Who's been? 🐪", artwork: .dunes, reactions: ["😍": 12_000, "🔥": 3_400], views: 410_000),
            ]),
            Channel(id: "ch-food", name: "Ramen Radar", handle: "ramenradar", description: "The best bowls around the world, rated.", followers: 86_000, isVerified: false, paletteIndex: 11, symbol: "fork.knife", isFollowing: false, posts: [
                ChannelPost(date: day(3, 12, 0), text: "Tonkotsu tier list dropping Friday 🍜", artwork: nil, reactions: ["🍜": 900], views: 30_000),
            ]),
            Channel(id: "ch-space", name: "Orbit Weekly", handle: "orbit", description: "Launches, landings and the occasional black hole.", followers: 540_000, isVerified: true, paletteIndex: 7, symbol: "sparkles", isFollowing: false, posts: [
                ChannelPost(date: day(1, 22, 0), text: "Aurora forecast: strong activity tonight at high latitudes 🌌", artwork: .aurora, reactions: ["🌌": 5_000], views: 120_000),
            ]),
        ]

        // MARK: Calls

        let calls: [CallRecord] = [
            CallRecord(participantIDs: ["hannah"], date: minutesAgo(140), isVideo: false, direction: .missed, duration: 0),
            CallRecord(participantIDs: ["alex"], date: day(0, 9, 30), isVideo: true, direction: .outgoing, duration: 1_260),
            CallRecord(participantIDs: ["mom"], date: day(1, 19, 0), isVideo: true, direction: .incoming, duration: 2_710),
            CallRecord(participantIDs: ["priya", "liam", "noah"], date: day(1, 20, 30), isVideo: false, direction: .incoming, duration: 640),
            CallRecord(participantIDs: ["jonas"], date: day(2, 14, 0), isVideo: false, direction: .outgoing, duration: 0),
            CallRecord(participantIDs: ["sofia"], date: day(3, 18, 15), isVideo: false, direction: .missed, duration: 0),
            CallRecord(participantIDs: ["chloe"], date: day(4, 10, 0), isVideo: true, direction: .outgoing, duration: 420),
            CallRecord(participantIDs: ["kenji"], date: day(6, 23, 0), isVideo: false, direction: .incoming, duration: 95),
        ]

        let myStatus: [StatusItem] = []

        return SeedData(contacts: contacts, chats: chats, stories: viewedStories, myStatus: myStatus, channels: channels, calls: calls)
    }
}
