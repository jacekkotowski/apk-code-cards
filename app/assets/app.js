// The three screens: home, one card, all cards. Everything shown comes from the packs, whose tables were made by running the code.
(function () {
  const A = window.Android, L = window.Logic, app = document.getElementById('app'), dlg = document.getElementById('dlg');
  let cards = [], progress = L.empty(), view = 'home', session = null, broken = false, waiting = null, arrived = 0, checking = false, draft = ['', ''];
  const today = () => L.day(new Date());
  const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  const byId = id => cards.find(c => c.id === id);
  const $ = s => app.querySelector(s);
  const load = () => A ? A.loadProgress() : (localStorage.getItem('progress') || '');
  function save(p) {
    const ok = A ? A.saveProgress(JSON.stringify(p)) : (localStorage.setItem('progress', JSON.stringify(p)), true);
    if (ok) progress = p; else message('Not saved', 'The phone could not save your progress. Is its storage full?');
    return ok;
  }
  function message(title, text, yes, onYes) {
    dlg.innerHTML = '<h2>' + esc(title) + '</h2><p>' + esc(text) + '</p>' + (yes ? '<button class="main" id="d-yes">' + esc(yes) + '</button>' : '') + '<button id="d-no">' + (yes ? 'Cancel' : 'OK') + '</button>';
    if (yes) dlg.querySelector('#d-yes').onclick = () => { dlg.close(); onYes(); };
    dlg.querySelector('#d-no').onclick = () => dlg.close();
    if (!dlg.open) dlg.showModal();
  }
  const line = l => L.tokens(l).map(k => k.t ? '<span class="' + k.t + '">' + esc(k.s) + '</span>' : esc(k.s)).join('') || ' ';
  const code = (lines, base) => '<div class="box code">' + lines.map(l => '<div' + (base && !base.includes(l) ? ' class="new"' : '') + '>' + line(l) + '</div>').join('') + '</div>';
  function table(t) {
    const cls = (v, i) => (t.num[i] ? 'r' : '') + (v === 'NA' ? ' na' : '');
    return (t.groups.length ? '<p class="dim">Grouped by ' + esc(t.groups.join(', ')) + '</p>' : '') + '<div class="box scroll"><table><tr>' + t.cols.map((c, i) => '<th class="' + (t.num[i] ? 'r' : '') + '">' + esc(c) + '</th>').join('') + '</tr>' +
      t.rows.map(r => '<tr>' + r.map((v, i) => '<td class="' + cls(v, i) + '">' + esc(v) + '</td>').join('') + '</tr>').join('') + '</table></div><p class="dim">' + t.rows.length + (t.rows.length === 1 ? ' row' : ' rows') + '</p>';
  }

  function home() {
    view = 'home'; session = null;
    if (waiting) { const had = new Set(cards.map(c => c.id)); arrived += waiting.filter(c => !had.has(c.id)).length; cards = waiting; waiting = null; }
    const q = L.queue(cards, progress, today()), n = q.due.length + q.fresh.length, nx = L.next(cards, progress);
    const known = cards.filter(c => (progress.cards[c.id] || {}).box >= 3).length;
    app.innerHTML = '<h1>Code Cards</h1><p class="dim">Read the code, guess, then see what it really does.</p>' +
      (broken ? '<div class="say wrong"><b>Your progress file could not be read.</b>It was kept as progress-unreadable.json. You can restore a backup below.</div>' : '') +
      (arrived ? '<div class="say right" id="new"><b>' + L.news(arrived) + '</b>Waiting under Start learning.</div>' : '') +
      (n ? '<p>' + q.due.length + ' to repeat, ' + q.fresh.length + ' new</p><button class="main" id="b-learn">Start learning</button>'
         : '<div class="say right"><b>Nothing to do now.</b>' + (nx ? 'The next card comes back on ' + nx + '. ' : '') + 'You can explore any card below.</div>') +
      '<h3>Your cards</h3><button class="item" id="b-all"><span>All cards</span><span class="dim">' + cards.length + ' cards, ' + known + ' known well</span></button>' +
      '<h3>New cards</h3><button class="item" id="b-idea">New idea</button><button class="item" id="b-check">Check for new cards</button>' +
      '<h3>Your progress</h3><button class="item" id="b-backup">Save a backup</button><button class="item" id="b-restore">Restore a backup</button><button class="item" id="b-share">Share what I got wrong</button><button class="item" id="b-settings">Settings</button>';
    $('#b-settings').onclick = settings;
    $('#b-idea').onclick = idea;
    $('#b-check').onclick = () => A ? check(true) : message('Only in the app', 'New cards are downloaded by the installed app.');
    if (n) $('#b-learn').onclick = () => { arrived = 0; session = { ids: q.due.concat(q.fresh), at: 0, right: 0 }; ask(byId(session.ids[0])); };
    $('#b-all').onclick = all;
    $('#b-backup').onclick = () => A ? A.saveFile('code-cards-' + today() + '.json', L.writeBackup(progress, today())) : message('Only in the app', 'Backups work in the installed app.');
    $('#b-restore').onclick = () => A ? A.openFile() : message('Only in the app', 'Backups work in the installed app.');
    $('#b-share').onclick = () => A ? A.share(L.summary(cards, progress)) : message('What you got wrong', L.summary(cards, progress));
    scrollTo(0, 0);
  }
  function idea() {
    view = 'idea'; session = null;
    app.innerHTML = '<button class="link" id="b-home">‹ Home</button><h1>New idea</h1><p class="dim">Copilot writes five cards about it and R runs them. For now: dplyr, tidyr, stringr and base R.</p>' +
      '<label for="topic">What should the cards be about?</label><input class="words" id="topic" maxlength="120" placeholder="joins that repeat rows">' +
      '<label for="more">What confuses you? (optional)</label><textarea id="more" maxlength="1500"></textarea>' +
      '<button class="main" id="b-send">Open GitHub to send it</button><h3>What happens next</h3>' +
      '<p>1. On GitHub, submit the request. It is already filled in, and everyone can read it, so write nothing private.</p><p>2. After some minutes, tell Claude: “check the new cards”. Claude reads and corrects them.</p><p>3. The app downloads them the next time you open it.</p>';
    $('#topic').value = draft[0]; $('#more').value = draft[1];
    const keep = () => { draft = [$('#topic').value, $('#more').value]; };
    $('#topic').oninput = keep; $('#more').oninput = keep;
    $('#b-home').onclick = home;
    $('#b-send').onclick = () => {
      const r = L.idea(draft[0], draft[1]); if (r.error) return message('Not yet', r.error);
      if (!A) return message('Only in the app', 'Ideas are sent from the installed app.');
      if (!A.openIdea(r.title, r.body)) message('Not opened', 'This phone has no browser.');
    };
    scrollTo(0, 0);
  }
  // New cards: the list first, then each pack one by one; the list is kept only when every pack is here.
  const answers = {};
  const call = (event, go) => new Promise((yes, no) => { answers[event] = (ok, text) => ok ? yes(text) : no(new Error(text)); go(); });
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
      if (view === 'home' && !dlg.open) home();
      if (asked) message(n ? L.news(n) : 'No new cards yet', n ? 'Waiting under Start learning.' : 'You have all the cards that were checked so far.');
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
  function settings() {
    view = 'settings'; session = null;
    const end = A ? A.tokenEnd() : '';
    app.innerHTML = '<button class="link" id="b-home">‹ Home</button><h1>Settings</h1><h3>Copilot token</h3>' +
      '<p class="dim">GitHub Copilot needs it to write new cards. It stays on this phone and is not in your backups. Copilot runs on GitHub, so the token must be added there once too.</p>' +
      (end ? '<div class="say right" id="has"><b>Token saved</b>It ends in ' + esc(end) + '</div><button class="main" id="b-github">Copy and open GitHub</button>' +
        '<p class="dim">On that page: Name is COPILOT_TOKEN, Secret is what was copied.</p><button class="item" id="b-copy">Copy token</button><button class="item" id="b-remove">Remove token</button><h3>Replace it</h3>' : '') +
      '<input id="token" type="password" autocomplete="off" autocapitalize="off" spellcheck="false" placeholder="github_pat_…" aria-label="Copilot token"><button class="' + (end ? 'item' : 'main') + '" id="b-save">Save token</button>';
    $('#b-home').onclick = home;
    $('#b-save').onclick = () => {
      if (!A) return message('Only in the app', 'The token is kept by the installed app.');
      if (A.saveToken($('#token').value)) settings(); else message('Not saved', 'A Copilot token starts with github_pat_ and has only letters, digits and _ after it.');
    };
    $('#token').onkeydown = e => { if (e.key === 'Enter') { e.preventDefault(); e.target.blur(); $('#b-save').click(); } };
    if (end) {
      $('#b-copy').onclick = () => A.copyToken(false) ? message('Copied', 'Paste it where you need it.') : message('Not copied', 'The token could not be read.');
      $('#b-github').onclick = () => { if (!A.copyToken(true)) message('Not copied', 'The token could not be read.'); };
      $('#b-remove').onclick = () => message('Remove the token?', 'Only from this phone. On GitHub it keeps working until you delete it there.', 'Remove', () => { if (A.removeToken()) settings(); });
    }
    scrollTo(0, 0);
  }
  function all() {
    view = 'all'; session = null;
    app.innerHTML = '<button class="link" id="b-home">‹ Home</button><h1>All cards</h1>' + cards.map(c => {
      const p = progress.cards[c.id] || {};
      const s = p.hidden ? 'marked as wrong, hidden' : !p.seen ? 'new' : 'right ' + p.right + ' of ' + p.seen + ', back on ' + p.due;
      return '<button class="item" data-id="' + c.id + '"><span>' + esc(c.title) + '</span><span class="dim">' + esc(c.topic) + ' · ' + s + '</span></button>';
    }).join('');
    $('#b-home').onclick = home;
    app.querySelectorAll('[data-id]').forEach(b => b.onclick = () => ask(byId(b.dataset.id)));
    scrollTo(0, 0);
  }
  function ask(c) {
    view = 'card';
    const p = progress.cards[c.id] || {}, list = L.choices(c, p.seen || 0);
    app.innerHTML = '<div class="row"><button class="link" id="b-back">‹ ' + (session ? 'Home' : 'All cards') + '</button><span class="dim">' + (session ? (session.at + 1) + ' of ' + session.ids.length : '') + '</span></div>' +
      '<p class="dim">' + esc(c.topic) + '</p><h2>' + esc(c.title) + '</h2>' + c.data.map(d => '<h3>' + esc(d.name) + '</h3>' + table(d)).join('') +
      '<h3>Code</h3>' + code(c.code) + '<p class="ask">' + esc(c.ask) + '</p><div id="answer"><p class="dim">Think first. Say your answer in your head.</p></div><div id="dock" class="dock"><button class="main" id="b-guess">I have a guess</button></div>';
    $('#b-back').onclick = () => session ? home() : all();
    $('#b-guess').onclick = () => {
      $('#dock').remove();
      $('#answer').innerHTML = list.map((x, i) => '<button class="choice" data-i="' + i + '">' + esc(x.text) + '</button>').join('');
      $('#answer').querySelectorAll('button').forEach(b => b.onclick = () => reveal(c, list, +b.dataset.i));
      $('#answer').lastElementChild.scrollIntoView({ block: 'nearest' });
    };
    scrollTo(0, 0);
  }
  function reveal(c, list, i) {
    if (view !== 'card') return;
    view = 'done';
    const pick = list[i], right = !!pick.right, w = right ? null : c.wrong[pick.wrong], before = progress.cards[c.id] || {};
    // A card opened from the list for a look before its day does not move its date when it is right; a mistake always counts.
    if (!(right && !session && before.seen && before.due > today())) save(L.answer(progress, c.id, right, pick.text, today()));
    if (session && right) session.right++;
    const last = !session || session.at + 1 >= session.ids.length;
    $('#answer').innerHTML = list.map((x, j) => '<div class="choice box ' + (x.right ? 'right' : j === i ? 'wrong' : '') + '" style="padding:10px 14px">' + (x.right ? '✓ ' : j === i ? '✗ ' : '') + esc(x.text) + '</div>').join('') +
      (w ? '<div class="say wrong" id="miss"><b>You picked ' + esc(pick.text) + '</b>' + esc(w.why) + '</div><h3>This code gives ' + esc(pick.text) + '</h3>' + code(w.code, c.code) : '') +
      '<div class="say right" id="why"><b>' + (right ? 'Right: ' : 'The answer is ') + esc(c.right) + '</b>' + esc(c.why) + '</div>' +
      '<h3>Explore: tap a line to see the table after it</h3><div id="ex"></div><h3>What if…</h3><div class="chips">' +
      c.whatif.map((x, j) => '<button data-w="' + j + '" aria-pressed="false">' + esc(x.label) + '</button>').join('') + '</div><button class="link" id="b-wrong">This card is wrong or unclear</button>' +
      '<div class="dock"><button class="main" id="b-next">' + (last ? 'Done' : 'Next card') + '</button></div>';
    document.getElementById('live').textContent = (right ? 'Right. ' : 'Not this time. ') + 'The answer is ' + c.right;
    steps(c, c.steps.length - 1);
    app.querySelectorAll('[data-w]').forEach(b => b.onclick = () => {
      const on = b.getAttribute('aria-pressed') === 'true';
      app.querySelectorAll('[data-w]').forEach(x => x.setAttribute('aria-pressed', 'false'));
      if (on) return steps(c, c.steps.length - 1);
      b.setAttribute('aria-pressed', 'true');
      const x = c.whatif[+b.dataset.w];
      $('#ex').innerHTML = code(x.code, c.code) + '<p>' + esc(x.say) + '</p>' + table(x);
      $('#ex').scrollIntoView({ block: 'nearest' });
    });
    $('#b-wrong').onclick = () => message('Hide this card?', 'It will not come back. It is named in "Share what I got wrong", so it can be fixed.', 'Hide it', () => { if (save(L.hide(progress, c.id, true))) go(); });
    $('#b-next').onclick = go;
    (w ? $('#miss') : $('#why')).scrollIntoView({ block: 'center' });
  }
  function steps(c, k) {
    const s = c.steps[k], from = k ? c.steps[k - 1].line : 0; let h = '<div class="box code pick">', at = 0;
    c.steps.forEach((x, j) => {
      const part = c.code.slice(at, x.line); at = x.line;
      h += '<button class="stop' + (j === k ? ' on' : '') + '" aria-pressed="' + (j === k) + '" data-s="' + j + '">' + part.map(line).join('\n') + '</button>';
    });
    $('#ex').innerHTML = h + '</div>' + (s.note ? '<p>' + esc(s.note) + '</p>' : '') + table(s);
    $('#ex').querySelectorAll('[data-s]').forEach(b => b.onclick = () => { app.querySelectorAll('[data-w]').forEach(x => x.setAttribute('aria-pressed', 'false')); steps(c, +b.dataset.s); });
  }
  function go() {
    if (!session) return all();
    if (++session.at < session.ids.length) return ask(byId(session.ids[session.at]));
    const r = session.right, n = session.ids.length; home();
    app.insertAdjacentHTML('afterbegin', '<div class="say right" id="done"><b>Finished: ' + r + ' of ' + n + ' right</b>The ones you missed come back tomorrow.</div>');
  }

  // Called by Java.
  window.onBack = () => { if (dlg.open) { dlg.close(); return true; } if (view === 'home') return false; if (view === 'all' || view === 'settings' || view === 'idea' || session) home(); else all(); return true; };
  window.onFile = (ok, text) => {
    if (!ok) return message('That did not work', text);
    const r = L.readBackup(text); if (r.error) return message('Not restored', r.error);
    const n = Object.keys(r.progress.cards).length;
    message('Replace your progress?', 'The backup from ' + (r.saved || 'an unknown day') + ' has ' + n + ' cards. What you have now is replaced.', 'Replace', () => { if (save(r.progress)) { broken = false; home(); } });
  };
  window.onSaved = (ok, text) => message(ok ? 'Backup saved' : 'Not saved', text);

  (async function start() {
    try {
      cards = await packs();
      const text = load();
      if (text) { const r = L.readBackup('{"app":"code-cards","progress":' + text + '}'); if (r.error) { broken = true; if (A) A.keepUnreadable(); } else progress = r.progress; }
      home();
      if (A) check(false);
    } catch (e) { app.innerHTML = '<h1>Code Cards</h1><p>The cards could not be opened.</p><p class="dim">' + esc(e) + '</p>'; }
  })();
})();
