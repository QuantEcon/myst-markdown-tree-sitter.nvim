const { test, expect } = require("@playwright/test");

test("fixture.md looks like the snapshot", async ({ page }) => {
  await page.goto("/");
  const rows = page.locator(".xterm-rows");
  // Wait until Neovim has drawn the whole fixture, first line to last.
  await expect(rows).toContainText("Visual fixture");
  await expect(rows).toContainText("\\frac{a}{b}");
  // toHaveScreenshot also waits until two consecutive screenshots match.
  await expect(page.locator(".xterm-screen")).toHaveScreenshot("fixture.png");
});
