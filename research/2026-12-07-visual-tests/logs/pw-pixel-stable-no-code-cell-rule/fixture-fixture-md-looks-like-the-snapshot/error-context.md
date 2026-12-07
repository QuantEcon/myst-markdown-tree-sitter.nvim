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
  651 pixels (ratio 0.01 of all image pixels) are different.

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
  - 2270 pixels (ratio 0.02 of all image pixels) are different.
  - waiting 100ms before taking screenshot
  - waiting for locator('.xterm-screen')
    - locator resolved to <div class="xterm-screen">…</div>
  - taking element screenshot
    - disabled all CSS animations
  - waiting for fonts to load...
  - fonts loaded
  - attempting scroll into view action
    - waiting for element to be stable
  - 2495 pixels (ratio 0.02 of all image pixels) are different.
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
  - 651 pixels (ratio 0.01 of all image pixels) are different.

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
    - generic [ref=e13]:
      - generic [ref=e14]: Plain
      - generic [ref=e15]: "*markdown*"
      - generic [ref=e16]: with
      - generic [ref=e17]: "`code`"
      - generic [ref=e18]: and a
      - generic [ref=e19]: "[link](https://examp"
    - generic [ref=e20]:
      - generic [ref=e21]: le.org)
      - generic [ref=e22]: .
    - generic [ref=e26]:
      - generic [ref=e27]: "```"
      - generic [ref=e28]: "{code-cell} python"
    - generic [ref=e30]: import numpy as np
    - generic [ref=e33]: "x = np.sum([1, 2]) # total"
    - generic [ref=e36]: "```"
    - generic [ref=e41]:
      - generic [ref=e42]: "```"
      - generic [ref=e43]: "{math}"
    - generic [ref=e45]:
      - generic [ref=e46]: \int
      - generic [ref=e47]: _
      - generic [ref=e48]: "0"
      - generic [ref=e49]: ^
      - generic [ref=e50]: 1 f(x)\,dx
    - generic [ref=e52]: "```"
    - generic [ref=e57]: $$
    - generic [ref=e60]:
      - generic [ref=e61]: E
      - generic [ref=e62]: =
      - generic [ref=e63]: mc
      - generic [ref=e64]: ^
      - generic [ref=e65]: "2"
    - generic [ref=e67]: $$
    - generic [ref=e72]:
      - generic [ref=e73]: "```"
      - generic [ref=e74]: latex
    - generic [ref=e76]:
      - generic [ref=e77]: \frac
      - generic [ref=e78]: "{"
      - generic [ref=e79]: a
      - generic [ref=e80]: "}{"
      - generic [ref=e81]: b
      - generic [ref=e82]: "}"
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