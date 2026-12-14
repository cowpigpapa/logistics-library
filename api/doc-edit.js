// 관리자 웹 수정: 문서 조각(*-docs/*.html)의 칸 하나를 고쳐 GitHub에 바로 커밋한다. DB는 쓰지 않는다.
// 커밋이 올라가면 GitHub Actions(.github/workflows/deploy.yml)가 빌드해 사이트에 반영한다.
//   GET  /api/doc-edit?file=bl-docs/bl-lc.html  → 저장소 최신 원문 {raw, sha}
//   POST /api/doc-edit {key}                     → 관리자 키 확인만
//   POST /api/doc-edit {key, file, index, old, html, dry?} → 칸 index(원래 안쪽 HTML이 old)를 html의 글자로 바꿔 커밋
// 관리자 키는 다른 관리 화면과 같은 키다(방문자 DB의 link_check_secret_ok로 확인). 토큰은 Vercel 환경변수 GITHUB_EDIT_TOKEN.
const core = require('../doc-edit-core.js');

const REPO = 'cowpigpapa/logistics-library';
const BRANCH = 'main';
const FILE_RE = /^(?:ac|battery|bl|ch|cn|cu|dg|ec|gd|incoterms|insurance|rg|rk|tc|uld)-docs\/(?!fw-)[a-z0-9-]+\.html$/;
const KEY_RPC = 'https://yihsukyedtlsdbexthlu.supabase.co/rest/v1/rpc/get_doc_link_runs';
const PUBLIC_KEY = 'sb_publishable_vgcDAWoOJRD8Xvp2p4Ew9A_exTmzuXM';

const gh = (path, opts = {}) => fetch(`https://api.github.com/repos/${REPO}/${path}`, {
  ...opts,
  headers: {
    Authorization: `Bearer ${process.env.GITHUB_EDIT_TOKEN}`,
    Accept: 'application/vnd.github+json',
    'X-GitHub-Api-Version': '2022-11-28',
    'User-Agent': 'logistics-library-doc-edit',
    ...(opts.headers || {}),
  },
});

async function keyOk(key) {
  if (!key || typeof key !== 'string') return false;
  const res = await fetch(KEY_RPC, {
    method: 'POST',
    headers: { apikey: PUBLIC_KEY, 'Content-Type': 'application/json' },
    body: JSON.stringify({ p_secret: key, p_limit: 1 }),
  });
  return res.ok;
}

async function load(file) {
  const res = await gh(`contents/${file}?ref=${BRANCH}`);
  if (res.status === 404) return null;
  if (!res.ok) throw new Error(`GitHub ${res.status}`);
  const j = await res.json();
  return { raw: Buffer.from(j.content, 'base64').toString('utf8'), sha: j.sha };
}

// 고칠 칸 찾기: 번호가 맞고 원래 내용이 같으면 그 칸, 아니면 원래 내용이 같은 칸이 하나뿐일 때 그 칸.
function locate(raw, index, old) {
  const bs = core.blocks(raw);
  const b = bs[index];
  if (b && raw.slice(b.start, b.end) === old) return b;
  const same = bs.filter(x => raw.slice(x.start, x.end) === old);
  return same.length === 1 ? same[0] : null;
}

const send = (res, status, body) => {
  res.setHeader('Cache-Control', 'no-store');
  return res.status(status).json(body);
};

module.exports = async function handler(req, res) {
  try {
    if (!process.env.GITHUB_EDIT_TOKEN) return send(res, 500, { error: '서버에 GitHub 토큰이 없습니다.' });

    if (req.method === 'GET') {
      const file = String(req.query.file || '');
      if (!FILE_RE.test(file)) return send(res, 400, { error: '고칠 수 없는 파일입니다.' });
      const doc = await load(file);
      return doc ? send(res, 200, doc) : send(res, 404, { error: '파일이 없습니다.' });
    }
    if (req.method !== 'POST') return send(res, 405, { error: 'GET 또는 POST만 받습니다.' });

    const body = typeof req.body === 'string' ? JSON.parse(req.body || '{}') : (req.body || {});
    const { key, file, index, old, html, dry } = body;
    if (!dry && !(await keyOk(key))) return send(res, 403, { error: '관리자 키가 맞지 않습니다.' });
    if (file === undefined) return send(res, 200, { ok: true });
    if (!FILE_RE.test(String(file))) return send(res, 400, { error: '고칠 수 없는 파일입니다.' });
    if (typeof old !== 'string' || typeof html !== 'string' || !Number.isInteger(index)) {
      return send(res, 400, { error: '요청 형식이 맞지 않습니다.' });
    }
    if (html.length > 20000) return send(res, 400, { error: '한 칸에 너무 긴 글입니다.' });

    for (let attempt = 0; attempt < 2; attempt++) {
      const doc = await load(file);
      if (!doc) return send(res, 404, { error: '파일이 없습니다.' });
      const b = locate(doc.raw, index, old);
      if (!b) return send(res, 409, { error: '그 사이에 이 칸이 바뀌었습니다. 새로고침한 뒤 다시 고쳐 주세요.' });
      if (b.start >= core.lockedFrom(doc.raw)) return send(res, 400, { error: 'EU 규정 번역문은 여기서 고치지 않습니다.' });
      const merged = core.merge(old, html);
      if (merged === null) {
        return send(res, 422, { error: '링크·굵은 글씨 같은 서식은 지우거나 늘리지 말고 글자만 고쳐 주세요. 줄바꿈도 넣을 수 없습니다.' });
      }
      if (merged === old) return send(res, 200, { ok: true, unchanged: true, merged });
      const raw = doc.raw.slice(0, b.start) + merged + doc.raw.slice(b.end);
      if (dry) return send(res, 200, { ok: true, dry: true, merged });

      const put = await gh(`contents/${file}`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          message: `Web edit: ${file} (block ${core.blocks(doc.raw).indexOf(b)})`,
          content: Buffer.from(raw, 'utf8').toString('base64'),
          sha: doc.sha,
          branch: BRANCH,
        }),
      });
      if (put.ok) {
        const j = await put.json();
        return send(res, 200, { ok: true, merged, commit: j.commit && j.commit.sha });
      }
      if (put.status !== 409 && put.status !== 422) throw new Error(`GitHub ${put.status}: ${(await put.text()).slice(0, 200)}`);
      // 같은 순간에 다른 커밋이 들어왔으면 한 번 다시 읽어서 시도한다.
    }
    return send(res, 409, { error: '저장소가 막 바뀌어 저장하지 못했습니다. 잠시 뒤 다시 저장해 주세요.' });
  } catch (e) {
    return send(res, 500, { error: '저장하지 못했습니다: ' + e.message });
  }
};
