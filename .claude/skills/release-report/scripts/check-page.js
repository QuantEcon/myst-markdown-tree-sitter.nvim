// Check a release page before publishing it.
//
//   node check-page.js PAGE.html OUT_DIR
//
// Loads the page at 1280 and 400 CSS px wide (1x), and for each width writes the
// first screen and the full page to OUT_DIR/page-<width>-{top,full}.png, then
// reports: content that sticks out past the viewport (outside any scrolling or
// clipping box), images that didn't load, page errors and console errors.
// Requests that fail (e.g. web fonts offline) are listed but don't fail the check,
// and neither does the console error Chromium logs for each of them; an image that
// fails still does, as a broken image. Exits 1 if anything else was found.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const [pagePath, outDir] = process.argv.slice(2);
if (!pagePath || !outDir) {
  console.error('usage: node check-page.js PAGE.html OUT_DIR');
  process.exit(2);
}

(async () => {
  fs.mkdirSync(outDir, { recursive: true });
  const browser = await chromium.launch();
  let bad = 0;
  for (const width of [1280, 400]) {
    const page = await browser.newPage({ viewport: { width, height: 900 }, deviceScaleFactor: 1 });
    const errors = [];
    const failed = [];
    page.on('pageerror', (e) => errors.push('page error: ' + e.message));
    page.on('console', (m) => {
      // Chromium logs "Failed to load resource: net::…" for every failed request
      if (m.type() === 'error' && !m.text().startsWith('Failed to load resource:')) {
        errors.push('console: ' + m.text());
      }
    });
    page.on('requestfailed', (r) => failed.push(r.url()));
    await page.goto('file://' + path.resolve(pagePath), { waitUntil: 'load' });
    await page.waitForTimeout(500);
    const found = await page.evaluate(() => {
      const vw = document.documentElement.clientWidth;
      const clips = (el) => {
        for (let a = el.parentElement; a && a !== document.body; a = a.parentElement) {
          if (getComputedStyle(a).overflowX !== 'visible') return true;
        }
        return false;
      };
      const name = (el) =>
        el.tagName.toLowerCase() + (el.id ? '#' + el.id : '') + (el.className ? '.' + String(el.className).split(' ').join('.') : '');
      const overflow = [...document.body.querySelectorAll('*')]
        .filter((el) => el.getBoundingClientRect().right > vw + 1 && !clips(el))
        .map((el) => `${name(el)} reaches ${Math.round(el.getBoundingClientRect().right)}px`);
      const broken = [...document.images].filter((i) => !i.complete || i.naturalWidth === 0).map((i) => i.getAttribute('src'));
      return { vw, scrollWidth: document.documentElement.scrollWidth, overflow, broken };
    });
    const top = path.join(outDir, `page-${width}-top.png`);
    const full = path.join(outDir, `page-${width}-full.png`);
    await page.screenshot({ path: top });
    await page.screenshot({ path: full, fullPage: true });
    const problems = found.overflow.length + found.broken.length + errors.length;
    bad += problems;
    console.log(
      `${width}px: scrollWidth ${found.scrollWidth}, ${found.overflow.length} overflowing, ` +
        `${found.broken.length} broken images, ${errors.length} errors, ${failed.length} failed requests -> ${top}, ${full}`
    );
    for (const o of found.overflow.slice(0, 8)) console.log('  overflow: ' + o);
    for (const b of found.broken) console.log('  broken image: ' + b);
    for (const e of errors) console.log('  ' + e);
    for (const f of failed) console.log('  failed request: ' + f);
    await page.close();
  }
  await browser.close();
  process.exit(bad ? 1 : 0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
