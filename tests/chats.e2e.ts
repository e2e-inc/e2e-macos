import { describe, test } from '@e2e-dev/desktop';
import { expect } from 'e2e';
import { search } from './support.ts';

describe('chats', () => {
  test('shows the seeded chat list on launch', async ({ app, screen }) => {
    await app.open();

    await expect(screen.getByTestId('chat-row-group-hiking')).toContainText('Weekend Hiking');
    await expect(screen.getByTestId('chat-row-chat-alex')).toContainText('Alex Rivera');
  });

  test('opens the first chat on launch', async ({ app, screen }) => {
    await app.open();

    await expect(screen.getByText('Vote in the poll pls', { exact: false })).toBeVisible();
    await expect(screen.getByText('Pick a chat to start messaging', { exact: false })).toHaveCount(0);
  });

  test('finds a message by searching chats', async ({ app, screen }) => {
    await app.open();

    await search(screen.getByRole('textbox', 'Search chats and messages'), 'sandwiches');

    await expect(screen.getByText("I'll bring sandwiches", { exact: false }).first()).toBeVisible();
    await expect(screen.getByTestId('chat-row-chat-alex')).toHaveCount(0);
  });
});
