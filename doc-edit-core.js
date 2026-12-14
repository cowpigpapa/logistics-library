// 웹 수정(관리자 모드)이 쓰는 공통 규칙. 브라우저(doc-editor.js)와 서버(api/doc-edit.js)가 똑같이 쓴다.
// 문서 조각(*-docs/*.html)에서 "고칠 수 있는 칸"을 찾고, 고친 글을 원래 태그 사이에 다시 끼운다.
// 고칠 수 있는 칸: 안에 다른 칸이나 그림·표·목록이 없는 문단·목록 줄·표 칸·소제목·그림 설명.
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.DocEditCore = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  const BLOCK = new Set(['p', 'li', 'td', 'th', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'figcaption', 'dt', 'dd', 'summary', 'caption', 'blockquote']);
  const INLINE = new Set(['a', 'b', 'strong', 'i', 'em', 'span', 'small', 'sup', 'sub', 'code', 'br', 'abbr', 'mark', 'u', 's',
    'q', 'cite', 'time', 'kbd', 'wbr', 'bdi', 'dfn', 'var', 'samp', 'del', 'ins']);
  const VOID = new Set(['br', 'img', 'hr', 'input', 'meta', 'link', 'source', 'wbr', 'col', 'area', 'base', 'embed', 'track', 'param']);
  const TOKEN = () => /<!--[\s\S]*?-->|<(\/?)([a-zA-Z][a-zA-Z0-9-]*)\b(?:[^>"']|"[^"]*"|'[^']*')*>/g;

  // 고칠 수 있는 칸 목록: [{tag, start, end}] (start~end는 원문 안에서 칸의 안쪽 HTML 위치), 원문 순서대로.
  function blocks(src) {
    const out = [], stack = [], re = TOKEN();
    let m;
    while ((m = re.exec(src))) {
      if (m[0].startsWith('<!--')) { stack.forEach(e => { e.leaf = false; }); continue; }
      const close = m[1] === '/', tag = m[2].toLowerCase();
      if (!close) {
        if (!INLINE.has(tag)) stack.forEach(e => { e.leaf = false; });
        if (VOID.has(tag) || /\/>$/.test(m[0])) continue;
        stack.push({ tag, block: BLOCK.has(tag), leaf: true, start: m.index + m[0].length });
      } else {
        let i = stack.length - 1;
        while (i >= 0 && stack[i].tag !== tag) i--;
        if (i < 0) continue;
        const popped = stack.splice(i);
        const e = popped[0];
        if (popped.length > 1) e.leaf = false;            // 닫히지 않은 태그가 끼어 있으면 손대지 않는다
        if (e.block && e.leaf) out.push({ tag, start: e.start, end: m.index });
      }
    }
    return out
      .filter(b => src.slice(b.start, b.end).replace(TOKEN(), '').trim() !== '')
      .sort((a, b) => a.start - b.start);
  }

  // 글자와 태그를 번갈아 나눈다: [text, tag, text, tag, ..., text]
  function split(s) {
    const parts = [], re = TOKEN();
    let last = 0, m;
    while ((m = re.exec(s))) {
      parts.push(s.slice(last, m.index));
      parts.push(m[0]);
      last = re.lastIndex;
    }
    parts.push(s.slice(last));
    return parts;
  }
  const tagName = t => {
    const m = /^<(\/?)([a-zA-Z][a-zA-Z0-9-]*)/.exec(t);
    return m ? m[1] + m[2].toLowerCase() : t;
  };
  const decode = s => s
    .replace(/&nbsp;/g, ' ').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&#39;/g, "'")
    .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(+n)).replace(/&#x([0-9a-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16)))
    .replace(/&amp;/g, '&');
  const encode = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

  // 브라우저에서 고친 칸(newInner)의 글자만 원래 칸(oldInner)의 태그 사이에 끼운다.
  // 태그 개수나 종류가 달라졌으면(링크·굵은 글씨를 지웠거나 줄바꿈을 넣었으면) null.
  function merge(oldInner, newInner) {
    const a = split(oldInner), b = split(newInner);
    if (a.length !== b.length) return null;
    for (let i = 1; i < a.length; i += 2) if (tagName(a[i]) !== tagName(b[i])) return null;
    return a.map((part, i) => {
      if (i % 2) return part;                                   // 태그는 원래 것(속성·링크 주소) 그대로
      const norm = s => decode(s).replace(/ /g, ' ').replace(/\s*\n\s*/g, ' ');
      const now = norm(b[i]);
      if (norm(part) === now) return part;                      // 안 고친 글자는 원래 표기(엔터티·줄바꿈 포함) 그대로
      return encode(now);
    }).join('');
  }

  // EU 규정 번역문(<!--translation--> 뒤)은 법령 번역이라 웹에서 고치지 않는다. 그 시작 위치(없으면 끝).
  function lockedFrom(src) {
    const i = src.indexOf('<!--translation-->');
    return i < 0 ? src.length : i;
  }

  return { blocks, merge, split, lockedFrom };
});
