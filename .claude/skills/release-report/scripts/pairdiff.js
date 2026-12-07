// Compare each before/after pair of screenshots pixel by pixel.
//
//   node pairdiff.js DIR BEFORE_LABEL AFTER_LABEL
//
// For every DIR/<case>-<BEFORE_LABEL>.png with a DIR/<case>-<AFTER_LABEL>.png,
// prints how many pixels differ and the box (in image pixels) they fall in, and
// writes DIR/diff/<case>.png: the after image dimmed, with every differing pixel
// in red, to show where to look when a change is subtle. Exits 1 if any pair is
// identical, so a change that renders the same can't reach the page as a change,
// or if the two images of a pair differ in size, since then nothing was compared.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const [dir, before, after] = process.argv.slice(2);
if (!dir || !before || !after) {
  console.error('usage: node pairdiff.js DIR BEFORE_LABEL AFTER_LABEL');
  process.exit(2);
}
const suffix = `-${before}.png`;
const cases = fs
  .readdirSync(dir)
  .filter((f) => f.endsWith(suffix))
  .map((f) => f.slice(0, -suffix.length))
  .filter((c) => fs.existsSync(path.join(dir, `${c}-${after}.png`)))
  .sort();
if (cases.length === 0) {
  console.error(`pairdiff.js: no <case>${suffix} with a matching <case>-${after}.png in ${dir}`);
  process.exit(2);
}

const dataUrl = (f) => 'data:image/png;base64,' + fs.readFileSync(f).toString('base64');

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  fs.mkdirSync(path.join(dir, 'diff'), { recursive: true });
  let bad = 0;
  for (const c of cases) {
    const r = await page.evaluate(
      async ([a, b]) => {
        const img = async (src) => {
          const i = new Image();
          i.src = src;
          await i.decode();
          return i;
        };
        const [ia, ib] = [await img(a), await img(b)];
        if (ia.width !== ib.width || ia.height !== ib.height) {
          return { sizes: [`${ia.width}x${ia.height}`, `${ib.width}x${ib.height}`] };
        }
        const { width: w, height: h } = ia;
        const px = (i) => {
          const cv = new OffscreenCanvas(w, h);
          const cx = cv.getContext('2d');
          cx.drawImage(i, 0, 0);
          return cx.getImageData(0, 0, w, h);
        };
        const [da, db] = [px(ia), px(ib)];
        const out = new ImageData(w, h);
        let n = 0;
        let box = [w, h, -1, -1];
        for (let p = 0; p < w * h; p++) {
          const k = p * 4;
          const same =
            da.data[k] === db.data[k] && da.data[k + 1] === db.data[k + 1] && da.data[k + 2] === db.data[k + 2];
          if (same) {
            out.data[k] = db.data[k] * 0.35;
            out.data[k + 1] = db.data[k + 1] * 0.35;
            out.data[k + 2] = db.data[k + 2] * 0.35;
          } else {
            n++;
            out.data[k] = 255;
            const x = p % w;
            const y = (p - x) / w;
            box = [Math.min(box[0], x), Math.min(box[1], y), Math.max(box[2], x), Math.max(box[3], y)];
          }
          out.data[k + 3] = 255;
        }
        const cv = new OffscreenCanvas(w, h);
        cv.getContext('2d').putImageData(out, 0, 0);
        const blob = await cv.convertToBlob({ type: 'image/png' });
        const bytes = new Uint8Array(await blob.arrayBuffer());
        let bin = '';
        for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
        return { w, h, n, box, png: btoa(bin) };
      },
      [dataUrl(path.join(dir, `${c}-${before}.png`)), dataUrl(path.join(dir, `${c}-${after}.png`))]
    );
    if (r.sizes) {
      bad++;
      console.log(`${c}: SIZES DIFFER (${r.sizes.join(' vs ')}); run shoot.js on both so the group is padded`);
      continue;
    }
    if (r.n === 0) {
      bad++;
      console.log(`${c}: IDENTICAL, no pixel differs`);
      continue;
    }
    const out = path.join(dir, 'diff', `${c}.png`);
    fs.writeFileSync(out, Buffer.from(r.png, 'base64'));
    const [x0, y0, x1, y1] = r.box;
    const pct = ((100 * r.n) / (r.w * r.h)).toFixed(2);
    console.log(`${c}: ${r.n} px differ (${pct}%) in x ${x0}-${x1}, y ${y0}-${y1} of ${r.w}x${r.h} -> ${out}`);
  }
  await browser.close();
  process.exit(bad ? 1 : 0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
