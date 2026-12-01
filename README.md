# e2e-macos

wha2at, a WhatsApp-style messenger for macOS built with SwiftUI. There is no real server: a mock backend inside the app holds the contacts, chats, and messages, and seeds the same data on every launch.

![The chat with Alex Rivera open next to the chat list, with a shared PDF, a reply, and a voice message](docs/screenshot.png)

## Run it

You need macOS 26.6 or newer and Xcode 27.

```sh
npm install
npm run build:macos
open build/DerivedData/Build/Products/Debug/e2e-macos.app
```

You can also open `e2e-macos.xcodeproj` in Xcode and run the `e2e-macos` scheme.

## Test it

The end-to-end tests use [e2e](https://e2e.com) with the [desktop engine](https://e2e.com/docs/desktop). It launches the built app, drives it through the macOS accessibility tree, and quits it after each test.

The app that starts e2e needs two permissions in **System Settings > Privacy & Security**: **Accessibility** to drive the app, and **Screen Recording** for screenshots. That app is your terminal, your IDE, or your CI agent. Check your setup with:

```sh
npx e2e doctor
```

Then build the app and run the tests:

```sh
npm run test:e2e
```

| File | Covers |
| --- | --- |
| `tests/chats.e2e.ts` | The seeded chat list, the first chat opening on launch, and searching messages |
| `tests/calls.e2e.ts` | Starting and ending a voice call from a chat |
| `tests/messages.e2e.ts` | Sending a text message |
| `tests/moments.e2e.ts` | Following a suggested stream |

`chats` and `calls` use locators only, so they need no model. `messages` and `moments` are agentic tests: an agent does the step from a plain-language goal, and locator assertions check the outcome. They need `AI_GATEWAY_API_KEY` for the [Vercel AI Gateway](https://vercel.com/ai-gateway).

The agent's context in `e2e.config.ts` tells it what the app calls things. The target runs headed, because the context menus, the Attach menu, and hover need the real pointer. Don't use the mouse or keyboard while the tests run.

The config launches the app with `-mockRandomIncoming NO`, so no unexpected messages arrive in the middle of a test.

Desktop support in e2e is experimental.

## What's inside

- `e2e-macos/App/`: the app entry point, the window, and the menu commands.
- `e2e-macos/Backend/`: the mock backend and its seed data.
- `e2e-macos/Models/`: contacts, chats, messages, and the other data types.
- `e2e-macos/Store/`: app state, navigation, and settings.
- `e2e-macos/Views/`: the screens: chats, conversation, chat info, Moments, calls, and settings.
- `e2e-macos/Design/`: theme, shared components, formatters, and generated artwork.
- `tests/`: the e2e tests. `tests/support.ts` has a helper that pastes a query into a search field.

## Features

- Chats and groups, with filters (All, Unread, Favorites, Groups), Archived chats, and Saved messages
- Sending, replying to, forwarding, editing, and deleting messages, with emoji reactions
- Attachments: photos, camera, documents, location, contacts, and polls
- Chat actions: pin, mute, mark as read or unread, add to favorites, archive, clear, and delete
- Moments, with stories and streams you can follow and react to
- Voice and video calls, and a call history
- Search across chats and messages
- Keyboard shortcuts: ⌘N for a new chat, ⇧⌘N for a new group, ⌘1 to ⌘4 to switch between Chats, Moments, Calls, and Settings, and ⌘, for Settings

## Mock backend settings

Contacts reply to your messages, and new messages arrive now and then. Change this in **Settings > Mock backend**, or with launch arguments:

| Argument | Effect |
| --- | --- |
| `-mockAutoReplies NO` | Contacts don't reply to your messages |
| `-mockRandomIncoming NO` | No new messages arrive on their own |

The same settings page also sets the simulated network latency and can simulate being offline.

## License

[MIT](LICENSE)
