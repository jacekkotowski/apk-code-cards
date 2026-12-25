// The screens: home, a question, its answer, a code to write, a card to read, look up, new idea, more, the token. Everything shown comes
// from the packs, whose tables were made by running the code. A screen is drawn from `at` and `set` alone; Java keeps both,
// so a call, a change of theme or a full memory does not lose the place.
(function () {
  const A = window.Android, L = window.Logic, el = id => document.getElementById(id), app = el('app'), dock = el('dock'), dlg = el('dlg');
  const SIZE = 5, DOUBLE = 400; // cards in one set; ms after a change in which a tap is the end of a double tap
  let cards = [], progress = L.empty(), broken = false, waiting = null, arrived = 0, checking = false, ready = 0, tapped = false;
  let at = { view: 'home' }, set = null, draft = ['', ''], words = '', top = 0; // set: { ids, done: how many are answered, missed: ids }

  const today = () => L.day(new Date()), byId = id => cards.find(c => c.id === id), many = (n, one) => n + ' ' + one + (n === 1 ? '' : 's');
  const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  /** A text of a card: names of functions, and the names given, look like code; a sum is not broken at the end of a line. */
  const say = (s, names) => String(s).replace(/(\d) ([-+=/x]) (?=\d)/g, '$1\u00a0$2\u00a0').split(/([\w.]*\w(?:\(\))?)/).map((x, i) => i % 2 && (/\)$/.test(x) || names && names.includes(x)) ? '<code>' + esc(x) + '</code>' : esc(x)).join('');
  /** The question; a column that the code makes looks like code in it. */
  const asked = c => say(c.ask, c.steps[c.steps.length - 1].cols.filter(x => !c.data.some(d => d.cols.includes(x))));
  const on = (id, f) => { if (el(id)) el(id).onclick = f; };
  const load = () => A ? A.loadProgress() : (localStorage.getItem('progress') || '');
  function save(p) {
    const ok = A ? A.saveProgress(JSON.stringify(p)) : (localStorage.setItem('progress', JSON.stringify(p)), true);
    if (ok) progress = p; else message('Not saved', 'The phone could not save your progress. Is its storage full?');
    return ok;
  }
  function message(title, text, yes, onYes) {
    dlg.innerHTML = '<h2>' + esc(title) + '</h2><p>' + esc(text) + '</p>' + (yes ? '<button class="main" id="d-yes">' + esc(yes) + '</button>' : '') + '<button id="d-no">' + (yes ? 'Cancel' : 'OK') + '</button>';
    on('d-yes', () => { dlg.close(); onYes(); }); on('d-no', () => dlg.close());
    ready = performance.now() + DOUBLE; if (!dlg.open) dlg.showModal();
  }
  // The buttons at the bottom change under the finger: the second tap of a double tap must not choose an answer or skip one.
  for (const x of [dock, dlg]) x.addEventListener('click', e => { if (performance.now() < ready) { e.stopPropagation(); e.preventDefault(); } }, true);

  // Pieces.
  const keep = () => { if (A) A.keepPlace(JSON.stringify({ at, set, draft, words, top })); };
  const go = (view, more) => { at = Object.assign({ view }, more); draw(); };
  const draw = () => { views[at.view](); ready = performance.now() + DOUBLE; keep(); };
  function screen(html, foot) { app.innerHTML = '<div>' + html + '</div>'; dock.innerHTML = foot ? '<div>' + foot + '</div>' : ''; dock.hidden = !foot; app.scrollTop = 0; on('b-back', back); fit(); }
  const bar = (to, middle, right) => '<div class="bar"><button class="link" id="b-back">‹ ' + to + '</button><span class="dim">' + (middle || '') + '</span><span>' + (right || '') + '</span></div>';
  const main = (id, text) => '<button class="main" id="' + id + '">' + esc(text) + '</button>';
  const item = (attr, title, text) => '<button class="item" ' + attr + '><b>' + esc(title) + '</b>' + (text ? '<span>' + esc(text) + '</span>' : '') + '</button>';
  const paint = l => L.tokens(l).map(k => k.t ? '<span class="' + k.t + '">' + esc(k.s) + '</span>' : esc(k.s)).join('') || ' ';
  /** Code to read; lines that are not in the other code are marked. */
  function code(lines, other) { const m = other ? L.changed(lines, other) : []; return '<div class="code">' + lines.map((l, i) => '<div' + (m[i] ? ' class="new"' : '') + '>' + paint(l) + '</div>').join('') + '</div>'; }
  /** A table and its number of rows; columns that are not among the old ones are marked. */
  function table(t, head, old, was) {
    const n = t.rows.length;
    return '<figure><figcaption>' + head + many(n, 'row') + (was !== undefined && was !== n ? ', was ' + was : '') + (t.groups.length ? ', grouped by ' + esc(t.groups.join(', ')) : '') + '</figcaption>' + grid(t, look(t, old)) + '</figure>';
  }
  const look = (t, old) => (i, v) => ' class="' + (t.num[i] ? 'r' : '') + (old && !old.includes(t.cols[i]) ? ' made' : '') + (v === 'NA' ? ' na' : '') + '"';
  const grid = (t, cls) => '<div class="box"><table><tr>' + t.cols.map((c, i) => '<th' + cls(i) + '>' + esc(c) + '</th>').join('') + '</tr>' + t.rows.map(r => '<tr>' + r.map((v, i) => '<td' + cls(i, v) + '>' + esc(v) + '</td>').join('') + '</tr>').join('') + '</table></div>';
  const input = d => table(d, '<b>' + esc(d.name) + '</b> ');
  /** A small table to compare with the one beside it; columns that are not among the old ones are marked. The number of rows is left out when the table is narrower than it. */
  const small = (t, name, old) => '<figure><figcaption><b>' + esc(name) + '</b> <i>' + many(t.rows.length, 'row') + '</i></figcaption>' + grid(t, look(t, old)) + (t.groups.length ? '<span class="made">grouped by ' + esc(t.groups.join(', ')) + '</span>' : '') + '</figure>';
  /** Code as large as fits: the card's longest line fills the width, up to 18 px. A table becomes smaller only when it is too wide. */
  function fit() {
    const c = at.id && byId(at.id);
    if (c && app.querySelector('.code')) {
      const p = document.createElement('span'); p.className = 'probe'; p.textContent = '0'.repeat(50); app.append(p); const em = p.getBoundingClientRect().width / 500; p.remove(); // one character at 1 px, the phone's text size included
      const w = c.write, long = a => Math.max(...[].concat(...a).map(l => l.length)), size = (wide, chars) => Math.min(18, Math.floor(wide / chars / em * 10) / 10) + 'px';
      app.style.setProperty('--code', size(app.firstChild.clientWidth - 20, long(at.view === 'write' ? [].concat(...w.tries.map(t => L.written(w, t.built.concat(t.line), t.ok && !t.done))) : [c.code].concat(c.whatif.concat(c.wrong).map(x => x.code)))));
      const b = dock.querySelector('.line'); if (b) dock.style.setProperty('--line', size(b.clientWidth - 20, long(w.lines.map(l => l.code))));
    }
    // The tables beside each other are 15 px; larger when there is room for it on the screen and beside each other.
    const pair = app.querySelector('.pair'), rows = () => new Set([...pair.children].map(e => e.offsetTop)).size; let base = 17;
    if (pair) { pair.style.fontSize = ''; const n = rows(); for (base = 18; base > 15; base--) { pair.style.fontSize = base + 'px'; if (rows() === n && app.scrollHeight <= app.clientHeight) break; pair.style.fontSize = ''; } }
    app.querySelectorAll('table').forEach(t => { t.style.fontSize = ''; const k = t.parentNode.clientWidth / t.offsetWidth; if (k < 1) t.style.fontSize = Math.max(12, Math.floor(base * 10 * k) / 10) + 'px'; });
  }
  addEventListener('resize', fit);

  function home() {
    if (waiting) { const had = new Set(cards.map(c => c.id)); arrived += waiting.filter(c => !had.has(c.id)).length; cards = waiting; waiting = null; if (!whole()) set = null; }
    const q = L.queue(cards, progress, today()), what = [[q.due, ' to repeat'], [q.write, ' to write'], [q.fresh, ' new']].filter(x => x[0].length), nx = L.next(cards, progress), left = set ? set.ids.length - set.done : 0;
    const n = q.due.length + q.write.length + q.fresh.length;
    const known = cards.filter(c => (progress.cards[c.id] || {}).box >= 3).length;
    screen('<h1>Code Cards</h1>' + (broken ? '<div class="say wrong"><b class="top">Your progress file could not be read.</b>It was kept as progress-unreadable.json. You can restore a backup under More.</div>' : '') +
      (arrived ? '<div class="say right" id="new"><b>' + L.news(arrived) + '</b></div>' : '') +
      '<p>' + (n ? what.map(x => x[0].length + x[1]).join(', ') : 'Nothing to do now.' + (nx ? ' The next card comes back ' + L.when(nx, today()) + '.' : '')) + '</p>' +
      item('id="b-find"', 'Look up', many(cards.length, 'card') + ', ' + known + ' known well') + item('id="b-idea"', 'New idea', 'Ask for cards on what confuses you') + item('id="b-more"', 'More', 'New cards, backup, token'),
      left ? main('b-learn', 'Continue: ' + left + ' left') : n ? main('b-learn', 'Start: ' + many(Math.min(n, SIZE), 'card')) : '');
    on('b-learn', left ? next : start); on('b-find', () => { top = 0; go('find'); }); on('b-idea', () => go('idea')); on('b-more', () => go('more'));
  }
  /** Are all cards of the set still there? A card can be taken out of the feed. */
  const whole = () => !set || set.ids.every(byId);
  function start() { arrived = 0; set = { ids: L.nextSet(cards, progress, today(), SIZE), done: 0, missed: [] }; next(); }
  function next() { if (at.from) go('find'); else if (set.done === set.ids.length) go('end'); else { const id = set.ids[set.done]; if (L.writes(byId(id), progress.cards[id])) build(id); else go('question', { id }); } }

  function question() {
    const c = byId(at.id);
    screen(bar(at.from ? 'Card' : 'Home', at.from ? '' : (set.done + 1) + ' of ' + set.ids.length) + '<h2 class="ask">' + asked(c) + '</h2><div class="tabs">' + c.data.map(input).join('') + '</div>' + code(c.code), main('b-guess', 'I have a guess'));
    if (at.open) choices(c); else on('b-guess', () => { at.open = true; choices(c); keep(); });
  }
  /** The choices take the place of the button: beside each other when they fit, else below each other. */
  function choices(c) {
    const list = L.choices(c, (progress.cards[c.id] || {}).seen || 0), box = dock.firstChild;
    box.innerHTML = list.map((x, i) => '<button class="choice" data-i="' + i + '">' + esc(x.text) + '</button>').join('');
    box.style.gridTemplateColumns = 'repeat(' + list.length + ',minmax(0,1fr))';
    if ([...box.children].some(b => b.scrollWidth > b.clientWidth)) { box.style.gridTemplateColumns = ''; box.className = 'long'; }
    ready = performance.now() + DOUBLE;
    box.querySelectorAll('button').forEach(b => b.onclick = () => pick(c, list[+b.dataset.i]));
  }
  function pick(c, x) {
    const before = progress.cards[c.id] || null, right = !!x.right;
    // A card looked at before its day does not move its date when it is right; a mistake always counts.
    if (!(right && at.from && before && before.seen && before.due > today())) save(L.answer(progress, c.id, right, x.text, today()));
    if (!at.from) { set.done++; if (!right) set.missed.push(c.id); }
    go('answer', { id: c.id, from: at.from, pick: right ? -1 : x.wrong, before });
    el('live').textContent = (right ? 'Right. ' : 'Not this time. ') + 'The answer is ' + c.right;
  }
  function answer() {
    const c = byId(at.id);
    explain(c, at.pick < 0 ? null : c.wrong[at.pick], bar(at.from ? 'Look up' : 'Home', at.from ? '' : set.done + ' of ' + set.ids.length, '<button class="link" id="b-undo">Undo</button>'), main('b-next', then()));
    on('b-next', next);
    on('b-undo', () => { if (!undo(c.id)) return; if (!at.from) set.done--; go('question', { id: c.id, from: at.from, open: true }); });
  }
  /** As if the answer had not been given. */
  function undo(id) {
    const p = Object.assign({}, progress.cards); if (at.before) p[id] = at.before; else delete p[id];
    if (!save({ format: 1, cards: p })) return false;
    if (!at.from) set.missed = set.missed.filter(x => x !== id);
    return true;
  }

  /** Write it: from the table to the goal, line by line. R has run every line that can be tapped, so each tap is answered with what it gives.
   * at: built = the lines that were right, order = all of them as they are offered, out = those that were wrong at this place, miss = the wrong one
   * now shown, missed = a mistake was counted, first = it is the one now shown, over = the goal is reached. */
  const build = (id, from) => go('write', { id, from, built: [], out: [], order: L.offer(byId(id), (progress.cards[id] || {}).seen || 0), missed: !from && set.missed.includes(id) });
  function write() {
    const c = byId(at.id), w = c.write, k = at.built.length, miss = at.miss !== undefined, bad = miss && L.tap(w, at.built, at.miss), stands = miss || at.over;
    const start = c.data.find(d => d.name === w.first[0].replace(/\s*\|>\s*$/, '')), had = (start || w.result).cols, rest = c.data.filter(d => d !== start).map(d => small(d, d.name)).join('');
    const goal = small(w.result, 'goal', had), now = k ? small(L.tap(w, at.built.slice(0, -1), at.built[k - 1]), 'now', had) : start ? small(start, start.name) : '';
    const why = miss ? '<div class="say wrong" id="miss"><b>Not yet.</b> ' + say(w.lines[at.miss].why) + ' ' + say(L.differs(bad, w.result), bad.stop ? [] : w.result.cols.concat(bad.cols)) + '</div>' : at.over ? '<div class="say right" id="why"><b>✓</b> ' + say(w.why) + '</div>' : '';
    const lines = L.written(w, miss ? at.built.concat(at.miss) : at.built, !stands).map((part, i) => part.map(x => '<div' + (miss && i === k + 1 ? ' class="off"' : '') + '>' + paint(x) + '</div>').join(''));
    if (!stands) lines.splice(k + 1, 0, '<div class="on">' + esc(w.indent) + '<i>tap the next line</i></div>' + ('<div>' + esc(w.indent) + '…</div>').repeat(w.steps - k - 1));
    screen(bar(at.from ? at.over ? 'Look up' : 'Card' : 'Home', at.from ? '' : set.done + !at.over + ' of ' + set.ids.length, at.first ? '<button class="link" id="b-undo">Undo</button>' : '') + '<h2 class="ask">Write it: ' + esc(w.goal) + '</h2>' + why +
      '<div class="tabs pair">' + (at.over ? goal : miss ? (bad.stop ? now : small(bad, 'yours', had)) + goal + rest : now + rest + goal) + '</div><div class="code">' + lines.join('') + '</div>' + (stands ? doubt(c) : ''),
      miss ? main('b-again', 'Try another line') : at.over ? main('b-next', then()) : at.order.filter(i => !at.built.includes(i) && !at.out.includes(i)).map(i => '<button class="line" data-l="' + i + '">' + w.lines[i].code.map(paint).join('\n') + '</button>').join(''));
    if (!stands) app.querySelector('.on').scrollIntoView({ block: 'nearest' }); // on a small phone the place of the next line matters more than the bar at the top
    dock.querySelectorAll('[data-l]').forEach(b => b.onclick = () => put(c, +b.dataset.l)); on('b-next', next);
    on('b-again', () => { at.out.push(at.miss); delete at.miss; at.first = false; draw(); });
    on('b-undo', () => { if (!undo(c.id)) return; delete at.miss; at.first = at.missed = false; draw(); });
    doubts(c, () => { if (!at.from && !at.over) set.done++; next(); });
  }
  /** A line was tapped. The first wrong one counts as a mistake; without one the card was right. */
  function put(c, i) {
    const w = c.write, p = progress.cards[c.id] || null, t = L.tap(w, at.built, i);
    if (t.ok) { at.built.push(i); at.out = []; at.over = t.done; } else { at.miss = i; at.first = !at.missed; }
    if (at.first) { at.missed = true; at.before = p; save(L.answer(progress, c.id, false, w.lines[i].code.map(x => x.trim()).join(' '), today(), true)); if (!at.from) set.missed.push(c.id); }
    if (at.over) { if (!at.from) set.done++; if (!at.missed && !(at.from && p && p.seen && p.due > today() && !L.waits(c, p))) save(L.answer(progress, c.id, true, '', today(), true)); }
    draw(); el('live').textContent = t.ok ? at.over ? 'Right. ' + w.why : 'Right. Now the next line.' : app.querySelector('#miss').textContent;
  }
  /** The main button after a card. */
  const then = () => at.from ? 'Back to the list' : set.done < set.ids.length ? 'Next card' : 'Finish';
  function read() {
    const c = byId(at.id); explain(c, null, bar('Look up'), '<button id="b-ask">Ask me this card</button>' + (c.write ? '<button id="b-write">Write it</button>' : '')); if (c.write) dock.firstChild.className = 'two';
    on('b-ask', () => go('question', { id: at.id, from: 'find' })); on('b-write', () => build(at.id, 'find'));
  }
  /** What the answer is and why, then the code to explore: its lines, and what other code would give. `w` is the wrong choice that was picked. */
  function explain(c, w, head, foot) {
    const same = (a, b) => a.code.join('\n') === b.code.join('\n');
    const more = c.whatif.filter(x => !w || !same(x, w)).map(x => [x.label.replace(/\??$/, '?'), x, x.say]).concat(c.wrong.filter(x => x !== w && !c.whatif.some(y => same(x, y))).map(x => ['When is it ' + x.text + '?', x, x.why]));
    if (w) more.unshift(['Your ' + w.text, w, (c.whatif.find(x => same(x, w)) || {}).say]);
    screen(head + '<h2>' + esc(c.title) + '</h2><p>' + asked(c) + '</p>' + (w ? '<div class="say wrong" id="miss"><b>✗ ' + esc(w.text) + '</b> ' + say(w.why) + '</div>' : '') +
      '<div class="say right" id="why"><b>✓ ' + esc(c.right) + '</b> ' + say(c.why) + '</div><div class="chips">' + [['The code']].concat(more).map((x, i) => '<button data-t="' + i + '">' + esc(x[0]) + '</button>').join('') + '</div><div id="ex"></div>' + doubt(c), foot);
    const tab = i => {
      at.tab = i; app.querySelectorAll('[data-t]').forEach((b, j) => b.setAttribute('aria-pressed', i === j));
      if (!i) steps(c, at.step === undefined ? c.steps.length - 1 : at.step);
      else { const [, x, text] = more[i - 1]; el('ex').innerHTML = code(x.code, c.code) + (text ? '<p>' + say(text) + '</p>' : '') + (x.cols ? beside(table(x, '', c.steps[0].cols)) : ''); fit(); }
    };
    app.querySelectorAll('[data-t]').forEach((b, i) => b.onclick = () => { tab(i); b.scrollIntoView({ block: 'nearest', inline: 'nearest' }); keep(); });
    tab(at.tab || 0); doubts(c, () => at.view === 'read' ? go('find') : next());
  }
  /** A card that is wrong or unclear can be hidden, and brought back. */
  const gone = c => !!(progress.cards[c.id] || {}).hidden, doubt = c => '<button class="link" id="b-wrong">' + (gone(c) ? 'Bring this card back' : 'This card is wrong or unclear') + '</button>';
  const doubts = (c, after) => on('b-wrong', () => {
    const hidden = gone(c), done = () => { if (save(L.hide(progress, c.id, !hidden))) after(); };
    if (hidden) done(); else message('Hide this card?', 'It will not come back. It is named in “Share what I got wrong”, so it can be fixed.', 'Hide it', done);
  });
  /** A result, and beside it the tables that the code only joins; the first table is the one after the first line. */
  const beside = result => { const c = byId(at.id), first = c.code[0].replace(/\s*\|>\s*$/, '').trim(); return '<div class="tabs">' + result + c.data.filter(d => d.name !== first).map(input).join('') + '</div>'; };
  /** The card's code in steps to tap, and the table after the marked one. */
  function steps(c, k) {
    const s = c.steps[k], was = c.steps[k - 1]; let from = 0;
    el('ex').innerHTML = '<div class="code">' + c.steps.map((x, j) => { const part = c.code.slice(from, x.line); from = x.line; return '<button data-s="' + j + '" aria-pressed="' + (j === k) + '"' + (j === k ? ' class="on"' : '') + '>' + part.map(paint).join('\n') + '</button>'; }).join('') + '</div>' +
      (s.note ? '<p>' + say(s.note) + '</p>' : '') + beside(table(s, '', was && was.cols, was && was.rows.length)) + (tapped ? '' : '<p class="dim">Tap another line to see the table after it.</p>');
    app.querySelectorAll('[data-s]').forEach(b => b.onclick = () => { tapped = true; at.step = +b.dataset.s; steps(c, at.step); keep(); }); fit();
  }
  function end() {
    const n = L.nextSet(cards, progress, today(), SIZE).length, again = set.missed.map(byId).filter(c => !gone(c));
    screen(bar('Home') + '<h1 id="done">' + (set.ids.length - set.missed.length) + ' of ' + set.ids.length + ' right</h1>' + (again.length ? '<p>You will see ' + (again.length === 1 ? 'this one' : 'these') + ' again tomorrow:</p>' + again.map(c => item('data-id="' + c.id + '"', c.title, progress.cards[c.id].turn === 'write' ? 'Write it: ' + c.write.goal : c.ask)).join('') : ''),
      n ? main('b-learn', many(n, 'more card')) : main('b-learn', 'Done'));
    on('b-learn', n ? start : () => go('home')); app.querySelectorAll('[data-id]').forEach(b => b.onclick = () => go('read', { id: b.dataset.id, from: 'end' }));
  }

  function find() {
    screen(bar('Home') + '<input id="q" type="search" enterkeyhint="search" autocomplete="off" autocapitalize="off" aria-label="Look up a card" placeholder="join, NA, running total…"><div id="list"></div>');
    const q = el('q'), list = () => {
      el('list').innerHTML = L.find(cards, words).map(c => {
        const p = progress.cards[c.id] || {}, s = p.hidden ? 'hidden as wrong or unclear' : !p.seen ? 'new' : p.due <= today() ? 'to repeat' : L.waits(c, p) ? 'to write' : 'back ' + L.when(p.due, today());
        return item('data-id="' + c.id + '"', c.title, c.topic + ' · ' + s);
      }).join('') || '<p>No card has these words yet.</p>' + item('id="b-new"', 'New idea', 'Ask for cards on this');
      app.querySelectorAll('[data-id]').forEach(b => b.onclick = () => { top = app.scrollTop; go('read', { id: b.dataset.id }); });
      on('b-new', () => { draft = [words.trim(), draft[1]]; go('idea'); });
    };
    q.value = words; q.oninput = () => { words = q.value; list(); keep(); }; q.onkeydown = e => { if (e.key === 'Enter') q.blur(); };
    list(); app.scrollTop = top;
  }
  function idea() {
    screen(bar('Home') + '<h1>New idea</h1><p>Copilot writes five cards about it and R runs them. For now: dplyr, tidyr, stringr and base R.</p>' +
      '<label for="topic">What should the cards be about?</label><input id="topic" maxlength="120" placeholder="joins that repeat rows"><label for="more">What confuses you? (optional)</label><textarea id="more" maxlength="1500"></textarea><h3>What happens next</h3>' +
      '<p>1. On GitHub, submit the request. It is already filled in, and everyone can read it, so write nothing private.</p><p>2. After some minutes, tell Claude: “check the new cards”. Claude reads and corrects them.</p><p>3. The app downloads them the next time you open it.</p>', main('b-send', 'Open GitHub to send it'));
    [el('topic'), el('more')].forEach((x, i) => { x.value = draft[i]; x.oninput = () => { draft[i] = x.value; keep(); }; });
    on('b-send', () => {
      const r = L.idea(draft[0], draft[1]); if (r.error) return message('Not yet', r.error);
      if (!A) return message('Only in the app', 'Ideas are sent from the installed app.');
      if (!A.openIdea(r.title, r.body)) message('Not opened', 'This phone has no browser.');
    });
  }
  function more() {
    const end = A ? A.tokenEnd() : '', inApp = f => () => A ? f() : message('Only in the app', 'This works in the installed app.');
    screen(bar('Home') + '<h1>More</h1>' + item('id="b-check"', 'Check for new cards', 'The app also looks each time it opens') + item('id="b-share"', 'Share what I got wrong', 'To ask for cards on it') + item('id="b-backup"', 'Save a backup') + item('id="b-restore"', 'Restore a backup') + item('id="b-token"', 'Copilot token', end ? 'Saved, ends in ' + end : 'Not on this phone'));
    on('b-check', inApp(() => check(true))); on('b-token', () => go('token')); on('b-restore', inApp(() => A.openFile()));
    on('b-backup', inApp(() => A.saveFile('code-cards-' + today() + '.json', L.writeBackup(progress, today()))));
    on('b-share', () => A ? A.share(L.summary(cards, progress)) : message('What you got wrong', L.summary(cards, progress)));
  }
  function token() {
    const end = A ? A.tokenEnd() : '';
    screen(bar('More') + '<h1>Copilot token</h1><p>GitHub Copilot needs it to write new cards. It stays on this phone and is not in your backups. Copilot runs on GitHub, so the token must be added there once too.</p>' +
      (end ? '<div class="say right" id="has"><b class="top">Token saved</b>It ends in ' + esc(end) + '</div><p>On GitHub’s page, Name is COPILOT_TOKEN and Secret is what was copied.</p>' + item('id="b-copy"', 'Copy token') + item('id="b-remove"', 'Remove token') + '<h3>Replace it</h3>' : '') +
      '<input id="token" type="password" autocomplete="off" autocapitalize="off" spellcheck="false" placeholder="github_pat_…" aria-label="Copilot token">' + (end ? item('id="b-save"', 'Save token') : ''), end ? main('b-github', 'Copy and open GitHub') : main('b-save', 'Save token'));
    on('b-save', () => {
      if (!A) return message('Only in the app', 'The token is kept by the installed app.');
      if (A.saveToken(el('token').value)) draw(); else message('Not saved', 'A Copilot token starts with github_pat_ and has only letters, digits and _ after it.');
    });
    el('token').onkeydown = e => { if (e.key === 'Enter') { e.preventDefault(); e.target.blur(); el('b-save').click(); } };
    on('b-copy', () => A.copyToken(false) ? message('Copied', 'Paste it where you need it.') : message('Not copied', 'The token could not be read.'));
    on('b-github', () => { if (!A.copyToken(true)) message('Not copied', 'The token could not be read.'); });
    on('b-remove', () => message('Remove the token?', 'Only from this phone. On GitHub it keeps working until you delete it there.', 'Remove', () => { if (A.removeToken()) draw(); }));
  }
  const views = { home, question, answer, write, read, end, find, idea, more, token };
  /** One step up, the same for ‹ and for the phone's own back. False on home: the app closes. */
  function back() {
    if (at.view === 'home') return false;
    if ((at.view === 'question' || at.view === 'write' && !at.over) && at.from) go('read', { id: at.id }); else if (at.view === 'read' || at.from) go(at.from === 'end' ? 'end' : 'find'); else go(at.view === 'token' ? 'more' : 'home');
    return true;
  }

  // New cards: the list first, then each pack one by one; the list is kept only when every pack is here.
  const answers = {};
  const call = (event, f) => new Promise((yes, no) => { answers[event] = (ok, text) => ok ? yes(text) : no(new Error(text)); f(); });
  window.onFeed = (ok, text) => answers.onFeed && answers.onFeed(ok, text);
  window.onPack = (ok, text) => answers.onPack && answers.onPack(ok, text);
  async function check(asked) {
    if (checking) { if (asked) message('Checking', 'The app is looking for new cards now.'); return; }
    checking = true;
    try {
      const text = await call('onFeed', () => A.feedIndex()), r = L.readFeed(text);
      if (r.error) throw new Error(r.error);
      for (const p of r.packs) await call('onPack', () => A.feedPack(p.file, p.sha256));
      if (!A.feedKeep(text)) throw new Error('The phone could not save them. Is its storage full?');
      const had = new Set(cards.map(c => c.id)); waiting = await packs();
      const n = waiting.filter(c => !had.has(c.id)).length;
      if (at.view === 'home' && !dlg.open) draw();
      if (asked) message(n ? L.news(n) : 'No new cards yet', n ? 'They wait on the first screen.' : 'You have all the cards that were checked so far.');
    } catch (e) { if (asked) message('No new cards now', e.message); }
    checking = false;
  }
  /** Every pack: those in the app, then the downloaded ones. A downloaded copy of the same pack is the newer one. */
  async function packs() {
    const files = (await (await fetch('packs/index.json')).json()).packs, inApp = new Set(files), more = A && A.feedRead('index.json');
    if (more) for (const p of L.readFeed(more).packs || []) if (!files.includes(p.file)) files.push(p.file);
    const all = [];
    for (const f of files) {
      const got = A ? L.readPack(A.feedRead(f)) : [];
      all.push(got.length ? got : inApp.has(f) ? L.readPack(await (await fetch('packs/' + f)).text()) : []);
    }
    return L.merge(all);
  }

  // Called by Java.
  window.onBack = () => { if (dlg.open) { dlg.close(); return true; } return back(); };
  window.onFile = (ok, text) => {
    if (!ok) return message('That did not work', text);
    const r = L.readBackup(text); if (r.error) return message('Not restored', r.error);
    message('Replace your progress?', 'The backup from ' + (r.saved || 'an unknown day') + ' has ' + many(Object.keys(r.progress.cards).length, 'card') + '. What you have now is replaced.', 'Replace', () => { if (save(r.progress)) { broken = false; set = null; go('home'); } });
  };
  window.onSaved = (ok, text) => message(ok ? 'Backup saved' : 'Not saved', text);

  (async function () {
    try {
      cards = await packs();
      const text = load();
      if (text) { const r = L.readBackup('{"app":"code-cards","progress":' + text + '}'); if (r.error) { broken = true; if (A) A.keepUnreadable(); } else progress = r.progress; }
      try { const s = JSON.parse(A ? A.place() : ''); ({ at, set, draft, words, top } = s); if (!whole()) throw 0; draw(); } // where the user was before the page was closed by the phone
      catch (e) { at = { view: 'home' }; set = null; draft = ['', '']; words = ''; top = 0; draw(); }
      if (A) check(false);
    } catch (e) { app.innerHTML = '<div><h1>Code Cards</h1><p>The cards could not be opened.</p><p>' + esc(e) + '</p></div>'; }
  })();
})();
