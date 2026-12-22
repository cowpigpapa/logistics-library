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
' v5 (2026-12-22): 대시보드는 QmsDash 모듈로 분리 (이 모듈은 현상×원인 표·하이라이트·추출만).
'   raw 머리는 이름으로 찾는다 (열 추가·삭제·순서 변경 무관, 이름은 아래 H_ 상수에서 고침)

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

' ── raw 머리 이름: 열 순서·위치는 상관없고 이름으로 찾는다. 이름이 바뀌면 여기만 고치면 된다.
'    여러 개면 | 로 구분 (앞에 있는 것부터 찾음). 대소문자·공백·기호( . ( ) / _ 등)는 무시하고 비교한다.
Private Const H_OCC As String = "Occurence|Occurrence"
Private Const H_CAUSE As String = "Cause"
Private Const H_KEY As String = "Irre. No."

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
