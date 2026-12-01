import type { E2EConfig } from 'e2e';
import { desktop } from '@e2e-dev/desktop';
import { gateway } from 'ai';

export default {
  // The Vercel AI Gateway serves the model id and reads AI_GATEWAY_API_KEY, or the OIDC token of a linked Vercel project.
  agents: {
    default: {
      model: gateway('openai/gpt-6-luna-fast'),
      system: 'You are a thorough QA agent. Verify every outcome.',
      context: [
        'wha2at is a WhatsApp-style messenger for macOS, signed in as Kacper, backed by a mock backend seeded with the same contacts and chats on every launch.',
        'The left sidebar switches sections: Chats, Archived, Saved (saved messages), Moments (stories and streams), Calls, and Settings.',
        'In Chats, the middle column lists chats with filter buttons (All, Unread, Favorites, Groups); the open conversation fills the right column, with a Message field and a send button at the bottom.',
        'Right-click a message for its actions: emoji reactions, Reply, Forward, Copy, Save, Edit, Info, Delete for me, Delete for everyone. Right-click a chat row for Pin, Mark as read or unread, Mute, Favorites, Archive, Clear chat, Delete chat.',
        'The Attach button (plus) next to the Message field opens Photos, Camera, Document, Location, Contact, and Poll.',
        'Moments holds stories ("<name> story" buttons) and streams (channels) you can follow and react to.',
      ].join('\n'),
    },
  },
  targets: [
    {
      name: 'macos',
      // Headed: the message and chat context menus, the Attach menu, and hover need the real pointer.
      engine: desktop({ headed: true }),
      // Built by `npm run build:macos`.
      app: {
        appPath: 'build/DerivedData/Build/Products/Debug/e2e-macos.app',
        bundleId: 'dev.e2e.macos',
        // Keep the mock backend from posting unsolicited messages mid-test.
        launchArguments: ['-mockRandomIncoming', 'NO'],
      },
    },
  ],
} satisfies E2EConfig;
