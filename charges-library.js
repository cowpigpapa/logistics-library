// 부대비용·보관료 메뉴(/library/charges): 해상 부대비용, DEM·DET, 부산 터미널 보관료, 인천공항 보관료, 분쟁 사례.
// 본문은 /ch-docs/<id>.html 조각을 문서를 열 때 불러온다. 주소 /library/charges/<id>로 문서 하나를 연다.
(function () {
  const LIBRARY_ORIGIN = 'https://logistics.onharu.app';
  const BASE = '/library/charges';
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
    { title: "해운법 제28조·제31조", org: "법제처 국가법령정보센터", kind: "법령", note: "외항 정기화물운송사업자의 운임·요금 공표 의무입니다.", url: "https://www.law.go.kr/법령/해운법" },
    { title: "외항운송사업자 운임 및 요금의 공표등에 관한 규정", org: "해양수산부", kind: "고시", note: "공표할 요금 항목과 공표 방법을 정합니다.", url: "https://www.law.go.kr/LSW/admRulInfoP.do?admRulSeq=2100000225094" },
    { title: "FIATA D&D Best Practice Guide(2018)", org: "FIATA", kind: "업계 지침", note: "Demurrage·Detention·통합 요금의 정의를 정리한 발표 자료입니다.", url: "https://fiata.cdn.prismic.io/fiata/a48563de-3aaf-455b-ac6d-e87635ef7a6c_FIATA_World_Congress_2018_-_Presentation_New_Working_Group_Sea_-Best_Practice_Guide_on_demurrage_and_detention-.pdf" },
    { title: "46 CFR Part 541", org: "U.S. FMC · eCFR", kind: "미국 규정", note: "미국 Demurrage·Detention 청구서 요건입니다.", url: "https://www.ecfr.gov/current/title-46/chapter-IV/subchapter-B/part-541" },
    { title: "PNC 2026 Standard Tariff", org: "부산신항만(PNC)", kind: "터미널 요율표", note: "수입 보관료 구간 요율이 실려 있습니다.", url: "https://www.pncport.com/resources/homepage/kor/data/2026_PNC_Standard_Tariff.pdf" },
    { title: "관세법 제172조", org: "법제처 국가법령정보센터", kind: "법령", note: "지정장치장 보관료의 근거 조문입니다.", url: "https://www.law.go.kr/법령/관세법/제172조" }
  ];
  // 문서 목록. level: 3 포워더 필수, 2 담당자 확인, 없으면 참고.
  const DOCS = [
    { id: 'ch-quote', checked: '2026-10-28', tag: "견적", level: 3, title: "견적서 읽는 법 — 해상 FCL·LCL·항공 견적의 다섯 묶음, 단위·환율·조건, 인보이스 대조", short: "견적서 읽는 법", summary: "해상 FCL·LCL과 항공 견적서를 출발지 비용·주운임·할증료·도착지 비용·통관·내륙의 다섯 묶음으로 나누고, 단위·통화·환율·지급 조건·유효기간과 Incoterms 2020 조건별 견적 범위를 정리합니다. 빠뜨리기 쉬운 항목 목록, 예시 금액으로 만든 견적 예시와 인보이스 대조 순서를 붙였습니다." },
    { id: 'ch-liner', checked: '2026-11-24', tag: "정기선", level: 3, title: "정기선 서비스 구조 — 루프와 투입 척수, 선복 공유(VSA)·얼라이언스와 2025년 재편, 해운법 공동행위 규율, 환적, 결항·기항지 생략, 스케줄 신뢰도", short: "정기선 서비스와 얼라이언스", summary: "컨테이너 정기선이 기항 순서와 요일을 고정한 서비스(루프)로 운항하고 회전 기간을 7일로 나눈 만큼 배를 투입하는 원리, 선복 공유·슬롯 용선과 FMC 공고로 확인한 2025년 얼라이언스 재편을 정리합니다. 해운법 제29조의 협약 신고·화주단체 협의와 한국-동남아 항로 운임 공동행위 제재·대법원 2024두35446 판결, 환적 지연과 결항·기항지 생략이 부킹에 주는 영향, 스케줄 신뢰도 지표의 정의와 한계, 서류로 대조할 항목과 역할별 점검표를 덧붙였습니다." },
    { id: 'ch-space', checked: '2026-11-03', tag: "스페이스계약", level: 3, title: "선사·항공사 스페이스 계약 — 서비스 계약(S/C)과 NAC·FAK, 최소 물량, 항공 BSA·블록 스페이스, 롤오버와 노쇼", short: "스페이스 계약·S/C·BSA", summary: "포워더가 선사·항공사에서 공간을 사는 스팟 부킹, 최소 물량(MQC)을 약속하는 해상 장기 계약, ULD 단위로 배정되는 항공 하드 블록·소프트 블록의 구조와 계약서에서 볼 조항(기간, 물량, 범위, 운임 변경, 할증료 별도, 성수기 공간 보장, 해지·위약)을 정리합니다. 미국 46 CFR Part 530·531·532·542와 한국 해운법의 장기운송계약 필수 내용·양쪽 금지행위를 다루고, 롤오버를 부르는 네 가지 마감과 터미널 대기 비용, 노쇼 요금과 배정 축소, 부킹 거절 기록과 기간 말 정산, 화주 계약에 같은 조건을 반영하는 방법을 덧붙였습니다." },
    { id: 'ch-surcharges', checked: '2026-10-18', tag: "할증료", level: 3, title: "해상 할증료 — 종류, 생긴 이유, 계산 원리", short: "해상 할증료 종류와 BAF", summary: "BAF·LSS·EBS·EU ETS·CAF·PSS 등 해상운임에 붙는 할증료가 왜 생겼는지, 1970년대 운임동맹 시절의 BAF·CAF 두 가지에서 왜 이렇게 늘어났는지, 원리상 어떻게 계산되고 어느 날짜 기준으로 붙는지를 금액 없이 정리합니다. 인보이스의 할증료 줄을 대조하는 순서도 보여 줍니다." },
    { id: 'ch-air-weight', checked: '2026-10-28', tag: "운임중량", level: 3, title: "항공 운임 중량 계산 — 실중량·부피 중량, 반올림, 중량 구간과 House·Master", short: "항공 운임 중량 계산", summary: "항공 운임 중량은 실중량과 부피 중량(cm³ ÷ 6,000) 중 큰 값입니다. 치수와 중량의 반올림, 여러 개 화물 합산, 최소 운임·중량 구간과 분기점, AWB 운임 칸, House와 Master 운임 중량이 다른 이유를 실제 숫자로 풉니다." },
    { id: 'ch-lcl', checked: '2026-10-18', tag: "LCL", level: 3, title: "LCL·CFS와 운임톤 계산 — 소량 해상화물이 모이고 나뉘는 길과 R/T 청구", short: "LCL·운임톤 계산", summary: "LCL 화물이 수출·수입 CFS에서 어떻게 모이고 나뉘는지 관세청 고시 기준으로 정리합니다. 1CBM과 1,000kg 중 큰 쪽으로 세는 운임톤(R/T), 최소 1 R/T, CFS 실측 차이는 공개 요율로 계산해 보입니다." },
    { id: 'ch-carbon', checked: '2026-10-27', tag: "탄소배출", level: 3, title: "물류 탄소 배출량 계산과 탄소 규제 — ISO 14083·GLEC 계산법, EU ETS·FuelEU·IMO·CBAM", short: "물류 탄소 배출량 계산", summary: "화주가 묻는 운송 탄소 배출량을 ISO 14083:2023과 GLEC Framework 방식(WTW·TTW, 운송 체인 요소, 허브, 배출 원단위, 1차 데이터와 기본값)으로 계산하는 법을 GLEC 공개 기본값으로 만든 해상 FCL·LCL·항공·트럭 예시로 보입니다. 포워더가 모을 자료와 계산서에 적을 것, Scope 3 카테고리 4·9 구분, EU ETS 해운·FuelEU Maritime의 확정 내용이 할증료에 반영되는 구조, 2026년 10월 현재 채택 전인 IMO Net-Zero Framework, 2026년 확정 기간에 들어간 EU CBAM(연 50t 면제, 2027년 9월 30일 신고)에서 생산자와 포워더의 자료 구분, 한국 탄소중립기본법·물류정책기본법 관련 조항도 금액 없이 정리합니다." },
    { id: 'ch-sea-charges', tag: "해상부대비용", level: 3, title: "해상 부대비용 지도 — 누가 받는 돈인가, 선사·나라마다 다른 이름, 해운법 공표 제도", short: "해상 부대비용 항목과 받는 곳", summary: "THC·서류비·D/O 비용·씰비·부두사용료(화물입출항료)·항만시설보안료·CFS 작업료·청소·수리비가 선사·항만공사·터미널·포워더 가운데 누가 받는 돈인지 정리합니다. Maersk·ONE·Hapag-Lloyd·장금상선의 2026년 한국 요율표로 부두사용료가 THC에 포함되거나 따로 붙는 차이(부산 4,429원/TEU), 2026년 7월 보안료 상한 145원/TEU, 공정위 의결의 THC 정의와 항만운송사업법상 하역료 구분, 미국·중국·일본·싱가포르의 다른 이름과 범위, 해운법 제28조·제29조의2·제31조와 해양수산부 운임공표 고시(요금 항목, 공표일자·적용일자, ±10% 범위, PORT-MIS 공표, 장기운송계약, 제재)도 다룹니다." },
    { id: 'ch-dnd', checked: '2026-10-19', tag: "DEM·DET", level: 3, title: "DEM·DET 제대로 읽기 — 같은 이름, 다른 시계와 계산법, LFD 확인과 손실 예방", short: "Demurrage·Detention과 무료 기간", summary: "Demurrage·Detention·통합 D&D·터미널 보관료를 구분하고 선사·나라별 요율표의 시계와 계산법 차이를 비교합니다. 컨테이너마다 Last Free Day(LFD)를 날짜로 세는 법과 계산 예시, free time 협의·연장 구매 시점, 지연 때 서면 요청, 수출 공컨테이너 반출일, 비용 협의 등 손실 예방 실무와 FMC 규정, 역할별 점검표도 정리합니다." },
    { id: 'ch-korea-storage', tag: "한국보관료", level: 3, title: "부산 터미널 보관료와 선사 D&D — 따로 쌓이는 두 시계, 부산 신항 요율과 PNC 2026 계산 예시", short: "부산 터미널 보관료와 선사 D&D", summary: "2023년부터 PNC·HJIT·GWCT·BNCT의 수입 보관료를 터미널이 수입자에게 직접 청구한다는 선사 공지와 그 결과 따로 도는 두 시계(양하일~반출일 보관료, 양하일~빈 컨테이너 반납일 선사 통합 D&D), PNC 2026 요율표의 '최고 구간 요율을 전 기간에' 규칙과 15일 = 500,500원·14일 = 318,500원 계산, 오전 8시 양하 기준, BNCT 일괄 적용 공지와 HJNC 2026 요율 비교, 두 시계를 합친 계산 예시, D/O 조건과 반출·반납 일정 관리, 화주 안내 문구, 포워더 체크리스트." },
    { id: 'ch-air-storage', tag: "항공보관료", level: 3, title: "인천공항 보관료: 종가료·종량료 — 두 요금을 더하는 구조, 무료 시간과 자정 규칙, 고가 특수화물 계산", short: "인천공항 화물 보관료 계산", summary: "인천공항 수입화물 보관료(창고료)가 종가액(과세가격 + 관세 기준)과 종량액(중량 기준)을 합산하는 구조와 '기본요율 + 할증요율 × 보관일수' 계산법, 대한항공 화물터미널·아시아나에어포트(AAP) C터미널·스위스포트코리아의 공개 요율과 최저 금액, 특수·귀중화물 50% 할증과 터미널별로 다른 무료 시간(12시간·24시간·없음), 공개 계산기로 확인한 보관일수 계산(무료 시간 미만 기준, 날짜 차이 최소 1일, 10일 계단)을 정리합니다. 10억 원·500kg 특수화물을 13시간에 출고한 사례(보관료 2,406,750원 중 약 98%가 종가, THC 81,555원 별도), 같은 청구서의 THC·특송 심야 할증·보류화물 기준, 보세창고 고시 제16조와 관세법 제172조, 하루 치를 피하는 포워더 체크리스트도 다룹니다. 모두 2026년 10월 11일 확인 기준입니다." },
    { id: 'ch-netting', checked: '2026-10-23', tag: "외환정산", level: 3, title: "해외 파트너와 운임 정산 — SOA 상계·제3자 지급과 외국환거래법 신고", short: "해외 파트너 정산과 외환 신고", summary: "해외 파트너와 SOA로 차액만 정산하는 상계, 다른 회사 계좌로 보내는 제3자 지급의 외국환거래규정상 신고 기준(미화 5천불, 외국환은행·한국은행 구분, 1개월 사후 보고)과 상호계산, 과태료·형벌, 관세청 검사 범위, SOA를 신고 요건에 맞추는 순서를 정리합니다." },
    { id: 'ch-cass', checked: '2026-10-28', tag: "항공정산", level: 3, title: "항공 운임 정산(CASS)과 항공사 크레딧 — 정산 구조, IATA 대리점 인가·보증, 한국 송금일, 선불·착불, 청구 이의와 불이행", short: "항공 운임 정산(CASS)", summary: "포워더가 AWB를 실행해 항공사에 화물을 넘기는 순간 생기는 항공사 운임 채무가 IATA CASS로 정산되는 구조를 공정거래위원회 의결서, 인도·EU 경쟁당국 결정, 미국 판결, 업계 언론·협회 자료로 정리합니다. 정산 은행이 포워더별 청구서를 만들고 항공사별로 나눠 입금하는 방식, IATA 화물대리점 인가 절차와 2022년 재무 보증 강화 논란, 2010년 공정위 의결서가 적은 한국 송금일(1일~15일분은 다음 달 15일, 16일~말일분은 다음 달 말일), 선불·착불과 포워더끼리의 착불 거래를 정리합니다. CASSLink 이의와 상업적 분쟁 때 불이행 선언의 보류·철회, 이상 통지와 불이행(default)의 결과, 착불 운임과 몬트리올 협약·상법, CASS 밖 항공사·항공운송총대리점(GSA)과의 정산, 2026년 7월 Direct AWB 개정, AWB 단위 내부 대사까지 모두 금액 없이 다룹니다." },
    { id: 'ch-partner', checked: '2026-11-03', tag: "파트너계약", level: 3, title: "해외 파트너(에이전트) 계약과 이익 배분 — 대리점 계약, 노미네이션 화물, Profit Share, 신용 한도와 연체, 고객 비유인, 해지", short: "해외 파트너 계약과 이익 배분", summary: "포워더끼리 맺는 상호 대리·독점·네트워크·일회성 관계, Routing Order(R/O)로 시작하는 노미네이션 화물과 프리핸드 화물의 돈 흐름(노미네이션은 핸들링 피만 받는 경우가 많음), 이익 배분(Profit Share)에서 원가를 무엇으로 보고 무엇을 먼저 빼는지(가상 숫자 예시)를 정리합니다. 도착지 인도 통제와 화물 방치 조항을 포함한 계약서 점검표, 신규 부킹 중지와 화물 보류의 차이, 1년 시효와 잔액 확인, 독립된 계약자 문구와 상법 대리상 쟁점, 준거법·중재, 2026년 2월 개정된 부가가치세법 시행령의 운송주선업자 간 국제운송용역 영세율, 파트너가 부도났을 때 화물 단계별로 할 일을 다룹니다." }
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
    { title: "운임 계산과 견적", sub: "견적서 읽기 · 정기선 서비스·얼라이언스 · 스페이스 계약(S/C·BSA) · 해상 할증료 · 항공 운임 중량 · LCL 운임톤 · 물류 탄소 배출량 계산", docs: ["ch-quote", "ch-liner", "ch-space", "ch-surcharges", "ch-air-weight", "ch-lcl", "ch-carbon"] },
    { title: "부대비용·D&D·보관료", sub: "해상 부대비용 지도 · DEM·DET · 부산 터미널 보관료 · 인천공항 보관료", docs: ["ch-sea-charges", "ch-dnd", "ch-korea-storage", "ch-air-storage"] },
    { title: "해외 파트너와 정산", sub: "파트너 계약과 이익 배분 · SOA 상계 · 제3자 지급 · 외국환거래법 신고 · 항공 운임 정산(CASS)", docs: ["ch-partner", "ch-netting", "ch-cass"] }
  ];
  // 질문으로 찾기: 법령 이름을 몰라도 궁금한 것에서 문서를 찾아가게 한다.
  const STAGES = [
    { name: "화주가 운송 탄소 배출량을 달라고 해요", ids: ["ch-carbon"] },
    { name: "견적서와 인보이스가 왜 다르죠", ids: ["ch-quote"] },
    { name: "왜 직항이 아니고 환적을 하나요", ids: ["ch-liner"] },
    { name: "배가 결항됐다는데 다음 배는 언제예요", ids: ["ch-liner", "ch-space"] },
    { name: "같은 배인데 선사마다 이름이 달라요", ids: ["ch-liner"] },
    { name: "선사와 연간 계약(S/C)·항공 블록을 맺으려 해요", ids: ["ch-space"] },
    { name: "배가 롤오버됐는데 비용은 누가 내나요", ids: ["ch-space", "ch-dnd"] },
    { name: "해외 파트너와 Profit Share 계약을 맺어요", ids: ["ch-partner"] },
    { name: "해외 파트너가 연락이 끊겼어요", ids: ["ch-partner", "ch-netting"] },
    { name: "할증료는 왜 이렇게 많아졌나요", ids: ["ch-surcharges"] },
    { name: "항공 운임 중량은 어떻게 계산하나요", ids: ["ch-air-weight"] },
    { name: "LCL 운임톤(R/T)은 어떻게 세나요", ids: ["ch-lcl"] },
    { name: "THC와 부두사용료는 누가 받는 돈인가요", ids: ["ch-sea-charges"] },
    { name: "DEM과 DET는 어떻게 다른가요", ids: ["ch-dnd"] },
    { name: "부산에서 보관료와 Demurrage가 따로 나왔어요", ids: ["ch-korea-storage", "ch-dnd"] },
    { name: "공항에서 몇 시간 늦었는데 보관료가 크게 나왔어요", ids: ["ch-air-storage"] },
    { name: "Detention·보관료는 누가 내야 하나요", ids: ["ch-dnd"] }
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
    view.innerHTML = `<div class="lib-head"><div class="lib-head-row"><div class="lib-intro-copy"><h2>같은 이름의 비용, 선사·터미널·나라마다 계산이 다르다</h2><p>THC, 부두사용료, Demurrage·Detention, 터미널·공항 보관료는 이름이 같아도 누가 받는지, 언제부터 세는지, 어떤 요율을 곱하는지가 회사와 나라마다 다릅니다. 1장은 견적서를 읽고 해상 할증료·항공 운임 중량·LCL 운임톤을 계산하는 법, 2장은 부대비용 지도와 Demurrage·Detention, 부산·인천공항 보관료, 3장은 해외 파트너와의 운임 상계·제3자 지급과 외국환거래법 신고를 다룹니다. 한국 판결과 미국 FMC·영국 사례 12건은 사고 사례 모음에 따로 모았습니다.</p><a class="lib-summary-button" href="${link('ch-quote')}">견적서 읽는 법부터 →</a></div><div class="lib-notice"><b>이 자료의 범위와 출처</b><p>${lines('해운법과 해양수산부 고시, 미국 FMC 규정, 선사·터미널·공항 화물터미널의 공개 요율표, 법원 판결과 FMC 결정문을 바탕으로 정리했습니다. 요율은 확인한 날짜를 함께 적었고 자주 바뀝니다. 요율표 전체는 옮기지 않고 계산에 필요한 값만 인용했습니다. 회사 이름은 비교를 위한 예시입니다. 해설은 AI가 작성했으며 전문가가 검토한 것이 아닙니다.')}</p></div></div></div>
      ${official}
      ${stagePath()}
      ${sections}`;
    makeFoldable(view);
  }
  // 첫 화면 구간 접기. 펼친 상태는 같은 탭 안에서만 기억한다.
  const FOLD_KEY = 'logisticsLibrary.charges.open';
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
  const CHECKED = '2026-10-14';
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
    const head = `<nav class="lib-crumb"><a href="${home}">← Charges · 부대비용</a></nav>`;
    const title = `<span class="lib-doc-head"><span class="lib-tag">${esc(doc.tag)}</span>${levelBadge(doc)}</span><h1 class="lib-doc-title">${esc(doc.title)}</h1><p class="lib-checked">자료 확인 ${doc.checked || CHECKED} · 요율과 규정은 자주 바뀌니 실제 업무는 최신 요율표와 선사·터미널 안내를 확인하세요.</p>`;
    view.innerHTML = `${head}<article class="lib-article">${title}<p class="lib-loading">불러오는 중…</p></article>`;
    let html;
    try {
      const response = await fetch(`/ch-docs/${doc.id}.html?v=${DOCS_VERSION}`);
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
      `<p class="lib-disclaimer">이 문서는 AI가 공개 자료를 읽고 작성한 참고 자료이며 전문가가 검토한 것이 아닙니다. 실제 청구 금액은 운송계약과 선사·터미널·창고의 최신 요율표를 따르며, 중요한 결정은 해당 회사와 확인하세요.</p>${pager(doc)}`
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
      document.title = `${doc.title} · Charges · 부대비용 · Logistics Library`;
      setCanonical(`${BASE}/${doc.id}`);
    } else {
      renderList(view);
      document.title = '부대비용·DEM/DET·보관료 해상과 항공 · Logistics Library';
      setCanonical(BASE);
    }
  }
  show();
})();
