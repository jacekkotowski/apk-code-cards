// The real page in headless Chromium at a phone's size, with a stand-in for the Android bridge.
const { chromium } = require('playwright'), http = require('http'), fs = require('fs'), path = require('path'), assert = require('assert');
const root = path.join(__dirname, '../app/assets'), shots = process.env.SHOTS;
const cards = [].concat(...JSON.parse(fs.readFileSync(root + '/packs/index.json')).packs.map(f => JSON.parse(fs.readFileSync(root + '/packs/' + f)).cards));
(async () => {
  const srv = http.createServer((q, r) => { const f = path.join(root, q.url === '/' ? 'index.html' : q.url); if (!fs.existsSync(f)) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'content-type': f.endsWith('.html') ? 'text/html' : f.endsWith('.js') ? 'text/javascript' : 'application/json' }); r.end(fs.readFileSync(f)); }).listen(0);
  const url = 'http://localhost:' + srv.address().port + '/';
  const br = await chromium.launch(process.env.CHROME ? { executablePath: process.env.CHROME } : {}); let n = 0; const ok = (name, b) => { assert(b, name); n++; };
  const open = async (dark, saved, width) => {
    const p = await (await br.newContext({ viewport: { width: width || 390, height: 800 }, deviceScaleFactor: shots ? 2 : 1, colorScheme: dark ? 'dark' : 'light' })).newPage();
    p.errors = []; p.on('pageerror', e => p.errors.push(String(e)));
    await p.addInitScript(s => { window.T = { file: s || '', saved: [], shared: '' }; window.Android = { loadProgress: () => T.file, saveProgress: x => { if (T.full) return false; T.file = x; return true; }, keepUnreadable: () => { T.kept = true; }, saveFile: (a, b) => T.saved.push([a, b]), openFile: () => { T.opened = true; }, share: x => { T.shared = x; }, tokenEnd: () => (T.token || '').slice(-4), saveToken: x => { if (!/^github_pat_\w+$/.test(x.trim())) return false; T.token = x.trim(); return true; }, removeToken: () => { T.token = ''; return true; }, copyToken: g => { T.copied = g; return !!T.token; }, feedIndex: () => { T.asked = (T.asked || 0) + 1; setTimeout(() => T.feed ? onFeed(true, T.feed) : onFeed(false, 'GitHub could not be reached. Is the phone online?'), 5); }, feedPack: (n, h) => setTimeout(() => { if (T.net[n]) T.disk[n] = T.net[n]; onPack(T.net[n] !== undefined || T.inApp.includes(n), 'GitHub answered 404.'); }, 5), feedKeep: x => { T.disk['index.json'] = x; return true; }, feedRead: n => T.disk[n] || '', openIdea: (t, b) => { T.idea = [t, b]; return true; } }; Object.assign(T, { net: {}, disk: {}, inApp: ['tidyverse-1.json', 'window-1.json', 'idea-2.json'] }); }, saved);
    await p.goto(url); await p.waitForSelector('h1'); return p;
  };
  const shot = (p, name) => shots ? p.screenshot({ path: shots + '/' + name + '.png' }) : null;
  const pick = async (p, text) => { await p.click('#b-guess'); await p.locator('.choice', { hasText: new RegExp('^' + text.replace('.', '\\.') + '$') }).click(); };
  const wide = p => p.evaluate(() => document.documentElement.scrollWidth > innerWidth);

  let p = await open(false);
  ok('every card waits on the first day', (await p.textContent('main')).includes('0 to repeat, ' + cards.length + ' new')); await shot(p, '1-home');
  await p.click('#b-learn');
  ok('the choices are hidden until you have a guess', await p.locator('.choice').count() === 0);
  ok('the answer is nowhere on the page before that', !(await p.textContent('main')).includes('0.25')); await shot(p, '2-think');
  await pick(p, '0.17'); await shot(p, '3-wrong');
  const txt = await p.textContent('main');
  ok('a wrong pick says what was done', /You divided by the total of all stores/.test(txt) && /The answer is 0.25/.test(txt));
  ok('the mistake is saved for tomorrow', await p.evaluate(() => { const c = JSON.parse(T.file).cards['tv-001']; return c.box === 0 && c.right === 0 && c.pick === '0.17'; }));
  await p.click('[data-s="1"]'); ok('a tap on a line shows the table after it', /Grouped by store/.test(await p.textContent('#ex')) && !/0.75/.test(await p.textContent('#ex')));
  await p.click('[data-w="0"]'); ok('a what-if shows its own code and result', /summarise\(total/.test(await p.textContent('#ex')) && /40/.test(await p.textContent('#ex'))); await shot(p, '4-whatif');
  await p.click('[data-w="0"]'); ok('a second tap goes back to the card', await p.locator('[data-s]').count() === 3);
  await p.click('#b-next');
  for (const c of cards.slice(1)) { ok(c.id + ' asks its question', (await p.textContent('.ask')) === c.ask); await pick(p, c.right); ok(c.id + ' accepts the right answer', /Right: /.test(await p.textContent('#why'))); ok(c.id + ' does not push the page sideways', !(await wide(p))); await p.click('#b-next'); }
  ok('the end says how it went', (await p.textContent('#done')).includes((cards.length - 1) + ' of ' + cards.length + ' right')); ok('nothing is left today', /Nothing to do now/.test(await p.textContent('main')));
  await p.click('#b-share'); ok('the summary to share names the missed card', /tv-001/.test(await p.evaluate(() => T.shared)));
  await p.click('#b-backup'); const saved = await p.evaluate(() => T.saved[0]); ok('the backup has a dated name', /^code-cards-\d{4}-\d\d-\d\d\.json$/.test(saved[0]));
  // Every card at the narrowest phone, each what-if opened.
  await p.setViewportSize({ width: 360, height: 740 });
  for (const c of cards) { await p.click('#b-all'); await p.click('[data-id="' + c.id + '"]'); await pick(p, c.right); for (let i = 0; i < c.whatif.length; i++) { await p.click('[data-w="' + i + '"]'); ok(c.id + ' what-if ' + i + ' fits 360 px', !(await wide(p)) && await p.evaluate(() => [...document.querySelectorAll('.code,.scroll')].every(e => e.scrollWidth <= e.clientWidth))); } await p.evaluate(() => onBack()); await p.evaluate(() => onBack()); }
  ok('looking at a card again before its day does not move it', await p.evaluate(() => JSON.parse(T.file).cards['tv-002'].seen === 1));
  await p.click('#b-settings'); await p.fill('#token', 'hello'); await p.click('#b-save'); ok('a wrong token is refused in words', /starts with github_pat_/.test(await p.textContent('#dlg'))); await p.click('#d-no');
  await p.fill('#token', 'github_pat_TESTTESTTESTwxyz'); await p.press('#token', 'Enter'); ok('Enter saves the token', await p.locator('#has').count() === 1); ok('a saved token shows only its end', /ends in wxyz/.test(await p.textContent('#has')) && !(await p.content()).includes('TESTTEST')); ok('settings fit 360 px', !(await wide(p))); await shot(p, '7-settings');
  await p.click('#b-github'); ok('one tap copies it and opens GitHub', await p.evaluate(() => T.copied === true));
  await p.evaluate(() => onBack()); await p.click('#b-backup'); ok('the token is not in a backup', !(await p.evaluate(() => T.saved[T.saved.length - 1][1])).includes('github_pat_'));
  await p.click('#b-settings'); await p.click('#b-remove'); await p.click('#d-yes'); ok('a removed token is gone', await p.locator('#has').count() === 0); await p.click('#b-home');
  ok('back on home leaves the app', await p.evaluate(() => onBack() === false));
  // A mark, a restore, a full phone, an unreadable file.
  await p.click('#b-all'); await p.click('[data-id="tv-003"]'); await pick(p, '2'); await p.click('#b-wrong'); await p.click('#d-yes'); ok('a marked card is hidden', /marked as wrong, hidden/.test(await p.textContent('[data-id="tv-003"]')));
  await p.click('#b-home'); const now = await p.evaluate(() => T.file);
  await p.evaluate(() => onFile(true, 'hello')); ok('a wrong file is refused', /not a Code Cards backup/.test(await p.textContent('#dlg'))); await p.click('#d-no');
  await p.evaluate(s => onFile(true, s), saved[1]); ok('nothing is replaced before yes', await p.evaluate(x => T.file === x, now)); await p.click('#d-yes'); ok('yes restores the backup', await p.evaluate(() => !JSON.parse(T.file).cards['tv-003'].hidden));
  await p.evaluate(() => { T.full = true; }); await p.click('#b-all'); await p.click('[data-id="tv-004"]'); await pick(p, '4'); ok('a failed save is said', /Not saved/.test(await p.textContent('#dlg')));
  ok('no script errors', p.errors.length === 0);
  p = await open(false, JSON.stringify({ format: 1, cards: Object.fromEntries(cards.slice(0, 10).map(c => [c.id, { box: 1, due: '2999-01-01', seen: 1, right: 1 }])) }));
  ok('after an update only the added cards are new', (await p.textContent('main')).includes('0 to repeat, ' + (cards.length - 10) + ' new'));
  p = await open(true, 'not json'); ok('an unreadable file is kept and named', await p.evaluate(() => T.kept) && /could not be read/.test(await p.textContent('main')));
  p = await open(true); await p.click('#b-learn'); await pick(p, '0.25'); await shot(p, '5-dark');
  p = await open(false); await p.click('#b-all'); await shot(p, '6-all');
  // New ideas and downloaded cards.
  p = await open(false, '', 360); await p.click('#b-idea'); await p.click('#b-send'); ok('an empty idea is not sent', /Write a topic first/.test(await p.textContent('#dlg')) && await p.evaluate(() => !T.idea)); await p.click('#d-no');
  await p.fill('#topic', '  joins & "keys"  '); await p.fill('#more', 'Why do rows repeat?'); ok('the idea screen fits 360 px', !(await wide(p))); await shot(p, '8-idea');
  await p.click('#b-home'); await p.click('#b-idea'); ok('a written idea is still there after a look at home', /joins/.test(await p.inputValue('#topic')));
  await p.click('#b-send'); ok('the idea goes to GitHub as it was written', await p.evaluate(() => T.idea[0] === 'joins & "keys"' && T.idea[1] === 'Why do rows repeat?')); ok('back from the idea is home', await p.evaluate(() => onBack()) && await p.locator('#b-check').count() === 1);
  await p.click('#b-check'); await p.waitForSelector('dialog[open]'); ok('without a connection it says so', /Is the phone online/.test(await p.textContent('#dlg'))); await p.click('#d-no');
  const list = fs.readFileSync(path.join(__dirname, '../feed/index.json'), 'utf8'), more = JSON.parse(list), extra = Object.assign({}, cards[0], { id: 'tv-901', title: 'A downloaded card' }), broken = { id: 'tv-902', title: 'half a card' };
  more.packs = more.packs.filter(x => ['tidyverse-1.json', 'window-1.json', 'idea-2.json'].includes(x.file)); const same = JSON.stringify(more); more.packs.push({ file: 'idea-900.json', title: 'x', cards: 2, sha256: 'a'.repeat(64) });
  await p.evaluate(x => { T.feed = x; }, same); await p.click('#b-check'); await p.waitForSelector('dialog[open]'); ok('nothing new is said plainly', /No new cards yet/.test(await p.textContent('#dlg'))); await p.click('#d-no');
  await p.evaluate(x => { T.feed = x; }, JSON.stringify(more)); await p.click('#b-check'); await p.waitForSelector('dialog[open]'); ok('a pack that does not arrive changes nothing', /404/.test(await p.textContent('#dlg')) && !/idea-900/.test(await p.evaluate(() => T.disk['index.json']))); await p.click('#d-no');
  await p.evaluate(x => { T.net['idea-900.json'] = x; }, JSON.stringify({ format: 1, cards: [extra, broken, cards[1]] })); await p.click('#b-check'); await p.waitForSelector('dialog[open]');
  ok('a new card arrives, a broken one and a second copy do not', /1 new cards? arrived/.test(await p.textContent('#dlg')) && (await p.textContent('main')).includes((cards.length + 1) + ' new')); await p.click('#d-no'); await shot(p, '9-new');
  await p.click('#b-all'); await p.click('[data-id="tv-901"]'); await pick(p, extra.right); ok('a downloaded card works like the others', /Right: /.test(await p.textContent('#why'))); ok('no script errors with downloads', p.errors.length === 0);
  // Opening the app with downloaded cards on the phone and no connection; then new cards arriving in the middle of learning.
  const ctx = await (await br.newContext({ viewport: { width: 390, height: 800 } })).newPage(); ctx.errors = []; ctx.on('pageerror', e => ctx.errors.push(String(e)));
  await ctx.addInitScript(d => { window.T = { file: '', disk: d.disk }; window.Android = { loadProgress: () => '', saveProgress: () => true, tokenEnd: () => '', feedRead: n => T.disk[n] || '', feedIndex: () => { T.go = () => onFeed(true, d.list); }, feedPack: (n, h) => setTimeout(() => { if (n === 'idea-901.json') T.disk[n] = d.late; onPack(true, ''); }, 1), feedKeep: x => { T.disk['index.json'] = x; return true; } }; },
    { disk: { 'index.json': JSON.stringify(more), 'idea-900.json': JSON.stringify({ format: 1, cards: [extra] }) }, list: JSON.stringify(Object.assign({}, more, { packs: more.packs.concat([{ file: 'idea-901.json', sha256: 'b'.repeat(64) }]) })), late: JSON.stringify({ format: 1, cards: [Object.assign({}, extra, { id: 'tv-903' })] }) });
  await ctx.goto(url); await ctx.waitForSelector('#b-learn'); ok('downloaded cards are there without a connection', (await ctx.textContent('main')).includes((cards.length + 1) + ' new'));
  await ctx.click('#b-learn'); const q = await ctx.textContent('.ask'); await ctx.evaluate(() => T.go()); await ctx.waitForTimeout(300); ok('new cards do not interrupt a card', await ctx.textContent('.ask') === q);
  await ctx.click('#b-back'); ok('they are announced on home', /1 new cards? arrived/.test(await ctx.textContent('#new')) && (await ctx.textContent('main')).includes((cards.length + 2) + ' new')); ok('no script errors in that case', ctx.errors.length === 0);
  await br.close(); srv.close(); console.log('screens: ' + n + ' passed');
})().catch(e => { console.error(e); process.exit(1); });
