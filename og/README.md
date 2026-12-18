# The link preview image

`static/og.png` (1200×630) is what chat apps and social sites show for a
link to the site. It is rendered from `og.html` here, which uses the site's
fonts and pattern from `../static/`: open it in a browser at 1200×630 and
take a screenshot, or with Playwright:

```js
const p = await browser.newPage({ viewport: { width: 1200, height: 630 } });
await p.goto('file://' + path.resolve('og/og.html'));
await p.evaluate(() => document.fonts.ready);
await p.screenshot({ path: 'static/og.png' });
```

The code in it is the home page's `Player` type, colored as the site's
`geng-jade-dark` theme colors Geng, in bold Fira Code, whose ligatures draw
`<=` as `≤`. It replaced an excerpt of the proofs report on 2026-12-18:
the type says what Geng is to someone who has not read the report. It stays
readable at 500 pixels wide, the size many chat apps show a preview.
