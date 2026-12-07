# Instructions

- Following Playwright test failed.
- Explain why, be concise, respect Playwright best practices.
- Provide a snippet of code with the fix, if possible.

# Test info

- Name: fixture.spec.js >> fixture.md looks like the snapshot
- Location: ../../../../../../home/user/myst-markdown-tree-sitter.nvim/research/2026-12-07-visual-tests/pixel/fixture.spec.js:3:1

# Error details

```
Error: expect(locator).toHaveScreenshot(expected) failed

Locator: locator('.xterm-screen')
  214 pixels (ratio 0.01 of all image pixels) are different.

  Snapshot: fixture.png

Call log:
  - Expect "toHaveScreenshot(fixture.png)" locator('.xterm-screen') with timeout 5000ms
    - verifying given screenshot expectation
  - waiting for locator('.xterm-screen')
    - locator resolved to <div class="xterm-screen">…</div>
  - taking element screenshot
    - disabled all CSS animations
  - waiting for fonts to load...
  - fonts loaded
  - attempting scroll into view action
    - waiting for element to be stable
  - 2974 pixels (ratio 0.02 of all image pixels) are different.
  - waiting 100ms before taking screenshot
  - waiting for locator('.xterm-screen')
    - locator resolved to <div class="xterm-screen">…</div>
  - taking element screenshot
    - disabled all CSS animations
  - waiting for fonts to load...
  - fonts loaded
  - attempting scroll into view action
    - waiting for element to be stable
  - 2857 pixels (ratio 0.02 of all image pixels) are different.
  - waiting 250ms before taking screenshot
  - waiting for locator('.xterm-screen')
    - locator resolved to <div class="xterm-screen">…</div>
  - taking element screenshot
    - disabled all CSS animations
  - waiting for fonts to load...
  - fonts loaded
  - attempting scroll into view action
    - waiting for element to be stable
  - captured a stable screenshot
  - 214 pixels (ratio 0.01 of all image pixels) are different.

```

# Page snapshot

```yaml
- generic [ref=e5]:
  - generic:
    - textbox "Terminal input" [active]
  - generic [aria-hidden] [ref=e6]:
    - generic [ref=e7]:
      - generic [ref=e8]: "#"
      - generic [ref=e9]: Visual fixture
    - generic [ref=e11]:
      - generic [ref=e12]: Plain
      - generic [ref=e13]: "*markdown*"
      - generic [ref=e14]: with
      - generic [ref=e15]: "`code`"
      - generic [ref=e16]: and a
      - generic [ref=e17]: "[link](https://examp"
    - generic [ref=e18]:
      - generic [ref=e19]: le.org)
      - generic [ref=e20]: .
    - generic [ref=e22]:
      - generic [ref=e23]: "```"
      - generic [ref=e24]: "{code-cell} python"
    - generic [ref=e25]: import numpy as np
    - generic [ref=e27]: "x = np.sum([1, 2]) # total"
    - generic [ref=e29]: "```"
    - generic [ref=e32]:
      - generic [ref=e33]: "```"
      - generic [ref=e34]: "{math}"
    - generic [ref=e35]: \int_0^1 f(x)\,dx
    - generic [ref=e37]: "```"
    - generic [ref=e40]: $$
    - generic [ref=e42]: E = mc^2
    - generic [ref=e44]: $$
    - generic [ref=e47]:
      - generic [ref=e48]: "```"
      - generic [ref=e49]: latex
    - generic [ref=e50]: "\\frac{a}{b}"
```

# Test source

```ts
  1  | const { test, expect } = require("@playwright/test");
  2  | 
  3  | test("fixture.md looks like the snapshot", async ({ page }) => {
  4  |   await page.goto("/");
  5  |   const rows = page.locator(".xterm-rows");
  6  |   // Wait until Neovim has drawn the whole fixture, first line to last.
  7  |   await expect(rows).toContainText("Visual fixture");
  8  |   await expect(rows).toContainText("\\frac{a}{b}");
  9  |   // toHaveScreenshot also waits until two consecutive screenshots match.
> 10 |   await expect(page.locator(".xterm-screen")).toHaveScreenshot("fixture.png");
     |                                               ^ Error: expect(locator).toHaveScreenshot(expected) failed
  11 | });
  12 | 
```