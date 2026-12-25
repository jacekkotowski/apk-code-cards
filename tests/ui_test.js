// The real page in headless Chromium at a phone's size, with a stand-in for the Android bridge. The parts run side by side.
const { chromium } = require('playwright'), http = require('http'), fs = require('fs'), path = require('path'), assert = require('assert');
const root = path.join(__dirname, '../app/assets'), feed = path.join(__dirname, '../feed/index.json');
const files = JSON.parse(fs.readFileSync(root + '/packs/index.json')).packs, cards = [].concat(...files.map(f => JSON.parse(fs.readFileSync(root + '/packs/' + f)).cards)), N = cards.length;
let n = 0, br, url; const ok = (name, b) => { assert(b, name); n++; }, exact = t => new RegExp('^' + t.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '$');

/** Runs in the page before it: what Java offers. Progress and place outlive a reload, as they do in the app. */
function bridge(o) {
  const S = sessionStorage; if (o.saved && !S.file) S.file = o.saved; if (o.place && !S.place) S.place = o.place;
  window.T = Object.assign({ saved: [], shared: '', net: {}, disk: {}, inApp: [] }, o.T);
  const later = f => setTimeout(f, 2);
  window.Android = {
    loadProgress: () => S.file || '', saveProgress: x => { if (T.full) return false; S.file = x; return true; }, keepUnreadable: () => { T.kept = true; }, keepPlace: x => { S.place = x; }, place: () => S.place || '',
    saveFile: (a, b) => T.saved.push([a, b]), openFile: () => { T.opened = true; }, share: x => { T.shared = x; },
    tokenEnd: () => (T.token || '').slice(-4), saveToken: x => { if (!/^github_pat_\w+$/.test(x.trim())) return false; T.token = x.trim(); return true; }, removeToken: () => { T.token = ''; return true; }, copyToken: g => { T.copied = g; return !!T.token; },
    feedIndex: () => { if (T.wait) { T.go = () => onFeed(true, T.feed); return; } later(() => T.feed ? onFeed(true, T.feed) : onFeed(false, 'GitHub could not be reached. Is the phone online?')); },
    feedPack: x => later(() => { if (T.net[x]) T.disk[x] = T.net[x]; onPack(T.net[x] !== undefined || T.disk[x] !== undefined || T.inApp.includes(x), 'GitHub answered 404.'); }),
    feedKeep: x => { T.disk['index.json'] = x; return true; }, feedRead: x => T.disk[x] || '', openIdea: (t, b) => { T.idea = [t, b]; return true; }
  };
  if (!o.clock) { let t = 0; const real = performance.now.bind(performance); performance.now = () => real() + (t += 1000); } // the wait after a change is over at once
  if (o.zoom) addEventListener('DOMContentLoaded', () => { const s = document.createElement('style'); s.textContent = 'html{-webkit-text-size-adjust:' + o.zoom + '%;text-size-adjust:' + o.zoom + '%}'; document.head.append(s); });
}
async function open(o = {}) {
  const p = await (await br.newContext({ viewport: { width: o.width || 360, height: o.height || 660 }, isMobile: true, hasTouch: true, colorScheme: o.dark ? 'dark' : 'light' })).newPage();
  p.errors = []; p.on('pageerror', e => p.errors.push(String(e))); await p.addInitScript(bridge, Object.assign({}, o, { T: Object.assign({ inApp: files }, o.T) }));
  await p.goto(url); await p.waitForSelector('h1,h2');
  p.text = s => p.textContent(s || '#app'); p.dock = () => p.textContent('#dock'); p.back = () => p.evaluate(() => onBack()); p.kept = id => p.evaluate(i => (JSON.parse(sessionStorage.file || '{"cards":{}}').cards)[i], id);
  p.pick = async t => { await p.click('#b-guess'); await p.locator('.choice', { hasText: exact(t) }).click(); };
  p.card = async id => { while (await p.back()); await p.click('#b-find'); await p.click('[data-id="' + id + '"]'); }; p.quiz = async id => { await p.card(id); await p.click('#b-ask'); };
  p.wide = () => p.evaluate(() => { const a = document.getElementById('app'); return a.scrollWidth > a.clientWidth || [...document.querySelectorAll('.code,.box')].some(e => e.scrollWidth > e.clientWidth); });
  p.seen = s => p.evaluate(q => { const r = document.querySelector(q).getBoundingClientRect(); return r.top >= 0 && r.bottom <= document.getElementById('dock').getBoundingClientRect().top; }, s);
  p.done = name => ok('no script errors ' + name, p.errors.length === 0 || console.log(p.errors)); return p;
}
const parts = {
  async learning() {
    const p = await open();
    ok('home says how much waits and starts five cards', (await p.text()).includes('0 to repeat, ' + N + ' new') && await p.dock() === 'Start: 5 cards');
    await p.click('#b-learn');
    ok('the choices are hidden until you have a guess', await p.locator('.choice').count() === 0);
    ok('neither the answer nor the title that gives it away is on the page before that', !/0\.25|Share within/.test(await p.text())); ok('a column in the question looks like code', await p.text('.ask code') === 'share');
    const tall = () => p.evaluate(() => document.getElementById('dock').offsetHeight), h = await tall(); await p.click('#b-guess');
    ok('the choices stand side by side where the button was', await tall() === h && await p.evaluate(() => new Set([...document.querySelectorAll('.choice')].map(e => e.getBoundingClientRect().top)).size === 1));
    await p.locator('.choice', { hasText: '0.17' }).click();
    ok('a wrong pick says what was done and what is right', /✗ 0\.17.*divides by the total of all stores/.test(await p.text('#miss')) && /✓ 0\.25.*works inside each store/.test(await p.text('#why')));
    const c = await p.kept('tv-001'); ok('the mistake is saved for tomorrow', c.box === 0 && c.right === 0 && c.pick === '0.17');
    await p.click('#b-undo'); ok('undo forgets the answer and shows the choices again', await p.kept('tv-001') === undefined && await p.locator('.choice').count() === 3 && /1 of 5/.test(await p.text()));
    await p.locator('.choice', { hasText: '0.17' }).click();
    await p.click('[data-s="1"]'); ok('a tap on a line shows the table after it', /grouped by store/.test(await p.text('#ex')) && !/0\.75/.test(await p.text('#ex')));
    await p.click('[data-t="1"]'); ok('the picked answer has its own code and table', /mutate/.test(await p.text('#ex')) && !/group_by/.test(await p.text('#ex .code')) && /0\.17/.test(await p.text('#ex table')));
    await p.click('[data-t="2"]'); ok('a what-if shows its own code and result, and marks what is different', /summarise/.test(await p.text('.code .new')) && /40/.test(await p.text('#ex table')) && await p.text('th.made') === 'total');
    ok('the same code is not offered twice', await p.locator('[data-t]').count() === 4); await p.click('[data-t="0"]'); ok('the first button brings the code back', await p.locator('[data-s]').count() === 3);
    await p.click('#b-next'); await p.pick(cards[1].right); ok('a right pick needs only the reason', await p.locator('#miss').count() === 0 && /✓ 2/.test(await p.text('#why')));
    await p.click('#b-back'); ok('a set left in the middle can be continued', await p.dock() === 'Continue: 3 left'); await p.click('#b-learn'); ok('it goes on with the next card', /3 of 5/.test(await p.text()) && await p.text('.ask') === cards[2].ask);
    for (let i = 2; i < 5; i++) { await p.pick(cards[i].right); await p.click('#b-next'); }
    ok('the end says how it went and names the missed card', await p.text('#done') === '4 of 5 right' && /Share within a store/.test(await p.text())); ok('five more are one tap away', await p.dock() === '5 more cards');
    await p.click('[data-id="tv-001"]'); ok('a missed card can be read at once', /✓ 0\.25/.test(await p.text('#why'))); await p.back(); ok('and back is the end of the set', await p.locator('#done').count() === 1);
    for (let i = 5; i < N; i++) { await p.click(i % 5 ? '#b-next' : '#b-learn'); if (i > 5 && !(i % 5)) ok('a new set starts with a new card', /1 of 5/.test(await p.text())); ok(cards[i].id + ' asks its question', await p.text('.ask') === cards[i].ask); await p.pick(cards[i].right); ok(cards[i].id + ' accepts the right answer', await p.locator('#miss').count() === 0); if (i % 5 === 4) await p.click('#b-next'); }
    ok('after the last card there is nothing more', await p.dock() === 'Done'); await p.click('#b-learn'); ok('home says when the next card comes back', /Nothing to do now\. The next card comes back tomorrow\./.test(await p.text()) && await p.evaluate(() => document.getElementById('dock').hidden)); p.done('while learning');
  },
  /** Every card on a small phone, at the normal and at a large size of the phone's text. */
  async small() {
    await Promise.all([[100, 0], [100, 10], [150, 0], [150, 10]].map(async ([zoom, from]) => {
      const p = await open({ zoom });
      for (const c of cards.slice(from, from + 10 >= N - 9 ? N : from + 10)) {
        const at = c.id + ' at ' + zoom + ' %'; await p.quiz(c.id); ok(at + ': the question is on the screen, nothing goes sideways', await p.seen('.ask') && !(await p.wide()));
        if (zoom === 100) ok(at + ': all of its code is on the screen with it', await p.seen('.code'));
        await p.pick(c.wrong[0].text); if (zoom === 100) ok(at + ': the reason is on the screen after the answer', await p.seen('#why'));
        for (let i = 0; i < await p.locator('[data-t]').count(); i++) { await p.click('[data-t="' + i + '"]'); ok(at + ': button ' + i + ' shows code and a table that fit', await p.locator('#ex .code').count() === 1 && await p.locator('#ex table').count() > 0 && !(await p.wide())); }
      }
      p.done('on a small phone');
    }));
  },
  /** Contrast, size and touch targets of everything on every screen. */
  async legible() {
    await Promise.all([false, true].map(async dark => {
      const p = await open({ dark, T: { token: 'github_pat_TESTTESTwxyz' } }), theme = dark ? 'dark' : 'light';
      const look = async where => {
        const bad = await p.evaluate(() => {
          const rgb = s => (s.match(/[\d.]+/g) || []).map(Number), out = [];
          const back = e => { for (; e; e = e.parentElement) { const c = rgb(getComputedStyle(e).backgroundColor); if (c.length < 4 || c[3] > 0) return c.slice(0, 3); } return [255, 255, 255]; };
          const lum = c => { const v = c.map(x => { x /= 255; return x <= .03928 ? x / 12.92 : ((x + .055) / 1.055) ** 2.4; }); return .2126 * v[0] + .7152 * v[1] + .0722 * v[2]; };
          const w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
          while (w.nextNode()) {
            const e = w.currentNode.parentElement, t = w.currentNode.data.trim(); if (!t || /SCRIPT|STYLE/.test(e.tagName) || e.closest('#live') || !e.getBoundingClientRect().width) continue;
            const s = getComputedStyle(e), a = lum(rgb(s.color).slice(0, 3)), b = lum(back(e)), r = (Math.max(a, b) + .05) / (Math.min(a, b) + .05);
            if (r < 7) out.push(t.slice(0, 20) + ' contrast ' + r.toFixed(1)); if (parseFloat(s.fontSize) < 15) out.push(t.slice(0, 20) + ' ' + s.fontSize);
          }
          document.querySelectorAll('input,textarea').forEach(e => { const a = lum(rgb(getComputedStyle(e, '::placeholder').color).slice(0, 3)), b = lum(back(e)), r = (Math.max(a, b) + .05) / (Math.min(a, b) + .05); if (e.placeholder && r < 7) out.push('hint ' + e.placeholder + ' contrast ' + r.toFixed(1)); });
          document.querySelectorAll('button,input').forEach(b => { const r = b.getBoundingClientRect(); if (r.width && (r.height < 47.9 || r.width < 47.9)) out.push(b.textContent + ' ' + r.width + 'x' + r.height); }); return out;
        });
        ok(theme + ' ' + where + ': contrast 7, text from 15 px, targets from 48 px: ' + bad.join(' | '), bad.length === 0);
      };
      await look('home'); await p.click('#b-learn'); await look('question'); await p.click('#b-guess'); await look('choices'); await p.locator('.choice', { hasText: '0.17' }).click(); await look('answer');
      await p.click('[data-t="2"]'); await look('what if'); await p.click('#b-wrong'); await look('dialog'); await p.click('#d-no'); await p.click('#b-next'); await p.pick(cards[1].right); await look('right answer');
      await p.back(); await p.click('#b-find'); await look('look up'); await p.click('[data-id="tv-020"]'); await look('card to read'); await p.back(); await p.back(); await p.click('#b-idea'); await look('new idea'); await p.back(); await p.click('#b-more'); await look('more'); await p.click('#b-token'); await look('token');
      p.done('in ' + theme);
    }));
  },
  async lookup() {
    const p = await open({ saved: JSON.stringify({ format: 1, cards: { 'tv-002': { box: 1, due: '2999-01-01', seen: 1, right: 1 }, 'tv-004': { box: 1, due: '2999-01-01', seen: 1, right: 1, hidden: true } } }) }); await p.click('#b-find');
    ok('look up lists every card', await p.locator('[data-id]').count() === N); await p.fill('#q', 'join NA'); const hits = await p.locator('[data-id]').allTextContents();
    ok('words narrow the list, the card about both comes first', hits.length < 6 && /Missing keys match/.test(hits[0])); await p.click('[data-id="tv-020"]');
    ok('a card opened there explains at once and asks nothing', /✓ 3/.test(await p.text('#why')) && await p.dock() === 'Ask me this card' && await p.kept('tv-020') === undefined); await p.back(); ok('back is the same list', await p.inputValue('#q') === 'join NA' && await p.locator('[data-id]').count() === hits.length);
    await p.fill('#q', 'pivot sideways'); ok('words that no card has lead to a new idea', /No card has these words yet/.test(await p.text())); await p.click('#b-new'); ok('with the words filled in', await p.inputValue('#topic') === 'pivot sideways');
    await p.evaluate(() => { while (onBack()); }); await p.click('#b-find'); await p.fill('#q', ''); await p.click('[data-id="tv-002"]'); await p.click('#b-ask'); ok('asked from the list, back is the card', await p.back() && await p.locator('#b-ask').count() === 1);
    await p.click('#b-ask'); await p.pick('2'); ok('right before its day does not move the card', (await p.kept('tv-002')).seen === 1); await p.click('#b-undo'); await p.locator('.choice', { hasText: exact('3') }).click(); ok('a mistake always counts', (await p.kept('tv-002')).box === 0); await p.click('#b-next'); ok('then the list again', await p.locator('#q').count() === 1);
    ok('a hidden card says so', /hidden as wrong or unclear/.test(await p.text('[data-id="tv-004"]'))); await p.click('[data-id="tv-004"]'); await p.click('#b-wrong'); ok('and can be brought back', !(await p.kept('tv-004')).hidden && /back in/.test(await p.text('[data-id="tv-004"]')));
    await p.evaluate(() => { document.getElementById('app').scrollTop = 500; }); await p.click('[data-id="tv-010"]'); await p.back(); ok('the list stays where it was', await p.evaluate(() => document.getElementById('app').scrollTop > 300)); p.done('in look up');
  },
  async more() {
    let p = await open(); await p.click('#b-learn'); await p.pick('0.17'); await p.back(); await p.click('#b-more');
    await p.click('#b-share'); ok('the summary to share names the missed card', /tv-001/.test(await p.evaluate(() => T.shared)));
    await p.click('#b-backup'); const saved = await p.evaluate(() => T.saved[0]); ok('the backup has a dated name', /^code-cards-\d{4}-\d\d-\d\d\.json$/.test(saved[0]));
    ok('more says that there is no token yet', /Not on this phone/.test(await p.text('#b-token'))); await p.click('#b-token'); await p.fill('#token', 'hello'); await p.click('#b-save'); ok('a wrong token is refused in words', /starts with github_pat_/.test(await p.text('#dlg'))); await p.click('#d-no');
    await p.fill('#token', 'github_pat_TESTTESTTESTwxyz'); await p.press('#token', 'Enter'); ok('Enter saves the token and only its end is shown', /ends in wxyz/.test(await p.text('#has')) && !(await p.content()).includes('TESTTEST')); ok('the token screen fits', !(await p.wide()));
    await p.click('#b-github'); ok('one tap copies it and opens GitHub', await p.evaluate(() => T.copied === true)); await p.back(); await p.click('#b-backup'); ok('the token is not in a backup', !(await p.evaluate(() => T.saved[1][1])).includes('github_pat_'));
    await p.click('#b-token'); await p.click('#b-remove'); await p.click('#d-yes'); ok('a removed token is gone', await p.locator('#has').count() === 0); await p.click('#b-back'); await p.click('#b-back'); ok('back on home leaves the app', await p.back() === false);
    await p.quiz('tv-003'); await p.pick('2'); await p.click('#b-wrong'); await p.click('#d-yes'); ok('a marked card is hidden', /hidden as wrong/.test(await p.text('[data-id="tv-003"]'))); const now = await p.evaluate(() => sessionStorage.file);
    await p.evaluate(() => onFile(true, 'hello')); ok('a wrong file is refused', /not a Code Cards backup/.test(await p.text('#dlg'))); await p.click('#d-no'); await p.evaluate(s => onFile(true, s), saved[1]); ok('nothing is replaced before yes', await p.evaluate(x => sessionStorage.file === x, now)); await p.click('#d-yes'); ok('yes restores the backup', await p.kept('tv-003') === undefined && (await p.kept('tv-001')).box === 0);
    await p.quiz('tv-004'); await p.evaluate(() => { T.full = true; }); await p.pick('4'); ok('a failed save is said', /Not saved/.test(await p.text('#dlg'))); p.done('in more');
    p = await open({ saved: JSON.stringify({ format: 1, cards: Object.fromEntries(cards.slice(0, 10).map(c => [c.id, { box: 1, due: '2999-01-01', seen: 1, right: 1 }])) }) }); ok('after an update only the added cards are new', (await p.text()).includes('0 to repeat, ' + (N - 10) + ' new'));
    p = await open({ saved: 'not json' }); ok('an unreadable file is kept and named', await p.evaluate(() => T.kept) && /could not be read/.test(await p.text()));
  },
  /** The phone may close the page at any time: a call, a change of theme, a full memory. */
  async interrupted() {
    let p = await open(); const again = async () => { await p.reload(); await p.waitForSelector('h1,h2'); };
    await p.click('#b-learn'); await again(); ok('a reloaded page shows the same question', await p.text('.ask') === cards[0].ask && /1 of 5/.test(await p.text())); await p.click('#b-guess'); const order = await p.locator('.choice').allTextContents(); await again(); ok('with its choices still open, in the same order', (await p.locator('.choice').allTextContents()).join() === order.join());
    await p.locator('.choice', { hasText: '0.17' }).click(); await p.click('[data-s="0"]'); const before = await p.evaluate(() => sessionStorage.file); await again(); ok('the same answer, line and count, and nothing is counted twice', /✗ 0\.17/.test(await p.text('#miss')) && await p.getAttribute('[data-s="0"]', 'aria-pressed') === 'true' && /1 of 5/.test(await p.text()) && await p.evaluate(x => sessionStorage.file === x, before));
    await p.click('#b-undo'); ok('undo still works after it', await p.kept('tv-001') === undefined); await p.back(); await p.click('#b-idea'); await p.fill('#topic', 'half a thou'); await again(); ok('half an idea is still there', await p.inputValue('#topic') === 'half a thou'); p.done('after a reload');
    p = await open({ place: JSON.stringify({ at: { view: 'answer', id: 'gone-001', pick: 7 }, set: null, draft: ['', ''], words: '', top: 0 }) }); ok('a place that no longer exists is home', await p.text('h1') === 'Code Cards'); p.done('with an old place');
    p = await open({ place: JSON.stringify({ at: { view: 'question', id: 'tv-001' }, set: { ids: ['tv-001', 'gone-001'], done: 0, missed: [] }, draft: ['', ''], words: '', top: 0 }) }); ok('a set with a card that was taken out starts anew', await p.text('h1') === 'Code Cards' && await p.dock() === 'Start: 5 cards'); p.done('with an old set');
  },
  async doubletap() {
    const p = await open({ clock: true }); await p.waitForTimeout(450); await p.dblclick('#b-learn'); ok('a double tap on Start does not guess', await p.locator('.choice').count() === 0); await p.waitForTimeout(450);
    await p.dblclick('#b-guess'); ok('a double tap on the guess does not choose an answer', await p.locator('.choice').count() === 3 && await p.kept('tv-001') === undefined); await p.waitForTimeout(450);
    await p.locator('.choice').first().dblclick(); ok('a double tap on a choice does not skip the reason', await p.locator('#why').count() === 1); p.done('with double taps');
  },
  async ideas() {
    const list = JSON.parse(fs.readFileSync(feed, 'utf8')), extra = Object.assign({}, cards[0], { id: 'tv-901', title: 'A downloaded card', wrong: cards[0].wrong.map(w => ({ text: w.text, code: w.code, why: w.why })) }), broken = { id: 'tv-902', title: 'half a card' };
    list.packs = list.packs.filter(x => files.includes(x.file)); const same = JSON.stringify(list); list.packs.push({ file: 'idea-900.json', title: 'x', cards: 2, sha256: 'a'.repeat(64) });
    let p = await open(); await p.click('#b-idea'); await p.click('#b-send'); ok('an empty idea is not sent', /Write a topic first/.test(await p.text('#dlg')) && await p.evaluate(() => !T.idea)); await p.click('#d-no');
    await p.fill('#topic', '  joins & "keys"  '); await p.fill('#more', 'Why do rows repeat?'); await p.click('#b-back'); await p.click('#b-idea'); ok('a written idea is still there after a look at home', /joins/.test(await p.inputValue('#topic')));
    await p.click('#b-send'); ok('the idea goes to GitHub as it was written', await p.evaluate(() => T.idea[0] === 'joins & "keys"' && T.idea[1] === 'Why do rows repeat?')); await p.back(); await p.click('#b-more');
    const check = async () => { await p.click('#b-check'); await p.waitForSelector('dialog[open]'); const t = await p.text('#dlg'); await p.click('#d-no'); return t; };
    ok('without a connection it says so', /Is the phone online/.test(await check())); await p.evaluate(x => { T.feed = x; }, same); ok('nothing new is said plainly', /No new cards yet/.test(await check()));
    await p.evaluate(x => { T.feed = x; }, JSON.stringify(list)); ok('a pack that does not arrive changes nothing', /404/.test(await check()) && !/idea-900/.test(await p.evaluate(() => T.disk['index.json'])));
    await p.evaluate(x => { T.net['idea-900.json'] = x; }, JSON.stringify({ format: 1, cards: [extra, broken, cards[1]] })); ok('a new card arrives, a broken one and a second copy do not', /1 new card arrived/.test(await check())); await p.back(); ok('and waits on home', /1 new card arrived/.test(await p.text('#new')) && (await p.text()).includes((N + 1) + ' new'));
    await p.quiz('tv-901'); await p.pick('0.17'); ok('a downloaded card without tables for its wrong choices still works', /✓ 0\.25/.test(await p.text('#why'))); await p.click('[data-t="1"]'); ok('its wrong code is shown without one', await p.locator('#ex .code').count() === 1 && await p.locator('#ex table').count() === 0); p.done('with downloads');
    // Opened without a connection, with downloaded cards on the phone; then new ones arrive in the middle of a card.
    const later = JSON.stringify(Object.assign({}, list, { packs: list.packs.concat([{ file: 'idea-901.json', sha256: 'b'.repeat(64) }]) }));
    p = await open({ T: { wait: true, feed: later, disk: { 'index.json': JSON.stringify(list), 'idea-900.json': JSON.stringify({ format: 1, cards: [extra] }) }, net: { 'idea-901.json': JSON.stringify({ format: 1, cards: [Object.assign({}, extra, { id: 'tv-903' })] }) } } });
    ok('downloaded cards are there without a connection', (await p.text()).includes((N + 1) + ' new')); await p.click('#b-learn'); const q = await p.text('.ask'); await p.evaluate(() => T.go()); await p.waitForTimeout(200); ok('new cards do not interrupt a card', await p.text('.ask') === q);
    await p.click('#b-back'); ok('they are announced on home', /1 new card arrived/.test(await p.text('#new')) && (await p.text()).includes((N + 2) + ' new')); p.done('with late downloads');
  }
};
(async () => {
  const srv = http.createServer((q, r) => { const f = path.join(root, q.url === '/' ? 'index.html' : q.url); if (!fs.existsSync(f)) { r.writeHead(404); return r.end(); } r.writeHead(200, { 'content-type': f.endsWith('.html') ? 'text/html' : f.endsWith('.js') ? 'text/javascript' : 'application/json' }); r.end(fs.readFileSync(f)); }).listen(0);
  url = 'http://localhost:' + srv.address().port + '/'; br = await chromium.launch(process.env.CHROME ? { executablePath: process.env.CHROME } : {});
  const only = process.argv.slice(2), run = Object.keys(parts).filter(k => !only.length || only.includes(k));
  const got = await Promise.all(run.map(k => parts[k]().then(() => null, e => k + ': ' + (e.message || e)))); await br.close(); srv.close();
  const bad = got.filter(Boolean); bad.forEach(x => console.error('FAILED in ' + x)); console.log('screens: ' + n + ' passed' + (bad.length ? ', ' + bad.length + ' parts failed' : '')); process.exit(bad.length ? 1 : 0);
})();
