/* Screenshots of each tab at 360 and 1280, both themes and languages, for review. */
import { expect, test } from '@playwright/test';
import { NOW, prefer, restoreSeed } from './seed';

const TABS = { today: '/', calendar: '/calendar/', cycles: '/cycles/', kit: '/kit/' };

for (const lang of ['en', 'ml'] as const) {
  for (const theme of ['light', 'dark'] as const) {
    test(`screenshots ${lang} ${theme}`, async ({ page }) => {
      test.setTimeout(90_000);
      await page.clock.setFixedTime(new Date(NOW));
      await page.emulateMedia({ reducedMotion: 'reduce', colorScheme: theme });
      await page.goto('/');
      await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
      await page.screenshot({ path: `screenshots/welcome-360-${theme}.png` });
      await restoreSeed(page);
      await prefer(page, lang, theme);
      for (const width of [360, 1280]) {
        await page.setViewportSize({ width, height: width === 360 ? 740 : 900 });
        for (const [name, route] of Object.entries({ ...TABS, settings: '/settings/', food: '/food/', movement: '/movement/' })) {
          await page.goto(route);
          await expect(page.getByRole('heading', { level: 1 })).toBeVisible();
          await page.evaluate(() => document.fonts.ready);
          await page.screenshot({ path: `screenshots/${name}-${width}-${lang}-${theme}.png`, fullPage: true });
        }
      }
    });
  }
}
