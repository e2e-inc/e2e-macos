import { describe, test } from '@e2e-dev/desktop';
import { expect } from 'e2e';

describe('messages', () => {
  test('sends a text message in a chat', async ({ app, screen, agent }) => {
    const text = 'Running ten minutes late';
    await app.open();
    await screen.getByTestId('chat-row-chat-alex').tap();

    await agent.act('send the message {text} in this chat', { params: { text } });

    await expect(screen.getByText(`You, ${text}`, { exact: false })).toBeVisible();
  });
});
