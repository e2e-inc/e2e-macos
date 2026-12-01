import { execFileSync } from 'node:child_process';
import { expect, type Locator } from 'e2e';

/**
 * Pastes a query into a toolbar search field through the clipboard. The field
 * filters on key events and text edits only: a value set through
 * accessibility (`fill`) never reaches the list, and `pressSequentially`
 * refuses the field because a list cell reports keyboard focus. Pasting with
 * Cmd+V goes through the field's own editing, so the list filters, and lands
 * the whole query in one key press. The previous clipboard text is restored.
 */
export async function search(field: Locator, text: string): Promise<void> {
  const previous = execFileSync('pbpaste', { encoding: 'utf8' });
  execFileSync('pbcopy', { input: text });
  try {
    await field.press('ControlOrMeta+v');
    await expect(field).toHaveValue(text);
  } finally {
    execFileSync('pbcopy', { input: previous });
  }
}
