Attribute VB_Name = "QmsCross"
Option Explicit
' 현상×원인 표 만들기 (2026-12-22)
' raw 시트(머리 행에 Occurence 또는 Occurrence, Cause 열)와 현상체계·원인체계 시트로 '현상×원인' 시트를 새로 만든다.
' 실행: Alt+F8 → MakeCrossTable. 다시 실행하면 지우고 새로 만든다.
' 칸 값은 맨 앞 코드(C2, P4, 22 등)로 읽고, 코드가 없으면 항목 이름(한/영)으로 찾는다.
' 못 읽은 값은 '(읽지 못함)'으로 세고, 표 아래에 값별 건수를 붙인다.
' 표는 대분류만 보이게 접어 둔다. 행 왼쪽·열 위의 + 를 누르면 항목이 펼쳐진다.
' v2 (2026-12-22): 시작할 때 ScreenUpdateFalse, 끝날 때(오류가 나도) ScreenUpdateTrue를 부른다. 두 Sub는 다른 모듈에 있어야 한다.
' v3 (2026-12-22): 표 서식 새로(머리 남색, 대분류 옅은 파랑, 0은 빈칸, 눈금선 끔). A1 제목 대신 버튼 2개:
'   A1 [상위 하이라이트 켜기/끄기] 정시성을 뺀 상위 조합 색칠 (항목 × 항목 상위 10칸, 대분류 × 대분류 상위 5칸)
'   B1 [선택한 칸 원본 추출] 고른 칸(여러 칸 가능)의 raw 행을 '추출 …' 시트로
' v4 (2026-12-22): 대시보드 시트 (Alt+F8 → MakeQmsDashboard). KPI 6개, 월별 추이 2개, 대분류·귀책·지역·Mode 표, 상위 조합 15, 반복 발생 10

Private Const OCC_SHEET As String = "현상체계"
Private Const CAU_SHEET As String = "원인체계"
Private Const OUT_SHEET As String = "현상×원인"
Private Const NA_KEY As String = "(읽지 못함)"
Private Const EX_PREFIX As String = "추출 "
Private Const BTN_HI As String = "btnQcHighlight"
Private Const BTN_EX As String = "btnQcExtract"
Private Const HI_ON As String = "상위 하이라이트 켜기"
Private Const HI_OFF As String = "상위 하이라이트 끄기"
Private Const TOP_ITEM As Long = 10      ' 항목 × 항목 상위 몇 칸
Private Const TOP_GROUP As Long = 5      ' 대분류 × 대분류 상위 몇 칸
Private Const FONT_KO As String = "맑은 고딕"      ' 한글
Private Const FONT_EN As String = "Arial Narrow"   ' 영어·숫자
Private Const DASH_SHEET As String = "대시보드"
Private Const DASH_OT_NAME As String = "QmsDashOT"   ' 숨은 이름: 정시성 포함 여부
Private Const BTN_DR As String = "btnQdRefresh"
Private Const BTN_DO As String = "btnQdOnTime"

Private Type Tax
    codes As Collection      ' 항목 코드 (시트 순서)
    groups As Collection     ' 대분류 (나온 순서)
    grp As Object            ' 코드 → 대분류
    nme As Object            ' 코드 → 항목
    look As Object           ' 대문자 코드·항목·항목 (Eng) → 코드
End Type

Private WB As Workbook

Public Sub MakeCrossTable()
    Dim msg As String
    msg = BuildCrossTable(False)
    If Left$(msg, 1) = "!" Then
        MsgBox Mid$(msg, 2), vbExclamation
    Else
        MsgBox msg, vbInformation
    End If
End Sub

' 표를 만들고 결과 문구를 돌려준다 (앞이 "!"면 실패). 대화상자는 띄우지 않는다 (MakeCrossTable이 띄움)
Public Function BuildCrossTable(ByVal quiet As Boolean) As String
    ScreenUpdateFalse
    On Error GoTo Fail
    BuildCrossTable = BuildCore()
    ScreenUpdateTrue
    Exit Function
Fail:
    BuildCrossTable = "!실행 중 오류: " & Err.Description
    ScreenUpdateTrue
End Function

Private Function BuildCore() As String
    Dim raw As Worksheet, hr As Long, cO As Long, cC As Long, cK As Long
    Dim taxO As Tax, taxC As Tax
    Set WB = ActiveWorkbook
    If Not ReadTax(OCC_SHEET, taxO) Then BuildCore = "!" & OCC_SHEET & " 시트(1행 머리: 대분류·코드·항목)를 찾지 못했습니다.": Exit Function
    If Not ReadTax(CAU_SHEET, taxC) Then BuildCore = "!" & CAU_SHEET & " 시트(1행 머리: 대분류·코드·항목)를 찾지 못했습니다.": Exit Function
    If Not FindRaw(raw, hr, cO, cC, cK) Then BuildCore = "!머리 행에 Occurence(또는 Occurrence)와 Cause 열이 있는 raw 시트를 찾지 못했습니다.": Exit Function

    ' --- raw 읽기 ---
    Dim lastR As Long, t As Long
    lastR = raw.Cells(raw.Rows.Count, cO).End(xlUp).Row
    t = raw.Cells(raw.Rows.Count, cC).End(xlUp).Row
    If t > lastR Then lastR = t
    If cK > 0 Then
        t = raw.Cells(raw.Rows.Count, cK).End(xlUp).Row
        If t > lastR Then lastR = t
    End If
    If lastR <= hr Then BuildCore = "!" & raw.Name & " 시트에 데이터가 없습니다.": Exit Function

    Dim vO As Variant, vC As Variant, vK As Variant
    vO = ColVals(raw, hr + 1, lastR, cO)
    vC = ColVals(raw, hr + 1, lastR, cC)
    If cK > 0 Then vK = ColVals(raw, hr + 1, lastR, cK)

    Dim cnt As Object, unk As Object, totO As Object, totC As Object
    Set cnt = CreateObject("Scripting.Dictionary")
    Set unk = CreateObject("Scripting.Dictionary")
    Set totO = CreateObject("Scripting.Dictionary")
    Set totC = CreateObject("Scripting.Dictionary")
    Dim i As Long, n As Long, so As String, sc As String, ko As String, kc As String, nUo As Long, nUc As Long
    For i = 1 To UBound(vO, 1)
        so = S(vO(i, 1)): sc = S(vC(i, 1))
        If cK > 0 Then
            If Len(S(vK(i, 1))) = 0 Then GoTo NextRow      ' Irre. No. 없는 줄은 건너뜀
        ElseIf Len(so) = 0 And Len(sc) = 0 Then
            GoTo NextRow
        End If
        n = n + 1
        ko = Resolve(so, taxO): kc = Resolve(sc, taxC)
        If ko = NA_KEY Then unk("Occurence" & vbTab & IIf(Len(so) = 0, "(빈 칸)", so)) = unk("Occurence" & vbTab & IIf(Len(so) = 0, "(빈 칸)", so)) + 1: nUo = nUo + 1
        If kc = NA_KEY Then unk("Cause" & vbTab & IIf(Len(sc) = 0, "(빈 칸)", sc)) = unk("Cause" & vbTab & IIf(Len(sc) = 0, "(빈 칸)", sc)) + 1: nUc = nUc + 1
        cnt(ko & "|" & kc) = cnt(ko & "|" & kc) + 1
        totO(ko) = totO(ko) + 1
        totC(kc) = totC(kc) + 1
NextRow:
    Next
    If n = 0 Then BuildCore = "!" & raw.Name & " 시트에 데이터가 없습니다.": Exit Function

    ' --- 행·열 목록: Array(머리, 위 칸/부제, 종류 g·i·x, 코드들 "A|B") ---
    Dim cols As New Collection, rws As New Collection, g As Variant, cd As Variant, ks As String
    For Each g In taxC.groups
        ks = KeysOf(taxC, CStr(g))
        cols.Add Array(CStr(g), "", "g", ks)
        For Each cd In Split(ks, "|")
            cols.Add Array(cd & " " & taxC.nme(cd), CStr(g), "i", CStr(cd))
        Next
    Next
    If nUc > 0 Then cols.Add Array(NA_KEY, "", "x", NA_KEY)
    For Each g In taxO.groups
        ks = KeysOf(taxO, CStr(g))
        rws.Add Array(CStr(g), "대분류 소계", "g", ks)
        For Each cd In Split(ks, "|")
            rws.Add Array(CStr(cd), taxO.nme(cd), "i", CStr(cd))
        Next
    Next
    If nUo > 0 Then rws.Add Array(NA_KEY, "Occurence 칸을 못 읽음", "x", NA_KEY)

    ' --- 표 값 ---
    Dim nR As Long, nC As Long, out() As Variant, r As Long, c As Long, v As Double, tot As Double
    Dim rv As Variant, cv As Variant, a As Variant, b As Variant
    nR = rws.Count + 3: nC = cols.Count + 3
    ReDim out(1 To nR, 1 To nC)
    out(2, 1) = "현상": out(2, 2) = "현상 항목": out(2, nC) = "합계"
    For c = 1 To cols.Count
        If c > 1 Then
            If cols(c)(2) = "i" And cols(c - 1)(2) = "g" Then out(1, c + 2) = cols(c)(1)   ' 원인 대분류 이름은 첫 항목 열 위에 한 번만
        End If
        out(2, c + 2) = cols(c)(0)
    Next
    For r = 1 To rws.Count
        rv = rws(r)
        out(r + 2, 1) = rv(0): out(r + 2, 2) = rv(1)
        tot = 0
        For Each a In Split(rv(3), "|")
            tot = tot + totO(a)
        Next
        For c = 1 To cols.Count
            cv = cols(c): v = 0
            For Each a In Split(rv(3), "|")
                For Each b In Split(cv(3), "|")
                    If cnt.Exists(a & "|" & b) Then v = v + cnt(a & "|" & b)
                Next
            Next
            If v <> 0 Then out(r + 2, c + 2) = v
        Next
        out(r + 2, nC) = tot
    Next
    out(nR, 1) = "합계"
    For c = 1 To cols.Count
        cv = cols(c): v = 0
        For Each b In Split(cv(3), "|")
            v = v + totC(b)
        Next
        If v <> 0 Then out(nR, c + 2) = v
    Next
    out(nR, nC) = n

    ' --- 시트 쓰기 ---
    Dim ws As Worksheet
    On Error Resume Next
    Set ws = WB.Worksheets(OUT_SHEET)
    On Error GoTo 0
    If Not ws Is Nothing Then
        Application.DisplayAlerts = False: ws.Delete: Application.DisplayAlerts = True
    End If
    Set ws = WB.Worksheets.Add(After:=WB.Worksheets(WB.Worksheets.Count))
    ws.Name = OUT_SHEET
    ws.Cells.Font.Name = FONT_EN
    ws.Cells.Font.Size = 10
    ws.Columns("A:B").NumberFormat = "@"
    ws.Range(ws.Cells(1, 1), ws.Cells(nR, nC)).Value = out
    ApplyFonts ws.Range(ws.Cells(1, 1), ws.Cells(nR, nC))
    SetRawName raw.Name
    ws.Columns(1).ColumnWidth = 17: ws.Columns(2).ColumnWidth = 34
    For c = 1 To cols.Count
        ws.Columns(c + 2).ColumnWidth = IIf(cols(c)(2) = "g", 12.5, 10.5)
    Next
    ws.Columns(nC).ColumnWidth = 10
    ws.Rows(1).RowHeight = 34: ws.Rows(2).RowHeight = 96
    ws.Range(ws.Cells(3, 1), ws.Cells(nR, 1)).RowHeight = 19
    StyleCross ws

    ' 그룹(접기): 대분류 행 아래 항목 행, 대분류 열 오른쪽 항목 열
    ws.Outline.SummaryRow = xlSummaryAbove
    ws.Outline.SummaryColumn = xlSummaryOnLeft
    Dim s0 As Long
    s0 = 0
    For r = 1 To rws.Count + 1
        If r > rws.Count Then
            If s0 > 0 And s0 <= r - 1 Then ws.Rows((s0 + 2) & ":" & (r + 1)).Group
        ElseIf rws(r)(2) <> "i" Then
            If s0 > 0 And s0 <= r - 1 Then ws.Rows((s0 + 2) & ":" & (r + 1)).Group
            s0 = IIf(rws(r)(2) = "g", r + 1, 0)
        End If
    Next
    s0 = 0
    For c = 1 To cols.Count + 1
        If c > cols.Count Then
            If s0 > 0 And s0 <= c - 1 Then ws.Range(ws.Cells(1, s0 + 2), ws.Cells(1, c + 1)).EntireColumn.Group
        ElseIf cols(c)(2) <> "i" Then
            If s0 > 0 And s0 <= c - 1 Then ws.Range(ws.Cells(1, s0 + 2), ws.Cells(1, c + 1)).EntireColumn.Group
            s0 = IIf(cols(c)(2) = "g", c + 1, 0)
        End If
    Next
    ws.Outline.ShowLevels RowLevels:=1, ColumnLevels:=1

    ' 못 읽은 값 목록 (건수 많은 순)
    If unk.Count > 0 Then
        Dim kk() As String, kn() As Long, j As Long, tk As String, tn As Long, u As Long
        ReDim kk(0 To unk.Count - 1): ReDim kn(0 To unk.Count - 1)
        i = 0
        For Each a In unk.Keys
            kk(i) = a: kn(i) = unk(a): i = i + 1
        Next
        For i = 0 To UBound(kk) - 1
            For j = i + 1 To UBound(kk)
                If kn(j) > kn(i) Then
                    tk = kk(i): kk(i) = kk(j): kk(j) = tk
                    tn = kn(i): kn(i) = kn(j): kn(j) = tn
                End If
            Next
        Next
        u = nR + 3
        ws.Cells(u, 1).Value = "읽지 못한 값 (체계 시트에 없는 코드·항목 이름)"
        ws.Cells(u, 1).Font.Bold = True
        ws.Cells(u + 1, 1).Value = "칸": ws.Cells(u + 1, 2).Value = "값": ws.Cells(u + 1, 3).Value = "건수"
        ws.Range(ws.Cells(u + 1, 1), ws.Cells(u + 1, 3)).Font.Bold = True
        ws.Range(ws.Cells(u + 1, 1), ws.Cells(u + 1, 3)).Interior.Color = RGB(226, 234, 244)
        For i = 0 To UBound(kk)
            ws.Cells(u + 2 + i, 1).Value = Split(kk(i), vbTab)(0)
            ws.Cells(u + 2 + i, 2).Value = Split(kk(i), vbTab)(1)
            ws.Cells(u + 2 + i, 3).Value = kn(i)
        Next
        ws.Range(ws.Cells(u + 2, 3), ws.Cells(u + 2 + UBound(kk), 3)).NumberFormat = "#,##0"
        ApplyFonts ws.Range(ws.Cells(u, 1), ws.Cells(u + 2 + UBound(kk), 3))
    End If

    MakeButtons ws
    On Error Resume Next                 ' 숨은 Excel 등 창이 없을 때는 창 설정만 건너뜀
    ws.Activate
    ActiveWindow.FreezePanes = False
    ws.Range("C3").Select
    ActiveWindow.FreezePanes = True
    ActiveWindow.DisplayGridlines = False
    ActiveWindow.Zoom = 90
    ws.Range("C3").Select
    On Error GoTo 0

    BuildCore = OUT_SHEET & " 시트를 만들었습니다 (" & raw.Name & " 시트 " & Format$(n, "#,##0") & "건" & _
        IIf(nUo + nUc > 0, ", 읽지 못함: 현상 " & Format$(nUo, "#,##0") & "건·원인 " & Format$(nUc, "#,##0") & "건 → 표 아래 목록", "") & ")."
End Function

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
    Dim r As Long, j As Long, lastC As Long, hd As String
    lastC = sh.UsedRange.Column + sh.UsedRange.Columns.Count - 1
    For r = 1 To 10
        cO = 0: cC = 0: cK = 0
        For j = 1 To lastC
            hd = UCase$(Replace(S(sh.Cells(r, j).Value), " ", ""))
            If (hd = "OCCURENCE" Or hd = "OCCURRENCE") And cO = 0 Then cO = j
            If hd = "CAUSE" And cC = 0 Then cC = j
            If hd = "IRRE.NO." And cK = 0 Then cK = j
        Next
        If cO > 0 And cC > 0 Then hr = r: HeaderOf = True: Exit Function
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

Private Function KeysOf(tx As Tax, ByVal g As String) As String
    Dim cd As Variant
    For Each cd In tx.codes
        If tx.grp(cd) = g Then KeysOf = KeysOf & IIf(Len(KeysOf) > 0, "|", "") & cd
    Next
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

' ===== v3: 서식 · 하이라이트 · 추출 =====

' 표 서식 (하이라이트를 끌 때도 이걸로 되돌린다)
Private Sub StyleCross(ws As Worksheet)
    Dim lastR As Long, lastC As Long, rkd() As String, rgp() As String, ckd() As String, cgp() As String
    Dim r As Long, c As Long
    If Not ReadLayout(ws, lastR, lastC, rkd, rgp, ckd, cgp) Then Exit Sub
    With ws.Range(ws.Cells(2, 1), ws.Cells(lastR, lastC))
        .Interior.Pattern = xlNone
        .Font.Bold = False: .Font.Italic = False: .Font.Size = 10: .Font.Color = RGB(55, 65, 81)
        .Borders.LineStyle = xlContinuous
        .Borders.Weight = xlThin
        .Borders.Color = RGB(221, 227, 234)
        .VerticalAlignment = xlCenter
    End With
    With ws.Range(ws.Cells(3, 3), ws.Cells(lastR, lastC))
        .NumberFormat = "#,##0;-#,##0;"
        .HorizontalAlignment = xlRight
    End With
    ws.Range(ws.Cells(3, 1), ws.Cells(lastR, 2)).HorizontalAlignment = xlLeft
    With ws.Range(ws.Cells(1, 3), ws.Cells(1, lastC))      ' 1행: 항목 열들 위에 원인 대분류 이름 (가운데 한 번)
        .Interior.Pattern = xlNone: .Borders.LineStyle = xlNone
        .Font.Size = 9: .Font.Bold = True: .Font.Color = RGB(90, 105, 130)
        .HorizontalAlignment = xlCenter: .VerticalAlignment = xlBottom: .WrapText = False
    End With
    Dim c0 As Long
    c0 = 0
    For c = 3 To lastC
        If ckd(c) = "i" Then
            If c0 = 0 Then c0 = c
        ElseIf c0 > 0 Then
            With ws.Range(ws.Cells(1, c0), ws.Cells(1, c - 1))
                .HorizontalAlignment = xlCenterAcrossSelection
                .Borders(xlEdgeBottom).LineStyle = xlContinuous
                .Borders(xlEdgeBottom).Color = RGB(31, 56, 100)
                .Borders(xlEdgeBottom).Weight = xlMedium
            End With
            c0 = 0
        End If
    Next
    With ws.Range(ws.Cells(2, 1), ws.Cells(2, lastC))      ' 2행: 머리
        .Interior.Color = RGB(31, 56, 100): .Font.Color = RGB(255, 255, 255): .Font.Bold = True
        .HorizontalAlignment = xlCenter: .WrapText = True
        .Borders.Color = RGB(70, 95, 140)
    End With
    For c = 3 To lastC - 1                                 ' 대분류 열
        If ckd(c) = "g" Then
            With ws.Range(ws.Cells(3, c), ws.Cells(lastR - 1, c))
                .Interior.Color = RGB(243, 246, 250): .Font.Bold = True: .Font.Color = RGB(31, 56, 100)
            End With
        ElseIf ckd(c) = "x" Then
            ws.Range(ws.Cells(3, c), ws.Cells(lastR - 1, c)).Font.Color = RGB(150, 150, 150)
        End If
    Next
    For r = 3 To lastR - 1                                 ' 행 종류별
        Select Case rkd(r)
        Case "g"
            With ws.Range(ws.Cells(r, 1), ws.Cells(r, lastC))
                .Interior.Color = RGB(226, 234, 244): .Font.Bold = True: .Font.Color = RGB(31, 56, 100)
                .Borders(xlEdgeTop).Color = RGB(150, 168, 194)
            End With
            For c = 3 To lastC - 1
                If ckd(c) = "g" Then ws.Cells(r, c).Interior.Color = RGB(205, 218, 235)
            Next
        Case "i"
            ws.Cells(r, 2).IndentLevel = 1
        Case "x"
            With ws.Range(ws.Cells(r, 1), ws.Cells(r, lastC)).Font
                .Color = RGB(150, 150, 150): .Italic = True
            End With
        End Select
    Next
    With ws.Range(ws.Cells(3, lastC), ws.Cells(lastR - 1, lastC))   ' 합계 열
        .Interior.Color = RGB(234, 237, 242): .Font.Bold = True: .Font.Color = RGB(31, 56, 100)
    End With
    For r = 3 To lastR - 1
        If rkd(r) = "g" Then ws.Cells(r, lastC).Interior.Color = RGB(205, 218, 235)
    Next
    With ws.Range(ws.Cells(lastR, 1), ws.Cells(lastR, lastC))       ' 합계 행
        .Interior.Color = RGB(31, 56, 100): .Font.Color = RGB(255, 255, 255): .Font.Bold = True
    End With
End Sub

' 표 모양 읽기: 합계 행·열 위치, 행·열 종류(g 대분류, i 항목, x 읽지 못함, t 합계)와 대분류 이름
Private Function ReadLayout(ws As Worksheet, lastR As Long, lastC As Long, rkd() As String, rgp() As String, ckd() As String, cgp() As String) As Boolean
    Dim r As Long, c As Long, endR As Long, g As String
    endR = ws.Cells(ws.Rows.Count, 1).End(xlUp).Row
    lastR = 0
    For r = 3 To endR
        If S(ws.Cells(r, 1).Value) = "합계" Then lastR = r: Exit For
    Next
    lastC = ws.Cells(2, ws.Columns.Count).End(xlToLeft).Column
    If lastR = 0 Or lastC < 3 Then Exit Function
    If S(ws.Cells(2, lastC).Value) <> "합계" Then Exit Function
    ReDim rkd(1 To lastR): ReDim rgp(1 To lastR): ReDim ckd(1 To lastC): ReDim cgp(1 To lastC)
    For r = 3 To lastR
        If r = lastR Then
            rkd(r) = "t"
        ElseIf S(ws.Cells(r, 2).Value) = "대분류 소계" Then
            rkd(r) = "g": g = S(ws.Cells(r, 1).Value): rgp(r) = g
        ElseIf S(ws.Cells(r, 1).Value) = NA_KEY Then
            rkd(r) = "x"
        Else
            rkd(r) = "i": rgp(r) = g
        End If
    Next
    g = ""
    For c = 3 To lastC
        If c = lastC Then
            ckd(c) = "t"
        ElseIf S(ws.Cells(2, c).Value) = NA_KEY Then
            ckd(c) = "x"
        ElseIf IsCode(CodeHead(S(ws.Cells(2, c).Value))) Then
            ckd(c) = "i": cgp(c) = g                     ' 항목 열: 머리가 코드로 시작, 대분류는 왼쪽 대분류 열
        Else
            ckd(c) = "g": g = S(ws.Cells(2, c).Value): cgp(c) = g
        End If
    Next
    ReadLayout = True
End Function

' A1 버튼: 정시성을 뺀 상위 조합 색칠 켜기/끄기
Public Sub ToggleTopHighlight()
    Dim ws As Worksheet, b As Object, msg As String
    Set ws = CrossWs()
    If ws Is Nothing Then MsgBox OUT_SHEET & " 시트가 없습니다. 먼저 MakeCrossTable을 실행하세요.", vbExclamation: Exit Sub
    Set b = BtnOf(ws, BTN_HI)
    If b Is Nothing Then
        msg = SetHighlight(True)
    Else
        msg = SetHighlight(InStr(b.Caption, "켜기") > 0)
    End If
    If Left$(msg, 1) = "!" Then MsgBox Mid$(msg, 2), vbExclamation
End Sub

' 하이라이트 켜기(True)/끄기(False). 대화상자 없이 결과 문구를 돌려준다 (앞이 "!"면 실패)
Public Function SetHighlight(ByVal turnOn As Boolean) As String
    Dim ws As Worksheet, b As Object
    Set ws = CrossWs()
    If ws Is Nothing Then SetHighlight = "!" & OUT_SHEET & " 시트가 없습니다.": Exit Function
    ScreenUpdateFalse
    On Error GoTo Fail
    StyleCross ws
    If turnOn Then
        HighlightTop ws, "i", TOP_ITEM
        HighlightTop ws, "g", TOP_GROUP
    End If
    Set b = BtnOf(ws, BTN_HI)
    If Not b Is Nothing Then b.Caption = IIf(turnOn, HI_OFF, HI_ON)
    ScreenUpdateTrue
    SetHighlight = IIf(turnOn, "on", "off")
    Exit Function
Fail:
    SetHighlight = "!실행 중 오류: " & Err.Description
    ScreenUpdateTrue
End Function

' kind 행 × kind 열 칸(i 항목, g 대분류) 중 정시성을 뺀 상위 topN 칸 색칠 (1~3위 진하게). 항목이면 그 행·열 머리도 표시
Private Sub HighlightTop(ws As Worksheet, ByVal kind As String, ByVal topN As Long)
    Dim lastR As Long, lastC As Long, rkd() As String, rgp() As String, ckd() As String, cgp() As String
    Dim r As Long, c As Long, n As Long, i As Long, j As Long, v As Double, t As Double, tl As Long
    Dim vr() As Double, rr() As Long, cc() As Long
    If Not ReadLayout(ws, lastR, lastC, rkd, rgp, ckd, cgp) Then Exit Sub
    ReDim vr(1 To lastR * lastC): ReDim rr(1 To lastR * lastC): ReDim cc(1 To lastR * lastC)
    For r = 3 To lastR - 1
        If rkd(r) = kind And InStr(rgp(r), "정시성") = 0 Then
            For c = 3 To lastC - 1
                If ckd(c) = kind And InStr(cgp(c), "정시성") = 0 Then
                    v = Val(CStr(ws.Cells(r, c).Value2))
                    If v > 0 Then n = n + 1: vr(n) = v: rr(n) = r: cc(n) = c
                End If
            Next
        End If
    Next
    If n = 0 Then Exit Sub
    If topN > n Then topN = n
    For i = 1 To topN
        For j = i + 1 To n
            If vr(j) > vr(i) Then
                t = vr(i): vr(i) = vr(j): vr(j) = t
                tl = rr(i): rr(i) = rr(j): rr(j) = tl
                tl = cc(i): cc(i) = cc(j): cc(j) = tl
            End If
        Next
        With ws.Cells(rr(i), cc(i))
            If i <= 3 Then
                .Interior.Color = RGB(214, 69, 65): .Font.Color = RGB(255, 255, 255)
            ElseIf i <= 6 Or kind = "g" Then
                .Interior.Color = RGB(244, 140, 96): .Font.Color = RGB(255, 255, 255)
            Else
                .Interior.Color = RGB(252, 205, 160): .Font.Color = RGB(90, 40, 20)
            End If
            .Font.Bold = True
        End With
        If kind = "i" Then
            ws.Range(ws.Cells(rr(i), 1), ws.Cells(rr(i), 2)).Interior.Color = RGB(255, 236, 179)
            With ws.Cells(2, cc(i))
                .Interior.Color = RGB(255, 213, 79): .Font.Color = RGB(31, 56, 100)
            End With
        End If
    Next
End Sub

' B1 버튼: 현상×원인 표에서 고른 칸(여러 칸 가능)의 raw 행을 새 시트로
Public Sub ExtractSelectedCross()
    Dim msg As String
    If ActiveSheet.Name <> OUT_SHEET Or TypeName(Selection) <> "Range" Then
        MsgBox OUT_SHEET & " 시트에서 숫자 칸을 고른 뒤 누르세요.", vbExclamation: Exit Sub
    End If
    msg = ExtractCross(Selection.Address)
    If Left$(msg, 1) = "!" Then
        MsgBox Mid$(msg, 2), vbExclamation
    Else
        MsgBox msg, vbInformation
    End If
End Sub

' addr = 현상×원인 시트의 칸 주소("D5", "D5:E7,G9" 등). 대화상자 없이 결과 문구를 돌려준다 (앞이 "!"면 실패)
Public Function ExtractCross(ByVal addr As String) As String
    ScreenUpdateFalse
    On Error GoTo Fail
    ExtractCross = ExtractCore(addr)
    ScreenUpdateTrue
    Exit Function
Fail:
    ExtractCross = "!실행 중 오류: " & Err.Description
    ScreenUpdateTrue
End Function

Private Function ExtractCore(ByVal addr As String) As String
    Dim ws As Worksheet, lastR As Long, lastC As Long, rkd() As String, rgp() As String, ckd() As String, cgp() As String
    Dim taxO As Tax, taxC As Tax, sel As Range, cl As Range
    Set ws = CrossWs()
    If ws Is Nothing Then ExtractCore = "!" & OUT_SHEET & " 시트가 없습니다.": Exit Function
    If Not ReadLayout(ws, lastR, lastC, rkd, rgp, ckd, cgp) Then ExtractCore = "!" & OUT_SHEET & " 표 모양을 읽지 못했습니다. MakeCrossTable로 다시 만드세요.": Exit Function
    If Not ReadTax(OCC_SHEET, taxO) Then ExtractCore = "!" & OCC_SHEET & " 시트를 찾지 못했습니다.": Exit Function
    If Not ReadTax(CAU_SHEET, taxC) Then ExtractCore = "!" & CAU_SHEET & " 시트를 찾지 못했습니다.": Exit Function

    ' 고른 칸 → (현상 코드들, 원인 코드들) 쌍
    Set sel = ws.Range(addr)
    If sel.Cells.Count > 1 Then
        On Error Resume Next
        Set sel = sel.SpecialCells(xlCellTypeVisible)     ' 접혀서 안 보이는 칸은 뺌
        On Error GoTo 0
    End If
    Dim rs() As String, cs() As String, np As Long, lab As String, hv As String
    ReDim rs(1 To 1): ReDim cs(1 To 1)
    For Each cl In sel.Cells
        If cl.Row >= 3 And cl.Row <= lastR And cl.Column >= 3 And cl.Column <= lastC Then
            np = np + 1
            ReDim Preserve rs(1 To np): ReDim Preserve cs(1 To np)
            hv = S(ws.Cells(2, cl.Column).Value)
            If ckd(cl.Column) = "i" Then hv = CodeHead(hv)
            rs(np) = SideKeys(rkd(cl.Row), rgp(cl.Row), UCase$(S(ws.Cells(cl.Row, 1).Value)), taxO)
            cs(np) = SideKeys(ckd(cl.Column), cgp(cl.Column), hv, taxC)
            If np = 1 Then lab = SideLabel(rkd(cl.Row), S(ws.Cells(cl.Row, 1).Value)) & "×" & SideLabel(ckd(cl.Column), hv)
            If np >= 2000 Then Exit For
        End If
    Next
    If np = 0 Then ExtractCore = "!" & OUT_SHEET & " 표의 숫자 칸(C3부터)을 고르세요.": Exit Function
    If np > 1 Then lab = np & "칸"

    ' raw 시트
    Dim raw As Worksheet, hr As Long, cO As Long, cC As Long, cK As Long, nm As String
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
        If Not FindRaw(raw, hr, cO, cC, cK) Then ExtractCore = "!raw 시트를 찾지 못했습니다.": Exit Function
    End If
    Dim endR As Long, endC As Long, t As Long, dat As Variant
    endR = raw.Cells(raw.Rows.Count, cO).End(xlUp).Row
    t = raw.Cells(raw.Rows.Count, cC).End(xlUp).Row
    If t > endR Then endR = t
    If cK > 0 Then
        t = raw.Cells(raw.Rows.Count, cK).End(xlUp).Row
        If t > endR Then endR = t
    End If
    endC = raw.Cells(hr, raw.Columns.Count).End(xlToLeft).Column
    If endR <= hr Then ExtractCore = "!" & raw.Name & " 시트에 데이터가 없습니다.": Exit Function
    dat = raw.Range(raw.Cells(hr, 1), raw.Cells(endR, endC)).Value

    ' 맞는 행 고르기 (표를 만들 때와 같은 규칙)
    Dim i As Long, j As Long, k As Long, nh As Long, hits() As Long, ko As String, kc As String, so As String, sc As String
    ReDim hits(1 To UBound(dat, 1))
    For i = 2 To UBound(dat, 1)
        so = S(dat(i, cO)): sc = S(dat(i, cC))
        If cK > 0 Then
            If Len(S(dat(i, cK))) = 0 Then GoTo NextRaw
        ElseIf Len(so) = 0 And Len(sc) = 0 Then
            GoTo NextRaw
        End If
        ko = "|" & Resolve(so, taxO) & "|": kc = "|" & Resolve(sc, taxC) & "|"
        For k = 1 To np
            If (rs(k) = "*" Or InStr(rs(k), ko) > 0) And (cs(k) = "*" Or InStr(cs(k), kc) > 0) Then
                nh = nh + 1: hits(nh) = i: Exit For
            End If
        Next
NextRaw:
    Next
    If nh = 0 Then ExtractCore = "!고른 칸(" & lab & ")에 해당하는 행이 없습니다.": Exit Function

    ' 새 시트에 쓰기
    Dim outA() As Variant, v As Variant, ns As Worksheet, sn As String
    ReDim outA(1 To nh + 1, 1 To endC)
    For j = 1 To endC
        outA(1, j) = dat(1, j)
    Next
    For i = 1 To nh
        For j = 1 To endC
            v = dat(hits(i), j)
            If VarType(v) = vbString Then
                If Len(v) > 0 Then
                    If InStr("=+-@", Left$(v, 1)) > 0 Then v = "'" & v     ' 수식으로 읽히지 않게
                End If
            End If
            outA(i + 1, j) = v
        Next
    Next
    sn = UniqueName(EX_PREFIX & lab)
    Set ns = WB.Worksheets.Add(After:=ws)
    ns.Name = sn
    ns.Cells.Font.Name = FONT_EN
    ns.Cells.Font.Size = 10
    ns.Columns(cO).NumberFormat = "@": ns.Columns(cC).NumberFormat = "@"
    If cK > 0 Then ns.Columns(cK).NumberFormat = "@"
    ns.Range(ns.Cells(1, 1), ns.Cells(nh + 1, endC)).Value = outA
    With ns.Range(ns.Cells(1, 1), ns.Cells(1, endC))
        .Font.Bold = True: .Interior.Color = RGB(31, 56, 100): .Font.Color = RGB(255, 255, 255)
        .WrapText = True: .VerticalAlignment = xlCenter: .HorizontalAlignment = xlCenter
    End With
    ns.Rows(1).RowHeight = 32
    For j = 1 To endC                      ' 한글이 있는 열은 맑은 고딕
        For i = 2 To nh + 1
            If VarType(outA(i, j)) = vbString Then
                If HasHangul(CStr(outA(i, j))) Then
                    ns.Range(ns.Cells(2, j), ns.Cells(nh + 1, j)).Font.Name = FONT_KO
                    Exit For
                End If
            End If
        Next
    Next
    ApplyFonts ns.Range(ns.Cells(1, 1), ns.Cells(1, endC))
    ns.Range(ns.Cells(1, 1), ns.Cells(1, endC)).EntireColumn.ColumnWidth = 14
    ns.Range(ns.Cells(1, 1), ns.Cells(nh + 1, endC)).AutoFilter
    On Error Resume Next
    ns.Activate
    ActiveWindow.FreezePanes = False
    ns.Range("A2").Select
    ActiveWindow.FreezePanes = True
    On Error GoTo 0
    ExtractCore = lab & ": " & Format$(nh, "#,##0") & "건을 '" & sn & "' 시트로 뽑았습니다."
End Function

' 행·열 종류에 맞는 코드 목록 "|A|B|" (합계는 "*")
Private Function SideKeys(ByVal kind As String, ByVal grpName As String, ByVal key As String, tx As Tax) As String
    Select Case kind
    Case "t": SideKeys = "*"
    Case "g": SideKeys = "|" & KeysOf(tx, grpName) & "|"
    Case "x": SideKeys = "|" & NA_KEY & "|"
    Case Else: SideKeys = "|" & UCase$(key) & "|"
    End Select
End Function

Private Function SideLabel(ByVal kind As String, ByVal txt As String) As String
    If kind = "t" Then SideLabel = "전체" Else SideLabel = txt
End Function

' "C2 제품파손…" → "C2"
Private Function CodeHead(ByVal txt As String) As String
    txt = Trim$(txt)
    If InStr(txt, " ") > 0 Then txt = Left$(txt, InStr(txt, " ") - 1)
    CodeHead = UCase$(txt)
End Function

Private Sub MakeButtons(ws As Worksheet)
    Dim b As Object
    Set b = ws.Buttons.Add(ws.Range("A1").Left + 3, ws.Range("A1").Top + 4, ws.Range("A1").Width - 6, ws.Range("A1").Height - 8)
    b.Name = BTN_HI: b.Caption = HI_ON: b.OnAction = "ToggleTopHighlight"
    b.Font.Name = FONT_KO: b.Font.Size = 9: b.Font.Bold = True: b.Placement = xlFreeFloating
    Set b = ws.Buttons.Add(ws.Range("B1").Left + 3, ws.Range("B1").Top + 4, ws.Range("B1").Width - 6, ws.Range("B1").Height - 8)
    b.Name = BTN_EX: b.Caption = "선택한 칸 원본 추출": b.OnAction = "ExtractSelectedCross"
    b.Font.Name = FONT_KO: b.Font.Size = 9: b.Font.Bold = True: b.Placement = xlFreeFloating
End Sub

Private Function CrossWs() As Worksheet
    Set WB = ActiveWorkbook
    On Error Resume Next
    Set CrossWs = WB.Worksheets(OUT_SHEET)
    On Error GoTo 0
End Function

Private Function BtnOf(ws As Worksheet, ByVal nm As String) As Object
    On Error Resume Next
    Set BtnOf = ws.Buttons(nm)
    On Error GoTo 0
End Function

' 표를 만든 raw 시트 이름을 숨은 이름(QmsCrossRaw)에 적어 두고 추출할 때 쓴다
Private Sub SetRawName(ByVal nm As String)
    On Error Resume Next
    WB.Names("QmsCrossRaw").Delete
    On Error GoTo 0
    WB.Names.Add Name:="QmsCrossRaw", RefersTo:="=""" & Replace(nm, """", """""") & """", Visible:=False
End Sub

Private Function RawName() As String
    Dim t As String
    On Error Resume Next
    t = WB.Names("QmsCrossRaw").RefersTo
    On Error GoTo 0
    If Len(t) > 3 Then RawName = Replace(Mid$(t, 3, Len(t) - 3), """""", """")
End Function

Private Function UniqueName(ByVal base As String) As String
    Dim k As Long, nm As String, sh As Object
    base = SafeName(base)
    nm = base: k = 1
    Do
        Set sh = Nothing
        On Error Resume Next
        Set sh = WB.Sheets(nm)
        On Error GoTo 0
        If sh Is Nothing Then Exit Do
        k = k + 1
        nm = Left$(base, 31 - Len(" (" & k & ")")) & " (" & k & ")"
    Loop
    UniqueName = nm
End Function

Private Function SafeName(ByVal txt As String) As String
    Dim ch As Variant
    For Each ch In Array("\", "/", "?", "*", "[", "]", ":")
        txt = Replace(txt, ch, "")
    Next
    SafeName = Left$(txt, 31)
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

Private Function IsCode(ByVal t As String) As Boolean
    IsCode = (t Like "[A-Z]#" Or t Like "[A-Z]##" Or t Like "##")
End Function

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
    colY = ColOf(raw, hr, "Year"): colM = ColOf(raw, hr, "Month")
    colRD = ColOf(raw, hr, "Registration Date(Irre.)")
    colLoss = ColOf(raw, hr, "Actual Loss Amt(USD)")
    colPay = ColOf(raw, hr, "Actual Loss Cost(Pay)USD")
    colColl = ColOf(raw, hr, "Actual Loss Cost(Collect)USD")
    colClose = ColOf(raw, hr, "Close Y/N")
    colResp = ColOf(raw, hr, "Resp. Group")
    colArea = ColOf(raw, hr, "Reg Dept Area", "Registrant Nation")
    colMode = ColOf(raw, hr, "Mode")
    colLane = ColOf(raw, hr, "LaneCust_Key")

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
    If colArea > 0 Then ks = TopWithOther(dAn, dAl, 8): r2 = DimTable(ws, r, 6, 2, mt, IIf(UCase$(Replace(S(raw.Cells(hr, colArea).Value), " ", "")) = "REGDEPTAREA", "지역 (Reg Dept Area)", "지역 (Registrant Nation)"), "지역", ks, dAn, dAl, n, tLoss)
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

Private Function ColOf(sh As Worksheet, ByVal hr As Long, ParamArray nms() As Variant) As Long
    Dim j As Long, lastC As Long, k As Long, want As String
    lastC = sh.Cells(hr, sh.Columns.Count).End(xlToLeft).Column
    For k = LBound(nms) To UBound(nms)
        want = UCase$(Replace(CStr(nms(k)), " ", ""))
        For j = 1 To lastC
            If UCase$(Replace(S(sh.Cells(hr, j).Value), " ", "")) = want Then ColOf = j: Exit Function
        Next
    Next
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
