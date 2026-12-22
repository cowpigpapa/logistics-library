Attribute VB_Name = "QmsCross"
Option Explicit
' 현상×원인 표 만들기 (2026-12-22)
' raw 시트(머리 행에 Occurence 또는 Occurrence, Cause 열)와 현상체계·원인체계 시트로 '현상×원인' 시트를 새로 만든다.
' 실행: Alt+F8 → MakeCrossTable. 다시 실행하면 지우고 새로 만든다.
' 칸 값은 맨 앞 코드(C2, P4, 22 등)로 읽고, 코드가 없으면 항목 이름(한/영)으로 찾는다.
' 못 읽은 값은 '(읽지 못함)'으로 세고, 표 아래에 값별 건수를 붙인다.
' 표는 대분류만 보이게 접어 둔다. 행 왼쪽·열 위의 + 를 누르면 항목이 펼쳐진다.
' v2 (2026-12-22): 시작할 때 ScreenUpdateFalse, 끝날 때(오류가 나도) ScreenUpdateTrue를 부른다. 두 Sub는 다른 모듈에 있어야 한다.

Private Const OCC_SHEET As String = "현상체계"
Private Const CAU_SHEET As String = "원인체계"
Private Const OUT_SHEET As String = "현상×원인"
Private Const NA_KEY As String = "(읽지 못함)"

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
    out(1, 1) = "현상 × 원인 (" & raw.Name & " 시트, " & Format$(n, "#,##0") & "건)"
    out(2, 1) = "현상": out(2, 2) = "현상 항목": out(2, nC) = "합계"
    For c = 1 To cols.Count
        out(1, c + 2) = cols(c)(1)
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
    ws.Columns("A:B").NumberFormat = "@"
    ws.Range(ws.Cells(1, 1), ws.Cells(nR, nC)).Value = out

    Dim HF As Long, GF As Long
    HF = RGB(214, 224, 236): GF = RGB(228, 233, 239)
    With ws.Range(ws.Cells(2, 1), ws.Cells(nR, nC))
        .Borders.LineStyle = xlContinuous
        .Borders.Color = RGB(200, 206, 214)
        .VerticalAlignment = xlCenter
    End With
    ws.Range(ws.Cells(3, 3), ws.Cells(nR, nC)).NumberFormat = "#,##0"
    ws.Cells(1, 1).Font.Bold = True: ws.Cells(1, 1).Font.Size = 12
    With ws.Range(ws.Cells(1, 3), ws.Cells(1, nC))
        .Font.Size = 9: .Font.Color = RGB(107, 119, 133): .HorizontalAlignment = xlCenter: .WrapText = True
    End With
    With ws.Range(ws.Cells(2, 1), ws.Cells(2, nC))
        .Font.Bold = True: .Interior.Color = HF: .HorizontalAlignment = xlCenter: .WrapText = True
    End With
    ws.Rows(1).RowHeight = 30: ws.Rows(2).RowHeight = 90
    ws.Columns(1).ColumnWidth = 10: ws.Columns(2).ColumnWidth = 30
    For c = 1 To cols.Count
        ws.Columns(c + 2).ColumnWidth = IIf(cols(c)(2) = "g", 12, 11)
        If cols(c)(2) = "g" Then
            With ws.Range(ws.Cells(3, c + 2), ws.Cells(nR, c + 2))
                .Font.Bold = True: .Interior.Color = GF
            End With
        End If
    Next
    ws.Columns(nC).ColumnWidth = 9
    For r = 1 To rws.Count
        If rws(r)(2) = "g" Then
            With ws.Range(ws.Cells(r + 2, 1), ws.Cells(r + 2, nC))
                .Font.Bold = True: .Interior.Color = GF
            End With
        End If
    Next
    With ws.Range(ws.Cells(nR, 1), ws.Cells(nR, nC))
        .Font.Bold = True: .Interior.Color = HF
    End With
    ws.Range(ws.Cells(3, nC), ws.Cells(nR, nC)).Font.Bold = True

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
        ws.Range(ws.Cells(u + 1, 1), ws.Cells(u + 1, 3)).Interior.Color = HF
        For i = 0 To UBound(kk)
            ws.Cells(u + 2 + i, 1).Value = Split(kk(i), vbTab)(0)
            ws.Cells(u + 2 + i, 2).Value = Split(kk(i), vbTab)(1)
            ws.Cells(u + 2 + i, 3).Value = kn(i)
        Next
        ws.Range(ws.Cells(u + 2, 3), ws.Cells(u + 2 + UBound(kk), 3)).NumberFormat = "#,##0"
    End If

    On Error Resume Next                 ' 숨은 Excel 등 창이 없을 때는 틀 고정만 건너뜀
    ws.Activate
    ws.Range("C3").Select
    ActiveWindow.FreezePanes = False
    ActiveWindow.FreezePanes = True
    ws.Range("A1").Select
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

' raw 시트 찾기: 지금 시트부터, 1~10행에서 Occurence(Occurrence)·Cause 머리가 있는 시트
Private Function FindRaw(raw As Worksheet, hr As Long, cO As Long, cC As Long, cK As Long) As Boolean
    Dim sh As Worksheet, cand As New Collection, r As Long, j As Long, lastC As Long, hd As String
    If TypeName(WB.ActiveSheet) = "Worksheet" Then cand.Add WB.ActiveSheet
    For Each sh In WB.Worksheets
        cand.Add sh
    Next
    For Each sh In cand
        If sh.Name <> OCC_SHEET And sh.Name <> CAU_SHEET And sh.Name <> OUT_SHEET Then
            lastC = sh.UsedRange.Column + sh.UsedRange.Columns.Count - 1
            For r = 1 To 10
                cO = 0: cC = 0: cK = 0
                For j = 1 To lastC
                    hd = UCase$(Replace(S(sh.Cells(r, j).Value), " ", ""))
                    If (hd = "OCCURENCE" Or hd = "OCCURRENCE") And cO = 0 Then cO = j
                    If hd = "CAUSE" And cC = 0 Then cC = j
                    If hd = "IRRE.NO." And cK = 0 Then cK = j
                Next
                If cO > 0 And cC > 0 Then
                    Set raw = sh: hr = r: FindRaw = True: Exit Function
                End If
            Next
        End If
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
