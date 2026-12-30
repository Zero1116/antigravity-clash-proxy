Option Explicit

' =============================================================================
' Antigravity Clash Proxy Launcher (Windows, No System Proxy Required)
' =============================================================================
' Leave OVERRIDE_PORT empty ("") to auto-detect Clash mixed-port from config,
' or set a fixed port such as "7890" or "7897".
' Leave OVERRIDE_EXE empty ("") to auto-detect Antigravity.exe.
Const OVERRIDE_PORT = ""
Const DEFAULT_PORT  = "7890"
Const PROXY_HOST    = "127.0.0.1"
Const OVERRIDE_EXE  = ""

Dim WshShell, Fso, Env
Set WshShell = CreateObject("WScript.Shell")
Set Fso      = CreateObject("Scripting.FileSystemObject")
Set Env      = WshShell.Environment("Process")

Function ExtractPortFromFile(filePath)
    ExtractPortFromFile = ""
    On Error Resume Next
    Dim ts, line, trimmed, colonPos, val, lineCount, fallbackPort
    fallbackPort = ""
    Set ts = Fso.OpenTextFile(filePath, 1, False)
    If Err.Number <> 0 Then
        Err.Clear
        Exit Function
    End If

    lineCount = 0
    Do While Not ts.AtEndOfStream And lineCount < 250
        line = ts.ReadLine
        lineCount = lineCount + 1
        trimmed = LCase(Trim(line))

        If Left(trimmed, 11) = "mixed-port:" Or Left(trimmed, 17) = "verge_mixed_port:" Then
            colonPos = InStr(trimmed, ":")
            val = Trim(Mid(trimmed, colonPos + 1))
            If InStr(val, "#") > 0 Then val = Trim(Left(val, InStr(val, "#") - 1))
            val = Replace(Replace(val, """", ""), "'", "")
            If IsNumeric(val) And CLng(val) > 0 And CLng(val) <= 65535 Then
                ts.Close
                ExtractPortFromFile = val
                Exit Function
            End If
        ElseIf Left(trimmed, 5) = "port:" And fallbackPort = "" Then
            colonPos = InStr(trimmed, ":")
            val = Trim(Mid(trimmed, colonPos + 1))
            If InStr(val, "#") > 0 Then val = Trim(Left(val, InStr(val, "#") - 1))
            val = Replace(Replace(val, """", ""), "'", "")
            If IsNumeric(val) And CLng(val) > 0 And CLng(val) <= 65535 Then
                fallbackPort = val
            End If
        End If
    Loop
    ts.Close
    Err.Clear
    On Error GoTo 0

    ExtractPortFromFile = fallbackPort
End Function

Function DetectClashPort()
    If OVERRIDE_PORT <> "" Then
        DetectClashPort = OVERRIDE_PORT
        Exit Function
    End If

    On Error Resume Next
    Dim appData, userProfile, candidates, path, portVal, bestPort, bestDate, hasBest, fDate
    appData     = WshShell.ExpandEnvironmentStrings("%APPDATA%")
    userProfile = WshShell.ExpandEnvironmentStrings("%USERPROFILE%")

    candidates = Array( _
        appData & "\io.github.clash-verge-rev.clash-verge-rev\clash-verge.yaml", _
        appData & "\io.github.clash-verge-rev.clash-verge-rev\verge.yaml", _
        appData & "\io.github.zzzgydi.clash-verge\clash-verge.yaml", _
        appData & "\io.github.zzzgydi.clash-verge\verge.yaml", _
        appData & "\clash-nyanpasu\clash-config.yaml", _
        appData & "\mihomo-party\mihomo.yaml", _
        appData & "\clash-party\mihomo.yaml", _
        appData & "\clash_win\config.yaml", _
        userProfile & "\.config\clash\config.yaml" _
    )

    hasBest  = False
    bestPort = ""

    For Each path In candidates
        If Fso.FileExists(path) Then
            portVal = ExtractPortFromFile(path)
            If portVal <> "" Then
                fDate = Fso.GetFile(path).DateLastModified
                If (Not hasBest) Or (fDate > bestDate) Then
                    bestPort = portVal
                    bestDate = fDate
                    hasBest  = True
                End If
            End If
        End If
        Err.Clear
    Next
    On Error GoTo 0

    If hasBest And bestPort <> "" Then
        DetectClashPort = bestPort
    Else
        DetectClashPort = DEFAULT_PORT
    End If
End Function

Function DetectAntigravityExe()
    If OVERRIDE_EXE <> "" Then
        If Fso.FileExists(OVERRIDE_EXE) Then
            DetectAntigravityExe = OVERRIDE_EXE
            Exit Function
        End If
    End If

    Dim candidates, p, lnkPath, sc
    candidates = Array( _
        WshShell.ExpandEnvironmentStrings("%LOCALAPPDATA%\Programs\antigravity\Antigravity.exe"), _
        WshShell.ExpandEnvironmentStrings("%ProgramFiles%\Antigravity\Antigravity.exe"), _
        WshShell.ExpandEnvironmentStrings("%ProgramFiles(x86)%\Antigravity\Antigravity.exe") _
    )

    For Each p In candidates
        If Fso.FileExists(p) Then
            DetectAntigravityExe = p
            Exit Function
        End If
    Next

    On Error Resume Next
    lnkPath = WshShell.ExpandEnvironmentStrings("%APPDATA%\Microsoft\Windows\Start Menu\Programs\Antigravity.lnk")
    If Fso.FileExists(lnkPath) Then
        Set sc = WshShell.CreateShortcut(lnkPath)
        If Err.Number = 0 And Fso.FileExists(sc.TargetPath) Then
            DetectAntigravityExe = sc.TargetPath
            Exit Function
        End If
    End If
    Err.Clear
    On Error GoTo 0

    DetectAntigravityExe = ""
End Function

Dim proxyPort, proxyUrl, noProxy, bypassList
proxyPort  = DetectClashPort()
proxyUrl   = "http://" & PROXY_HOST & ":" & proxyPort
noProxy    = "localhost,127.0.0.1,::1"
bypassList = "localhost;127.0.0.1;[::1];<local>"

' Inject proxy environment variables ONLY for Antigravity and its child processes
Env("HTTP_PROXY")  = proxyUrl
Env("HTTPS_PROXY") = proxyUrl
Env("http_proxy")  = proxyUrl
Env("https_proxy") = proxyUrl
Env("NO_PROXY")    = noProxy
Env("no_proxy")    = noProxy

Dim exePath
exePath = DetectAntigravityExe()

If exePath = "" Then
    MsgBox "Antigravity.exe was not found. Please re-run install.bat or set OVERRIDE_EXE in this script.", vbCritical, "Antigravity (Clash)"
    WScript.Quit 1
End If

Dim cmd, i, arg, dryRun
dryRun = False
cmd = """" & exePath & """ --proxy-server=""" & proxyUrl & """ --proxy-bypass-list=""" & bypassList & """"

For i = 0 To WScript.Arguments.Count - 1
    arg = WScript.Arguments(i)
    If arg = "--dry-run" Then
        dryRun = True
    Else
        cmd = cmd & " """ & arg & """"
    End If
Next

If dryRun Then
    WScript.Echo "PROXY_URL=" & proxyUrl
    WScript.Echo "NO_PROXY=" & noProxy
    WScript.Echo "EXE_PATH=" & exePath
    WScript.Echo "CMD=" & cmd
    WScript.Quit 0
End If

WshShell.CurrentDirectory = Fso.GetParentFolderName(exePath)
WshShell.Run cmd, 1, False
