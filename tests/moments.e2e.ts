import { describe, test } from '@e2e-dev/desktop';
import { expect } from 'e2e';

describe('moments', () => {
  test('follows a suggested stream', async ({ app, screen, agent }) => {
    const stream = 'Orbit Weekly';
    await app.open();
    await screen.getByTestId('sidebar-moments').tap();

    await agent.act('follow the {stream} stream', { params: { stream } });

    await expect(screen.getByRole('button', /^Orbit Weekly.*Aurora forecast/)).toBeVisible();
    await expect(screen.getByRole('button', `Follow ${stream}`)).toHaveCount(0);
  });
});
