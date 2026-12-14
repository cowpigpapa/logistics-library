// 관리자 웹 수정. 관리자 키가 저장된 브라우저에서만 site-shell.js가 불러온다.
// 문서 화면 오른쪽 아래 "수정" 버튼 → 고칠 칸을 눌러 글자를 고치고 저장 → api/doc-edit.js가 GitHub에 커밋 → 자동 배포.
(() => {
  if (window.__docEditor) return;
  window.__docEditor = true;

  const DIRS = {
    'accident-cases': 'ac-docs', 'eu-lithium-battery': 'battery-docs', 'bl-awb': 'bl-docs', charges: 'ch-docs',
    container: 'cn-docs', customs: 'cu-docs', 'dangerous-goods': 'dg-docs', 'export-control': 'ec-docs', guide: 'gd-docs',
    'incoterms-2020': 'incoterms-docs', 'cargo-insurance': 'insurance-docs', 'regulated-goods': 'rg-docs',
    'cargo-risk': 'rk-docs', 'temperature-cargo': 'tc-docs', 'air-uld': 'uld-docs',
  };
  const API = '/api/doc-edit';
  const ACTIONS = 'https://github.com/cowpigpapa/logistics-library/actions';
  const TAGS = 'p,li,td,th,h1,h2,h3,h4,h5,h6,figcaption,dt,dd,summary,caption,blockquote';
  const key = () => { try { return localStorage.getItem('ll-admin-key'); } catch (_) { return null; } };

  let core = null, on = false, state = null, editing = null, saved = 0, keyChecked = false;

  // ------------------------------------------------------------ 화면 요소
  const css = document.createElement('style');
  css.textContent = `
    .de-fab{position:fixed;right:16px;bottom:16px;z-index:60;padding:10px 16px;border-radius:999px;border:0;
      background:#1f2937;color:#fff;font:600 14px/1.2 system-ui,sans-serif;box-shadow:0 4px 14px rgba(0,0,0,.25);cursor:pointer}
    .de-fab.is-on{background:#b45309}
    @media (min-width:901px){.de-fab{bottom:80px}}
    .de-on .bat-commentary .de-ok{cursor:text;border-radius:3px;transition:outline-color .1s}
    .de-on .bat-commentary .de-ok:hover{outline:2px dashed #d97706;outline-offset:2px}
    .de-on .bat-commentary .de-editing{outline:2px solid #b45309 !important;outline-offset:2px;background:rgba(251,191,36,.12)}
    .de-bar{position:fixed;left:50%;transform:translateX(-50%);bottom:16px;z-index:61;display:flex;gap:8px;align-items:center;
      max-width:calc(100vw - 32px);padding:10px 12px;border-radius:12px;background:#111827;color:#f9fafb;
      font:14px/1.4 system-ui,sans-serif;box-shadow:0 6px 20px rgba(0,0,0,.3)}
    .de-bar[hidden]{display:none}
    .de-bar span{opacity:.85}
    .de-bar a{color:#fcd34d}
    .de-bar button{padding:6px 12px;border-radius:8px;border:0;font:600 14px system-ui,sans-serif;cursor:pointer}
    .de-bar .de-save{background:#f59e0b;color:#111827}
    .de-bar .de-cancel{background:#374151;color:#f9fafb}
    .de-bar button:disabled{opacity:.5;cursor:default}
    @media (min-width:901px){.de-bar{bottom:80px}}`;
  document.head.append(css);

  const fab = document.createElement('button');
  fab.type = 'button';
  fab.className = 'de-fab';
  fab.hidden = true;
  const bar = document.createElement('div');
  bar.className = 'de-bar';
  bar.hidden = true;
  document.body.append(fab, bar);

  const say = (html, buttons = '') => { bar.innerHTML = `<span>${html}</span>${buttons}`; bar.hidden = false; };
  const idle = () => {
    if (!on) { bar.hidden = true; return; }
    say(saved
      ? `저장 ${saved}건. 사이트에는 몇 분 뒤 반영됩니다. <a href="${ACTIONS}" target="_blank" rel="noopener">반영 진행 보기</a>`
      : '고칠 칸을 누르세요. 글자만 고칠 수 있고 링크·굵은 글씨는 그대로 둡니다.');
  };

  // ------------------------------------------------------------ 지금 화면의 문서
  function current() {
    const m = location.pathname.match(/^\/library\/([a-z0-9-]+)\/([a-z0-9-]+)(?:\.html)?\/?$/);
    if (!m || !DIRS[m[1]] || m[2].startsWith('fw-')) return null;
    const wrap = document.querySelector('#liView .lib-article .bat-commentary') || document.querySelector('.lib-article .bat-commentary');
    return wrap ? { slug: m[1], file: `${DIRS[m[1]]}/${m[2]}.html`, wrap } : null;
  }

  const norm = (text, tag) => {
    let t = text.replace(/\s+/g, ' ').trim();
    if (tag === 'h3') t = t.replace(/^\d{1,2}[.)]\s+/, '');    // site-shell.js가 "1. "을 번호 배지로 바꾼다
    return t;
  };
  const srcText = (inner, tag) => {
    const t = document.createElement('template');
    t.innerHTML = inner;
    return norm(t.content.textContent, tag);
  };
  const domText = el => {
    const c = el.cloneNode(true);
    c.querySelectorAll('.lib-num').forEach(n => n.remove());
    return norm(c.textContent, el.tagName.toLowerCase());
  };

  async function loadCore() {
    if (core) return core;
    await new Promise((resolve, reject) => {
      const s = document.createElement('script');
      s.src = '/doc-edit-core.js?v=20261214-01';
      s.onload = resolve;
      s.onerror = reject;
      document.head.append(s);
    });
    core = window.DocEditCore;
    return core;
  }

  async function api(body) {
    const res = await fetch(API, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) });
    const j = await res.json().catch(() => ({}));
    return { status: res.status, ...j };
  }

  // 원문 칸과 화면 칸을 글자로 짝짓는다. 같은 글자의 칸이 여럿이면 나오는 순서대로.
  function mapBlocks(doc, raw) {
    const bs = core.blocks(raw);
    const cut = core.lockedFrom(raw);
    const pool = new Map();
    doc.wrap.querySelectorAll(TAGS).forEach(el => {
      const k = el.tagName.toLowerCase() + '\u0001' + domText(el);
      if (!pool.has(k)) pool.set(k, []);
      pool.get(k).push(el);
    });
    let matched = 0;
    bs.forEach((b, i) => {
      if (b.start >= cut) return;
      const inner = raw.slice(b.start, b.end);
      const list = pool.get(b.tag + '\u0001' + srcText(inner, b.tag));
      const el = list && list.shift();
      if (!el) return;
      el.dataset.deIdx = i;
      el.classList.add('de-ok');
      matched++;
    });
    return { bs, matched };
  }

  function clearMarks() {
    document.querySelectorAll('.de-ok').forEach(el => { el.classList.remove('de-ok'); delete el.dataset.deIdx; });
  }

  async function start() {
    const doc = current();
    if (!doc) return;
    on = true;
    document.documentElement.classList.add('de-on');
    fab.classList.add('is-on');
    fab.textContent = '수정 끝내기';
    say('문서 원문을 불러오는 중입니다…');
    try {
      await loadCore();
      if (!keyChecked) {
        const r = await api({ key: key() });
        if (r.status === 403) { say('관리자 키가 맞지 않습니다. 관리 화면에서 키를 다시 넣어 주세요.'); return; }
        if (!r.ok) throw new Error(r.error || r.status);
        keyChecked = true;
      }
      const res = await fetch(`${API}?file=${encodeURIComponent(doc.file)}`, { cache: 'no-store' });
      const j = await res.json();
      if (!res.ok) throw new Error(j.error || res.status);
      if (!on || current()?.file !== doc.file) return;
      const { bs, matched } = mapBlocks(doc, j.raw);
      state = { ...doc, raw: j.raw, bs };
      if (!matched) { say('이 문서는 화면과 원문이 달라 여기서 고칠 수 없습니다. 사이트 반영이 끝난 뒤 다시 열어 보세요.'); return; }
      idle();
    } catch (e) {
      say('불러오지 못했습니다: ' + (e.message || e));
    }
  }

  function stop() {
    if (editing) cancel();
    on = false;
    state = null;
    clearMarks();
    document.documentElement.classList.remove('de-on');
    fab.classList.remove('is-on');
    fab.textContent = '수정';
    bar.hidden = true;
  }

  // ------------------------------------------------------------ 칸 하나 고치기
  function caretAt(x, y, el) {
    const sel = getSelection();
    let range = document.caretRangeFromPoint ? document.caretRangeFromPoint(x, y) : null;
    if (!range && document.caretPositionFromPoint) {
      const p = document.caretPositionFromPoint(x, y);
      if (p) { range = document.createRange(); range.setStart(p.offsetNode, p.offset); }
    }
    if (!range || !el.contains(range.startContainer)) { range = document.createRange(); range.selectNodeContents(el); range.collapse(false); }
    sel.removeAllRanges();
    sel.addRange(range);
  }

  function edit(el, x, y) {
    const idx = +el.dataset.deIdx;
    const b = state.bs[idx];
    const old = state.raw.slice(b.start, b.end);
    editing = { el, idx, old, shown: el.innerHTML };
    el.innerHTML = old;
    el.contentEditable = 'true';
    el.classList.add('de-editing');
    el.focus();
    caretAt(x, y, el);
    say('고치는 중입니다. Enter는 줄바꿈이 아니라 저장입니다.',
      '<button type="button" class="de-save">저장</button><button type="button" class="de-cancel">취소</button>');
    bar.querySelector('.de-save').onclick = save;
    bar.querySelector('.de-cancel').onclick = cancel;
  }

  function finish(html) {
    const { el } = editing;
    el.contentEditable = 'false';
    el.removeAttribute('contenteditable');
    el.classList.remove('de-editing');
    el.innerHTML = html;
    if (el.tagName === 'H3') delete el.dataset.num;            // site-shell.js가 소제목 번호 배지를 다시 단다
    editing = null;
  }

  function cancel() {
    if (!editing) return;
    finish(editing.shown);
    idle();
  }

  // 원문 표기(data-doc 링크)를 화면 표기로 바꿔 보여 준다.
  function display(merged) {
    const t = document.createElement('template');
    t.innerHTML = merged;
    t.content.querySelectorAll('a[data-doc]').forEach(a => {
      const [id, hash] = a.dataset.doc.split('#');
      a.href = `/library/${state.slug}/${id}${hash ? '#' + hash : ''}`;
    });
    const div = document.createElement('div');
    div.append(t.content);
    return div.innerHTML;
  }

  async function save() {
    if (!editing) return;
    const { idx, old, el } = editing;
    bar.querySelectorAll('button').forEach(b => { b.disabled = true; });
    const r = await api({ key: key(), file: state.file, index: idx, old, html: el.innerHTML }).catch(e => ({ status: 0, error: e.message }));
    if (r.ok) {
      if (r.unchanged) { cancel(); return; }
      const b = state.bs[idx];
      state.raw = state.raw.slice(0, b.start) + r.merged + state.raw.slice(b.end);
      state.bs = core.blocks(state.raw);
      finish(display(r.merged));
      saved++;
      idle();
      return;
    }
    bar.querySelectorAll('button').forEach(b => { b.disabled = false; });
    const span = bar.querySelector('span');
    if (span) span.textContent = r.error || `저장하지 못했습니다(${r.status}).`;
    if (r.status === 403) keyChecked = false;
  }

  // ------------------------------------------------------------ 이벤트
  fab.addEventListener('click', () => (on ? stop() : start()));

  document.addEventListener('click', e => {
    if (!on) return;
    const wrap = e.target.closest && e.target.closest('.bat-commentary');
    if (!wrap) return;
    if (e.target.closest('a')) e.preventDefault();             // 수정 중에는 본문 링크로 옮겨 가지 않는다
    if (editing) {
      if (!editing.el.contains(e.target)) e.preventDefault();
      return;
    }
    const el = e.target.closest('.de-ok');
    if (!el || !state) return;
    e.preventDefault();
    edit(el, e.clientX, e.clientY);
  }, true);

  document.addEventListener('keydown', e => {
    if (!editing || !editing.el.contains(e.target)) return;
    if (e.key === 'Enter') { e.preventDefault(); save(); }
    else if (e.key === 'Escape') { e.preventDefault(); cancel(); }
  }, true);

  document.addEventListener('paste', e => {
    if (!editing || !editing.el.contains(e.target)) return;
    e.preventDefault();
    const text = (e.clipboardData.getData('text/plain') || '').replace(/\s*\n\s*/g, ' ');
    document.execCommand('insertText', false, text);
  }, true);
  document.addEventListener('drop', e => { if (editing && editing.el.contains(e.target)) e.preventDefault(); }, true);

  window.addEventListener('beforeunload', e => { if (editing) { e.preventDefault(); e.returnValue = ''; } });

  // 화면이 바뀌면(색인에서 다른 문서를 열면) 수정 모드를 끄고 버튼만 다시 맞춘다.
  const refresh = () => {
    if (on && state && current()?.file !== state.file) stop();
    fab.hidden = !current();
    if (!on) fab.textContent = '수정';
  };
  document.addEventListener('li:pageview', refresh);
  window.addEventListener('popstate', () => setTimeout(refresh, 0));
  const view = document.getElementById('liView');
  if (view) new MutationObserver(() => { if (!editing) refresh(); }).observe(view, { childList: true });
  refresh();
})();
