// Screenshot Neovim's HTML renderings (render.sh output) at 2x, cropped to the text.
//
//   node shoot.js IN_DIR OUT_DIR [--max-height PX]
//
// Writes OUT_DIR/<name>.png for every IN_DIR/<name>.html. Files named
// <case>-<label>.html form a group (e.g. no-setup-v0.5.2 and no-setup-v0.6.0),
// and every image in a group gets the size of its largest member, so before and
// after panes line up. --max-height crops tall renderings, such as :checkhealth,
// to their first PX CSS pixels.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const args = process.argv.slice(2);
const mh = args.indexOf('--max-height');
const maxHeight = mh >= 0 ? Number(args.splice(mh, 2)[1]) : Infinity;
const [inDir, outDir] = args;
if (!inDir || !outDir || Number.isNaN(maxHeight)) {
  console.error('usage: node shoot.js IN_DIR OUT_DIR [--max-height PX]');
  process.exit(2);
}

// The viewport is wide so long lines don't wrap; body sizes to its text. Ligatures
// are off so `<-` and `->` read as typed.
const CSS = `html,body{margin:0}
body{display:block!important;padding:14px 18px 16px;width:max-content}
pre{margin:0;font-size:14px;line-height:1.5}
*{font-variant-ligatures:none;font-feature-settings:"liga" 0,"calt" 0}`;
const group = (f) => f.replace(/\.html$/, '').replace(/-[^-]+$/, '');

(async () => {
  const files = fs.readdirSync(inDir).filter((f) => f.endsWith('.html')).sort();
  if (files.length === 0) {
    console.error(`shoot.js: no .html files in ${inDir}`);
    process.exit(1);
  }
  fs.mkdirSync(outDir, { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1400, height: 400 }, deviceScaleFactor: 2 });
  const load = async (f) => {
    await page.goto('file://' + path.resolve(inDir, f));
    await page.addStyleTag({ content: CSS });
    await page.evaluate(() => document.fonts.ready);
    const box = await page.locator('body').boundingBox();
    return { w: Math.ceil(box.width), h: Math.min(Math.ceil(box.height), maxHeight) };
  };

  const size = {};
  for (const f of files) size[f] = await load(f);
  const groupSize = {};
  for (const f of files) {
    const g = group(f);
    const m = groupSize[g] || { w: 0, h: 0 };
    groupSize[g] = { w: Math.max(m.w, size[f].w), h: Math.max(m.h, size[f].h) };
  }

  for (const f of files) {
    await load(f);
    const { w, h } = groupSize[group(f)];
    const out = path.join(outDir, f.replace(/\.html$/, '.png'));
    // body's background fills the canvas, so padding a smaller member of a group
    // to the group's size extends the editor background.
    await page.screenshot({ path: out, fullPage: true, clip: { x: 0, y: 0, width: w, height: h } });
    const padded = w !== size[f].w || h !== size[f].h ? ` (padded from ${size[f].w}x${size[f].h})` : '';
    console.log(`${out} ${w}x${h} CSS px${padded}`);
  }
  await browser.close();
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
