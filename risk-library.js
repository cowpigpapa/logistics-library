// Cargo Risk · 화물 사고 예방·인증 메뉴(/library/cargo-risk): 운송·창고·보안·특수화물·젖음·뒤바뀜 사고 예방과 인증·공급업체 평가.
// 본문은 /rk-docs/<id>.html 조각을 문서를 열 때 불러온다. 주소 /library/cargo-risk/<id>로 문서 하나를 연다.
(function () {
  const LIBRARY_ORIGIN = 'https://logistics.onharu.app';
  const BASE = '/library/cargo-risk';
  const DOCS_VERSION = '20261130-01';
  const routed = location.pathname.startsWith(BASE);
  const link = id => (routed ? `${BASE}/${id}` : `${location.pathname}?doc=${id}`);
  const home = routed ? BASE : location.pathname;
  const setCanonical = pathname => {
    let canonical = document.querySelector('link[rel="canonical"]');
    if (!canonical) {
      canonical = document.createElement('link');
      canonical.rel = 'canonical';
      document.head.append(canonical);
    }
    canonical.href = LIBRARY_ORIGIN + pathname;
  };
  const esc = v =>
    String(v ?? '').replace(
      /[&<>"']/g,
      c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]
    );
  // 공식 자료(배포처 링크만).
  const OFFICIAL = [
    { title: "CTU Code(화물운송단위 적입 규범)", org: "IMO · ILO · UNECE", kind: "국제 규범", note: "적입·고박·젖음 방지의 기본 기준입니다.", url: "https://www.imo.org/en/ourwork/safety/pages/ctu-code.aspx" },
    { title: "화물자동차 운수사업법", org: "법제처 국가법령정보센터", kind: "법령", note: "화물 운송사업자의 의무와 적재 기준의 근거 법률입니다.", url: "https://www.law.go.kr/법령/화물자동차운수사업법" },
    { title: "도로교통법", org: "법제처 국가법령정보센터", kind: "법령", note: "적재 화물의 고정·덮개 의무와 적재 제한의 근거입니다.", url: "https://www.law.go.kr/법령/도로교통법" }
  ];
  // 문서 목록. level: 3 포워더 필수, 2 담당자 확인, 없으면 참고.
  const DOCS = [
    { id: 'rk-truck', tag: "운송", level: 3, title: "트럭 운송 사고와 주차 중 도난 — 적재·고정 의무, 밤샘주차 규정, 사고 뒤 대응", short: "트럭 운송 사고·도난", summary: "도로교통법·화물자동차 운수사업법이 운전자·운송사·포워더에게 지우는 적재 고정 의무와 컨테이너 잠금 기준, 밤샘주차 법정 장소와 씰 대조, 사고 직후 할 일과 적재물배상책임보험·적하보험의 차이를 역할별로 정리합니다." },
    { id: 'rk-license', checked: '2026-10-23', tag: "운송자격", level: 3, title: "내륙운송 주선 자격과 자가용 화물차 — 국제물류주선업·운송주선사업 허가, 유상운송 금지, 직접운송의무", short: "내륙운송 주선 자격과 자가용 화물차", summary: "국제물류주선업자가 수출입화물의 국내 트럭 운송을 허가 없이 주선할 수 있는 근거와 한계(법제처 10-0004, 제26조의2), 자가용 화물자동차 유상운송 금지·예외·벌칙, 직접운송의무와 다단계 주선 제한, 유상운송 보험 면책, 운송사에게 받을 서류를 정리합니다." },
    { id: 'rk-inland', checked: '2026-11-24', tag: "트럭킹", level: 3, title: "컨테이너 내륙운송(트럭킹)과 운송 중단 위험 — 위·수탁 구조, 터미널·ICD 운송 단계, 안전운임제 연혁, 2022년 운송거부와 업무개시명령, D&D·보관료, 불가항력 조항, 운송사 서류", short: "컨테이너 내륙운송과 운송 중단", summary: "화주·포워더·운송사·위·수탁차주로 이어지는 컨테이너 내륙운송의 계약 구조와 터미널 반출(EIR)·철도·ICD·빈 컨테이너 반납 단계를 법령과 안전운임 고시 부대조항으로 정리합니다. 안전운임제의 2020~2022년 시행과 일몰, 2023년 표준운임제 방안, 2025년 재도입(2026~2028년)과 국제물류주선업자가 고시상 화주로 읽히는 점, 2022년 6월·11월 집단운송거부와 업무개시명령, 항만 반출입 통계를 공적 자료로 다룹니다. 운송이 멈출 때 보관료·Demurrage·Detention이 쌓이는 구조, 화주 통지와 대체 수단, 불가항력 조항 검토, 운송사 서류 확인과 역할별 점검표를 덧붙였습니다." },
    { id: 'rk-warehouse', tag: "창고", level: 3, title: "창고 보관 리스크 — 고가화물·야적·출고 확인과 사고 뒤 대응", short: "창고 보관 리스크", summary: "창고업자 책임(상법)과 계약서 한도, 고가품 신고·CCTV 보존·보험 가액, 야적 품목과 특수가연물 기준, 가짜 픽업을 막는 출고 확인, 사고 당일 대응을 화주·포워더·창고·운송사 역할별로 정리합니다." },
    { id: 'rk-special', checked: '2026-10-20', tag: "특수화물", level: 3, title: "특수화물(중량물·고높이 화물) 육상 운송 — 로드 서베이, 도로 운행허가, 상부 구조물 충돌 사고 예방", short: "대형·중량 화물 육상 운송", summary: "중량물·고높이·광폭 화물과 프로젝트 카고를 도로로 옮길 때 높이 한도가 정해지는 구조(4.0m 한도, 표지는 실제 높이보다 20cm 낮게, 허가는 실제 높이 −0.2m까지)와 국내외 충돌 사례·재구성 사례, 운송 계약 유형(포워더 책임·비용 분담·실비)과 선적지부터 도착지까지 단계별 점검을 정리합니다. 로드 서베이 순서·점검 항목·보고서 형식, 장애물 이설·유도차량 협조, 운행허가 위반 책임과 보험도 역할별로 다룹니다." },
    { id: 'rk-damage', checked: '2026-10-19', tag: "손상", level: 3, title: "젖음 손상 예방 — 컨테이너 누수·결로·비 오는 날 작업, 손상이 났을 때 기록과 책임", short: "젖음 손상 예방", summary: "컨테이너 누수·결로·비 오는 날 작업·악천후 침수로 생기는 젖음 손상을 빈 컨테이너 점검과 회차 기준(예), 수침 예방 포장, 항공 비닐 보강으로 막는 법과, 손상 발견 시 기록·통지 기한·사전 클레임, ICC와 상법상 책임을 역할별로 정리합니다." },
    { id: 'rk-cross', checked: '2026-10-19', tag: "뒤바뀜", level: 3, title: "화물 뒤바뀜(크로스) 방지 — 섞이고 잘못 실리고 잘못 나가는 사고는 어디서 나고 어떻게 막나", short: "화물 뒤바뀜(크로스) 방지", summary: "CFS·창고·선적지에서 다른 화물이 섞이거나 다른 목적지로 실리는 크로스가 왜 생기는지, 화인·라벨, 해상·항공 선적지 단계별 점검, 컨테이너·씰 번호 대조, 출고 확인으로 막는 법과, 실제 사례 2건, 화물 위치별 대응(반송신고·수입신고 취하)과 비용 부담을 정리합니다." },
    { id: 'rk-security', checked: '2026-10-20', tag: "보안", level: 2, title: "물류 보안 점검 — TAPA 기준, 하청 운송사 검증과 POD 확인, 영역별 보안 점검표", short: "도난·사기 예방과 보안 점검", summary: "TAPA FSR·TSR·PSR의 등급·인증 방식·2026년판 전환과 요구사항 구조, TSR 하청·가짜 운송사 지침에 따른 운송사·하청 운송사 검증과 배송 완료(POD) 확인을 정리합니다. AEO·CTPAT 조항을 붙인 시설·CCTV·화물·씰·운송·정보·거래처·사고 보고 통합 점검표도 창고·운송사·포워더·화주 역할별로 제시합니다." },
    { id: 'rk-payment-fraud', checked: '2026-10-27', tag: "사기", level: 3, title: "송금 사기(BEC) — 계좌 변경 메일, 가짜 포워더·선사·바이어, 송금 전 확인과 사고 직후 대응, 손해 분담 판결", short: "송금 사기(이메일 계좌 변경)", summary: "국내 은행 송금 무역사기의 95%를 차지하는 이메일 계좌 변경 사기(인보이스 위조, 유사 도메인, 메일 계정 탈취)와 가짜 포워더·선사·바이어 수법, 포워더 메일이 해킹되거나 해외 파트너가 사칭되는 경우, 콜백·서면 확인·이중 승인·계좌 대조로 막는 송금 전 절차를 정리합니다. 사기 송금 직후 은행 반환 요청·경찰·FBI IC3 신고와 통신사기피해환급법의 한계, 속은 쪽과 해킹당한 쪽의 손해 분담에 관한 영국·독일·미국 판결도 다룹니다." },
    { id: 'rk-cert', checked: '2026-11-05', tag: "인증·평가", level: 2, title: "물류 기업 인증과 공급업체 평가 — ISO 9001·14001·45001·27001·28000·22301, EcoVadis, CyberVadis, CDP·SBTi, 화주 입찰에서 요구받을 때", short: "인증과 공급업체 평가(ISO·EcoVadis)", summary: "화주 입찰·공급업체 등록에서 요구받는 ISO 경영시스템 인증(현재 판과 범위), EcoVadis·CyberVadis 평가 점수와 메달, CDP 공시와 SBTi 목표 검증을 구분합니다. ISO·인정기구(KAB, Global ACI)·인증기관의 신뢰 구조와 인증서의 범위·사업장·유효기간 확인법도 정리합니다. EU CSDDD·CSRD, 독일 LkSG, NIS2가 화주 계약으로 포워더에게 오는 경로와 현장 감사권·하청 전달·평가 비용·배출량 데이터·통지 조항 대응, 질문지 준비 서류, 작은 포워더의 우선순위, 허위 답변·위조 인증서의 위험을 다룹니다." }
  ];
  const byId = id => DOCS.find(d => d.id === id);
  const LEVEL_LABELS = { 3: '★★★ 꼭 알아야 함', 2: '★★ 알아두면 좋음' };
  const levelBadge = d =>
    LEVEL_LABELS[d.level] ? `<span class="lib-level" data-level="${d.level}">${LEVEL_LABELS[d.level]}</span>` : '';
  const docCard = d =>
    `<a class="lib-doc" href="${link(d.id)}"><span class="lib-doc-head"><span class="lib-tag">${esc(d.tag)}</span>${levelBadge(d)}</span><b>${esc(d.title)}</b><span>${esc(d.summary)}</span></a>`;
  const lines = text => text.replace(/\.\s+/g, '.<br>');
  const officialRow = o =>
    `<tr><td><b>${esc(o.title)}</b></td><td class="lib-publisher"><b>${esc(o.org)}</b><small>(${esc(o.kind)})</small></td><td class="lib-official-note">${lines(esc(o.note))}</td><td><a href="${esc(o.url)}" target="_blank" rel="noopener noreferrer">열기 ↗</a></td></tr>`;
  const SECTIONS = [
    { title: "운송·보관 사고 예방", sub: "트럭 사고·도난 · 내륙운송 주선 자격과 자가용 화물차 · 컨테이너 내륙운송·안전운임·운송 중단 · 창고 보관 · 특수화물 육상 운송", docs: ["rk-truck", "rk-license", "rk-inland", "rk-warehouse", "rk-special"] },
    { title: "젖음·뒤바뀜 예방", sub: "젖음 손상 · 화물 뒤바뀜(크로스)", docs: ["rk-damage", "rk-cross"] },
    { title: "도난·사기와 보안", sub: "TAPA · 운송사·하청 검증 · 보안 점검표 · 송금 사기(이메일 계좌 변경)", docs: ["rk-security", "rk-payment-fraud"] },
    { title: "인증과 공급업체 평가", sub: "ISO 9001·14001·45001·27001·28000 인증 · EcoVadis·CyberVadis 평가 · CDP·SBTi · 화주 입찰과 공급망 실사 조항", docs: ["rk-cert"] }
  ];
  // 질문으로 찾기: 법령 이름을 몰라도 궁금한 것에서 문서를 찾아가게 한다.
  const STAGES = [
    { name: "거래처가 계좌가 바뀌었다는 메일을 보냈어요", ids: ["rk-payment-fraud"] },
    { name: "화주 입찰에서 ISO 인증서와 EcoVadis 점수를 내래요", ids: ["rk-cert"] },
    { name: "인증서가 진짜인지 어떻게 확인하나요", ids: ["rk-cert"] },
    { name: "화물연대가 운송을 거부하면 컨테이너는 어떻게 빼나요", ids: ["rk-inland"] },
    { name: "포워더도 안전운임을 지켜야 하나요", ids: ["rk-inland"] },
    { name: "트럭이 못 와서 쌓인 Demurrage는 누가 내나요", ids: ["rk-inland", "ch-dnd"] },
    { name: "트럭 주차 중 화물이 없어졌어요", ids: ["rk-truck", "rk-security"] },
    { name: "고가 화물을 창고에 둘 때 무엇을 확인하나요", ids: ["rk-warehouse"] },
    { name: "창고에 불이 나면 누가 물어 주나요", ids: ["rk-warehouse"] },
    { name: "컨테이너를 열었더니 화물이 젖어 있어요", ids: ["rk-damage"] },
    { name: "다른 화주의 화물이 섞여 갔어요", ids: ["rk-cross"] },
    { name: "대형 화물이 육교 밑을 지날 수 있나요", ids: ["rk-special"] },
    { name: "운송사가 하청을 줬는데 화물이 사라졌어요", ids: ["rk-security"] },
    { name: "육교에 부딪히거나 화물이 떨어진 사고 사례가 있나요", ids: ["rk-special"] }
  ];
  const stagePath = () =>
    `<section class="lib-section lib-path"><h3>질문으로 찾기</h3><div class="lib-stages">${STAGES.map(
      ({ name, ids }) =>
        `<div class="lib-stage"><b>${esc(name)}</b><ul>${ids
          .map(byId)
          .filter(Boolean)
          .map(d => `<li><a href="${link(d.id)}">${esc(d.short || d.title.split(' — ')[0])}</a></li>`)
          .join('')}</ul></div>`
    ).join('')}</div></section>`;
  function renderList(view) {
    const official = `<section class="lib-section lib-official"><h3>공식 자료</h3><div class="lib-table-wrap"><table class="lib-table lib-official-table"><thead><tr><th>자료</th><th>발행 기관</th><th>내용</th><th></th></tr></thead><tbody>${OFFICIAL.map(officialRow).join('')}</tbody></table></div></section>`;
    const sections = SECTIONS.map(
      g =>
        `<section class="lib-section"><h3>${esc(g.title)} <small>${esc(g.sub)}</small></h3><div class="lib-docs">${g.docs
          .map(byId)
          .filter(Boolean)
          .map(docCard)
          .join('')}</div></section>`
    ).join('');
    view.innerHTML = `<div class="lib-head"><div class="lib-head-row"><div class="lib-intro-copy"><h2>사고는 운송보다 대기와 보관에서 더 자주 난다</h2><p>도로 위 사고만이 아니라 주차 중 도난, 창고의 젖음과 파손, 다른 화주 화물과의 뒤바뀜, 가짜 운송사까지 화물 사고는 여러 곳에서 납니다. 운송·보관, 젖음·뒤바뀜, 도난·사기와 보안 순으로 화주·포워더·창고·운송사가 각자 무엇을 확인하면 사고를 줄이고 났을 때 무엇을 남겨야 하는지 정리했습니다. 실제 사고·판결 28건은 사고 사례 모음에 따로 모았습니다. 내륙운송을 주선할 자격과 자가용 화물차를 쓰면 안 되는 이유도 1장에 있습니다. 화주 입찰과 공급망 실사에서 요구하는 ISO 인증, EcoVadis·CyberVadis 평가는 4장에 정리했습니다.</p><a class="lib-summary-button" href="${link('rk-truck')}">트럭 운송 사고부터 →</a></div><div class="lib-notice"><b>이 자료의 범위와 출처</b><p>${lines('법령, CTU Code, 보험·운송 업계 공개 자료를 바탕으로 정리했습니다. 회사마다 내부 절차와 계약 조건이 다르므로 자기 회사 규정과 보험 조건을 함께 보십시오. 해설은 AI가 작성했으며 보험사나 전문가가 검토한 것이 아닙니다.')}</p></div></div></div>
      ${official}
      ${stagePath()}
      ${sections}`;
    makeFoldable(view);
  }
  // 첫 화면 구간 접기. 펼친 상태는 같은 탭 안에서만 기억한다.
  const FOLD_KEY = 'logisticsLibrary.risk.open';
  const readOpen = () => {
    try {
      const v = JSON.parse(sessionStorage.getItem(FOLD_KEY) || 'null');
      return Array.isArray(v) ? v : null;
    } catch {
      return null;
    }
  };
  const saveOpen = list => {
    try {
      sessionStorage.setItem(FOLD_KEY, JSON.stringify(list));
    } catch {}
  };
  function makeFoldable(view) {
    const saved = readOpen();
    const sections = [...view.querySelectorAll('section.lib-section')].map((section, i) => {
      const details = document.createElement('details'),
        summary = document.createElement('summary'),
        h3 = section.querySelector(':scope > h3');
      details.className = section.className;
      summary.append(h3);
      details.append(summary, ...section.childNodes);
      details.open = saved ? saved.includes(i) : true;
      section.replaceWith(details);
      return details;
    });
    const sync = () => {
      saveOpen(sections.map((d, i) => (d.open ? i : -1)).filter(i => i >= 0));
    };
    sections.forEach(d => d.addEventListener('toggle', sync));
    sync();
  }
  // 자료를 확인한 날짜.
  const CHECKED = '2026-10-19';
  const pager = doc => {
    const i = DOCS.indexOf(doc),
      prev = DOCS[i - 1],
      next = DOCS[i + 1];
    const cell = (d, label) =>
      d ? `<a href="${link(d.id)}"><small>${label}</small><b>${esc(d.short || d.title)}</b></a>` : '<span></span>';
    return `<nav class="bat-pager" aria-label="이전·다음 문서">${cell(prev, '← 이전')}${cell(next, '다음 →')}</nav>`;
  };
  // 문서 머리의 소제목 바로가기: 본문의 h3에서 만든다.
  const sectionToc = root => {
    const items = [...root.querySelectorAll(':scope > h3')];
    if (items.length < 4) return '';
    items.forEach((h, i) => (h.id = h.id || `s${i + 1}`));
    return `<nav class="law-toc" aria-label="이 문서의 차례">${items.map(h => `<a href="#${h.id}">${esc(h.textContent.trim())}</a>`).join('')}</nav>`;
  };
  const SHORT_CELL = 14;
  function fitTableColumns(root) {
    root.querySelectorAll('.lib-article table').forEach(table => {
      const columns = [];
      [...table.rows].forEach(row => {
        if ([...row.cells].some(c => c.colSpan > 1 || c.rowSpan > 1)) return;
        [...row.cells].forEach((cell, i) => (columns[i] = columns[i] || []).push(cell));
      });
      columns.forEach(cells => {
        const body = cells.filter(c => c.tagName === 'TD');
        const fits = c => c.textContent.trim().length <= SHORT_CELL;
        if (body.length && body.every(fits)) cells.forEach(c => c.classList.add('lib-nowrap'));
      });
    });
  }
  async function renderDoc(view, doc) {
    const head = `<nav class="lib-crumb"><a href="${home}">← Cargo Risk · 화물 사고 예방·인증</a></nav>`;
    const title = `<span class="lib-doc-head"><span class="lib-tag">${esc(doc.tag)}</span>${levelBadge(doc)}</span><h1 class="lib-doc-title">${esc(doc.title)}</h1><p class="lib-checked">자료 확인 ${doc.checked || CHECKED} · 회사·보험·계약 조건에 따라 대응이 달라질 수 있으니 실제 사고는 계약서와 보험사·운송사 안내를 함께 확인하세요.</p>`;
    view.innerHTML = `${head}<article class="lib-article">${title}<p class="lib-loading">불러오는 중…</p></article>`;
    let html;
    try {
      const response = await fetch(`/rk-docs/${doc.id}.html?v=${DOCS_VERSION}`);
      if (!response.ok) throw new Error(response.status);
      html = await response.text();
    } catch (_) {
      view.querySelector('.lib-loading').textContent = '문서를 불러오지 못했습니다. 잠시 뒤 다시 열어 주세요.';
      return;
    }
    const template = document.createElement('template');
    template.innerHTML = `<div class="bat-commentary">${html}</div>`;
    const body = template.content.firstElementChild;
    const toc = sectionToc(body);
    // 조각 안의 문서 링크(data-doc)를 현재 주소 방식에 맞춘다.
    body.querySelectorAll('a[data-doc]').forEach(a => {
      const [id, hash] = a.dataset.doc.split('#');
      if (byId(id)) a.href = link(id) + (hash ? `#${hash}` : '');
    });
    view.innerHTML = `${head}<article class="lib-article">${title}${toc}</article>`;
    const article = view.querySelector('.lib-article');
    article.append(body);
    article.insertAdjacentHTML(
      'beforeend',
      `<p class="lib-disclaimer">이 문서는 AI가 공개 자료를 읽고 작성한 참고 자료이며 보험사나 전문가가 검토한 것이 아닙니다. 실제 사고 대응은 계약서와 보험 조건, 관계 기관 안내를 따르세요.</p>${pager(doc)}`
    );
    fitTableColumns(view);
    if (location.hash) document.getElementById(decodeURIComponent(location.hash.slice(1)))?.scrollIntoView();
  }
  function show() {
    const view = document.getElementById('libraryView');
    if (!view) return;
    const raw = routed ? location.pathname.split('/')[3] : new URLSearchParams(location.search).get('doc');
    const id = raw;
    const doc = byId(id);
    if (doc) {
      // tools/prerender.py가 미리 채운 같은 문서·같은 버전이면 다시 불러오지 않는다(깜박임 방지). 조각을 고쳐 DOCS_VERSION이 바뀌면 새로 불러온다.
      if (view.dataset.prerendered !== `${doc.id}@${DOCS_VERSION}`) renderDoc(view, doc);
      document.title = `${doc.title} · Cargo Risk · 화물 사고 예방·인증 · Logistics Library`;
      setCanonical(`${BASE}/${doc.id}`);
    } else {
      renderList(view);
      document.title = '화물 사고 예방·인증 — 운송·창고·보안·특수화물·젖음·뒤바뀜·인증 · Logistics Library';
      setCanonical(BASE);
    }
  }
  show();
})();
