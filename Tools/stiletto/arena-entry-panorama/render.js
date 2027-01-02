// Flattens the arena page's header, arena symbol and lower player plate into
// PNGs for Bulwark's Panorama port (layout/web/ql-menu/arena-entry.xml), from
// the same Figma exports and drawing steps arena-entry.js uses, at 2x.
// Run from the repository root with Playwright installed:
//   node Tools/stiletto/arena-entry-panorama/render.js
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
(async () => {
	const out = path.resolve('base/data/web/ql-menu/assets/arena-entry');
	const page = path.resolve(__dirname, 'render.html');
	const b = await chromium.launch({ args: ['--allow-file-access-from-files'] });
	const p = await b.newPage();
	await p.goto('file://' + page);
	const shots = await p.evaluate(() => window.run());
	const names = { header: 'panorama-header.png', symbol: 'panorama-symbol.png', plate2: 'player-plate-lower.png' };
	for (const k in shots)
		fs.writeFileSync(path.join(out, names[k]), Buffer.from(shots[k].split(',')[1], 'base64'));
	await b.close();
})();
