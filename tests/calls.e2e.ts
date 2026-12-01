import { describe, test } from '@e2e-dev/desktop';
import { expect } from 'e2e';

describe('calls', () => {
  test('starts and ends a voice call from a chat', async ({ app, screen }) => {
    await app.open();
    await screen.getByTestId('chat-row-chat-alex').tap();

    await screen.getByRole('button', 'Voice call').tap();
    // The call screen slides up from the bottom; wait until it's in place.
    await expect(screen.getByTestId('end-call')).toBeVisible();
    await screen.getByTestId('end-call').tap();

    await expect(screen.getByTestId('call-status')).toContainText('Call ended');
  });
});
