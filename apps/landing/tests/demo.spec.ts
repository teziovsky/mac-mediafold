import { expect, type Page, test } from "@playwright/test";

const source = (page: Page) => page.locator("[data-source] [data-item]");
const archived = (page: Page, folder: string) => page.locator(`[data-folder="${folder}"] [data-item]`);
const button = (page: Page) => page.locator("[data-organize]");
/** Waits until no picture is moving. */
const settled = (page: Page) =>
  expect.poll(() => page.evaluate(() => document.getAnimations().filter((a) => a.playState !== "finished").length)).toBe(0);

const expectOrganized = async (page: Page) => {
  for (const [folder, count] of [["2019", 4], ["2023", 3], ["2023/Videos", 1], ["2024", 4]] as const) {
    await expect(archived(page, folder).filter({ visible: true })).toHaveCount(count);
  }
  await expect(source(page).filter({ visible: true })).toHaveCount(0);
};

const expectMixed = async (page: Page) => {
  await expect(source(page).filter({ visible: true })).toHaveCount(12);
  await expect(page.locator("[data-archive] [data-item]").filter({ visible: true })).toHaveCount(0);
};

/** Every visible picture lies inside its own window. */
const expectInPlace = async (page: Page) => {
  const outside = await page.evaluate(() =>
    [...document.querySelectorAll<HTMLElement>("[data-item]")].filter((item) => {
      if (getComputedStyle(item).visibility === "hidden") return false;
      const box = item.getBoundingClientRect();
      const home = item.closest("[data-folder], [data-source]")!.getBoundingClientRect();
      return box.left < home.left - 1 || box.right > home.right + 1 || box.top < home.top - 1 || box.bottom > home.bottom + 1;
    }).length,
  );
  expect(outside).toBe(0);
};

test("Organize sorts the album by year, and Start over puts it back", async ({ page }) => {
  await page.goto("/");
  await expectMixed(page);
  await expect(page.getByText("One file has the wrong year: 2025.")).toBeVisible();
  await expect(page.getByText("One file said 2025.")).toBeHidden();

  await page.getByRole("button", { name: "Organize" }).click();
  await expectOrganized(page);
  await settled(page);
  await expectInPlace(page);
  await expect(archived(page, "2019").and(page.locator("[data-wrong]"))).toBeVisible();
  await expect(page.getByText("One file said 2025. An older date in it says 2019.")).toBeVisible();
  await expect(page.getByText("Nothing left to organize")).toBeVisible();
  await expect(page.locator('[data-folder="2023/Videos"]')).toContainText("1 item");
  await expect(page.getByRole("status")).toContainText("2023/Videos: 1 item");

  await page.getByRole("button", { name: "Start over" }).click();
  await expectMixed(page);
  await settled(page);
  await expectInPlace(page);
  await expect(page.getByRole("status")).toHaveText("All 12 files are back in the album.");
});

test("pictures fly from the album to their folder", async ({ page }) => {
  await page.goto("/");
  await button(page).click();
  expect(await page.evaluate(() => document.getAnimations().length)).toBeGreaterThanOrEqual(12);
});

test("the keyboard works, and focus stays on the button", async ({ page }) => {
  await page.goto("/");
  await button(page).focus();
  await page.keyboard.press("Enter");
  await expectOrganized(page);
  await expect(button(page)).toBeFocused();
  await page.keyboard.press("Space");
  await expectMixed(page);
  await expect(button(page)).toBeFocused();
});

test("pressed again and again while pictures are moving, nothing is left half way", async ({ page }) => {
  await page.goto("/");
  for (let press = 0; press < 5; press += 1) {
    await button(page).dispatchEvent("click");
    await page.waitForTimeout(120);
  }
  await expectOrganized(page);
  await settled(page);
  await expectInPlace(page);
  await button(page).dispatchEvent("click");
  await expectMixed(page);
  await settled(page);
  await expectInPlace(page);
});

test("a resize after Organize keeps pictures in their folders", async ({ page }) => {
  await page.goto("/");
  await button(page).click();
  await page.waitForTimeout(150);
  await page.setViewportSize({ width: 390, height: 844 });
  await settled(page);
  await expectOrganized(page);
  await expectInPlace(page);
});

test("on a phone the archive comes into view", async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 600 });
  await page.goto("/");
  await button(page).click();
  await expect(page.locator('[data-folder="2024"]')).toBeInViewport({ ratio: 1 });
  await expectOrganized(page);
});

test("a wide window does not scroll by itself", async ({ page }) => {
  await page.goto("/");
  await button(page).click();
  await settled(page);
  expect(await page.evaluate(() => scrollY)).toBe(0);
});

test("with reduced motion the end state is the same, without movement", async ({ page }) => {
  await page.emulateMedia({ reducedMotion: "reduce" });
  await page.goto("/");
  await button(page).click();
  expect(await page.evaluate(() => document.getAnimations().length)).toBe(0);
  await expectOrganized(page);
  await expectInPlace(page);
});

test("the Polish demo speaks Polish", async ({ page }) => {
  await page.goto("/pl/");
  await page.getByRole("button", { name: "Porządkuj" }).click();
  await expect(page.getByRole("button", { name: "Od nowa" })).toBeVisible();
  await expect(page.locator('[data-folder="2019"]')).toContainText("4 pliki");
});

test("the film's length never covers its year", async ({ page }) => {
  await page.goto("/");
  for (const width of [360, 641, 1081, 1200, 1440]) {
    await page.setViewportSize({ width, height: 900 });
    const film = page.locator('[data-source] [data-item="f"]');
    const [year, duration] = await Promise.all([film.locator(".year").boundingBox(), film.locator(".duration").boundingBox()]);
    expect(duration!.y + duration!.height, `at ${width}px`).toBeLessThanOrEqual(year!.y);
  }
});

test("a picture leaves from exactly where it was", async ({ page }) => {
  await page.goto("/");
  const jump = await page.evaluate(() => {
    const boxes = (place: string) =>
      new Map([...document.querySelectorAll<HTMLElement>(`${place} [data-item]`)].map((item) => [item.dataset["item"], item.getBoundingClientRect()]));
    const before = boxes("[data-source]");
    document.querySelector<HTMLElement>("[data-organize]")!.click();
    for (const animation of document.getAnimations()) {
      animation.pause();
      animation.currentTime = 0;
    }
    const after = boxes("[data-archive]");
    return Math.max(...[...before].map(([id, box]) => Math.hypot(box.left - after.get(id)!.left, box.top - after.get(id)!.top)));
  });
  expect(jump).toBeLessThan(1);
});

test("screen readers don't get a list of empty places", async ({ page }) => {
  await page.goto("/");
  const album = page.getByRole("list", { name: "Pictures in the album" });
  await expect(album).toBeVisible();
  await button(page).click();
  await expect(album).toHaveCount(0);
});
