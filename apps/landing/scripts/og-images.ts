import { chromium } from "@playwright/test";

/**
 * Draws public/og-en.png and public/og-pl.png, the pictures shown with a shared link, from the built page.
 * Run `pnpm build && pnpm og` after changing the headline, the landscape or the demo.
 */
await import("../tests/serve.ts");

const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1200, height: 630 }, colorScheme: "light", reducedMotion: "reduce" });
for (const [language, path] of [
  ["en", "/"],
  ["pl", "/pl/"],
] as const) {
  await page.goto(`http://localhost:8441${path}`);
  await page.addStyleTag({
    content: `.bar, .get, .hero .lead, .in-the-app, .pocket { display: none !important }
      .first { height: 630px; padding-top: 0 } .hero { padding: 44px 0 30px } .hero::before { content: "Mediafold"; font-size: 24px; font-weight: 700 }
      h1 { font-size: 72px }`,
  });
  await page.locator("[data-organize]").click();
  // Both sides at once: the mixed album and the archive made of it.
  await page.addStyleTag({ content: ".pictures .item, .app .before { visibility: visible !important } .emptied, .app .after { visibility: hidden !important }" });
  await page.mouse.move(0, 0);
  await page.evaluate(() => (document.activeElement as HTMLElement | null)?.blur());
  await page.screenshot({ path: `public/og-${language}.png` });
}
await browser.close();
process.exit(0);
