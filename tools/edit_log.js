// 화면에서 고친 기록(edit-log.json)을 만든다. 사이트 수정 기능이 남긴 "Web edit:" 커밋마다
// 바로 앞 커밋과 문서를 비교해서, 바뀐 칸의 수정 전·수정 후 글자와 위치(제목, 몇 번째 칸, 원본 몇 번째 줄)를 적는다.
// 실행: node tools/edit_log.js   (git 기록 전체가 필요하다. CI는 fetch-depth 0으로 받는다.)
'use strict';
const { execFileSync } = require('child_process');
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const ROOT = path.resolve(__dirname, '..');
const core = require(path.join(ROOT, 'doc-edit-core.js'));
const git = (...a) => execFileSync('git', a, { cwd: ROOT, encoding: 'utf8', maxBuffer: 64 << 20 });

// doc-editor.js의 DIRS를 뒤집은 것: 문서 폴더 → 자료실 주소의 분류 이름
const SLUG = {
  'ac-docs': 'accident-cases', 'battery-docs': 'eu-lithium-battery', 'bl-docs': 'bl-awb', 'ch-docs': 'charges',
  'cn-docs': 'container', 'cu-docs': 'customs', 'dg-docs': 'dangerous-goods', 'ec-docs': 'export-control', 'gd-docs': 'guide',
  'incoterms-docs': 'incoterms-2020', 'insurance-docs': 'cargo-insurance', 'rg-docs': 'regulated-goods',
  'rk-docs': 'cargo-risk', 'tc-docs': 'temperature-cargo', 'uld-docs': 'air-uld',
};

const ENT = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ', middot: '·', ndash: '–', mdash: '—', hellip: '…', times: '×', rarr: '→', larr: '←' };
function text(html) {
  return html.replace(/<br\s*\/?>/gi, ' ').replace(/<[^>]*>/g, '')
    .replace(/&(#x[0-9a-f]+|#\d+|[a-z]+);/gi, (m, e) => e[0] === '#'
      ? String.fromCodePoint(e[1] === 'x' || e[1] === 'X' ? parseInt(e.slice(2), 16) : +e.slice(1))
      : (ENT[e.toLowerCase()] ?? m))
    .replace(/\s+/g, ' ').trim();
}

function titles() {
  const ctx = { window: {} };
  vm.runInNewContext(fs.readFileSync(path.join(ROOT, 'library-index-data.js'), 'utf8'), ctx);
  const out = {};
  for (const g of ctx.window.LIB_INDEX || []) for (const c of g.cats || []) for (const [id, d] of Object.entries(c.docs || {})) out[id] = d.short || d.title;
  return out;
}

function show(rev, file) {
  try { return git('show', `${rev}:${file}`); } catch (_) { return null; }
}

const TITLE = titles();
const SEP = '\x1f';
const log = git('log', '--grep=^Web edit:', '--format=%H' + SEP + '%aI' + SEP + '%s', 'HEAD').split('\n').filter(Boolean);
const entries = [];
for (const line of log) {
  const [sha, when, subject] = line.split(SEP);
  const m = subject.match(/^Web edit: ([a-z-]+)\/([a-z0-9-]+)\.html/);
  if (!m) continue;
  const [dir, id] = [m[1], m[2]];
  const file = `${dir}/${id}.html`;
  const after = show(sha, file), before = show(sha + '^', file);
  if (after == null || before == null) continue;
  const bb = core.blocks(before), ab = core.blocks(after);
  if (bb.length !== ab.length) continue; // 수정 기능은 칸 수를 바꾸지 않는다. 다르면 다른 변경이 섞인 커밋이다.
  ab.forEach((b, i) => {
    const was = text(before.slice(bb[i].start, bb[i].end)), is = text(after.slice(b.start, b.end));
    if (was === is) return;
    // 바로 앞의 제목(h2·h3)을 위치로 쓴다
    let section = '';
    for (let k = i - 1; k >= 0; k--) if (/^h[1-4]$/.test(ab[k].tag)) { section = text(after.slice(ab[k].start, ab[k].end)); break; }
    entries.push({
      when, commit: sha.slice(0, 8), file, id, title: TITLE[id] || id,
      url: SLUG[dir] ? `/library/${SLUG[dir]}/${id}` : null,
      tag: b.tag, block: i + 1, line: after.slice(0, b.start).split('\n').length,
      section, before: was, after: is,
    });
  });
}

fs.writeFileSync(path.join(ROOT, 'edit-log.json'), JSON.stringify({ built: new Date().toISOString(), entries }, null, 1) + '\n');
console.log(`edit-log.json: ${entries.length} change(s) from ${log.length} web edit commit(s)`);
