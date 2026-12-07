// Pixel prototype: Neovim in a browser terminal (ttyd + xterm.js), compared
// with a committed PNG by Playwright's toHaveScreenshot().
//
//   npx playwright test -c research/2026-12-07-visual-tests/pixel/playwright.config.js
//   ... --update-snapshots   rewrites ../snapshots/fixture.png
const path = require("path");

const port = Number(process.env.PORT || 7681);

module.exports = {
  testDir: __dirname,
  outputDir: process.env.PW_OUTPUT_DIR || path.join(__dirname, "test-results"),
  // One snapshot for every Neovim version and platform, to see whether they agree.
  snapshotPathTemplate: "{testDir}/../snapshots/{arg}{ext}",
  reporter: "line",
  use: {
    baseURL: `http://127.0.0.1:${port}`,
    viewport: { width: 560, height: 420 },
    deviceScaleFactor: 1,
  },
  // threshold 0: with the default 0.2, light cyan and light grey text count as
  // the same colour, and only differences in glyph shape (bold) register.
  expect: { toHaveScreenshot: { maxDiffPixels: 0, threshold: 0 } },
  webServer: {
    command: `sh ${path.join(__dirname, "serve.sh")}`,
    url: `http://127.0.0.1:${port}`,
    reuseExistingServer: false,
    env: { PORT: String(port) },
  },
};
