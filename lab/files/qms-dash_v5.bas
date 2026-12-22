Attribute VB_Name = "QmsDash"
Option Explicit
' QMS 대시보드 (2026-12-22, v5)
' 현상×원인 표 모듈(QmsCross)과 따로 쓰는 모듈. 이 모듈만 있어도 돌아간다 (공통 함수는 이 안에 따로 들어 있음).
' 실행: Alt+F8 → MakeQmsDashboard. ScreenUpdateFalse·ScreenUpdateTrue는 다른 모듈에 있어야 한다.
' raw 머리는 이름으로 찾는다 (열 추가·삭제·순서 변경 무관). 없는 열은 그 카드·표만 빠지고 맨 위 기준 줄에 '없는 열'로 적힌다.
' raw 시트는 QmsCross가 마지막에 표를 만든 시트(숨은 이름 QmsCrossRaw)를 먼저 쓰고, 없으면 지금 시트부터 찾는다.

Private Const OCC_SHEET As String = "현상체계"
Private Const CAU_SHEET As String = "원인체계"
Private Const OUT_SHEET As String = "현상×원인"
Private Const NA_KEY As String = "(읽지 못함)"
Private Const EX_PREFIX As String = "추출 "
Private Const FONT_KO As String = "맑은 고딕"      ' 한글
Private Const FONT_EN As String = "Arial Narrow"   ' 영어·숫자
Private Const DASH_SHEET As String = "대시보드"
Private Const DASH_OT_NAME As String = "QmsDashOT"   ' 숨은 이름: 정시성 포함 여부
Private Const BTN_DR As String = "btnQdRefresh"
Private Const BTN_DO As String = "btnQdOnTime"

' ── raw 머리 이름: 열 순서·위치는 상관없고 이름으로 찾는다. 이름이 바뀌면 여기만 고치면 된다.
'    여러 개면 | 로 구분 (앞에 있는 것부터 찾음). 대소문자·공백·기호( . ( ) / _ 등)는 무시하고 비교한다.
Private Const H_OCC As String = "Occurence|Occurrence"
Private Const H_CAUSE As String = "Cause"
Private Const H_KEY As String = "Irre. No."
Private Const H_YEAR As String = "Year"
Private Const H_MONTH As String = "Month"
Private Const H_REGDATE As String = "Registration Date(Irre.)"
Private Const H_LOSS As String = "Actual Loss Amt(USD)"
Private Const H_PAY As String = "Actual Loss Cost(Pay)USD"
Private Const H_COLL As String = "Actual Loss Cost(Collect)USD"
Private Const H_CLOSE As String = "Close Y/N"
Private Const H_RESP As String = "Resp. Group"
Private Const H_AREA As String = "Reg Dept Area|Registrant Nation"
Private Const H_MODE As String = "Mode"
Private Const H_LANE As String = "LaneCust_Key"

Private Type Tax
    codes As Collection      ' 항목 코드 (시트 순서)
    groups As Collection     ' 대분류 (나온 순서)
    grp As Object            ' 코드 → 대분류
    nme As Object            ' 코드 → 항목
    look As Object           ' 대문자 코드·항목·항목 (Eng) → 코드
End Type

Private WB As Workbook

' ===== v4: 대시보드 시트 =====
' Alt+F8 → MakeQmsDashboard. '대시보드' 시트를 새로 만든다(있으면 지우고 다시).
' B1 [새로 고침] 다시 만들기, D1 [정시성 포함/제외] 바꾸고 다시 만들기 (처음은 제외)
' 금액: 순손실 = Actual Loss Amt(USD) (= 당사 지불 - 당사 회수), 당사 지불 = Actual Loss Cost(Pay)USD, 당사 회수 = Actual Loss Cost(Collect)USD

Public Sub MakeQmsDashboard()
    Dim msg As String
    msg = BuildDash()
    If Left$(msg, 1) = "!" Then MsgBox Mid$(msg, 2), vbExclamation Else MsgBox msg, vbInformation
End Sub

Public Sub RefreshQmsDashboard()
    Dim msg As String
    msg = BuildDash()
    If Left$(msg, 1) = "!" Then MsgBox Mid$(msg, 2), vbExclamation
End Sub

Public Sub ToggleDashOnTime()
    Dim msg As String
    Set WB = ActiveWorkbook
    SetFlag DASH_OT_NAME, Not GetFlag(DASH_OT_NAME)
    msg = BuildDash()
    If Left$(msg, 1) = "!" Then MsgBox Mid$(msg, 2), vbExclamation
End Sub

' 정시성 포함 여부를 정하고 다시 만든다 (대화상자 없음)
Public Function SetDashOnTime(ByVal incOT As Boolean) As String
    Set WB = ActiveWorkbook
    SetFlag DASH_OT_NAME, incOT
    SetDashOnTime = BuildDash()
End Function

' 대화상자 없이 결과 문구를 돌려준다 (앞이 "!"면 실패)
Public Function BuildDash() As String
    ScreenUpdateFalse
    On Error GoTo Fail
    BuildDash = DashCore()
    ScreenUpdateTrue
    Exit Function
Fail:
    BuildDash = "!실행 중 오류: " & Err.Description
    ScreenUpdateTrue
End Function

Private Function DashCore() As String
    Dim taxO As Tax, taxC As Tax, raw As Worksheet, hr As Long, cO As Long, cC As Long, cK As Long, nm As String
    Set WB = ActiveWorkbook
    If Not ReadTax(OCC_SHEET, taxO) Then DashCore = "!" & OCC_SHEET & " 시트를 찾지 못했습니다.": Exit Function
    If Not ReadTax(CAU_SHEET, taxC) Then DashCore = "!" & CAU_SHEET & " 시트를 찾지 못했습니다.": Exit Function
    nm = RawName()
    If Len(nm) > 0 Then
        On Error Resume Next
        Set raw = WB.Worksheets(nm)
        On Error GoTo 0
    End If
    If Not raw Is Nothing Then
        If Not HeaderOf(raw, hr, cO, cC, cK) Then Set raw = Nothing
    End If
    If raw Is Nothing Then
        If Not FindRaw(raw, hr, cO, cC, cK) Then DashCore = "!raw 시트를 찾지 못했습니다.": Exit Function
    End If

    ' --- 열 찾기 (없으면 0) ---
    Dim colY As Long, colM As Long, colRD As Long, colLoss As Long, colPay As Long, colColl As Long
    Dim colClose As Long, colResp As Long, colArea As Long, colMode As Long, colLane As Long
    Dim missing As String
    colY = ColOf(raw, hr, H_YEAR, missing): colM = ColOf(raw, hr, H_MONTH, missing)
    colRD = ColOf(raw, hr, H_REGDATE, missing)
    colLoss = ColOf(raw, hr, H_LOSS, missing)
    colPay = ColOf(raw, hr, H_PAY, missing)
    colColl = ColOf(raw, hr, H_COLL, missing)
    colClose = ColOf(raw, hr, H_CLOSE, missing)
    colResp = ColOf(raw, hr, H_RESP, missing)
    colArea = ColOf(raw, hr, H_AREA, missing)
    colMode = ColOf(raw, hr, H_MODE, missing)
    colLane = ColOf(raw, hr, H_LANE, missing)
    If cK = 0 Then missing = missing & IIf(Len(missing) > 0, ", ", "") & Split(H_KEY, "|")(0)

    Dim endR As Long, t As Long
    endR = raw.Cells(raw.Rows.Count, cO).End(xlUp).Row
    t = raw.Cells(raw.Rows.Count, cC).End(xlUp).Row
    If t > endR Then endR = t
    If cK > 0 Then
        t = raw.Cells(raw.Rows.Count, cK).End(xlUp).Row
        If t > endR Then endR = t
    End If
    If endR <= hr Then DashCore = "!" & raw.Name & " 시트에 데이터가 없습니다.": Exit Function
    Dim vO As Variant, vC As Variant, vK As Variant, vY As Variant, vM As Variant, vRD As Variant, vLoss As Variant
    Dim vPay As Variant, vColl As Variant, vClose As Variant, vResp As Variant, vArea As Variant, vMode As Variant, vLane As Variant
    vO = ColVals(raw, hr + 1, endR, cO): vC = ColVals(raw, hr + 1, endR, cC)
    If cK > 0 Then vK = ColVals(raw, hr + 1, endR, cK)
    If colY > 0 Then vY = ColVals(raw, hr + 1, endR, colY)
    If colM > 0 Then vM = ColVals(raw, hr + 1, endR, colM)
    If colRD > 0 Then vRD = ColVals(raw, hr + 1, endR, colRD)
    If colLoss > 0 Then vLoss = ColVals(raw, hr + 1, endR, colLoss)
    If colPay > 0 Then vPay = ColVals(raw, hr + 1, endR, colPay)
    If colColl > 0 Then vColl = ColVals(raw, hr + 1, endR, colColl)
    If colClose > 0 Then vClose = ColVals(raw, hr + 1, endR, colClose)
    If colResp > 0 Then vResp = ColVals(raw, hr + 1, endR, colResp)
    If colArea > 0 Then vArea = ColVals(raw, hr + 1, endR, colArea)
    If colMode > 0 Then vMode = ColVals(raw, hr + 1, endR, colMode)
    If colLane > 0 Then vLane = ColVals(raw, hr + 1, endR, colLane)

    ' --- 집계 ---
    Dim incOT As Boolean, isOT As Boolean
    incOT = GetFlag(DASH_OT_NAME)
    Dim dOn As Object, dOl As Object, dCn As Object, dCl As Object, dRn As Object, dRl As Object, dAn As Object, dAl As Object
    Dim dMn As Object, dMl As Object, dXn As Object, dXl As Object, dLn As Object, dLl As Object, dMon As Object, dMonL As Object, dMonths As Object
    Set dOn = NewDict(): Set dOl = NewDict(): Set dCn = NewDict(): Set dCl = NewDict()
    Set dRn = NewDict(): Set dRl = NewDict(): Set dAn = NewDict(): Set dAl = NewDict()
    Set dMn = NewDict(): Set dMl = NewDict(): Set dXn = NewDict(): Set dXl = NewDict()
    Set dLn = NewDict(): Set dLl = NewDict(): Set dMon = NewDict(): Set dMonL = NewDict(): Set dMonths = NewDict()
    Dim i As Long, n As Long, nAll As Long, nNon As Long, nClose As Long
    Dim so As String, sc As String, ko As String, kc As String, oGrp As String, cGrp As String, mk As String, lk As String
    Dim lo As Double, tLoss As Double, tPay As Double, tColl As Double, yv As Variant, mv As Variant, dv As Variant
    For i = 1 To UBound(vO, 1)
        so = S(vO(i, 1)): sc = S(vC(i, 1))
        If cK > 0 Then
            If Len(S(vK(i, 1))) = 0 Then GoTo NextD
        ElseIf Len(so) = 0 And Len(sc) = 0 Then
            GoTo NextD
        End If
        nAll = nAll + 1
        ko = Resolve(so, taxO): kc = Resolve(sc, taxC)
        If ko = NA_KEY Then oGrp = NA_KEY Else oGrp = taxO.grp(ko)
        If kc = NA_KEY Then cGrp = NA_KEY Else cGrp = taxC.grp(kc)
        isOT = (InStr(oGrp, "정시성") > 0)
        If Not isOT Then nNon = nNon + 1
        If isOT And Not incOT Then GoTo NextD
        n = n + 1
        lo = 0
        If colLoss > 0 Then lo = Num(vLoss(i, 1))
        tLoss = tLoss + lo
        If colPay > 0 Then tPay = tPay + Num(vPay(i, 1))
        If colColl > 0 Then tColl = tColl + Num(vColl(i, 1))
        If colClose > 0 Then
            If UCase$(S(vClose(i, 1))) = "Y" Then nClose = nClose + 1
        End If
        yv = Empty: mv = Empty: dv = Empty
        If colY > 0 Then yv = vY(i, 1)
        If colM > 0 Then mv = vM(i, 1)
        If colRD > 0 Then dv = vRD(i, 1)
        mk = MonthKey(yv, mv, dv)
        dMonths(mk) = 1
        dMon(mk & "|" & oGrp) = dMon(mk & "|" & oGrp) + 1
        dMonL(mk) = dMonL(mk) + lo
        AddTo dOn, dOl, oGrp, lo
        AddTo dCn, dCl, cGrp, lo
        AddTo dXn, dXl, ko & "|" & kc, lo
        If colResp > 0 Then AddTo dRn, dRl, Blank(S(vResp(i, 1))), lo
        If colArea > 0 Then AddTo dAn, dAl, Blank(S(vArea(i, 1))), lo
        If colMode > 0 Then AddTo dMn, dMl, Blank(S(vMode(i, 1))), lo
        If colLane > 0 Then
            lk = S(vLane(i, 1))
            If Len(lk) > 0 Then AddTo dLn, dLl, lk, lo
        End If
NextD:
    Next
    If nAll = 0 Then DashCore = "!" & raw.Name & " 시트에 데이터가 없습니다.": Exit Function
    If n = 0 Then DashCore = "!정시성을 빼면 남는 건이 없습니다. [정시성 포함하기]로 보세요.": Exit Function

    ' --- 시트 ---
    Dim ws As Worksheet, prev As Worksheet
    On Error Resume Next
    Set ws = WB.Worksheets(DASH_SHEET)
    Set prev = WB.Worksheets(OUT_SHEET)
    On Error GoTo 0
    If Not ws Is Nothing Then
        Application.DisplayAlerts = False: ws.Delete: Application.DisplayAlerts = True
    End If
    If prev Is Nothing Then Set prev = WB.Worksheets(WB.Worksheets.Count)
    Set ws = WB.Worksheets.Add(After:=prev)
    ws.Name = DASH_SHEET
    ws.Cells.Font.Name = FONT_EN
    ws.Cells.Font.Size = 10
    ws.Cells.VerticalAlignment = xlCenter
    ws.Columns(1).ColumnWidth = 2
    ws.Range(ws.Columns(2), ws.Columns(13)).ColumnWidth = 12
    ws.Columns(14).ColumnWidth = 2
    ws.Rows(1).RowHeight = 34

    Dim hasLoss As Boolean, basis As String, mks As Variant
    hasLoss = (colLoss > 0)
    mks = SortedAsc(dMonths)
    basis = "기준: " & raw.Name & " 시트 · " & mks(0) & " ~ " & mks(UBound(mks)) & " · " & IIf(incOT, "정시성 포함", "정시성 제외") & " " & Format$(n, "#,##0") & "건"
    If Len(missing) > 0 Then basis = basis & " · 없는 열: " & missing
    ws.Cells(1, 6).Value = basis
    ws.Cells(1, 6).Font.Color = RGB(102, 102, 102)

    ' KPI (카드 6개)
    Dim r As Long
    r = 3
    Tile ws, r, 2, "전체 건수", nAll, "#,##0", "raw 시트 전체"
    Tile ws, r, 4, "정시성 제외 건수", nNon, "#,##0", "전체의 " & Format$(nNon / nAll, "0.0%")
    If hasLoss Then
        Tile ws, r, 6, "순손실 (USD)", tLoss, "#,##0", "지불 - 회수, " & IIf(incOT, "정시성 포함", "정시성 제외")
    Else
        Tile ws, r, 6, "순손실 (USD)", "열 없음", "", "Actual Loss Amt(USD)"
    End If
    If colPay > 0 Then
        Tile ws, r, 8, "당사 지불 (USD)", tPay, "#,##0", "회수 전 지불 금액"
    Else
        Tile ws, r, 8, "당사 지불 (USD)", "열 없음", "", "Actual Loss Cost(Pay)USD"
    End If
    If colColl > 0 Then
        Tile ws, r, 10, "당사 회수 (USD)", tColl, "#,##0", IIf(tPay > 0, "회수율 " & Format$(tColl / IIf(tPay = 0, 1, tPay), "0.0%"), "")
    Else
        Tile ws, r, 10, "당사 회수 (USD)", "열 없음", "", "Actual Loss Cost(Collect)USD"
    End If
    If colClose > 0 And n > 0 Then
        Tile ws, r, 12, "종결률", nClose / n, "0.0%", "종결 " & Format$(nClose, "#,##0") & " / " & Format$(n, "#,##0") & "건"
    Else
        Tile ws, r, 12, "종결률", "열 없음", "", "Close Y/N"
    End If

    ' 월별 추이 (스플릿: 왼쪽 건수 누적 막대, 오른쪽 순손실 선)
    r = 8
    DashHead ws, r, "월별 추이"
    Dim m0 As Long, nm0 As Long, g As Variant, gi As Long, j As Long, hc As Long, gl As Object
    Set gl = NewDict()                       ' 실제로 나온 현상 대분류 (체계 순서)
    For Each g In taxO.groups
        If dOn.Exists(CStr(g)) Then gl(CStr(g)) = gl.Count
    Next
    If dOn.Exists(NA_KEY) Then gl(NA_KEY) = gl.Count
    m0 = 0
    If UBound(mks) + 1 > 36 Then m0 = UBound(mks) + 1 - 36      ' 최근 36개월만 그림
    nm0 = UBound(mks) + 1 - m0
    hc = 30                                   ' 그림 데이터는 숨은 AD열부터
    ws.Range(ws.Cells(1, hc), ws.Cells(nm0 + 1, hc)).NumberFormat = "@"
    j = 0
    For Each g In gl.Keys
        j = j + 1
        ws.Cells(1, hc + j).Value = g
    Next
    For i = m0 To UBound(mks)
        ws.Cells(i - m0 + 2, hc).Value = mks(i)
        j = 0
        For Each g In gl.Keys
            j = j + 1
            ws.Cells(i - m0 + 2, hc + j).Value = dMon(mks(i) & "|" & g) + 0
        Next
        ws.Cells(i - m0 + 2, hc + gl.Count + 2).Value = mks(i)
        ws.Cells(i - m0 + 2, hc + gl.Count + 3).Value = dMonL(mks(i)) + 0
    Next
    ws.Range(ws.Cells(1, hc + gl.Count + 2), ws.Cells(nm0 + 1, hc + gl.Count + 2)).NumberFormat = "@"
    ws.Cells(1, hc + gl.Count + 3).Value = "순손실"
    Dim chObj As Object, sr As Object, k As Long
    For k = 9 To 24
        ws.Rows(k).RowHeight = 18
    Next
    Set chObj = ws.ChartObjects.Add(ws.Cells(9, 2).Left, ws.Cells(9, 2).Top, ws.Cells(9, 8).Left - ws.Cells(9, 2).Left - 8, ws.Cells(25, 2).Top - ws.Cells(9, 2).Top)
    chObj.Chart.ChartType = xlColumnStacked
    chObj.Chart.SetSourceData Source:=ws.Range(ws.Cells(1, hc), ws.Cells(nm0 + 1, hc + gl.Count)), PlotBy:=xlColumns
    chObj.Chart.PlotVisibleOnly = False
    StyleChart chObj.Chart, "월별 건수 (현상 대분류별)"
    chObj.Chart.ChartGroups(1).GapWidth = 60
    j = 0
    For Each g In gl.Keys
        j = j + 1
        Set sr = chObj.Chart.SeriesCollection(j)
        sr.Format.Fill.ForeColor.RGB = GroupColor(taxO, CStr(g))
        sr.Format.Line.Visible = True
        sr.Format.Line.ForeColor.RGB = RGB(255, 255, 255)
        sr.Format.Line.Weight = 0.75
    Next
    chObj.Chart.HasLegend = True
    chObj.Chart.Legend.Position = xlLegendPositionBottom
    chObj.Chart.Legend.Font.Size = 9
    chObj.Chart.Legend.Font.Color = RGB(102, 102, 102)
    If hasLoss Then
        Set chObj = ws.ChartObjects.Add(ws.Cells(9, 8).Left + 8, ws.Cells(9, 8).Top, ws.Cells(9, 14).Left - ws.Cells(9, 8).Left - 8, ws.Cells(25, 2).Top - ws.Cells(9, 2).Top)
        chObj.Chart.ChartType = xlLine
        chObj.Chart.SetSourceData Source:=ws.Range(ws.Cells(1, hc + gl.Count + 2), ws.Cells(nm0 + 1, hc + gl.Count + 3)), PlotBy:=xlColumns
        chObj.Chart.PlotVisibleOnly = False
        StyleChart chObj.Chart, "월별 순손실 (USD)"
        chObj.Chart.HasLegend = False
        Set sr = chObj.Chart.SeriesCollection(1)
        sr.Format.Line.ForeColor.RGB = RGB(37, 125, 224)
        sr.Format.Line.Weight = 2
        sr.MarkerStyle = xlMarkerStyleCircle
        sr.MarkerSize = 4
        sr.MarkerBackgroundColor = RGB(37, 125, 224)
        sr.MarkerForegroundColor = RGB(255, 255, 255)
    End If
    ws.Range(ws.Columns(hc), ws.Columns(hc + gl.Count + 3)).EntireColumn.Hidden = True

    ' 현상 대분류 · 원인 대분류 (표 + 데이터 막대)
    Dim mt As String, ks As Variant, r1 As Long, r2 As Long, r3 As Long
    mt = IIf(hasLoss, "NRLA", "NR")
    r = 27
    DashHead ws, r - 1, "현상 대분류 · 원인 대분류"
    ks = GroupKeys(taxO, dOn)
    r1 = DimTable(ws, r, 2, 2, mt, "현상 대분류", "현상 대분류", ks, dOn, dOl, n, tLoss)
    ks = GroupKeys(taxC, dCn)
    r2 = DimTable(ws, r, 8, 2, mt, "원인 대분류", "원인 대분류", ks, dCn, dCl, n, tLoss)
    r = IIf(r1 > r2, r1, r2) + 2

    ' 귀책 · 지역 · 운송 모드 (상위 8 + 기타)
    DashHead ws, r, "귀책 · 지역 · 운송 모드"
    r = r + 1
    mt = IIf(hasLoss, "NL", "NR")
    r1 = r: r2 = r: r3 = r
    If colResp > 0 Then ks = TopWithOther(dRn, dRl, 8): r1 = DimTable(ws, r, 2, 2, mt, "귀책 (Resp. Group)", "귀책", ks, dRn, dRl, n, tLoss)
    If colArea > 0 Then ks = TopWithOther(dAn, dAl, 8): r2 = DimTable(ws, r, 6, 2, mt, "지역 (" & S(raw.Cells(hr, colArea).Value) & ")", "지역", ks, dAn, dAl, n, tLoss)
    If colMode > 0 Then ks = TopWithOther(dMn, dMl, 8): r3 = DimTable(ws, r, 10, 2, mt, "운송 모드 (Mode)", "Mode", ks, dMn, dMl, n, tLoss)
    r = r1
    If r2 > r Then r = r2
    If r3 > r Then r = r3
    r = r + 2

    ' 상위 현상 × 원인 조합 15
    DashHead ws, r, "상위 현상 × 원인 조합 (건수 상위 15)"
    r = r + 1
    ks = TopKeys(dXn, 15)
    PutCell ws, r, 2, 1, "순위": PutCell ws, r, 3, 3, "현상 항목": PutCell ws, r, 6, 4, "원인 항목"
    PutCell ws, r, 10, 1, "건수": PutCell ws, r, 11, 1, "비율"
    If hasLoss Then PutCell ws, r, 12, 1, "순손실 (USD)": PutCell ws, r, 13, 1, "건당 순손실"
    r1 = r
    For i = 0 To UBound(ks)
        r = r + 1
        PutCell ws, r, 2, 1, i + 1
        PutCell ws, r, 3, 3, CodeLabel2(Split(ks(i), "|")(0), taxO)
        PutCell ws, r, 6, 4, CodeLabel2(Split(ks(i), "|")(1), taxC)
        PutCell ws, r, 10, 1, dXn(ks(i)), "#,##0"
        PutCell ws, r, 11, 1, dXn(ks(i)) / n, "0.0%"
        If hasLoss Then
            PutCell ws, r, 12, 1, dXl(ks(i)), "#,##0"
            PutCell ws, r, 13, 1, dXl(ks(i)) / dXn(ks(i)), "#,##0"
        End If
    Next
    ws.Range(ws.Cells(r1 + 1, 2), ws.Cells(r, 2)).HorizontalAlignment = xlCenter
    TableStyle ws, r1, r, 2, 13
    If r > r1 Then
        AddBar ws.Range(ws.Cells(r1 + 1, 10), ws.Cells(r, 10)), RGB(132, 185, 243)
        If hasLoss Then AddBar ws.Range(ws.Cells(r1 + 1, 12), ws.Cells(r, 12)), RGB(250, 170, 130)
    End If
    r = r + 2

    ' 반복 발생 (같은 LaneCust_Key 2건 이상, 상위 10)
    If colLane > 0 Then
        DashHead ws, r, "반복 발생 (같은 LaneCust_Key 2건 이상, 건수 상위 10)"
        r = r + 1
        ks = TopKeys(dLn, 10)
        PutCell ws, r, 2, 1, "순위": PutCell ws, r, 3, 8, "LaneCust_Key": PutCell ws, r, 11, 1, "건수"
        If hasLoss Then PutCell ws, r, 12, 1, "순손실 (USD)": PutCell ws, r, 13, 1, "건당 순손실"
        r1 = r
        For i = 0 To UBound(ks)
            If dLn(ks(i)) < 2 Then Exit For
            r = r + 1
            PutCell ws, r, 2, 1, i + 1
            PutCell ws, r, 3, 8, ks(i)
            PutCell ws, r, 11, 1, dLn(ks(i)), "#,##0"
            If hasLoss Then
                PutCell ws, r, 12, 1, dLl(ks(i)), "#,##0"
                PutCell ws, r, 13, 1, dLl(ks(i)) / dLn(ks(i)), "#,##0"
            End If
        Next
        If r = r1 Then
            r = r + 1: PutCell ws, r, 2, 12, "2건 이상 반복된 키가 없습니다."
        Else
            ws.Range(ws.Cells(r1 + 1, 2), ws.Cells(r, 2)).HorizontalAlignment = xlCenter
            AddBar ws.Range(ws.Cells(r1 + 1, 11), ws.Cells(r, 11)), RGB(132, 185, 243)
        End If
        TableStyle ws, r1, r, 2, 13
    End If

    ApplyFonts ws.Range(ws.Cells(1, 2), ws.Cells(r + 1, 13))
    MakeDashButtons ws, incOT
    On Error Resume Next
    ws.Activate
    ActiveWindow.DisplayGridlines = False
    ActiveWindow.Zoom = 90
    ws.Range("A1").Select
    ActiveWindow.ScrollRow = 1
    On Error GoTo 0
    DashCore = DASH_SHEET & " 시트를 만들었습니다 (" & basis & ")."
End Function

' 표 하나: 제목 행, 머리 행, keys 순서대로 행, 합계 행. metrics: N 건수, R 비율, L 순손실, A 건당 순손실. 다음 행 번호를 돌려준다
Private Function DimTable(ws As Worksheet, ByVal r As Long, ByVal c As Long, ByVal nameSpan As Long, ByVal metrics As String, ByVal title As String, ByVal nameHead As String, ks As Variant, dn As Object, dl As Object, ByVal totN As Double, ByVal totL As Double) As Long
    Dim i As Long, j As Long, cc As Long, ch As String, rH As Long, rr As Long, nv As Double, lv As Double
    ws.Cells(r, c).Value = title
    ws.Cells(r, c).Font.Bold = True: ws.Cells(r, c).Font.Color = RGB(31, 56, 100)
    rH = r + 1
    PutCell ws, rH, c, nameSpan, nameHead
    For j = 1 To Len(metrics)
        ch = Mid$(metrics, j, 1)
        PutCell ws, rH, c + nameSpan + j - 1, 1, Choose(InStr("NRLA", ch), "건수", "비율", "순손실 (USD)", "건당 순손실")
    Next
    rr = rH
    For i = 0 To UBound(ks)
        rr = rr + 1
        nv = dn(ks(i)) + 0: lv = dl(ks(i)) + 0
        PutCell ws, rr, c, nameSpan, ks(i)
        ws.Cells(rr, c).IndentLevel = 1
        For j = 1 To Len(metrics)
            cc = c + nameSpan + j - 1
            Select Case Mid$(metrics, j, 1)
            Case "N": PutCell ws, rr, cc, 1, nv, "#,##0"
            Case "R": PutCell ws, rr, cc, 1, IIf(totN = 0, 0, nv / IIf(totN = 0, 1, totN)), "0.0%"
            Case "L": PutCell ws, rr, cc, 1, lv, "#,##0"
            Case "A": PutCell ws, rr, cc, 1, IIf(nv = 0, 0, lv / IIf(nv = 0, 1, nv)), "#,##0"
            End Select
        Next
    Next
    If rr > rH Then
        For j = 1 To Len(metrics)
            cc = c + nameSpan + j - 1
            If Mid$(metrics, j, 1) = "N" Then AddBar ws.Range(ws.Cells(rH + 1, cc), ws.Cells(rr, cc)), RGB(132, 185, 243)
            If Mid$(metrics, j, 1) = "L" Then AddBar ws.Range(ws.Cells(rH + 1, cc), ws.Cells(rr, cc)), RGB(250, 170, 130)
        Next
    End If
    rr = rr + 1                                   ' 합계 행
    PutCell ws, rr, c, nameSpan, "합계"
    ws.Cells(rr, c).IndentLevel = 1
    For j = 1 To Len(metrics)
        cc = c + nameSpan + j - 1
        Select Case Mid$(metrics, j, 1)
        Case "N": PutCell ws, rr, cc, 1, totN, "#,##0"
        Case "R": PutCell ws, rr, cc, 1, 1, "0.0%"
        Case "L": PutCell ws, rr, cc, 1, totL, "#,##0"
        Case "A": PutCell ws, rr, cc, 1, IIf(totN = 0, 0, totL / IIf(totN = 0, 1, totN)), "#,##0"
        End Select
    Next
    TableStyle ws, rH, rr, c, c + nameSpan + Len(metrics) - 1
    With ws.Range(ws.Cells(rr, c), ws.Cells(rr, c + nameSpan + Len(metrics) - 1))
        .Font.Bold = True: .Interior.Color = RGB(243, 246, 250)
    End With
    DimTable = rr
End Function

Private Sub Tile(ws As Worksheet, ByVal r As Long, ByVal c As Long, ByVal lab As String, ByVal v As Variant, ByVal fmt As String, ByVal subTxt As String)
    ws.Rows(r).RowHeight = 18: ws.Rows(r + 1).RowHeight = 20: ws.Rows(r + 2).RowHeight = 20: ws.Rows(r + 3).RowHeight = 16
    With ws.Range(ws.Cells(r, c), ws.Cells(r + 3, c + 1))
        .Interior.Color = RGB(243, 246, 250)
        .BorderAround LineStyle:=xlContinuous, Weight:=xlThin, Color:=RGB(221, 227, 234)
    End With
    PutCell ws, r, c, 2, lab
    With ws.Cells(r, c)
        .Font.Size = 9: .Font.Color = RGB(102, 102, 102): .IndentLevel = 1
    End With
    With ws.Range(ws.Cells(r + 1, c), ws.Cells(r + 2, c + 1))
        .Merge
        .HorizontalAlignment = xlCenter
        .Font.Size = 20: .Font.Bold = True: .Font.Color = RGB(31, 56, 100)
    End With
    If Len(fmt) > 0 Then ws.Cells(r + 1, c).NumberFormat = fmt
    ws.Cells(r + 1, c).Value = v
    PutCell ws, r + 3, c, 2, subTxt
    With ws.Cells(r + 3, c)
        .Font.Size = 8: .Font.Color = RGB(102, 102, 102): .IndentLevel = 1
    End With
End Sub

Private Sub DashHead(ws As Worksheet, ByVal r As Long, ByVal txt As String)
    ws.Rows(r).RowHeight = 26
    ws.Cells(r, 2).Value = txt
    With ws.Cells(r, 2).Font
        .Size = 12: .Bold = True: .Color = RGB(31, 56, 100)
    End With
    With ws.Range(ws.Cells(r, 2), ws.Cells(r, 13)).Borders(xlEdgeBottom)
        .LineStyle = xlContinuous: .Weight = xlMedium: .Color = RGB(31, 56, 100)
    End With
    ws.Cells(r, 2).VerticalAlignment = xlBottom
End Sub

Private Sub PutCell(ws As Worksheet, ByVal r As Long, ByVal c As Long, ByVal span As Long, ByVal v As Variant, Optional ByVal fmt As String = "")
    If span > 1 Then ws.Range(ws.Cells(r, c), ws.Cells(r, c + span - 1)).Merge
    If VarType(v) = vbString Then
        ws.Cells(r, c).NumberFormat = "@"
    ElseIf Len(fmt) > 0 Then
        ws.Cells(r, c).NumberFormat = fmt
    End If
    ws.Cells(r, c).Value = v
End Sub

Private Sub TableStyle(ws As Worksheet, ByVal rH As Long, ByVal r2 As Long, ByVal c1 As Long, ByVal c2 As Long)
    With ws.Range(ws.Cells(rH, c1), ws.Cells(rH, c2))
        .Interior.Color = RGB(226, 234, 244): .Font.Bold = True: .Font.Color = RGB(31, 56, 100)
        .HorizontalAlignment = xlCenter
    End With
    If r2 > rH + 1 Then
        With ws.Range(ws.Cells(rH + 1, c1), ws.Cells(r2, c2)).Borders(xlInsideHorizontal)
            .LineStyle = xlContinuous: .Color = RGB(231, 231, 231)
        End With
    End If
    If r2 > rH Then
        With ws.Range(ws.Cells(r2, c1), ws.Cells(r2, c2)).Borders(xlEdgeBottom)
            .LineStyle = xlContinuous: .Color = RGB(194, 194, 194)
        End With
    End If
End Sub

Private Sub AddBar(rng As Range, ByVal clr As Long)
    Dim db As Object
    Set db = rng.FormatConditions.AddDatabar
    db.BarColor.Color = clr
    db.BarFillType = 0          ' 단색
    db.BarBorder.Type = 0       ' 테두리 없음
End Sub

Private Sub StyleChart(ch As Object, ByVal title As String)
    ch.HasTitle = True
    ch.ChartTitle.Text = title
    With ch.ChartTitle.Font
        .Name = FONT_KO: .Size = 11: .Bold = True: .Color = RGB(25, 25, 25)
    End With
    ch.ChartArea.Border.LineStyle = xlNone
    ch.PlotArea.Format.Fill.Visible = False
    With ch.Axes(xlValue)
        .HasMajorGridlines = True
        .MajorGridlines.Border.Color = RGB(231, 231, 231)
        .Format.Line.Visible = False
        .TickLabels.NumberFormat = "#,##0"
        .TickLabels.Font.Name = FONT_EN: .TickLabels.Font.Size = 9: .TickLabels.Font.Color = RGB(102, 102, 102)
    End With
    With ch.Axes(xlCategory)
        .Format.Line.ForeColor.RGB = RGB(194, 194, 194)
        .TickLabels.Font.Name = FONT_EN: .TickLabels.Font.Size = 8: .TickLabels.Font.Color = RGB(102, 102, 102)
    End With
End Sub

Private Sub MakeDashButtons(ws As Worksheet, ByVal incOT As Boolean)
    Dim b As Object
    Set b = ws.Buttons.Add(ws.Cells(1, 2).Left + 2, ws.Cells(1, 2).Top + 4, ws.Cells(1, 4).Left - ws.Cells(1, 2).Left - 6, ws.Rows(1).RowHeight - 8)
    b.Name = BTN_DR: b.Caption = "새로 고침": b.OnAction = "RefreshQmsDashboard"
    b.Font.Name = FONT_KO: b.Font.Size = 9: b.Font.Bold = True: b.Placement = xlFreeFloating
    Set b = ws.Buttons.Add(ws.Cells(1, 4).Left + 2, ws.Cells(1, 4).Top + 4, ws.Cells(1, 6).Left - ws.Cells(1, 4).Left - 6, ws.Rows(1).RowHeight - 8)
    b.Name = BTN_DO: b.Caption = IIf(incOT, "정시성 제외하기", "정시성 포함하기"): b.OnAction = "ToggleDashOnTime"
    b.Font.Name = FONT_KO: b.Font.Size = 9: b.Font.Bold = True: b.Placement = xlFreeFloating
End Sub

' 현상 대분류 색: 체계 시트의 대분류 순서대로 고정 (필터로 개수가 바뀌어도 같은 색)
Private Function GroupColor(tx As Tax, ByVal g As String) As Long
    Dim pal As Variant, i As Long, x As Variant
    pal = Array(RGB(37, 125, 224), RGB(244, 114, 48), RGB(0, 184, 148), RGB(242, 166, 0), RGB(238, 127, 172), RGB(0, 138, 23), RGB(106, 76, 226), RGB(236, 70, 71))
    GroupColor = RGB(170, 170, 170)
    For Each x In tx.groups
        If x = g Then
            If i <= UBound(pal) Then GroupColor = pal(i)
            Exit Function
        End If
        i = i + 1
    Next
End Function

' 체계 순서대로, 실제로 나온 대분류만 (+ 읽지 못함)
Private Function GroupKeys(tx As Tax, dn As Object) As Variant
    Dim out() As String, n As Long, g As Variant
    ReDim out(0 To tx.groups.Count)
    For Each g In tx.groups
        If dn.Exists(CStr(g)) Then out(n) = g: n = n + 1
    Next
    If dn.Exists(NA_KEY) Then out(n) = NA_KEY: n = n + 1
    If n = 0 Then GroupKeys = Array(): Exit Function
    ReDim Preserve out(0 To n - 1)
    GroupKeys = out
End Function

' 건수 많은 순 topK개 (0이면 전부)
Private Function TopKeys(dn As Object, ByVal topK As Long) As Variant
    Dim ks() As String, i As Long, j As Long, t As String, k As Variant, n As Long
    If dn.Count = 0 Then TopKeys = Array(): Exit Function
    ReDim ks(0 To dn.Count - 1)
    For Each k In dn.Keys
        ks(n) = k: n = n + 1
    Next
    If topK <= 0 Or topK > n Then topK = n
    For i = 0 To topK - 1
        For j = i + 1 To n - 1
            If dn(ks(j)) > dn(ks(i)) Then t = ks(i): ks(i) = ks(j): ks(j) = t
        Next
    Next
    ReDim Preserve ks(0 To topK - 1)
    TopKeys = ks
End Function

' 상위 topK개 + 나머지는 (기타)로 합침
Private Function TopWithOther(dn As Object, dl As Object, ByVal topK As Long) As Variant
    Dim ks As Variant, out() As String, i As Long, k As Variant, keep As Object, restN As Double, restL As Double
    ks = TopKeys(dn, topK)
    If dn.Count <= topK Then TopWithOther = ks: Exit Function
    Set keep = NewDict()
    ReDim out(0 To UBound(ks) + 1)
    For i = 0 To UBound(ks)
        keep(ks(i)) = 1: out(i) = ks(i)
    Next
    For Each k In dn.Keys
        If Not keep.Exists(k) Then restN = restN + dn(k): restL = restL + dl(k)
    Next
    dn("(기타)") = restN: dl("(기타)") = restL
    out(UBound(out)) = "(기타)"
    TopWithOther = out
End Function

Private Function SortedAsc(d As Object) As Variant
    Dim a() As String, i As Long, j As Long, t As String, k As Variant, n As Long
    ReDim a(0 To d.Count - 1)
    For Each k In d.Keys
        a(n) = k: n = n + 1
    Next
    For i = 1 To n - 1
        t = a(i): j = i - 1
        Do While j >= 0
            If a(j) <= t Then Exit Do
            a(j + 1) = a(j): j = j - 1
        Loop
        a(j + 1) = t
    Next
    SortedAsc = a
End Function

Private Function CodeLabel2(ByVal cd As String, tx As Tax) As String
    If tx.nme.Exists(cd) Then CodeLabel2 = cd & " " & tx.nme(cd) Else CodeLabel2 = cd
End Function

Private Function NewDict() As Object
    Set NewDict = CreateObject("Scripting.Dictionary")
End Function

Private Sub AddTo(dn As Object, dl As Object, ByVal k As String, ByVal v As Double)
    dn(k) = dn(k) + 1
    dl(k) = dl(k) + v
End Sub

Private Function Blank(ByVal txt As String) As String
    If Len(txt) = 0 Then Blank = "(빈 칸)" Else Blank = txt
End Function

' 숫자로 읽기 (쉼표·문자열 숫자 허용, 못 읽으면 0)
Private Function Num(ByVal v As Variant) As Double
    Dim t As String
    If IsError(v) Or IsEmpty(v) Or IsNull(v) Then Exit Function
    If VarType(v) = vbString Then
        t = Replace(Trim$(v), ",", "")
        If Len(t) > 0 Then
            If IsNumeric(t) Then Num = CDbl(t)
        End If
    ElseIf IsNumeric(v) Then
        Num = CDbl(v)
    End If
End Function

' "2026-01" 꼴 월 키: Month가 2026-01 꼴이면 그대로, Year+Month 숫자면 합치고, 아니면 등록일에서
Private Function MonthKey(ByVal y As Variant, ByVal m As Variant, ByVal d As Variant) As String
    Dim ys As String, ms As String
    ys = S(y): ms = S(m)
    If ms Like "####-##*" Then MonthKey = Left$(ms, 7): Exit Function
    If Len(ys) >= 4 And Len(ms) > 0 Then
        If IsNumeric(ms) Then
            If Val(ms) >= 1 And Val(ms) <= 12 Then MonthKey = Left$(ys, 4) & "-" & Format$(Val(ms), "00"): Exit Function
        End If
    End If
    If VarType(d) = vbDate Then MonthKey = Format$(d, "yyyy-mm"): Exit Function
    ms = S(d)
    If ms Like "####[-./]##*" Then MonthKey = Left$(ms, 4) & "-" & Mid$(ms, 6, 2): Exit Function
    MonthKey = "(날짜 없음)"
End Function

' 머리 행 hr에서 열 찾기 (nms = "이름1|이름2"). 없으면 0을 돌려주고 missing에 첫 이름을 붙인다
Private Function ColOf(sh As Worksheet, ByVal hr As Long, ByVal nms As String, missing As String) As Long
    ColOf = HeadCol(sh, hr, sh.UsedRange.Column + sh.UsedRange.Columns.Count - 1, nms)
    If ColOf = 0 Then missing = missing & IIf(Len(missing) > 0, ", ", "") & Split(nms, "|")(0)
End Function

Private Function GetFlag(ByVal nm As String) As Boolean
    Dim t As String
    On Error Resume Next
    t = WB.Names(nm).RefersTo
    On Error GoTo 0
    GetFlag = (UCase$(t) = "=TRUE")
End Function

Private Sub SetFlag(ByVal nm As String, ByVal v As Boolean)
    On Error Resume Next
    WB.Names(nm).Delete
    On Error GoTo 0
    WB.Names.Add Name:=nm, RefersTo:=IIf(v, "=TRUE", "=FALSE"), Visible:=False
End Sub

' ===== 공통 함수 (QmsCross와 같은 내용, 이 모듈 전용 사본) =====

' 체계 시트 읽기: 1행 머리에서 대분류·코드·항목·항목 (Eng) 열을 찾는다 (공백은 무시)
Private Function ReadTax(ByVal nm As String, tx As Tax) As Boolean
    Dim ws As Worksheet, j As Long, hd As String, cG As Long, cK As Long, cN As Long, cE As Long
    Dim r As Long, lastR As Long, cd As String, g As String, k As String
    On Error Resume Next
    Set ws = WB.Worksheets(nm)
    On Error GoTo 0
    If ws Is Nothing Then Exit Function
    For j = 1 To ws.Cells(1, ws.Columns.Count).End(xlToLeft).Column
        hd = UCase$(Replace(S(ws.Cells(1, j).Value), " ", ""))
        If hd = "대분류" And cG = 0 Then cG = j
        If hd = "코드" And cK = 0 Then cK = j
        If hd = "항목" And cN = 0 Then cN = j
        If hd = "항목(ENG)" And cE = 0 Then cE = j
    Next
    If cG = 0 Or cK = 0 Or cN = 0 Then Exit Function
    Set tx.codes = New Collection: Set tx.groups = New Collection
    Set tx.grp = CreateObject("Scripting.Dictionary")
    Set tx.nme = CreateObject("Scripting.Dictionary")
    Set tx.look = CreateObject("Scripting.Dictionary")
    lastR = ws.Cells(ws.Rows.Count, cK).End(xlUp).Row
    For r = 2 To lastR
        cd = UCase$(S(ws.Cells(r, cK).Value)): g = S(ws.Cells(r, cG).Value)
        If Len(g) > 0 And (cd Like "[A-Z]#" Or cd Like "[A-Z]##" Or cd Like "##") Then
            If Not tx.grp.Exists(cd) Then
                tx.codes.Add cd
                If Not InCol(tx.groups, g) Then tx.groups.Add g
                tx.grp(cd) = g
                tx.nme(cd) = S(ws.Cells(r, cN).Value)
                tx.look(cd) = cd
                k = UCase$(S(ws.Cells(r, cN).Value))
                If Len(k) > 0 And Not tx.look.Exists(k) Then tx.look(k) = cd
                If cE > 0 Then
                    k = UCase$(S(ws.Cells(r, cE).Value))
                    If Len(k) > 0 And Not tx.look.Exists(k) Then tx.look(k) = cd
                End If
            End If
        End If
    Next
    ReadTax = tx.codes.Count > 0
End Function

' raw 시트 찾기: 지금 시트부터, 1~10행에서 Occurence(Occurrence)·Cause 머리가 있는 시트 ('추출 …' 시트는 뺌)
Private Function FindRaw(raw As Worksheet, hr As Long, cO As Long, cC As Long, cK As Long) As Boolean
    Dim sh As Worksheet, cand As New Collection
    If TypeName(WB.ActiveSheet) = "Worksheet" Then cand.Add WB.ActiveSheet
    For Each sh In WB.Worksheets
        cand.Add sh
    Next
    For Each sh In cand
        If sh.Name <> OCC_SHEET And sh.Name <> CAU_SHEET And sh.Name <> OUT_SHEET And sh.Name <> DASH_SHEET And Left$(sh.Name, Len(EX_PREFIX)) <> EX_PREFIX Then
            If HeaderOf(sh, hr, cO, cC, cK) Then Set raw = sh: FindRaw = True: Exit Function
        End If
    Next
End Function

' 시트의 1~10행에서 Occurence(Occurrence)·Cause·Irre. No. 머리 찾기
Private Function HeaderOf(sh As Worksheet, hr As Long, cO As Long, cC As Long, cK As Long) As Boolean
    Dim r As Long, lastC As Long
    lastC = sh.UsedRange.Column + sh.UsedRange.Columns.Count - 1
    For r = 1 To 10
        cO = HeadCol(sh, r, lastC, H_OCC): cC = HeadCol(sh, r, lastC, H_CAUSE): cK = HeadCol(sh, r, lastC, H_KEY)
        If cO > 0 And cC > 0 Then hr = r: HeaderOf = True: Exit Function
    Next
End Function

' r행 1~lastC열에서 머리 이름 찾기 (nms = "이름1|이름2", 앞 이름부터). 없으면 0
Private Function HeadCol(sh As Worksheet, ByVal r As Long, ByVal lastC As Long, ByVal nms As String) As Long
    Dim a As Variant, k As Long, j As Long, want As String
    a = Split(nms, "|")
    For k = LBound(a) To UBound(a)
        want = Norm(CStr(a(k)))
        If Len(want) > 0 Then
            For j = 1 To lastC
                If Norm(S(sh.Cells(r, j).Value)) = want Then HeadCol = j: Exit Function
            Next
        End If
    Next
End Function

' 비교용: 대문자로, 영문·숫자·한글만 남김 ("Close Y/N" → "CLOSEYN")
Private Function Norm(ByVal t As String) As String
    Dim i As Long, ch As String
    t = UCase$(t)
    For i = 1 To Len(t)
        ch = Mid$(t, i, 1)
        If ch Like "[A-Z0-9]" Or IsHangul(ch) Then Norm = Norm & ch
    Next
End Function

' 값 → 코드. 맨 앞 영문·숫자 묶음이 체계 코드면 그 코드, 아니면 항목 이름(한/영)·코드 그대로 찾기, 없으면 NA_KEY
Private Function Resolve(ByVal s0 As String, tx As Tax) As String
    Dim lead As String, i As Long, ch As String
    s0 = Trim$(s0)
    If Len(s0) = 0 Then Resolve = NA_KEY: Exit Function
    For i = 1 To Len(s0)
        ch = Mid$(s0, i, 1)
        If ch Like "[A-Za-z0-9]" Then lead = lead & ch Else Exit For
    Next
    lead = UCase$(lead)
    If Len(lead) > 0 And tx.grp.Exists(lead) Then Resolve = lead: Exit Function
    If tx.look.Exists(UCase$(s0)) Then Resolve = tx.look(UCase$(s0)): Exit Function
    Resolve = NA_KEY
End Function

Private Function InCol(col As Collection, ByVal v As String) As Boolean
    Dim x As Variant
    For Each x In col
        If x = v Then InCol = True: Exit Function
    Next
End Function

Private Function S(ByVal v As Variant) As String
    If IsError(v) Or IsEmpty(v) Or IsNull(v) Then Exit Function
    S = Trim$(CStr(v))
End Function

Private Function ColVals(ws As Worksheet, ByVal r1 As Long, ByVal r2 As Long, ByVal c As Long) As Variant
    Dim a As Variant
    If r2 = r1 Then
        ReDim a(1 To 1, 1 To 1)
        a(1, 1) = ws.Cells(r1, c).Value
    Else
        a = ws.Range(ws.Cells(r1, c), ws.Cells(r2, c)).Value
    End If
    ColVals = a
End Function

Private Function RawName() As String
    Dim t As String
    On Error Resume Next
    t = WB.Names("QmsCrossRaw").RefersTo
    On Error GoTo 0
    If Len(t) > 3 Then RawName = Replace(Mid$(t, 3, Len(t) - 3), """""", """")
End Function

' 한글은 맑은 고딕, 영어·숫자는 Arial Narrow. 한 칸에 섞여 있으면 한글 글자만 맑은 고딕으로
Private Sub ApplyFonts(rng As Range)
    Dim cl As Range, txt As String, i As Long, st As Long, ko As Boolean, prev As Boolean
    rng.Font.Name = FONT_EN
    For Each cl In rng.Cells
        If VarType(cl.Value2) = vbString Then
            txt = cl.Value2
            If HasHangul(txt) Then
                If Not txt Like "*[A-Za-z0-9]*" Then
                    cl.Font.Name = FONT_KO
                Else
                    st = 1: prev = IsHangul(Mid$(txt, 1, 1))
                    For i = 2 To Len(txt) + 1
                        If i > Len(txt) Then ko = Not prev Else ko = IsHangul(Mid$(txt, i, 1))
                        If ko <> prev Then
                            If prev Then cl.Characters(st, i - st).Font.Name = FONT_KO
                            st = i: prev = ko
                        End If
                    Next
                End If
            End If
        End If
    Next
End Sub

Private Function HasHangul(ByVal txt As String) As Boolean
    Dim i As Long
    For i = 1 To Len(txt)
        If IsHangul(Mid$(txt, i, 1)) Then HasHangul = True: Exit Function
    Next
End Function

Private Function IsHangul(ByVal ch As String) As Boolean
    Dim w As Long
    If Len(ch) = 0 Then Exit Function
    w = AscW(ch)
    If w < 0 Then w = w + 65536
    IsHangul = (w >= &HAC00& And w <= &HD7A3&) Or (w >= &H3131& And w <= &H318E&) Or (w >= &H1100& And w <= &H11FF&)
End Function
