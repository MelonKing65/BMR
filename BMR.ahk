#NoEnv
#SingleInstance Force
SendMode Event
SetKeyDelay, 30, 30
CoordMode, Mouse, Screen
CoordMode, Pixel, Screen

; close any other copy of BMR (or the old BlockHem) that is still running (for example one started from another folder),
; so two copies never answer the same hotkeys or send the same webhook message twice
CloseOtherCopies()

; BMR  -  Version 2.4.0
global BmrVer := "2.4.0"             ; shown under every Discord message and in BMR.log

; ------------------------------ NOTES ------------------------------
; Built for Windows Scaling 100% and Roblox Fullscreen (screen detection supports 1920x1080 and 2560x1440)
; Must have auto run enabled
; Keep these next to this script:
;   bmr_icon.png   - icon shown on the Discord embeds
;   ui\            - pictures for this window
;   hud\           - bottom-right icons (biomes, weather, day/night, luck) and digit shapes
; Biome banners are read as text (OCR), so they work at any screen size
; Rare blocks, luck and the clock are read with the built-in Windows 10/11 text recognition (OCR)
; Settings and stats are saved to BMR.ini in the same folder
; Make you are solo in a Private Server, players can body block
; Owner: Melon (Discord: melonking665)
; Contributor: Comedic Chicken
; Notify if any bugs or problems occur
; The window is drawn with HTML/CSS inside an embedded browser control (AutoHotkey v1.1)

; ------------------------------ KEYBINDS ------------------------------
; F1 = start
; F2 = pause / resume
; F3 = stop

; ------------------------------ GLOBALS ------------------------------
global iniFile := A_ScriptDir "\BMR.ini"
if (!FileExist(iniFile) && FileExist(A_ScriptDir "\BlockHem.ini"))   ; renamed from BlockHem: keep the old settings and stats
    FileCopy, %A_ScriptDir%\BlockHem.ini, %iniFile%
global FirstRun := !FileExist(iniFile)               ; no settings yet: a new user, who gets the tutorial
global IconFile := A_ScriptDir "\bmr_icon.png"
global BiomeIconDir := A_ScriptDir "\biome_icons"   ; big picture for biome messages (<biome>.png)
; Screen size (Setup tab). R scales every position from 2560x1440 to the chosen size.
global ScreenMode := "auto"
global ScreenLabel := ""
global CustomW := 0
global CustomH := 0
global R := 1.0
global HudInfo := ""             ; what the last look at the bottom-right icons saw (for the test report)
global Held := {}               ; keys the macro is holding down right now
global CamTurn := 355           ; right-drag pixels for the 180 degree camera turn (depends on Roblox camera sensitivity)
global PlaySpeed := 1          ; how fast the click pattern is played (1 = as recorded)
global BugFiles := []           ; pictures and videos picked for a bug report (bug.ahk)
global BugJob := ""
global BugLast := 0
global UpdReq := ""
global UpdT := 0
global TurnFix := 0             ; what the camera check adds to CamTurn (AimCheck)
global CamTilt := 250           ; right-drag pixels to tilt the camera down (Roblox stops at about 80 degrees)
global PatternFile := A_ScriptDir "\ClickPattern.rec"   ; TinyTask recording that is played while collecting
global CollectMin := 5          ; minutes to collect before resetting and walking back (0 = until the biome changes)
global PendingStart := ""       ; a biome-start message waiting for the bottom-right icons to come back
global LastHud := ""            ; last time weather / time of day were read successfully
global RareTestEnd := 0
global RareTestSent := ""
global RareTestPend := ""
global RareTestImgs := 0
global RareQueue := []           ; rare finds waiting 8 seconds before they are sent (see QueueRareReport)
global LastLuck := ""
global DetectMin := 0            ; Detect Minimum: rare finds more common than 1/DetectMin are not sent
global RarePend := ""            ; a rare find still waiting for its [1/xxx] to be readable
global PlayerName := ""         ; your Roblox display name (rare block detection)
global scanSafe := false        ; true while the macro is standing still (light screen reading allowed)
global scanIdle := false        ; true only while the macro is just waiting (heavy full-screen search allowed)
global ocrBusy := false
global ocrSince := 0             ; when the current screen read started
global OcrFile := ""             ; the last picture that was read
global OcrFails := 0             ; failed reads in a row
global OcrReads := 0             ; good reads since the last hourly log line
global ScanErrors := 0
global CycleStart := 0           ; when this cycle's camera reset began
global ShowCap := 0              ; Setup tab: show this window in screenshots while nothing is being read
global NavGK := ""               ; remembered patch of ground (see NavGroundKey)
global NavBusy := false          ; the walk to the crate shop is being tested
global TestBusy := false         ; a one-off screen test is running
global FailsafeMin := 11         ; minutes without a reset before one is forced
global CrateTestEnd := 0
global CrateTestSent := ""
global CrateTestImgs := 0
global LastRareKey := ""
global LastRareTick := 0
global StopReason := ""
global running := false
global paused := false
global stopRequested := false
global restartReq := false      ; set when a biome changes: the cycle restarts
global restartAt := 0           ; tick count when the restarted cycle may begin
global state := "Stopped"
global cycles := 0
global runMs := 0
global lastTick := A_TickCount
global saveTick := 0
global SessionStart := 0
global SessionBiomes := 0
global PresOn := 1, PresReady := false, PresNow := false, PresNext := 0, PresHits := 0, PresTries := 0, PresNextTry := 0      ; Santa's presents
global NavZf := 1
global BagLast := "", BagTotal := 0, BagSeen := false, BagNext := 0, BagMiss := 0, BagCand := "", BagHits := 0
global hMain, wb, doc, wnd, pIPAO, pTA
global WIN_W := 880
global WinH := 572
global FxLevel := 1   ; 2 = Max, 1 = Balanced, 0 = Low

; misc toggles (all off by default)
global Opt := {}
global MasterOf := {}
global AllToggleKeys := []
global PingList := [["ping_rareblock", "Notify when a rare block spawns"]
    , ["ping_biome", "Notify when a biome spawns"]
    , ["ping_crateshop", "Notify when crate shop resets"]
    , ["ping_rarecrate", "Notify when a rare crate spawns"]]
global MsgList := [["msg_biome", "Message when a biome spawns"]
    , ["msg_rareblock", "Message when a rare block spawns"]]

; webhook
global WebhookUrl := ""
global MentionId := ""
global MentionType := "User"
global HookQ := []
global HookReq := ""
global HookCur := ""
global HookStart := 0
global LastCrateSlot := ""

; lifetime stats
global lifeRuntimeMs := 0
global TourAt := -1
global lifeCycles := 0
global lifeCrates := 0
global lifeRares := 0
global lifeBought := 0          ; crates bought in the crate shop

; crate shop (Crates tab)
global ShopAuto := 0            ; buy crates automatically
global ShopMsg := 1             ; Discord message for every claimed worker
global ShopBuy := {}            ; crate types to buy
global WorkerPing := {}         ; worker rarities that ping
global ShopNextAt := 0          ; next trip (UTC seconds)
global ShopTries := 0
global ShopNow := false         ; on a shop trip right now

; rejoining (Rejoin tab)
global RejoinOn := 1
global RejoinPing := 0
global RejoinLink := ""
global Rejoining := false
global LostWhy := ""

; what BMR does while running (Home tab)
global CollectOn := 1           ; collect blocks; 0 = only watch, also in the background
global StayOn := 1              ; only watching: a tiny input every 15 minutes, so Roblox does not disconnect
global Collecting := false      ; a collecting cycle is under way

; milestones (Milestones tab)
global MsJump := 0, MsStuds := 0, MsPlace := 0, MsHell := 0
global MsMode := ""             ; what the held milestone keys are for right now
global MsKeys := {}             ; milestone keys that are down (not in Held: they must not stop the screen reading)
global MsZoomTop := 99, ChatNext := 0, ChatSeen := {}, ChatBase := false, RareSelf := "", RareSelfFor := "", OcrLang := ""
global MsZoom := 8                ; placing: wheel steps closer to the player
global MsS := "", MsX0 := 0, MsOwe := 0, MsTrim := 0, MsLookT := 0       ; keeping the stud steps in place (see MsLook)
global MpOn := 1, MpNow := false, MpNextAt := 0, MpTries := 0, MpForce := false, MpBase := true      ; milestone progress page
global Finds := []              ; every rare block found (Stats tab)
global MsHalt := false          ; placing stopped itself, because the block went missing
global NowMode := "collect"     ; hell / place / collect / watch
global BackDC := 0, BackT := 0, BackState := "", BackForce := false

; clips of rare finds (Clips tab)
global ClipApp := "off"         ; off / medal / obs
global ClipKeys := {}           ; hotkey per app
global ClipDirs := {}           ; clips folder per app ("" = found by itself)
global ClipJobs := []           ; clips being made
global ClipWait := []           ; rare find messages waiting for their clip
global Biome := {}
global BiomeKeys := ["arctic", "overworld", "void", "hell", "heaven", "glitch", "golden"]
global BName := {arctic: "Arctic", overworld: "Overworld", void: "Void", hell: "Hell", heaven: "Heaven", glitch: "Glitch", golden: "Golden"}
; embed colours: Overworld green, Arctic light blue, Hell orange, Void purple, Heaven white, Golden gold, Glitch cyan
global BColor := {arctic: 8246268, overworld: 2278750, void: 9133302, hell: 16348950, heaven: 16711422, glitch: 65535, golden: 16766720}
global BEmoji := {arctic: "\u2744\ufe0f", overworld: "\ud83c\udf33", void: "\ud83d\udd2e", hell: "\ud83d\udd25", heaven: "\u2601\ufe0f", glitch: "\ud83d\udc7e", golden: "\ud83d\udc51"}
global BiomePing := {}          ; which biomes ping you (Alerts tab)

; biome detection
global CurBiome := ""
global CurBiomeStart := 0
global CurBiomeSent := false
global BX := -1
global BY := -1
global BIdx := 0
global BPend := ""              ; a first sighting waiting to be confirmed on the next scan

LoadSettings()
LoadShop()
LoadRejoin()
LoadClips()
LoadWatch()
LoadPres()
LoadMile()
LoadProg()
FindsLoad()
IniRead, FxLevel, %iniFile%, UI, fxlevel, 1
FxLevel := (FxLevel = 0 || FxLevel = 2) ? FxLevel + 0 : 1
IniRead, ShowCap, %iniFile%, UI, show_capture, 0
ShowCap := (ShowCap = 1) ? 1 : 0
; tutorial: a number = the page it was closed at, "done" = finished or skipped, -1 = not needed
IniRead, TourAt, %iniFile%, UI, tutorial, %A_Space%
TourAt := Trim(TourAt)
if (TourAt = "")
    TourAt := (FirstRun || (WebhookUrl = "" && lifeRuntimeMs < 60000)) ? 0 : -1
TourAt := RegExMatch(TourAt, "^\d+$") ? TourAt + 0 : -1
IniRead, CollectMin, %iniFile%, Macro, collect_min, 5
CollectMin := (CollectMin >= 0 && CollectMin <= 600) ? CollectMin + 0 : 5
IniRead, PlayerName, %iniFile%, Player, name, %A_Space%
PlayerName := Trim(PlayerName)
IniRead, CamTurn, %iniFile%, Macro, cam_turn, 355
CamTurn := RegExMatch(CamTurn, "^-?\d+$") ? CamTurn + 0 : 355
IniRead, PlaySpeed, %iniFile%, Macro, speed, 1
PlaySpeed := CleanSpeed(PlaySpeed)
IniRead, CamTilt, %iniFile%, Macro, cam_tilt, 250
CamTilt := RegExMatch(CamTilt, "^-?\d+$") ? CamTilt + 0 : 250
if (CamTurn = 500 && CamTilt = 340)                 ; the old defaults: use the new ones
    CamTurn := 355, CamTilt := 250
IniRead, DetectMin, %iniFile%, Player, detect_min, 0
DetectMin := RegExMatch(DetectMin, "^\d+$") ? DetectMin + 0 : 0
IniRead, ScreenMode, %iniFile%, Screen, mode, auto
IniRead, CustomW, %iniFile%, Screen, w, 0
IniRead, CustomH, %iniFile%, Screen, h, 0
CustomW += 0, CustomH += 0
ApplyScreen()
for _, k in BiomeKeys {
    IniRead, v, %iniFile%, BiomePing, %k%, 1
    BiomePing[k] := (v = 0) ? 0 : 1
}

; ------------------------------ UI ------------------------------
; make the embedded browser use the modern (IE11) engine for this AutoHotkey exe
if (A_IsCompiled)
    exeName := A_ScriptName
else
    SplitPath, A_AhkPath, exeName
RegWrite, REG_DWORD, HKCU\Software\Microsoft\Internet Explorer\Main\FeatureControl\FEATURE_BROWSER_EMULATION, %exeName%, 11001
; let it draw with the graphics card instead of the CPU (much smoother)
RegWrite, REG_DWORD, HKCU\Software\Microsoft\Internet Explorer\Main\FeatureControl\FEATURE_GPU_RENDERING, %exeName%, 1

if (FileExist(A_ScriptDir "\ui\bmr.ico"))
    Menu, Tray, Icon, %A_ScriptDir%\ui\bmr.ico
Gui, +AlwaysOnTop -Caption +0x20000 +HwndhMain
Gui, Color, 0A0C1C
Gui, Margin, 0, 0
Gui, Add, ActiveX, x0 y0 w%WIN_W% h%WinH% vwb, Shell.Explorer
wb.Silent := true
wb.Navigate("about:blank")
startT := A_TickCount
while (wb.ReadyState < 4 && A_TickCount - startT < 5000)
    Sleep, 20
doc := wb.Document
doc.open()
doc.write(BuildHtml())
doc.close()
startT := A_TickCount
while (doc.readyState != "complete" && A_TickCount - startT < 5000)
    Sleep, 20
wnd := doc.parentWindow
wnd.ahk := new JSBridge

; let Ctrl+V, Backspace, Delete, arrows etc. work inside the text boxes
pIPAO := ComObjQuery(wb, "{00000117-0000-0000-C000-000000000046}")
pTA := NumGet(NumGet(pIPAO + 0) + 5 * A_PtrSize)
OnMessage(0x100, "OnBrowserKey")
OnMessage(0x101, "OnBrowserKey")

try {
    wnd.boot(BuildState())   ; fills everything in
    LoadArt()
} catch e {
    MsgBox, 16, BMR, The window failed to load.`nPlease send a screenshot of this to melonking665 on Discord
}

Gui, Show, Hide w%WIN_W% h%WinH%, BMR
ShapeWindow()
Gui, Show, w%WIN_W% h%WinH%, BMR
; the macro's screen reading looks "through" this window (Windows 10 2004+). It also won't
; show up in screenshots or recordings.
; The Setup tab switch shows it in screenshots, but never while the screen is being read.
ApplyCapture()
SetState("Stopped")
RefreshButtons()
OnExit, DoExit
SetTimer, UpdateClock, 500
SetTimer, CrateCheck, 1000
SetTimer, RareSelfLabel, -1500
SetTimer, UpdCheck, -2500
return

; ------------------------------ LABELS ------------------------------
GuiClose:
CloseApp:
    ExitApp
return

DoExit:
    SaveStats()
    ExitApp
return

PauseLabel:
    DoTogglePause()
return

StopLabel:
    DoStop()
return

HookPumpLabel:
    HookPump()
return

ScreenTestLabel:
    TestBusy := true
    ApplyCapture()
    FileAppend, % A_Now " - screen test started`n", %A_ScriptDir%\BMR.log
    WinActivate, ahk_exe RobloxPlayerBeta.exe
    Sleep, 600
    try testRes := ScreenTest()
    catch e
        testRes := "Test failed: " (IsObject(e) ? e.Message " (line " e.Line ")" : e)
    FileAppend, % A_Now " - screen test: " testRes "`n", %A_ScriptDir%\BMR.log
    JS("toast", testRes)
    JS("testDone", testRes)
    TestBusy := false
return

TestRareLabel:
    TestBusy := true
    ApplyCapture()
    Sleep, 150
    lk := BlockLookup("Chromatic Regalia")
    hudT := ReadHud(true)
    HookRare(lk.name, lk.rarity, hudT, true, true, hudT.biome)
    TestBusy := false
return

; crate shop restocks every 10 minutes on the clock (XX:00, XX:10, XX:20 ...)
CrateCheck:
    nowUtc := A_NowUTC
    if (Mod(SubStr(nowUtc, 11, 2) + 0, 10) = 0 && SubStr(nowUtc, 13, 2) + 0 < 30) {
        slot := SubStr(nowUtc, 1, 12)
        if (slot != LastCrateSlot) {
            LastCrateSlot := slot
            if (Opt["pings_master"] && Opt["ping_crateshop"])
                HookCrate()
        }
    }
return

UpdateClock:
    Critical
    ApplyCapture()
    now := A_TickCount
    if (state = "Running") {
        d := now - lastTick
        runMs += d
        lifeRuntimeMs += d
        saveTick++
        if (saveTick >= 20) {
            saveTick := 0
            SaveStats()
        }
    }
    lastTick := now
    JS("setClock", FmtTime(runMs), FmtTime(lifeRuntimeMs))
    JS("setShopLine", ShopStatus())
    JS("setWatchLine", WatchStatus())
    JS("setRareLine", RareProblem())
return

; ------------------------------ HOTKEYS ------------------------------
F1::
    JS("flashKey", 1)
    SetTimer, StartMacro, -1
return

F2::
    JS("flashKey", 2)
    DoTogglePause()
return

F3::
    JS("flashKey", 3)
    DoStop()
return

; F4: rare block replay test (60 seconds, works on a video of a rare find)
F4::
    StartRareTest()
return

; reads the rare block line from whatever is on screen for 60 seconds, even when Roblox is not the
; active window. Everything it reads goes to BMR_raretest.txt; a match sends a TEST rare find.
StartRareTest() {
    global RareTestEnd, RareTestSent, RareTestPend, RareTestImgs
    RareTestEnd := A_TickCount + 60000
    RareTestSent := ""
    RareTestPend := ""
    RareTestImgs := 0
    Loop, Files, %A_ScriptDir%\debug_rare_*.png
        FileDelete, %A_LoopFileFullPath%
    f := A_ScriptDir "\BMR_raretest.txt"
    if (FileExist(f))
        FileDelete, %f%
    FileAppend, % "BMR rare block test  " A_Now "  screen " A_ScreenWidth "x" A_ScreenHeight "`r`n", %f%
    FileAppend, % GlyphSelfTest() "`r`n", %f%
    if (!(Opt["pings_master"] && Opt["ping_rareblock"]) && !(Opt["msgs_master"] && Opt["msg_rareblock"]))
        FileAppend, % "NOTE: both rare block switches are off in the Alerts tab, so this test works but real finds are NOT sent`r`n", %f%
    JS("toast", "Rare block test running for 60 seconds")
    SetTimer, RareTestLabel, 250
}

RareTestLabel:
    RareTestTick()
return

RareReportLabel:
    RareReportTick()
return

CrateTestLabel:
    CrateTestTick()
return

CamTestLabel:
    if (running || NavBusy)
        return
    stopRequested := false, restartReq := false, paused := false
    MoveOutOfTheWay()
    WinActivate, ahk_exe RobloxPlayerBeta.exe
    Sleep, 500
    try ResetAndAim()
    ReleaseKeys()
    JS("toast", "Camera test done")
return

RareTestTick() {
    global ClipApp, DetectMin, RareQueue, RareTestEnd, RareTestSent, RareTestPend
    f := A_ScriptDir "\BMR_raretest.txt"
    if (A_TickCount > RareTestEnd) {
        SetTimer, RareTestLabel, Off
        FileAppend, % "done: " ((RareTestSent != "") ? "matched " RareTestSent : "no rare block for your name was read") "`r`n", %f%
        JS("toast", (RareTestSent != "") ? "Rare test: detected " RareTestSent : "Rare test: nothing detected (see BMR_raretest.txt)")
        return
    }
    if (RareTestSent != "" && RareQueue.Length() && A_TickCount >= RareQueue[1].due)     ; let the find be sent first
        return
    t0 := IsObject(RareTestPend) ? RareTestPend.t : A_TickCount
    found := RareStep(RareTestPend, f)
    if (IsObject(found) && RareTestSent = "") {
        RareTestSent := found.block " (" found.rarity ")"
        if (BelowDetectMin(found.rarity)) {
            FileAppend, % "    -> detected " RareTestSent ", but it is below your Detect Minimum (1/" Commas(DetectMin) "), so nothing is sent`r`n", %f%
            JS("toast", "Rare test: " RareTestSent " - below Detect Minimum, not sent")
        } else {
            FileAppend, % "    -> detected " RareTestSent ", test message sent in 8 seconds (after reading weather / time / luck / biome)`r`n", %f%
            QueueRareReport(found.block, found.rarity, true, true, t0)
            JS("toast", "Rare test: detected " RareTestSent (ClipApp = "off" ? " - sending in 8 seconds" : " - clip in 5 seconds, then sending"))
        }
    }
}

CloseOtherCopies() {
    prev := A_DetectHiddenWindows
    DetectHiddenWindows, On
    WinGet, ids, List, ahk_class AutoHotkey
    closed := 0
    Loop, %ids%
    {
        id := ids%A_Index%
        if (id + 0 = A_ScriptHwnd + 0)
            continue
        WinGetTitle, wt, ahk_id %id%
        if (RegExMatch(wt, "i)\\(BlockHem|BMR)[^\\]*\.(ahk|exe) - AutoHotkey")) {
            PostMessage, 0x111, 65307, , , ahk_id %id%      ; asks that copy to exit
            closed++
        }
    }
    DetectHiddenWindows, %prev%
    if (closed)
        Sleep, 300                                         ; let it release the hotkeys
}

DoStop() {
    global running, stopRequested, paused, NavBusy
    if (!running && !NavBusy)
        return
    stopRequested := true
    paused := false
    ReleaseKeys()
}

; pause is cooperative: the macro waits inside Wait() while paused
DoTogglePause() {
    global running, state, paused, lastTick
    if (!running)
        return
    if (paused) {
        SetState("Running")
        lastTick := A_TickCount
        RefreshButtons()
        HookSession("resume")
        WinActivate, ahk_exe RobloxPlayerBeta.exe
        Sleep, 200
        paused := false
    } else {
        paused := true
        ReleaseKeys()
        SetState("Paused")
        RefreshButtons()
        SaveStats()
        HookSession("pause")
    }
}

; ------------------------------ MAIN LOOP ------------------------------
StartMacro:
    if (running || NavBusy)
        return
    running := true
    paused := false
    ApplyCapture()
    stopRequested := false
    restartReq := false
    restartAt := 0
    runMs := 0
    cycles := 0
    SessionBiomes := 0
    SessionStart := UnixNow()
    BagReset()
    PresReady := false, PresHits := 0, PresTries := 0, PresNext := 0, PresNextTry := 0
    StopReason := ""
    lastTick := A_TickCount
    Collecting := false
    ChatBase := false, ChatSeen := {}, ChatNext := 0
    if (RareProblem() != "")
        DebugLog("rare find check: " RareProblem()), JS("toast", "Rare finds: " RareProblem(), 1)
    else
        DebugLog("rare find check: ok, Windows text reading in " (OcrLang != "" ? OcrLang : "?"))
    leftLog := 0
    MpBase := true, MpNextAt := 0, MpTries := 0, MpForce := false
    MsHalt := false, MsMode := "", NowMode := ActMode()
    if (NowMode != "watch")
        MoveOutOfTheWay()
    JS("setCycles", 0)
    SetState("Running")
    RefreshButtons()
    HookSession("start")
    ShopNextAt := ShopNextRestock(), ShopTries := 0      ; the first trip is at the next restock, not at Start
    DebugLog("crate shop: " ShopStatus())
    CycleStart := A_TickCount, OcrFails := 0, OcrReads := 0, ScanErrors := 0
    ApplyScreen()
    DebugLog("macro started, BMR " BmrVer ", " A_ScreenWidth "x" A_ScreenHeight ", camera " CamTurn " / " CamTilt "  (rare block switches: ping " (Opt["pings_master"] && Opt["ping_rareblock"] ? "on" : "off") ", message " (Opt["msgs_master"] && Opt["msg_rareblock"] ? "on" : "off") ", name '" PlayerName "', Detect Minimum " DetectMin ")")
    DllCall("SetThreadExecutionState", "UInt", 0x80000003)     ; keep the PC and the screen awake while running
    SetTimer, MsTickLabel, 10
    if (NowMode != "watch")
        WinActivate, ahk_exe RobloxPlayerBeta.exe
    else
        DebugLog("only watching: collecting is off" (ShopAuto ? ", crate shop trips are on" : ", crate shop trips are off"))
    if (NowMode = "collect" && !LoadPattern().Length()) {
        JS("toast", "ClickPattern.rec is missing or empty - put it next to BMR.ahk", 1)
        FileAppend, % A_Now " - ClickPattern.rec missing or empty`n", %A_ScriptDir%\BMR.log
    }
    Loop
    {
        try {
            ; one cycle: reset, zoom out, turn the camera round and down, then play the click
            ; pattern until the biome changes or a rare block is found (both throw "restart")
            scanSafe := true, scanIdle := true
            if (restartAt > A_TickCount)
                Wait(restartAt - A_TickCount)   ; biome changed: 5 seconds before starting again
            waitT := A_TickCount + 15000      ; a rare find message is sent first (it reads the bottom-right icons)
            while (RareQueue.Length() && A_TickCount < waitT)
                Wait(250)
            if (ShopDue()) {                  ; crates to buy: go to the shop first, then start collecting
                backWin := (ActMode() != "watch") ? 0 : WinExist("A")
                try ShopTrip()
                finally
                    ReturnTo(backWin)         ; only watching: back to the window you were using
                continue
            }
            if (PresDue()) {                  ; Santa's present is ready: fetch it first
                backWin := (ActMode() != "watch") ? 0 : WinExist("A")
                try PresTrip()
                finally
                    ReturnTo(backWin)
                continue
            }
            if (MpDue()) {                    ; every hour: read the milestones
                backWin := (ActMode() != "watch") ? 0 : WinExist("A")
                try MpTrip()
                finally
                    ReturnTo(backWin)
                continue
            }
            NowMode := ActMode()
            if (NowMode = "watch") {
                WatchLoop()
                continue
            }
            Collecting := true
            CycleStart := A_TickCount
            if (NowMode = "hell")                 ; milestone: die in Hell until the biome is over
                HellRun()
            if (NowMode = "place")                ; milestone: place blocks instead of collecting
                PlaceRun()
            ResetAndAim()
            if (!LoadPattern().Length()) {
                Wait(1000)                    ; no pattern: just keep watching the screen
                continue
            }
            MsLookReset()
            MsMode := "collect"                   ; from here on: jumping / stud steps, if switched on
            Loop
                PlayPattern()
        } catch e {
            MsMode := ""
            ReleaseKeys()
            Collecting := false
            if (!IsObject(e) && e = "mode")
                continue
            if (!IsObject(e) && e = "restart" && NowMode = "watch")      ; only watching: nothing to restart
                continue
            if (!IsObject(e) && e = "restart") {
                CycleStart := A_TickCount            ; the failsafe counts from here
                cycles++
                lifeCycles++
                JS("setCycles", cycles)
                UpdateStatsUI()
                try SaveStats()
                continue
            }
            if (!IsObject(e) && e = "lost") {        ; Roblox closed or disconnected
                if (Rejoin())
                    continue
                break
            }
            if (!IsObject(e) && e = "menu")              ; the reset at the start of the next cycle closes it
                continue
            if (!IsObject(e) && e = "shop") {
                if (A_TickCount - leftLog > 10000)
                    DebugLog(ShopDue() ? "crate shop restocked - leaving collecting to go there" : (PresDue() ? "santa: leaving collecting to open the present" : "milestones: leaving collecting to read them"))        ; the crate shop restocked: the loop starts with a trip there
                leftLog := A_TickCount
                CycleStart := A_TickCount
                continue
            }
            if (IsObject(e)) {
                ; one odd error must not end an overnight run: log it and start a new cycle
                DebugLog("error in a cycle: " e.Message " (line " e.Line ") - starting a new cycle")
                Sleep, 1000
                if (!stopRequested)
                    continue
                break
            }
            if (e != "stopped") {
                ; an unexpected error: record it instead of stopping silently
                StopReason := IsObject(e) ? e.Message " (line " e.Line ")" : e
                FileAppend, % A_Now " - stopped by error: " StopReason "`n", %A_ScriptDir%\BMR.log
                JS("toast", "Stopped: " StopReason, 1)
            }
            break
        }
    }
    MsMode := ""
    SetTimer, MsTickLabel, Off
    ReleaseKeys()
    scanSafe := false, scanIdle := false
    Collecting := false
    BagFinal()                               ; before "running" goes off, so F1 can not start in the middle of it
    running := false
    paused := false
    restartReq := false
    DllCall("SetThreadExecutionState", "UInt", 0x80000000)
    SetState("Stopped")
    RefreshButtons()
    SaveStats()
    HookSession("stop")
return

; ------------------------------ SCREEN READING (biomes, HUD, rare blocks) ------------------------------
; All screen reading happens inside Wait(), and only when there is enough time left before the
; macro's next key change. That way a check can never make a key stay held too long.
MaybeScan(left) {
    global running, paused, PlayerName, PendingStart, LastHud, RarePend, OcrReads, ScanErrors, BagNext, PresNext, NowMode, ChatNext
    static tHud := 0, tBanner := 0, tRare := 0, tPend := 0, tCrate := 0, tCut := 0, cut := false, tBeat := 0
    if (!running || paused)
        return
    if (!WinActive("ahk_exe RobloxPlayerBeta.exe") && !(Watching() && BackOk()))      ; watching works in the background too
        return
    anyHeld := KeysHeld()
    now := A_TickCount
    if (now - tBeat >= 3600000) {                ; once an hour: a sign of life in BMR.log
        if (tBeat)
            DebugLog("still watching: " OcrReads " screen reads in the last hour, " ScanErrors " errors so far")
        tBeat := now, OcrReads := 0
    }
    if (now - tCut >= 400) {                     ; black bars = a rare block cutscene: read its text more often
        tCut := now
        cut := (PlayerName != "") ? CutsceneUp() : false
    }
    if (IsObject(PendingStart) && now - tPend >= 1000 && (!anyHeld || left >= 1500)) {
        tPend := now
        h := ReadHud(false)
        if ((h.tod != "Unknown" && h.biome = PendingStart.k) || now - PendingStart.t > 20000) {
            if (h.tod != "Unknown")
                LastHud := h
            else if (IsObject(LastHud))
                h := LastHud
            p := PendingStart
            PendingStart := ""
            HookBiomeStart(p.k, p.S, p.ping, h)
        }
        return
    }
    if (PlayerName != "" && now >= ChatNext && !IsObject(RarePend) && (!anyHeld || left >= 900))      ; the chat, as a second chance
        ChatScan()
    if (now >= PresNext && (!anyHeld || left >= 700))     ; is a present ready?
        PresStep()
    if (MsStuds && MsMode = "collect" && now >= MsLookT && (!anyHeld || left >= 400))      ; stud steps: still in place?
        MsLook()
    if (now >= BagNext && NowMode != "place" && (!anyHeld || left >= 700))      ; the red number on the inventory
        BagStep()
    ; each check has its own interval. The one that has waited longest (compared with its interval)
    ; goes next, so a check can never be crowded out by the others.
    oHud := (now - tHud) / 1500
    oBan := (now - tBanner) / 1000
    oCrate := (now - tCrate) / 1200
    ; a rare find in progress gets read about 4 times a second until it is complete
    if (IsObject(RarePend)) {
        if (now - tRare >= 250 && (!anyHeld || left >= 1500)) {
            tRare := now
            RareScan()
        }
        return
    }
    oRare := (PlayerName != "") ? (now - tRare) / (cut ? 350 : 1500) : 0
    if (anyHeld) {
        if (left < 700)
            oHud := 0
        if (left < 600)
            oBan := 0, oCrate := 0
        if (left < 1500)
            oRare := 0
    }
    pick := "", pickO := 1
    if (oHud >= pickO)
        pick := "hud", pickO := oHud
    if (oBan > pickO || (pick = "" && oBan >= 1))
        pick := "banner", pickO := oBan
    if (oCrate > pickO || (pick = "" && oCrate >= 1))
        pick := "crate", pickO := oCrate
    if (oRare > pickO || (pick = "" && oRare >= 1))
        pick := "rare", pickO := oRare
    if (pick = "hud") {
        tHud := now
        HudBiomeCheck()
    } else if (pick = "banner") {
        tBanner := now
        BannerScan()
    } else if (pick = "crate") {
        tCrate := now
        CrateScan()
    } else if (pick = "rare") {
        tRare := now
        RareScan()
    }
}

; the big biome banner (e.g. "Overworld") is read as text from the middle of the screen
BannerScan() {
    global BPend
    static names := ["Overworld", "Arctic", "Void", "Hell", "Heaven", "Glitch", "Golden"]
    t := OcrRegion(A_ScreenWidth * 0.15, A_ScreenHeight * 0.18, A_ScreenWidth * 0.70, A_ScreenHeight * 0.50, 0.3)
    found := "", sure := false
    if (t != "") {
        ; a line that is just the biome name (one misread letter allowed) is the banner itself
        for _, line in StrSplit(t, "`n") {
            word := Format("{:U}", RegExReplace(line, "[^A-Za-z]"))
            if (StrLen(word) < 4 || StrLen(word) > 10)
                continue
            for _, n in names {
                nu := Format("{:U}", n)
                if (word = nu || (StrLen(nu) >= 5 && Lev(word, nu) <= 1) || (nu = "VOID" && RegExMatch(word, "^V[O0][IL1]D$"))) {
                    found := Format("{:L}", n), sure := true
                    break 2
                }
            }
        }
        if (found = "") {
            for _, n in names {
                if (RegExMatch(t, "i)(^|[^A-Za-z])" n "($|[^A-Za-z])")) {
                    found := Format("{:L}", n)
                    break
                }
            }
        }
    }
    if (found = "") {
        BPend := ""
        return
    }
    if (sure || BPend = found) {        ; a clean banner line, or seen twice in a row
        BPend := ""
        OnBiome(found)
    } else
        BPend := found
}

DetectText() {
    global ScreenLabel
    return "Screen " ScreenLabel ". Biomes are read from the big banner text and the bottom-right biome icon."
}

; The biome icon in the bottom-right row: catches a missed banner, and quietly learns the starting
; biome without counting it. A new biome must be seen twice in a row.
HudBiomeCheck() {
    global CurBiome, CurBiomeStart, BName, LastHud
    static cand := ""
    s := HudScan()
    if (s.ok && s.tod != "")                     ; remembered for messages sent while the row is hidden
        LastHud := {weather: (s.weather = "rainy") ? "Rainy" : ((s.weather = "foggy") ? "Foggy" : "Clear"), tod: (s.tod = "day") ? "Day" : "Night", clock: "", luck: "", biome: s.biome}
    found := s.biome
    if (found = "" || found = CurBiome) {
        cand := ""
        return
    }
    if (cand != found) {
        cand := found
        return
    }
    cand := ""
    if (CurBiome = "") {                         ; starting biome: just note it
        CurBiome := found
        CurBiomeStart := UnixNow()
        JS("setBiome", found, BName[found], CurBiomeStart)
    } else {
        DebugLog("biome change to " BName[found] " noticed from the bottom-right icon")
        OnBiome(found)
    }
}

OnBiome(k) {
    global CurBiome, CurBiomeStart, CurBiomeSent, Biome, SessionBiomes, Opt, BiomePing, BName, restartReq, restartAt, PendingStart, LastHud
    if (k = CurBiome)
        return
    now := UnixNow()
    ; restart the cycle 5 seconds from now (set first, so nothing below can prevent it)
    restartAt := A_TickCount + 5000
    restartReq := true
    ; the banner hides the bottom-right icons, so the end message uses the last good reading
    hud := ReadHud(false)
    if (hud.biome != k)                  ; the row still shows the old biome (or nothing): read it again later
        hud := {weather: "Unknown", tod: "Unknown", clock: "", luck: "", biome: ""}
    if (IsObject(PendingStart))          ; an earlier start message never got its reading: send it first
        HookBiomeStart(PendingStart.k, PendingStart.S, PendingStart.ping, IsObject(LastHud) ? LastHud : hud)
    PendingStart := ""
    if (CurBiome != "" && CurBiomeSent)
        HookBiomeEnd(CurBiome, CurBiomeStart, now, IsObject(LastHud) ? LastHud : hud)
    CurBiome := k
    CurBiomeStart := now
    Biome[k] := Biome[k] + 1
    SessionBiomes++
    try SaveStats()
    UpdateStatsUI()
    JS("setBiome", k, BName[k], now)
    wantMsg := Opt["msgs_master"] && Opt["msg_biome"]
    wantPing := Opt["pings_master"] && Opt["ping_biome"] && BiomePing[k]
    CurBiomeSent := (wantMsg || wantPing) ? true : false
    if (CurBiomeSent) {
        if (hud.tod != "Unknown")
            HookBiomeStart(k, now, wantPing, hud)
        else                              ; sent as soon as the icons are visible again (max 20 s)
            PendingStart := {k: k, S: now, ping: wantPing, t: A_TickCount}
    }
}

; ------------------------------ DISCORD WEBHOOK ------------------------------
; Messages are queued and sent in the background, so the macro never waits on Discord.
HookValid() {
    global WebhookUrl
    return RegExMatch(Trim(WebhookUrl), "i)^https://(canary\.|ptb\.)?discord(app)?\.com/api/webhooks/")
}

QueueHook(json, label, isTest := false, img := "", v2 := false, alts := "") {
    global HookQ
    if (!HookValid()) {
        if (isTest)
            JS("testResult", 0, "no valid webhook URL")
        return
    }
    HookQ.Push({json: json, label: label, test: isTest, tries: 0, notBefore: 0, img: img, v2: v2, alts: alts})
    SetTimer, HookPumpLabel, 100
}

HookPump() {
    global HookQ, HookReq, HookCur, HookStart, WebhookUrl
    if (IsObject(HookReq)) {
        done := 0
        err := ""
        pics := HookCur.img != "" && !InStr(HookCur.img, ".mp4")
        try done := HookReq.WaitForResponse(0)
        catch
            err := "no connection"
        if (err != "" && pics && A_TickCount - HookStart > 4000) {        ; the picture was on its way already: sending it
            DebugLog("Discord did not answer about '" HookCur.label "' - not sending it twice")       ; again could show it twice
            job := HookCur, HookReq := "", HookCur := ""
            HookDone(job, 0, "no answer from Discord (it may have arrived)")
            return
        }
        if (err = "" && !done) {
            if (A_TickCount - HookStart < (InStr(HookCur.img, ".mp4") ? 240000 : (pics ? 120000 : 20000)))      ; pictures and videos take longer
                return
            err := "timed out"
            if (pics) {
                DebugLog("Discord took too long for '" HookCur.label "' - not sending it twice")
                job := HookCur, HookReq := "", HookCur := ""
                HookDone(job, 0, "no answer from Discord (it may have arrived)")
                return
            }
        }
        job := HookCur
        req := HookReq
        HookReq := ""
        HookCur := ""
        if (err = "") {
            st := 0
            try st := req.Status
            if (st >= 200 && st < 300) {
                HookDone(job, 1, "")
                return
            }
            err := "HTTP " st
            if (pics && !st) {                         ; no readable answer, but the picture has gone out
                HookDone(job, 0, "no answer from Discord (it may have arrived)")
                return
            }
            if (st = 429) {          ; rate limited: wait as long as Discord asks
                ra := 0
                try ra := req.GetResponseHeader("Retry-After") + 0
                job.notBefore := A_TickCount + ((ra > 0 && ra < 60) ? Round(ra * 1000) + 200 : 2000)
                HookQ.InsertAt(1, job)
                return
            }
            if (st >= 400 && st < 500 && IsObject(job.alts) && job.alts.Length()) {      ; refused: the next simpler version
                info := ""
                try info := SubStr(req.ResponseText, 1, 300)
                DebugLog("Discord refused the message with the clip (" err "): " info)
                alt := job.alts.RemoveAt(1), job.json := alt.json, job.img := alt.img, job.v2 := false, job.notBefore := A_TickCount + 500
                HookQ.InsertAt(1, job)
                return
            }
            if (st >= 400 && st < 500) {  ; bad URL / deleted webhook: retrying won't help
                HookDone(job, 0, err)
                return
            }
        }
        HookRetry(job, err)
        return
    }
    if (HookQ.Length() = 0) {
        SetTimer, HookPumpLabel, Off
        return
    }
    job := HookQ[1]
    if (A_TickCount < job.notBefore)
        return
    HookQ.RemoveAt(1)
    if (!HookValid()) {
        HookDone(job, 0, "no valid webhook URL")
        return
    }
    try {
        req := ComObjCreate("WinHttp.WinHttpRequest.5.1")
        try req.Option(9) := 0x2800      ; TLS 1.2 + 1.3
        catch
            try req.Option(9) := 0x800   ; TLS 1.2 (older Windows)
        big := InStr(job.img, ".mp4") ? 120000 : ((job.img != "") ? 100000 : 15000)
        req.SetTimeouts(5000, 5000, big, big)
        hookU := Trim(WebhookUrl)
        if (job.v2)                      ; message layout with the video inside the box
            hookU .= (InStr(hookU, "?") ? "&" : "?") "with_components=true"
        req.Open("POST", hookU, true)
        body := MakeBody(job.json, ctype, job.img)
        req.SetRequestHeader("Content-Type", ctype)
        req.SetRequestHeader("User-Agent", "BMR/2.0 (AutoHotkey)")
        req.Send(body)
        HookReq := req
        HookCur := job
        HookStart := A_TickCount
    } catch {
        HookRetry(job, "no connection")
    }
}

HookRetry(job, err) {
    global HookQ
    job.tries++
    if (job.tries < 3) {
        job.notBefore := A_TickCount + 1500
        HookQ.InsertAt(1, job)
    } else
        HookDone(job, 0, err)
}

HookDone(job, ok, info) {
    JS("hookStatus", job.label, ok, info)
    if (job.test)
        JS("testResult", ok, info)
}

; multipart/form-data body: the JSON payload, bmr_icon.png (attachment://bmr.png)
; and, for biome messages, the biome picture (attachment://biome.png)
MakeBody(json, ByRef ctype, img := "") {
    static png, pngLen := -1
    global IconFile
    if (pngLen = -1) {
        pngLen := 0
        if (FileExist(IconFile)) {
            FileGetSize, sz, %IconFile%
            if (sz > 0 && sz < 8000000) {
                FileRead, png, *c %IconFile%
                pngLen := sz
            }
        }
    }
    imgLen := 0
    if (img != "" && FileExist(img)) {
        FileGetSize, isz, %img%
        if (isz > 0 && isz < 9000000) {
            FileRead, ipng, *c %img%
            imgLen := isz
        }
    }
    jpg := InStr(img, ".jpg") ? true : false
    if (jpg)
        json := StrReplace(json, "attachment://biome.png", "attachment://biome.jpg")
    b := "BMRFormBoundary7Qx2Lm"
    ctype := "multipart/form-data; boundary=" b
    p1 := "--" b "`r`nContent-Disposition: form-data; name=""payload_json""`r`nContent-Type: application/json`r`n`r`n" json "`r`n"
    p2 := pngLen ? "--" b "`r`nContent-Disposition: form-data; name=""files[0]""; filename=""bmr.png""`r`nContent-Type: image/png`r`n`r`n" : ""
    p3 := pngLen ? "`r`n" : ""
    p4 := imgLen ? "--" b "`r`nContent-Disposition: form-data; name=""files[" (pngLen ? 1 : 0) "]""; filename=""" (InStr(img, ".mp4") ? "rare.mp4""`r`nContent-Type: video/mp4" : (jpg ? "biome.jpg""`r`nContent-Type: image/jpeg" : "biome.png""`r`nContent-Type: image/png")) "`r`n`r`n" : ""
    p5 := imgLen ? "`r`n" : ""
    p6 := "--" b "--`r`n"
    ; text parts ("s") and the two pictures ("b": address + length), in order
    segs := [["s", p1], ["s", p2], ["b", &png, pngLen], ["s", p3], ["s", p4], ["b", &ipng, imgLen], ["s", p5], ["s", p6]]
    total := 0
    for _, sg in segs {
        if (sg[1] = "b")
            total += sg[3]
        else if (sg[2] != "")
            total += StrPut(sg[2], "UTF-8") - 1
    }
    VarSetCapacity(buf, total + 8, 0)
    off := 0
    for _, sg in segs {
        if (sg[1] = "b") {
            if (sg[3] > 0) {
                DllCall("RtlMoveMemory", "Ptr", &buf + off, "Ptr", sg[2], "UPtr", sg[3])
                off += sg[3]
            }
        } else if (sg[2] != "") {
            StrPut(sg[2], &buf + off, "UTF-8")
            off += StrPut(sg[2], "UTF-8") - 1
        }
    }
    arr := ComObjArray(0x11, total)
    pv := NumGet(ComObjValue(arr) + 8 + A_PtrSize, "Ptr")
    DllCall("RtlMoveMemory", "Ptr", pv, "Ptr", &buf, "UPtr", total)
    return arr
}

IconOK() {
    global IconFile
    return FileExist(IconFile) ? true : false
}

; rawName = true when the name already contains \uXXXX emoji escapes
HookField(name, value, inline := true, rawName := false) {
    return "{""name"":""" (rawName ? name : JsonEsc(name)) """,""value"":""" JsonEsc(value) """,""inline"":" (inline ? "true" : "false") "}"
}

; title may contain \uXXXX emoji escapes, so it is not escaped again here
HookPayload(title, desc, color, fields, mention := "", pingText := "", thumb := true, biomeImg := false, bigImg := false) {
    icon := IconOK()
    e := "{""title"":""" title """,""description"":""" JsonEsc(desc) """,""color"":" color
    if (fields != "")
        e .= ",""fields"":[" fields "]"
    e .= ",""author"":{""name"":""BMR"",""url"":""https://github.com/MelonKing65/BMR""" (icon ? ",""icon_url"":""attachment://bmr.png""" : "") "}"
    if (biomeImg)                                    ; biome messages: the biome picture in the top-right corner
        e .= ",""thumbnail"":{""url"":""attachment://biome.png""}"
    else if (icon && thumb)
        e .= ",""thumbnail"":{""url"":""attachment://bmr.png""}"
    if (bigImg)                                      ; a claimed worker: the screenshot, large
        e .= ",""image"":{""url"":""attachment://biome.png""}"
    e .= ",""footer"":{""text"":""BMR v" BmrVer " \u2022 by melonking665 \u2022 github.com/MelonKing65/BMR""" (icon ? ",""icon_url"":""attachment://bmr.png""" : "") "}"
    e .= ",""timestamp"":""" UtcIso() """}"
    p := "{""username"":""BMR"""
    if (mention != "")
        p .= ",""content"":""" JsonEsc(mention (pingText != "" ? " " pingText : "")) """,""allowed_mentions"":{""parse"":[""users"",""roles""]}"
    p .= ",""embeds"":[" e "]}"
    return p
}

HookSession(kind) {
    global SessionStart, cycles, SessionBiomes, lifeCycles, runMs, StopReason
    S := SessionStart
    now := UnixNow()
    if (kind = "start") {
        f := HookField("Started", "<t:" S ":F>") "," HookField("Live since", "<t:" S ":R>") "," HookField("Lifetime cycles", lifeCycles)
        HookQ_(HookPayload("\u25b6\ufe0f Macro Started", "Your farming session is now live.", 3900150, f), "Macro started")
    } else if (kind = "stop") {
        f := HookField("Started", "<t:" S ":F>") "," HookField("Ended", "<t:" now ":F>")
            . "," HookField("Session length", FmtDur(now - S)) "," HookField("Active time", FmtDur(runMs // 1000))
            . "," HookField("Cycles", cycles) "," HookField("Biomes found", SessionBiomes)
            . "," HookField("Blocks collected this session", BagText())
        if (StopReason != "")
            f .= "," HookField("Stopped because", StopReason, false)
        HookQ_(HookPayload("\u23f9\ufe0f Macro Stopped", "The farming session has ended.", 15680580, f), "Macro stopped")
    } else if (kind = "pause") {
        f := HookField("Paused", "<t:" now ":R>") "," HookField("Ran so far", FmtDur(runMs // 1000)) "," HookField("Cycles", cycles)
        HookQ_(HookPayload("\u23f8\ufe0f Macro Paused", "Press F2 or Resume to continue.", 16096779, f, "", "", false), "Macro paused")
    } else if (kind = "resume") {
        f := HookField("Resumed", "<t:" now ":R>") "," HookField("Started", "<t:" S ":R>") "," HookField("Cycles", cycles)
        HookQ_(HookPayload("\u25b6\ufe0f Macro Resumed", "Back to farming.", 2278750, f, "", "", false), "Macro resumed")
    }
}

HookQ_(json, label, img := "") {
    QueueHook(json, label, false, img)
}

BiomeImg(k) {
    global BiomeIconDir
    f := BiomeIconDir "\" k ".png"
    return FileExist(f) ? f : ""
}

HookBiomeStart(k, S, ping, hud) {
    global BName, BColor, BEmoji
    n := BName[k]
    f := HookField("Active for", "<t:" S ":R>")
        . "," HookField("\u2601\ufe0f Weather", hud.weather, true, true) "," HookField("\ud83d\udd52 Time of day", TodText(hud), true, true)
    HookQ_(HookPayload(BEmoji[k] " Biome Started: " n, "**" n "** has started!", BColor[k], f, ping ? BuildMention() : "", "", true, BiomeImg(k) != ""), "Biome started: " n, BiomeImg(k))
}

HookBiomeEnd(k, S, E, hud) {
    global BName, BEmoji, BColor
    n := BName[k]
    f := HookField("Ended", "<t:" E ":R>")
        . "," HookField("\u2601\ufe0f Weather", hud.weather, true, true) "," HookField("\ud83d\udd52 Time of day", TodText(hud), true, true)
    HookQ_(HookPayload(BEmoji[k] " Biome Ended: " n, "**" n "** has ended! It lasted " FmtDur(E - S) ".", BColor[k], f, "", "", true, BiomeImg(k) != ""), "Biome ended: " n, BiomeImg(k))
}

HookCrate() {
    t := UnixNow()
    slot := t - Mod(t, 600)
    f := HookField("Restocked", "<t:" slot ":R>") "," HookField("Next restock", "<t:" (slot + 600) ":R>")
    HookQ_(HookPayload("\ud83d\udce6 Crate Shop Restocked", "The crate shop just reset with new stock!", 16756768, f, BuildMention(), "Crate shop restocked!"), "Crate shop restocked")
}

UnixNow() {
    t := A_NowUTC
    EnvSub, t, 19700101000000, Seconds
    return t
}

UtcIso() {
    t := A_NowUTC
    return SubStr(t, 1, 4) "-" SubStr(t, 5, 2) "-" SubStr(t, 7, 2) "T" SubStr(t, 9, 2) ":" SubStr(t, 11, 2) ":" SubStr(t, 13, 2) "Z"
}

FmtDur(sec) {
    sec := Floor(sec + 0)
    if (sec < 0)
        sec := 0
    h := sec // 3600, m := Mod(sec // 60, 60), s := Mod(sec, 60)
    if (h)
        return h "h " Format("{:02}", m) "m " Format("{:02}", s) "s"
    if (m)
        return m "m " Format("{:02}", s) "s"
    return s "s"
}

; ------------------------------ BROWSER BRIDGE ------------------------------
; JavaScript calls ahk.Name(...) -> AutoHotkey function UI_Name(...)
class JSBridge {
    __Call(name, params*) {
        if (fn := Func("UI_" name))
            return fn.Call(params*)
    }
}

UI_Click(what) {
    if (what = "start")
        SetTimer, StartMacro, -1
    else if (what = "pause")
        SetTimer, PauseLabel, -1
    else if (what = "stop")
        SetTimer, StopLabel, -1
}

; cuts the window into its shape: raised name plate top-left, cut corners (same outline as in BuildHtml)
ShapeWindow() {
    global hMain
    pts := [0,34, 34,0, 317,0, 339,22, 853,22, 880,49, 880,538, 846,572, 25,572, 0,547]
    n := pts.Length()
    VarSetCapacity(pt, n * 4, 0)
    for i, v in pts
        NumPut(v, pt, (i - 1) * 4, "Int")
    rgn := DllCall("CreatePolygonRgn", "Ptr", &pt, "Int", n // 2, "Int", 1, "Ptr")
    DllCall("SetWindowRgn", "Ptr", hMain, "Ptr", rgn, "Int", 1)
}

; hands the pictures in the ui folder to the window
LoadArt() {
    for _, name in ["cube", "vortex", "arctic", "overworld", "void", "hell", "heaven", "glitch", "golden"] {
        b := FileBase64(A_ScriptDir "\ui\" name ".png")
        if (b != "")
            JS("setImg", name, "data:image/png;base64," b)
    }
}

FileBase64(file) {
    if (!FileExist(file))
        return ""
    FileGetSize, sz, %file%
    if (sz < 1 || sz > 4000000)
        return ""
    FileRead, bin, *c %file%
    len := 0
    DllCall("crypt32\CryptBinaryToStringW", "Ptr", &bin, "UInt", sz, "UInt", 0x40000001, "Ptr", 0, "UInt*", len)
    VarSetCapacity(out, len * 2 + 2, 0)
    if (!DllCall("crypt32\CryptBinaryToStringW", "Ptr", &bin, "UInt", sz, "UInt", 0x40000001, "Ptr", &out, "UInt*", len))
        return ""
    return StrGet(&out, len, "UTF-16")
}

; hides this window from screen capture (so the macro reads the game behind it), unless the Setup tab
; switch is on and nothing is reading the screen right now
ApplyCapture() {
    global hMain, ShowCap, running, TestBusy, NavBusy, RareTestEnd, CrateTestEnd, RareQueue
    static last := -1
    reading := running || TestBusy || NavBusy || RareTestEnd > A_TickCount || CrateTestEnd > A_TickCount || RareQueue.Length()
    want := (ShowCap && !reading) ? 0 : 0x11
    if (want = last)
        return
    if (DllCall("SetWindowDisplayAffinity", "Ptr", hMain, "UInt", want))
        last := want
}

UI_SetTour(v) {
    global iniFile
    v := (v = "done") ? "done" : v + 0
    IniWrite, %v%, %iniFile%, UI, tutorial
}

UI_SetShowCap(on) {
    global ShowCap, iniFile
    ShowCap := on ? 1 : 0
    IniWrite, %ShowCap%, %iniFile%, UI, show_capture
    ApplyCapture()
}

UI_Drag() {
    global hMain
    DllCall("ReleaseCapture")
    PostMessage, 0xA1, 2,,, ahk_id %hMain%
}

UI_Min() {
    global hMain
    WinMinimize, ahk_id %hMain%
}

UI_Close() {
    SetTimer, CloseApp, -1
}

UI_SetOpt(key, val) {
    global Opt, iniFile
    if (!Opt.HasKey(key))
        return
    Opt[key] := val ? 1 : 0
    v := Opt[key]
    IniWrite, %v%, %iniFile%, Misc, %key%
}

UI_SetBPing(key, val) {
    global BiomePing, iniFile
    if (!BiomePing.HasKey(key))
        return
    BiomePing[key] := val ? 1 : 0
    v := BiomePing[key]
    IniWrite, %v%, %iniFile%, BiomePing, %key%
}

UI_ResetDetect() {
    global BPend, CurBiome
    BPend := "", CurBiome := ""
    JS("setDetect", DetectText())
}

UI_SetCollect(v) {
    global CollectMin, iniFile
    v := Round(v + 0)
    CollectMin := (v >= 0 && v <= 600) ? v : 5
    IniWrite, %CollectMin%, %iniFile%, Macro, collect_min
    return CollectMin
}

UI_ScreenTest() {
    SetTimer, ScreenTestLabel, -3000
}

UI_SetFx(n) {
    global FxLevel, iniFile
    FxLevel := (n = 0 || n = 2) ? n + 0 : 1
    IniWrite, %FxLevel%, %iniFile%, UI, fxlevel
}

UI_SetHook(url, id) {
    global WebhookUrl, MentionId, iniFile
    WebhookUrl := Trim(url)
    MentionId := RegExReplace(id, "\D")   ; digits only, so pasting <@123> works too
    IniWrite, %WebhookUrl%, %iniFile%, Webhook, url
    IniWrite, %MentionId%, %iniFile%, Webhook, mention_id
}

UI_SetMType(t) {
    global MentionType, iniFile
    MentionType := (t = "Role") ? "Role" : "User"
    IniWrite, %MentionType%, %iniFile%, Webhook, mention_type
}

; result arrives later through testResult() in the window
UI_Test() {
    f := HookField("Status", "Webhook connected") "," HookField("Sent", "<t:" UnixNow() ":R>")
    m := BuildMention()
    QueueHook(HookPayload("\ud83e\uddea Test Message", "Your BMR webhook is working!", 5793266, f, m, m != "" ? "Mention test" : ""), "Test message", true)
}

UI_Open(what) {
    if (what = "yt")
        Run, https://www.youtube.com/@ComedicChicken
    if (what = "github")
        Run, https://github.com/MelonKing65/BMR
}

UI_Copy(text) {
    if (text = "melonking665")
        Clipboard := text
}

; "10,000,000", "10m", "2.5b", "250k" -> 10000000 ... (0 or blank = send every rare find)
UI_SetDetectMin(v) {
    global DetectMin, iniFile
    s := StrReplace(StrReplace(Trim(v), ","), " ")
    n := 0
    if (RegExMatch(s, "i)^(\d+(?:\.\d+)?)([KMB]?)$", m))
        n := Round(m1 * ((m2 = "K" || m2 = "k") ? 1000 : (m2 = "M" || m2 = "m") ? 1000000 : (m2 = "B" || m2 = "b") ? 1000000000 : 1))
    DetectMin := n
    IniWrite, %DetectMin%, %iniFile%, Player, detect_min
    return n ? Commas(n) : ""
}

; collection speed: 0.1 to 50, "10x" and "1,5" are fine too; anything else = 1
CleanSpeed(v) {
    v := RegExReplace(StrReplace(Trim(v), ",", "."), "i)\s*x$")
    if (!RegExMatch(v, "^(\d+\.?\d*|\.\d+)$") || v + 0 <= 0)
        return 1
    return RegExReplace(Format("{:.2f}", Max(0.1, Min(50, v + 0))), "\.?0+$")
}

UI_SetSpeed(v) {
    global PlaySpeed, iniFile
    PlaySpeed := CleanSpeed(v)
    IniWrite, %PlaySpeed%, %iniFile%, Macro, speed
    return PlaySpeed
}

UI_SetCam(turn, tilt) {
    global CamTurn, CamTilt, iniFile
    CamTurn := RegExMatch(Trim(turn), "^-?\d+$") ? Trim(turn) + 0 : 355
    CamTilt := RegExMatch(Trim(tilt), "^-?\d+$") ? Trim(tilt) + 0 : 250
    IniWrite, %CamTurn%, %iniFile%, Macro, cam_turn
    IniWrite, %CamTilt%, %iniFile%, Macro, cam_tilt
}

; "Test camera": reset, zoom out, turn and tilt once (only while the macro is stopped)
UI_TestCam() {
    global running
    if (running)
        return "Stop the macro first"
    SetTimer, CamTestLabel, -10
    return ""
}

UI_SetPlayer(name) {
    global PlayerName, iniFile
    PlayerName := Trim(name)
    SetTimer, RareSelfLabel, -1200
    IniWrite, %PlayerName%, %iniFile%, Player, name
}

UI_RareWatch() {
    StartRareTest()
}

UI_CrateWatch() {
    StartCrateTest()
}

; sends an example rare crate message (Legendary)
UI_TestCrate() {
    HookRareCrate("Legendary", true, true)
}

; sends an example rare find (reads weather / time / luck if Roblox is on screen)
UI_TestRare() {
    SetTimer, TestRareLabel, -10
}

; call a JavaScript function in the window (silently ignored if it fails)
JS(fn, a := "", b := "", c := "") {
    global wnd
    try wnd[fn](a, b, c)
}

OnBrowserKey(wParam, lParam, msg, hwnd) {
    global pIPAO, pTA, doc
    WinGetClass, cls, ahk_id %hwnd%
    if (cls != "Internet Explorer_Server")
        return
    if (wParam = 0x74)   ; F5 would reload and wipe the window
        return 0
    VarSetCapacity(kMsg, 48, 0)
    NumPut(A_GuiY, NumPut(A_GuiX, NumPut(A_EventInfo, NumPut(lParam, NumPut(wParam, NumPut(msg, NumPut(hwnd, kMsg)))), "UInt"), "Int"), "Int")
    Loop, 2
        rc := DllCall(pTA, "Ptr", pIPAO, "Ptr", &kMsg)
    until (wParam != 9 || doc.activeElement != "")
    if (rc = 0)
        return 0
}

BuildState() {
    global TourAt, Opt, AllToggleKeys, WebhookUrl, MentionId, MentionType, FxLevel, BiomePing, BiomeKeys, PlayerName, CollectMin, DetectMin, CamTurn, CamTilt, ShowCap, PlaySpeed
    o := ""
    for _, k in AllToggleKeys
        o .= (o = "" ? "" : ",") """" k """:" (Opt[k] ? "true" : "false")
    bp := ""
    for _, k in BiomeKeys
        bp .= (bp = "" ? "" : ",") """" k """:" (BiomePing[k] ? 1 : 0)
    return "{""ver"":""" BmrVer """,""opts"":{" o "},""bping"":{" bp "},""url"":""" JsonEsc(WebhookUrl) """,""mid"":""" JsonEsc(RegExReplace(MentionId, "\D")) """,""player"":""" JsonEsc(PlayerName) """,""dmin"":""" (DetectMin ? Commas(DetectMin) : "") """,""speed"":""" PlaySpeed """,""camturn"":" CamTurn ",""camtilt"":" CamTilt ",""mtype"":""" MentionType """,""tour"":" TourAt ",""fx"":" FxLevel ",""showcap"":" ShowCap ",""collect"":" CollectMin ",""screen"":{""mode"":""" ScreenSel() """,""w"":" CustomW ",""h"":" CustomH ",""real"":""" A_ScreenWidth "x" A_ScreenHeight """},""detect"":""" JsonEsc(DetectText()) """,""watch"":" WatchJson() ",""mile"":" MileJson() ",""prog"":" MpOn ",""clip"":" ClipJson() ",""rejoin"":" RejoinJson() ",""shop"":" ShopJson() ",""stats"":" StatsJson() "}"
}

ScreenSel() {
    global ScreenMode
    if (ScreenMode = "auto")
        return (A_ScreenHeight >= 1260) ? "1440" : "1080"
    return ScreenMode
}

StatsJson() {
    global lifeRuntimeMs, lifeCycles, lifeCrates, lifeRares, lifeBought, Biome, BiomeKeys
    b := ""
    total := 0
    for _, k in BiomeKeys {
        v := Biome[k] + 0
        total += v
        b .= (b = "" ? "" : ",") """" k """:" v
    }
    return "{""runtime"":""" FmtTime(lifeRuntimeMs) """,""cycles"":" (lifeCycles + 0) ",""crates"":" (lifeCrates + 0) ",""rares"":" (lifeRares + 0) ",""bought"":" (lifeBought + 0) ",""b"":{" b "},""total"":" total ",""f"":" FindsJson() "}"
}

; ------------------------------ UI HELPERS ------------------------------
SetState(s) {
    global state
    state := s
    JS("setState", s)
}

RefreshButtons() {
    global running, paused
    JS("setButtons", running ? 1 : 0, paused ? 1 : 0)
}

UpdateStatsUI() {
    JS("setStats", StatsJson())
}

BuildMention() {
    global MentionId, MentionType
    id := RegExReplace(MentionId, "\D")
    if (id = "")
        return ""
    return (MentionType = "Role") ? "<@&" id ">" : "<@" id ">"
}

FmtTime(ms) {
    s := ms // 1000
    return Format("{:02}:{:02}:{:02}", s // 3600, Mod(s // 60, 60), Mod(s, 60))
}

; sends keys in one go: no background check can squeeze in between the key presses
KeySend(keys) {
    global Held
    EnsureRoblox()
    ; never press anything in another window (Roblox closed, or something else in front); letting go is always fine
    if (!WinActive("ahk_exe RobloxPlayerBeta.exe") && !RegExMatch(keys, "i)^(\{\w+ up\}\s*)+$"))
        return
    wasCritical := A_IsCritical
    Critical, On
    Send, %keys%
    if (!wasCritical)
        Critical, Off
    pos := 1
    while (pos := RegExMatch(keys, "i)\{(\w+) (down|up)\}", m, pos)) {
        if (m2 = "down")
            Held[m1] := 1
        else
            Held.Delete(m1)
        pos += StrLen(m)
    }
}

KeysHeld() {
    global Held
    for k in Held
        return true
    return false
}

; The size of everything on screen. This always follows the real screen: with a wrong setting (a BMR.ini copied from
; a PC with another screen, for example) BMR walked fine, but looked for every menu and button in the wrong place.
ApplyScreen() {
    global ScreenMode, CustomW, CustomH, R, ScreenLabel
    static said := ""
    w := A_ScreenWidth, h := A_ScreenHeight
    real := (w = 1920 && h = 1080) ? "1080" : (w = 2560 && h = 1440) ? "1440" : "custom"
    R := h / 1440, ScreenLabel := w "x" h
    if (ScreenMode != "auto" && (ScreenMode != real || (real = "custom" && (CustomW != w || CustomH != h))) && said != ScreenLabel) {
        said := ScreenLabel
        DebugLog("the resolution setting was " (ScreenMode = "1080" ? "1920x1080" : ScreenMode = "1440" ? "2560x1440" : CustomW "x" CustomH) ", but this screen is " ScreenLabel " - using " ScreenLabel)
    }
    ScreenMode := real
    if (real = "custom")
        CustomW := w, CustomH := h
}

UI_SetScreen(mode, w, h) {
    global ScreenMode, CustomW, CustomH, iniFile, ScreenLabel
    w := Round(w + 0), h := Round(h + 0)
    if (mode = "custom" && (w < 640 || h < 400 || w > 7680 || h > 4320))
        return "Enter a width and height like 1600 x 900"
    ScreenMode := (mode = "1080" || mode = "custom") ? mode : "1440"
    if (mode = "custom")
        CustomW := w, CustomH := h
    IniWrite, %ScreenMode%, %iniFile%, Screen, mode
    IniWrite, %CustomW%, %iniFile%, Screen, w
    IniWrite, %CustomH%, %iniFile%, Screen, h
    ApplyScreen()
    JS("setDetect", DetectText())
    if (ScreenMode != ((mode = "1080" || mode = "custom") ? mode : "1440") || (mode = "custom" && (CustomW != w || CustomH != h)))
        return "Your screen is " ScreenLabel ", so BMR uses that"
    return "ok"
}

; makes sure Roblox has focus, so the macro's keys and clicks can't land in another window
EnsureRoblox() {
    if (!WinActive("ahk_exe RobloxPlayerBeta.exe") && WinExist("ahk_exe RobloxPlayerBeta.exe")) {
        try {
            WinActivate, ahk_exe RobloxPlayerBeta.exe
            WinWaitActive, ahk_exe RobloxPlayerBeta.exe,, 1
        }
    }
}

; The macro clicks along the click pattern and turns the camera from the middle of the screen. If this
; window covers one of those spots it moves to a free corner, or minimises when the screen is too small.
MoveOutOfTheWay() {
    global hMain, R
    WinGet, mm, MinMax, ahk_id %hMain%
    WinGetPos, gx, gy, gw, gh, ahk_id %hMain%
    if (gx = "" || mm = -1)
        return
    busy := [[A_ScreenWidth // 2 - 20, A_ScreenHeight // 2 - 20, A_ScreenWidth // 2 + 20, A_ScreenHeight // 2 + 20]]
    x0 := 99999, y0 := 99999, x1 := -99999, y1 := -99999
    for _, e in LoadPattern() {
        px := A_ScreenWidth / 2 + (e.x - 1280) * R, py := e.y * R
        x0 := Min(x0, px), y0 := Min(y0, py), x1 := Max(x1, px), y1 := Max(y1, py)
    }
    if (MpOn || MpNow) {                             ; the quest menu: its icon, "Milestones" and Exit
        busy.Push([200 * R, 580 * R, 570 * R, 830 * R])
        busy.Push([1095 * R, 1215 * R, 1465 * R, 1335 * R])
    }
    if (MsPlace) {                                   ; the inventory: icon and first block, the red X
        busy.Push([300 * R, 440 * R, 680 * R, 740 * R])
        busy.Push([A_ScreenWidth / 2 + 850 * R, 100 * R, A_ScreenWidth / 2 + 1010 * R, 270 * R])
    }
    if (x1 >= x0)
        busy.Push([x0 - 10, y0 - 10, x1 + 10, y1 + 10])
    ; the crate shop: its Buy / Claim button and the red X
    busy.Push([A_ScreenWidth - 660 * R, A_ScreenHeight / 2 + 20 * R, A_ScreenWidth - 130 * R, A_ScreenHeight / 2 + 220 * R])
    busy.Push([A_ScreenWidth - 160 * R, 60 * R, A_ScreenWidth, 220 * R])
    for i, s in [[gx, gy], [12, A_ScreenHeight - gh - 12], [A_ScreenWidth - gw - 12, A_ScreenHeight - gh - 12], [12, 12], [A_ScreenWidth - gw - 12, 12]] {
        free := (i = 1) || (s[1] >= 0 && s[2] >= 0)
        for _, b in busy
            if (s[1] < b[3] && s[1] + gw > b[1] && s[2] < b[4] && s[2] + gh > b[2])
                free := false
        if (!free)
            continue
        if (i > 1) {
            WinMove, ahk_id %hMain%,, % s[1], % s[2]
            JS("toast", "Moved BMR so it does not block the clicks")
        }
        return
    }
    JS("toast", "Minimised BMR: it would block the clicks on this screen")
    WinMinimize, ahk_id %hMain%
}

ReleaseKeys() {
    global Held, MsKeys
    Held := {}, MsKeys := {}
    Send, {w up}{a up}{s up}{d up}{Space up}{RButton up}{LButton up}{Left up}{Right up}{Up up}{Down up}
}

; Sleep that lets Stop end the macro, a biome change restart it, and Pause hold it in place.
; It also runs the screen checks, but only when they can finish before this wait ends
; (or when no key is held), so key timings stay exactly as written.
Wait(ms) {
    global stopRequested, paused, restartReq, running, CycleStart, FailsafeMin, ScanErrors, ShopNow, Collecting, NowMode
    static MenuCheck := 0
    endT := A_TickCount + ms
    Loop
    {
        LinkCheck()                          ; Roblox closed or disconnected: throws "lost"
        if (!A_IsCritical) {
            try MaybeScan(endT - A_TickCount)   ; screen reading can never stop the macro
            catch e {
                ScanErrors++
                if (ScanErrors <= 10 || Mod(ScanErrors, 500) = 0)
                    DebugLog("screen check error " ScanErrors ": " (IsObject(e) ? e.Message " " e.Extra " (line " e.Line ")" : e))
            }
            ; failsafe: no camera reset for 11 minutes means a biome change was missed
            if (running && !paused && !ShopNow && CycleStart && A_TickCount - CycleStart > FailsafeMin * 60000) {
                CycleStart := A_TickCount
                DebugLog("failsafe: " FailsafeMin " minutes without a reset - starting a new cycle")
                throw "restart"
            }
            ; the crate menu open while collecting (it can come back after a biome): close it and start again
            if (Collecting && ActMode() != NowMode)      ; a switch was flipped, or it is Hell now
                throw "mode"
            if (running && !paused && !ShopNow && !Watching() && !stopRequested && !KeysHeld() && A_TickCount - MenuCheck > 3000) {
                MenuCheck := A_TickCount
                if (IsObject(ShopFindX()) || IsObject(PresMenu()) || (NowMode != "place" && (IsObject(PlaceX()) || PlaceStop())) || MpExit())
                    throw "menu"
            }
            if (running && !paused && !restartReq && !stopRequested && (ShopDue() || PresDue() || MpDue()))
                throw "shop"
        }
        if (stopRequested)
            throw "stopped"
        if (restartReq && !ShopNow) {        ; during a shop trip the restart waits until the trip is over
            restartReq := false
            throw "restart"
        }
        if (paused) {
            ReleaseKeys()
            left := endT - A_TickCount
            while (paused && !stopRequested)
                Sleep, 50
            endT := A_TickCount + ((left > 0) ? left : 0)
            continue
        }
        left := endT - A_TickCount
        if (left <= 0)
            break
        Sleep, % (left > 50) ? 50 : left
    }
    if (stopRequested)
        throw "stopped"
    if (restartReq && !ShopNow) {
        restartReq := false
        throw "restart"
    }
}

; ------------------------------ RARE BLOCKS ------------------------------
; The game announces "<Block> JUST SPAWNED FOR <Player> [1/xxx]" along the bottom of the screen.
; That band is read with OCR about every 1.5 seconds, and about 3 times a second while the black bars
; of the rare block cutscene are on screen (from Wait(), see MaybeScan and CutsceneUp).
RareScan() {
    global ocrBusy, PlayerName, LastRareKey, LastRareTick, RarePend
    if (ocrBusy || PlayerName = "")
        return
    t0 := IsObject(RarePend) ? RarePend.t : A_TickCount      ; when the find was first seen (its clip counts from here)
    found := RareStep(RarePend)
    if (!IsObject(found))
        return
    if (SameFind(found.block, LastRareKey) && A_TickCount - LastRareTick < 30000)
        return
    LastRareKey := found.block
    LastRareTick := A_TickCount
    OnRare(found.block, found.rarity, t0)
}

; One read of the rare block line. The text moves and glows, so single reads are not trusted:
; once anything like "SPAWNED" is seen, the line is read about 4 times a second for up to 5 seconds
; (pend). The block name and the [1/xxx] are voted on: the rarity is accepted as soon as two reads
; agree, otherwise the most common reading wins when the 5 seconds are up.
; Returns {block, rarity} once a find for your name is decided, otherwise "".
RareStep(ByRef pend, logFile := "") {
    global PlayerName, RareTestImgs, OcrFile
    static flip := 0
    y1 := Round(A_ScreenHeight * 0.74)
    if (IsObject(pend)) {
        pend.n++
        v := Mod(pend.n, 3)
        sc := (v = 0) ? 0.5 : ((v = 1) ? 1 : 0.75)
        hc := (v = 2)
    } else {
        flip := !flip
        sc := 0.5, hc := flip
    }
    t := FixSpawned(OcrRegion(0, y1, A_ScreenWidth, A_ScreenHeight - y1, sc, hc, wl))
    seen := (t != "" && InStr(t, "SPAWN"))
    ok := false, mine := false, complete := false, rarity := "", block := "", who := "", br := "", known := false, exact := false
    if (logFile != "" && t != "" && (seen || InStr(t, " FOR ") || InStr(t, "JUST")) && RareTestImgs < 12) {
        RareTestImgs++
        FileCopy, %OcrFile%, %A_ScriptDir%\debug_rare_%RareTestImgs%.png, 1
    }
    if (seen) {
        if (logFile != "")
            FileAppend, % A_Hour ":" A_Min ":" A_Sec "  read (" (hc ? "contrast" : "normal") " x" sc "): " RegExReplace(t, "\s+", " ") "`r`n", %logFile%
        if (ParseRare(t, block, who, rarity, complete)) {
            ok := true
            mine := NameMatch(who, PlayerName)
            if (mine) {
                ; 1) a listed block: the rarity comes from the list, never from the screen
                raw := block, lk := RareLookup(raw)
                if (IsObject(lk) && !lk.exact) {
                    ; a near-match is double-checked: if the digits on screen clearly say something
                    ; else, it is probably an unlisted block with a similar name
                    chk := RareBracket(wl, logFile)
                    if (chk != "" && chk != lk.rarity) {
                        if (logFile != "")
                            FileAppend, % "    name looks like " lk.name " but the screen says " chk ", so it is not used`r`n", %logFile%
                        lk := ""
                        lk := BlockByRarity(raw, StrReplace(SubStr(chk, 3), ","))
                    }
                }
                if (IsObject(lk)) {
                    known := true, exact := lk.exact, block := lk.name, br := lk.rarity
                } else {
                    ; 2) not on the list: read the [1/xxx] on screen (see RareBracket)
                    br := RareBracket(wl, logFile)
                    if (br = "" && complete)
                        br := rarity
                    ; 3) a garbled name, but only one block with a name like that has this number
                    lk := (br != "") ? BlockByRarity(raw, StrReplace(SubStr(br, 3), ",")) : ""
                    if (IsObject(lk))
                        known := true, block := lk.name, br := lk.rarity
                }
            }
            if (logFile != "")
                FileAppend, % "    block: " block "   player: " who "   rarity: " ((br != "") ? br : "-") (known ? (exact ? "  (from the block list)" : "  (from the block list, close match)") : "") "   your name (" PlayerName "): " (mine ? "MATCH" : "no match") "`r`n", %logFile%
        } else if (logFile != "")
            FileAppend, % "    could not split it into block / player / rarity`r`n", %logFile%
    }
    if (!IsObject(pend)) {
        if (!seen)
            return ""
        if (ok && !mine) {
            if (logFile = "")
                FileAppend, % A_Now " - rare block for another player: " block " / " who "`n", %A_ScriptDir%\BMR.log
            return ""
        }
        ; an exact match with a listed block needs no second look
        if (ok && known && exact)
            return {block: block, rarity: br}
        pend := {mine: ok, t: A_TickCount, n: 0, votes: {}, blocks: {}, known: {}, knownRar: {}}
        if (ok)
            RareVote(pend, block, br, known)
        return ""
    }
    if (ok && mine) {
        pend.mine := true
        if (known && exact) {
            pend := ""
            return {block: block, rarity: br}
        }
        ; a name that is not on the list has to be read the same way twice too; otherwise keep looking (5 seconds)
        if (RareVote(pend, block, br, known) >= 2 && (known || pend.blocks[block] >= 2))
            return RareDecide(pend)
    } else if (ok && !pend.mine) {
        pend := ""          ; it was someone else's find
        return ""
    }
    if (A_TickCount - pend.t > 5000)
        return RareDecide(pend)
    return ""
}

; "SPAVVNED", "SPAWNEO" ... -> "SPAWNED", so one misread letter can not hide the whole message
FixSpawned(t) {
    if (t = "" || InStr(t, "SPAWNED"))
        return t
    out := ""
    for i, line in StrSplit(t, "`n") {
        if (StrLen(line) >= 12) {
            ws := StrSplit(line, " ")
            for j, w in ws
                if (StrLen(w) >= 5 && StrLen(w) <= 9 && Lev(Format("{:U}", w), "SPAWNED") <= 2)
                    ws[j] := "SPAWNED"
            line := ""
            for j, w in ws
                line .= (j > 1 ? " " : "") w
        }
        out .= (i > 1 ? "`n" : "") line
    }
    return out
}

; true while the black bars of the rare block cutscene are at the top and bottom of the screen
CutsceneUp() {
    global R
    hdc := ScrDC()
    dark := true
    for _, y in [Round(62 * R), A_ScreenHeight - Round(12 * R)] {
        hdcM := DllCall("CreateCompatibleDC", "Ptr", hdc, "Ptr")
        VarSetCapacity(bi, 40, 0)
        NumPut(40, bi, 0, "UInt"), NumPut(A_ScreenWidth, bi, 4, "Int"), NumPut(-1, bi, 8, "Int"), NumPut(1, bi, 12, "UShort"), NumPut(32, bi, 14, "UShort")
        bits := 0
        hbm := DllCall("CreateDIBSection", "Ptr", hdcM, "Ptr", &bi, "UInt", 0, "Ptr*", bits, "Ptr", 0, "UInt", 0, "Ptr")
        obm := DllCall("SelectObject", "Ptr", hdcM, "Ptr", hbm, "Ptr")
        DllCall("BitBlt", "Ptr", hdcM, "Int", 0, "Int", 0, "Int", A_ScreenWidth, "Int", 1, "Ptr", hdc, "Int", 0, "Int", y, "UInt", 0x00CC0020)
        Loop, 24
        {
            c := NumGet(bits + Floor(A_ScreenWidth * (0.14 + 0.03 * (A_Index - 1))) * 4, "UInt")
            if (((c >> 16) & 255) > 8 || ((c >> 8) & 255) > 8 || (c & 255) > 8) {
                dark := false
                break
            }
        }
        DllCall("SelectObject", "Ptr", hdcM, "Ptr", obm)
        DllCall("DeleteObject", "Ptr", hbm)
        DllCall("DeleteDC", "Ptr", hdcM)
        if (!dark)
            break
    }
    ScrFree(hdc)
    return dark
}

; counts one reading; returns how many reads now agree on this rarity
RareVote(pend, block, br, known := false) {
    if (known) {
        pend.known[block] := (pend.known.HasKey(block) ? pend.known[block] : 0) + 1
        pend.knownRar[block] := br
        return pend.known[block]
    }
    if (block != "")
        pend.blocks[block] := (pend.blocks.HasKey(block) ? pend.blocks[block] : 0) + 1
    if (br = "")
        return 0
    pend.votes[br] := (pend.votes.HasKey(br) ? pend.votes[br] : 0) + 1
    return pend.votes[br]
}

; the most common block name and rarity (ties: the longer one); clears pend
RareDecide(ByRef pend) {
    p := pend
    pend := ""
    if (!p.mine) {
        DebugLog("a rare block message was on screen, but no name could be read from it")
        return ""
    }
    ; a listed block that was matched wins, with its rarity from the list
    kb := "", kn := 0
    for k, c in p.known
        if (c > kn || (c = kn && StrLen(k) > StrLen(kb)))
            kb := k, kn := c
    if (kb != "")
        return {block: kb, rarity: p.knownRar[kb]}
    bb := "", bn := 0
    for k, c in p.blocks
        if (c > bn || (c = bn && StrLen(k) > StrLen(bb)))
            bb := k, bn := c
    rr := "", rn := 0
    for k, c in p.votes
        if (c > rn || (c = rn && StrLen(k) > StrLen(rr)))
            rr := k, rn := c
    if (bb = "")
        return ""
    if (rr != "")
        for k in p.blocks
            if (IsObject(lk := BlockByRarity(k, StrReplace(SubStr(rr, 3), ","))))
                return {block: lk.name, rarity: lk.rarity}
    return {block: bb, rarity: (rr != "") ? rr : "Unknown rarity"}
}

; ---------- RARE+ CRATES: "A <Rarity> Crate is in the Crate Shop!" near the top of the screen ----------
CrateScan() {
    global ocrBusy
    static seen := {}
    if (ocrBusy)
        return
    for _, rar in CrateRead(t) {
        ; the message stays up for a few seconds: report each rarity once
        if (seen.HasKey(rar) && A_TickCount - seen[rar] < 120000)
            continue
        seen[rar] := A_TickCount
        OnCrate(rar)
    }
}

; reads the message area once -> the rarities announced right now, e.g. ["Epic"]. text = what was read.
; The name decides. If the name can not be read but it is written in red, it is a Mythical crate.
CrateRead(ByRef text, logFile := "") {
    global R
    out := []
    text := OcrRegion(A_ScreenWidth * 0.25, A_ScreenHeight * 0.035, A_ScreenWidth * 0.50, A_ScreenHeight * 0.13, (R >= 1) ? 0.75 : 1, false, words)
    if (text = "")
        return out
    for i, line in StrSplit(text, "`n") {
        if (!IsCrateLine(line))
            continue
        rar := ParseCrate(line)
        if (rar = "") {
            red := CrateRed(words, i, around)
            if (logFile != "")
                FileAppend, % "    crate message without a readable rarity: " Round(red * 100) "% red text (background " Round(around * 100) "%)`r`n", %logFile%
            if (red >= 0.06 && around < red / 2)
                rar := "Mythical"
        }
        if (rar != "")
            out.Push(rar)
    }
    return out
}

CrateNames(list) {
    s := ""
    for i, rar in list
        s .= (i > 1 ? " + " : "") rar " crate"
    return s
}

; does this line look like "... is in the ... Crate Shop!"? ("Crate Shop restocked!" and name tags do not)
IsCrateLine(line) {
    s := Format("{:U}", RegExReplace(line, "[^A-Za-z]"))
    p := InStr(s, "INTHE")
    if (!p)
        p := FuzzyFind(s, "ISINTHE", 2)
    if (!p)
        return false
    rest := SubStr(s, p)
    return (FuzzyFind(rest, "CRATE", 1) || FuzzyFind(rest, "SHOP", 1)) ? true : false
}

; share of red pixels where the crate's name is written (left of "is in the"), and just below the text
CrateRed(words, ln, ByRef around) {
    around := 0, inW := ""
    for _, wd in words {
        if (wd.ln = ln && RegExMatch(wd.t, "i)^i[sn]")) {
            inW := wd
            break
        }
    }
    if (!IsObject(inW) || inW.h < 4)
        return 0
    hh := inW.h
    around := RedShare(inW.x - 11 * hh, inW.y + hh * 1.35, 10.5 * hh, hh * 0.3)
    return RedShare(inW.x - 11 * hh, inW.y, 10.5 * hh, hh)
}

; share of clearly red pixels in a screen area (orange, purple and pink do not count)
RedShare(x, y, w, h) {
    x := Round(x), y := Round(y), w := Round(w), h := Round(h)
    x := (x < 0) ? 0 : x
    if (w < 2 || h < 2)
        return 0
    hdcS := ScrDC()
    hdcM := DllCall("CreateCompatibleDC", "Ptr", hdcS, "Ptr")
    VarSetCapacity(bi, 40, 0)
    NumPut(40, bi, 0, "UInt"), NumPut(w, bi, 4, "Int"), NumPut(-h, bi, 8, "Int"), NumPut(1, bi, 12, "UShort"), NumPut(32, bi, 14, "UShort")
    bits := 0
    hbm := DllCall("CreateDIBSection", "Ptr", hdcM, "Ptr", &bi, "UInt", 0, "Ptr*", bits, "Ptr", 0, "UInt", 0, "Ptr")
    obm := DllCall("SelectObject", "Ptr", hdcM, "Ptr", hbm, "Ptr")
    DllCall("BitBlt", "Ptr", hdcM, "Int", 0, "Int", 0, "Int", w, "Int", h, "Ptr", hdcS, "Int", x, "Int", y, "UInt", 0x00CC0020)
    hit := 0, n := 0, py := 0
    while (py < h) {
        px := 0
        while (px < w) {
            c := NumGet(bits + (py * w + px) * 4, "UInt")
            r0 := (c >> 16) & 255, g0 := (c >> 8) & 255, b0 := c & 255
            if (r0 > 140 && r0 - g0 > 70 && r0 - b0 > 70 && Abs(g0 - b0) < 55)
                hit++
            n++, px += 2
        }
        py += 2
    }
    DllCall("SelectObject", "Ptr", hdcM, "Ptr", obm)
    DllCall("DeleteObject", "Ptr", hbm)
    DllCall("DeleteDC", "Ptr", hdcM)
    ScrFree(hdcS)
    return n ? hit / n : 0
}

; ---------- "Test crate detection" button ----------
; for 60 seconds, reads the crate message area of whatever is on screen (a video or picture works too).
; Everything goes to BMR_cratetest.txt; the first match also sends a TEST crate message.
StartCrateTest() {
    global CrateTestEnd, CrateTestSent, CrateTestImgs
    CrateTestEnd := A_TickCount + 60000, CrateTestSent := "", CrateTestImgs := 0
    f := A_ScriptDir "\BMR_cratetest.txt"
    try FileDelete, %A_ScriptDir%\debug_crate_*.png
    try FileDelete, %f%
    FileAppend, % "BMR crate test  " A_Now "  screen " A_ScreenWidth "x" A_ScreenHeight "`r`n", %f%
    if (!(Opt["pings_master"] && Opt["ping_rarecrate"]))
        FileAppend, % "NOTE: 'Notify when a rare crate spawns' is off in the Alerts tab, so real crates are counted but not sent`r`n", %f%
    JS("toast", "Crate test running for 60 seconds")
    SetTimer, CrateTestLabel, 700
}

CrateTestTick() {
    global CrateTestEnd, CrateTestSent, CrateTestImgs, OcrFile
    static last := ""
    f := A_ScriptDir "\BMR_cratetest.txt"
    if (A_TickCount > CrateTestEnd) {
        SetTimer, CrateTestLabel, Off
        last := ""
        FileAppend, % "done: " ((CrateTestSent != "") ? "detected " CrateTestSent : "no rare crate was read") "`r`n", %f%
        JS("toast", (CrateTestSent != "") ? "Crate test: detected " CrateTestSent : "Crate test: nothing detected (see BMR_cratetest.txt)")
        return
    }
    cr := CrateRead(t, f)
    t := RegExReplace(t, "\s+", " ")
    if (t != "" && t != last) {
        last := t
        FileAppend, % A_Hour ":" A_Min ":" A_Sec "  read: " t "  ->  " (cr.Length() ? CrateNames(cr) : "no rare crate") "`r`n", %f%
        if (CrateTestImgs < 10 && FuzzyFind(Format("{:U}", RegExReplace(t, "[^A-Za-z]")), "CRATE", 1)) {
            CrateTestImgs++
            try FileCopy, %OcrFile%, %A_ScriptDir%\debug_crate_%CrateTestImgs%.png, 1
        }
    }
    if (cr.Length() && CrateTestSent = "") {
        CrateTestSent := CrateNames(cr)
        FileAppend, % "    -> sent a test message for: " cr[1] "`r`n", %f%
        HookRareCrate(cr[1], true, true)
        JS("toast", "Crate test: detected " CrateTestSent)
    }
}

; finds the rarity in a line like "A Rare Crate is in the Crate Shop!" (allows a misread letter or two)
ParseCrate(text) {
    static names := ["Legendary", "Mythical", "Mythic", "Epic", "Rare"]
    for _, line in StrSplit(text, "`n") {
        s := Format("{:U}", RegExReplace(line, "[^A-Za-z]"))
        p := FuzzyFind(s, "CRATE", 1)
        if (!p)
            continue
        pre := SubStr(s, 1, p - 1)
        post := SubStr(s, p + 5)
        ; the rest of the line must look like "is in the Crate Shop" (a crate's name tag alone does not count)
        if (!(FuzzyFind(post, "SHOP", 1) || InStr(post, "ISIN") || InStr(post, "INTHE")))
            continue
        best := "", bestD := 99, lp := StrLen(pre)
        for _, nm in names {
            u := Format("{:U}", nm)
            L := StrLen(u)
            tol := (L >= 6) ? 2 : 1
            n := L - tol
            while (n <= L + 1) {
                if (n >= 3 && n <= lp) {
                    d := Lev(SubStr(pre, lp - n + 1), u)
                    if (d <= tol && d < bestD)
                        best := nm, bestD := d
                }
                n++
            }
        }
        if (best != "")
            return (best = "Mythic") ? "Mythical" : best
    }
    return ""
}

; position of the first piece of s that matches w with at most tol wrong letters (0 = none)
FuzzyFind(s, w, tol) {
    L := StrLen(w), cnt := StrLen(s) - L + 1
    if (cnt < 1)
        return 0
    Loop, %cnt%
    {
        if (Lev(SubStr(s, A_Index, L), w) <= tol)
            return A_Index
    }
    return 0
}

OnCrate(rar) {
    global lifeCrates, Opt
    ping := Opt["pings_master"] && Opt["ping_rarecrate"]
    if (ping)
        HookRareCrate(rar, true, false)
    lifeCrates++
    DebugLog("rare crate: " rar (ping ? "" : " - not sent: 'Notify when a rare crate spawns' is off (Alerts tab)"))
    try SaveStats()
    UpdateStatsUI()
    JS("crateFound", rar)
}

; Rare blue, Epic purple, Legendary orange, Mythical pink-red
HookRareCrate(rar, ping, test) {
    global CurBiome, BName
    static col := {Rare: 4033535, Epic: 12603120, Legendary: 16751135, Mythical: 16723311}
    now := UnixNow()
    slot := now - Mod(now, 600)
    desc := "# " Format("{:U}", rar) " CRATE`nA **" rar " Crate** is in the Crate Shop!"
    bn := (CurBiome != "") ? BName[CurBiome] : "Unknown"
    f := HookField("\ud83c\udfb2 Rarity", rar, true, true) "," HookField("\u23f0 Spotted", "<t:" now ":T> (<t:" now ":R>)", true, true)
        . "," HookField("\ud83d\udd04 Next restock", "<t:" (slot + 600) ":R>", true, true) "," HookField("\ud83c\udf0d Biome", bn, true, true)
    m := ping ? BuildMention() : ""
    title := "\ud83d\udce6 " rar " Crate in the Shop!" (test ? " (TEST)" : "")
    QueueHook(HookPayload(title, desc, col.HasKey(rar) ? col[rar] : 4033535, f, m, (m != "") ? "A **" rar " Crate** is in the Crate Shop!" : ""), test ? "Test rare crate" : rar " crate", test)
}

; ---------- KNOWN RARE BLOCKS (1 in 1,000,000 and rarer) ----------
; Base rarities from the in-game index (74 blocks). Inverted = x10, Chromatic = x25.
; A rare find whose name matches this list ALWAYS uses this rarity (the digits on screen are not used).
BlockTable() {
    static T := ""
    if (IsObject(T))
        return T
    T := []
        src := "Entropy=500000|SNAKEBLOCK=505000|Temporal=525600|Relic=600000|Imperial=1000000|Thermos=1000000|Encryption=1048576|Atonion=1111111|Helion=2500000|Purity=2500000|Ethereal=3000000"
        src .= "|Puzzlar=3141592|Tesseract=3200000|Glitchnado=3303303|Borealis=3511000|Sovereign=4500000|Geode=4750000|Forsaken=4800000|Amorphalus=5000000|Voidrinyx=6666666|Turnabout=7000000|Vaporwave=8000000"
        src .= "|Exagonios=9500000|Beyond=10000000|Firewall=10485760|Ignityx=10666000|Hailstorm=15000000|Corrupt Drive=15404000|Whirlpool=20000000|Social=21000444|Wish=22222222|Glimmer=25000000|Moonlit=29530000"
        src .= "|RELIX=33333333|Missing=33700000|Mycobloom=45454545|Quantumyx=50000000|Regalia=55000000|C0NSTRUCT=60060060|Expanse=75000000|VISUALISE=88000088|Divinity=90000000|Mercury=100080000|Cyberspace=100663296"
        src .= "|Amalgam=111333777|Jellyfish=112500000|Daydream=150000000|Desolate=200000000|World Gate=200000000|ANSWER=242424242|Primordial=250000000|Unbinilium=250120000|Terminus=299999999|Haunt=311000000|Gaia=350000000"
        src .= "|V'galith=370000000|DOGE DANCE!!!=388883838|Wither=400000000|Ether=400000004|Prismatic=500000000|Chromanomaly=605504403|Sacrinare=666666666|Complex Major=712712712|Unlock=725396204|Covenant=888888888|Veyra=950000000"
        src .= "|Caverna=1000000000|Andromeda=1068470833|E.O.K.=1100000000|Onyx=1250000000|Celeste=1350000000|Iris=1515151515|Cosana=1999999999|Hypergiant=2000000000|Galactic Rift=2147483647|Thing=2345678901|Euphoria=3000000000"
        src .= "|VIRTUE=3333333333|Grim=3666666666|Convergence=4000000000|Photolume=4299792458|ORBIT=4777447774|Oracle=5555555555|Collapse=6500000000|Glacier=7000000000|Controller=8080808080|Event Horizon=16618618618|Zenith=39999999999"
    for _, e in StrSplit(src, "|") {
        p := InStr(e, "=")
        nm := SubStr(e, 1, p - 1)
        T.Push({name: (nm = "RELIX") ? "RELIX " Chr(0x3A9) : nm, key: BlockKey(nm), n: SubStr(e, p + 1)})      ; (its name ends with an omega)
    }
    return T
}

; name -> letters and digits only, upper case, with look-alike characters folded together
; (I l 1 | -> I, O 0 -> O, S 5 -> S), so "lris", "E.O.K." or "DOGE DANCE" still match
BlockKey(s) {
    s := RegExReplace(Format("{:U}", s), "[^A-Z0-9|]")
    s := StrReplace(s, "L", "I"), s := StrReplace(s, "1", "I"), s := StrReplace(s, "|", "I")
    s := StrReplace(s, "0", "O"), s := StrReplace(s, "5", "S")
    return s
}

; "Inverted Quantumyx" -> {name: "Inverted Quantumyx", rarity: "1/500,000,000", exact: true}
; A misread letter or two is allowed, but only when one listed name is clearly the closest.
; Returns "" when the name is not (clearly) one of the listed blocks.
BlockLookup(raw) {
    s := BlockKey(raw)
    mut := "", mult := 1
    if (StrLen(s) > 9 && Lev(SubStr(s, 1, 9), "CHROMATIC") <= 2)
        mut := "Chromatic", mult := 25, s := SubStr(s, 10)
    else if (StrLen(s) > 8 && Lev(SubStr(s, 1, 8), "INVERTED") <= 2)
        mut := "Inverted", mult := 10, s := SubStr(s, 9)
    if (RegExMatch(s, "^REIIX.{1,2}$"))                ; RELIX (omega): the omega is read as Q, n, O ...
        s := "REIIX"
    if (s = "")
        return ""
    best := "", bd := 99, sec := 99
    for _, b in BlockTable() {
        d := Lev(s, b.key)
        if (d < bd)
            sec := bd, bd := d, best := b
        else if (d < sec)
            sec := d
    }
    if (!IsObject(best))
        return ""
    L := StrLen(best.key)
    allow := (L <= 4) ? 1 : ((L <= 7) ? 2 : Floor(L / 3) + 1)
    if (bd > allow || (bd > 0 && sec - bd < 2))
        return ""
    return {name: ((mut != "") ? mut " " : "") best.name, rarity: "1/" Commas(best.n * mult), exact: (bd = 0)}
}

; 1234567 -> "1,234,567"
Commas(n) {
    s := n "", out := ""
    while (StrLen(s) > 3) {
        out := "," SubStr(s, -2) out
        s := SubStr(s, 1, StrLen(s) - 3)
    }
    return s out
}

; Reads just the "[1/xxx]" part. It sits right after your name, so that small area is captured on its
; own in high contrast with the text about 56 px tall. BMR then reads the digits itself
; (GlyphRarity), because Windows OCR is unreliable on this font. Windows OCR is only the backup.
; Returns "1/xxx" or "".
RareBracket(words, logFile := "") {
    global PlayerName, RareTestImgs
    box := ""
    if (!IsObject(words))
        return ""
    for _, wd in words {
        if ((NameMatch(wd.t, PlayerName) || NameTail(wd.t, PlayerName)) && (!IsObject(box) || wd.x > box.x))
            box := wd
    }
    if (!IsObject(box) || box.h < 4)
        return ""
    hh := box.h
    brX := Round(box.x + box.w + hh * 0.1), brY := Round(box.y - hh * 0.4)
    brW := Round(hh * 12), brH := Round(hh * 1.8)
    brX := (brX < 0) ? 0 : brX, brY := (brY < 0) ? 0 : brY
    brW := (brX + brW > A_ScreenWidth) ? A_ScreenWidth - brX : brW
    brH := (brY + brH > A_ScreenHeight) ? A_ScreenHeight - brY : brH
    if (brW < 8 || brH < 8)
        return ""
    ; 1) BMR's own digit reader
    gf := A_Temp "\bmr_rarity.png"
    if (CapturePng(brX, brY, brW, brH, gf, 56 / hh, true)) {
        num := GlyphRarity(gf, shapes)
        if (logFile != "") {
            FileAppend, % "    digit reader: " shapes "  ->  " ((num != "") ? num : "no valid number") "`r`n", %logFile%
            if (RareTestImgs < 24) {
                RareTestImgs++
                FileCopy, %gf%, %A_ScriptDir%\debug_rare_%RareTestImgs%_bracket.png, 1
            }
        }
        if (num != "")
            return num
    }
    ; 2) backup: Windows OCR on the same area
    for _, tr in [[true, 56], [false, 56]] {
        sc := tr[2] / hh
        sc := (sc < 0.5) ? 0.5 : ((sc > 4) ? 4 : sc)
        t2 := OcrRegion(brX, brY, brW, brH, sc, tr[1])
        num := RareFromBracket(t2)
        if (logFile != "")
            FileAppend, % "    windows ocr (" (tr[1] ? "contrast" : "normal") "): " RegExReplace(t2, "\s+", " ") "  ->  " ((num != "") ? num : "-") "`r`n", %logFile%
        if (num != "")
            return num
    }
    return ""
}

; ---------- BMR's own reader for "[1/10,000,000]" ----------
; The high-contrast picture is cut into characters at the empty columns between them. Each character
; is sorted by its size and position: a tall narrow one is a bracket, a tall one a slash, a small low
; one a comma, the rest digits. Every digit is matched against hud\digits.txt: the digit shapes of
; 12 bold fonts plus real game samples, each as an 8 x 12 grid of how much ink is in each cell.
; shapes receives what was seen, e.g. "[1/10,000,000[" (both brackets show as "[").
GlyphRarity(file, ByRef shapes := "") {
    shapes := ""
    T := DigitTemplates()
    if (T.Length() = 0)
        return ""
    GdipStart()
    p := 0
    DllCall("gdiplus\GdipCreateBitmapFromFile", "WStr", file, "Ptr*", p)
    if (!p)
        return ""
    w := 0, h := 0
    DllCall("gdiplus\GdipGetImageWidth", "Ptr", p, "UInt*", w)
    DllCall("gdiplus\GdipGetImageHeight", "Ptr", p, "UInt*", h)
    if (w < 4 || h < 4 || w * h > 600000) {
        DllCall("gdiplus\GdipDisposeImage", "Ptr", p)
        return ""
    }
    ; dark pixels -> 1 byte each, and how many dark pixels each column has
    VarSetCapacity(mk, w * h, 0)
    cols := []
    Loop, %w%
        cols[A_Index] := 0
    VarSetCapacity(rect, 16, 0), NumPut(w, rect, 8, "Int"), NumPut(h, rect, 12, "Int")
    VarSetCapacity(bd, 16 + 2 * A_PtrSize, 0)
    if (DllCall("gdiplus\GdipBitmapLockBits", "Ptr", p, "Ptr", &rect, "UInt", 1, "Int", 0x26200A, "Ptr", &bd) != 0) {
        DllCall("gdiplus\GdipDisposeImage", "Ptr", p)
        return ""
    }
    stride := NumGet(bd, 8, "Int"), scan := NumGet(bd, 16, "Ptr")
    y := 0
    while (y < h) {
        row := scan + y * stride, base := y * w, x := 0
        while (x < w) {
            c := NumGet(row + x * 4, "UInt")
            if (((c >> 16 & 255) * 299 + (c >> 8 & 255) * 587 + (c & 255) * 114) < 169500) {
                NumPut(1, mk, base + x, "UChar")
                cols[x + 1]++
            }
            x++
        }
        y++
    }
    DllCall("gdiplus\GdipBitmapUnlockBits", "Ptr", p, "Ptr", &bd)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", p)
    ; characters = runs of columns with at least 2 dark pixels
    gl := [], inRun := false
    Loop, %w%
    {
        x := A_Index - 1
        if (cols[A_Index] >= 2 && !inRun)
            gx0 := x, inRun := true
        else if (cols[A_Index] < 2 && inRun)
            gl.Push({x0: gx0, x1: x}), inRun := false
    }
    if (inRun)
        gl.Push({x0: gx0, x1: w})
    if (gl.Length() < 3)
        return ""
    hs := []
    for _, g in gl {
        g.y0 := -1, g.y1 := -1
        y := 0
        while (y < h) {
            x := g.x0, any := false
            while (x < g.x1) {
                if (NumGet(mk, y * w + x, "UChar")) {
                    any := true
                    break
                }
                x++
            }
            if (any) {
                if (g.y0 < 0)
                    g.y0 := y
                g.y1 := y + 1
            }
            y++
        }
        hs.Push(g.y1 - g.y0)
    }
    ; digit height = the middle height of the tall characters; digit top = the middle top of the digits
    mx := 0
    for _, v in hs
        mx := (v > mx) ? v : mx
    tall := []
    for _, v in hs
        if (v > 0.6 * mx)
            tall.Push(v)
    SortNums(tall)
    dh := tall[Floor(tall.Length() / 2) + 1]
    tops := []
    for _, g in gl
        if (Abs((g.y1 - g.y0) - dh) < 0.12 * dh)
            tops.Push(g.y0)
    SortNums(tops)
    top := tops.Length() ? tops[Floor(tops.Length() / 2) + 1] : 0
    for _, g in gl {
        gh := g.y1 - g.y0, gw := g.x1 - g.x0
        if (gh < 0.45 * dh && g.y0 > top + 0.5 * dh)
            shapes .= ","
        else if (gh > 1.12 * dh && gw < 0.6 * dh)
            shapes .= "["
        else if (gh > 1.05 * dh)
            shapes .= "/"
        else
            shapes .= GlyphDigit(mk, w, g, T)
    }
    ; must look like [1/10,000,000 (anything before the first bracket is ignored)
    if (RegExMatch(shapes, "\[(\d{1,3})/([1-9]\d{0,2}(?:,\d{3})*)(?!\d)", m)
        || RegExMatch(shapes, "(\d)/([1-9]\d{0,2}(?:,\d{3})*)(?!\d)", m))
        return m1 "/" m2
    return ""
}

; one character -> the digit whose 8 x 12 ink grid (and width/height) is closest
GlyphDigit(ByRef mk, w, g, T, ByRef bestD := 0) {
    gw := g.x1 - g.x0, gh := g.y1 - g.y0
    q := []
    Loop, 12
    {
        i := A_Index - 1
        cy0 := (i * gh) // 12, cy1 := ((i + 1) * gh) // 12
        cy1 := (cy1 > cy0) ? cy1 : cy0 + 1
        Loop, 8
        {
            j := A_Index - 1
            cx0 := (j * gw) // 8, cx1 := ((j + 1) * gw) // 8
            cx1 := (cx1 > cx0) ? cx1 : cx0 + 1
            n := 0, yy := cy0
            while (yy < cy1) {
                xx := cx0, rowBase := (g.y0 + yy) * w + g.x0
                while (xx < cx1) {
                    n += NumGet(mk, rowBase + xx, "UChar")
                    xx++
                }
                yy++
            }
            q.Push(Floor(n / ((cy1 - cy0) * (cx1 - cx0)) * 15 + 0.5))
        }
    }
    ar := Floor(gw / gh * 10 + 0.5)
    ar := (ar > 15) ? 15 : ar
    best := "?", bestD := 999999999
    for _, tp in T {
        d := 0
        Loop, 96
        {
            e := q[A_Index] - tp.q[A_Index]
            d += e * e
        }
        e := (ar - tp.ar) / 10 * 1.5
        d := d / 225 + e * e
        if (d != "" && d < bestD)
            bestD := d, best := tp.d
    }
    return best
}

; hud\digits.txt: one line per sample: digit, space, width/height x10 (hex), 96 hex ink levels (0-f)
DigitTemplates() {
    static T := ""
    if (IsObject(T))
        return T
    T := []
    f := A_ScriptDir "\hud\digits.txt"
    if (!FileExist(f))
        return T
    FileRead, txt, %f%
    for _, ln in StrSplit(txt, "`n", "`r") {
        if (StrLen(ln) < 99)
            continue
        ; each level is one hex character 0-f; InStr in this list gives its value (no hex-string maths)
        q := [], bad := false
        Loop, 96
        {
            v := InStr("0123456789abcdef", SubStr(ln, 3 + A_Index, 1)) - 1
            if (v < 0)
                bad := true
            q.Push(v)
        }
        av := InStr("0123456789abcdef", SubStr(ln, 3, 1)) - 1
        if (!bad && av >= 0)
            T.Push({d: SubStr(ln, 1, 1), ar: av, q: q})
    }
    return T
}

; quick check that the digit samples loaded and compare properly (written to the rare test file)
GlyphSelfTest() {
    T := DigitTemplates()
    n := T.Length()
    if (n < 10)
        return "digit samples loaded: " n " (hud\digits.txt missing or broken)"
    ; every sample must find itself (distance 0); a "1" and a "0" must be clearly different
    okSelf := 0
    for i, tp in T {
        d := 0
        Loop, 96
            d += (tp.q[A_Index] - tp.q[A_Index]) ** 2
        okSelf += (d = 0) ? 1 : 0
    }
    d01 := 0
    Loop, 96
        d01 += (T[1].q[A_Index] - T[2].q[A_Index]) ** 2
    ; full run of the digit reader on a saved picture of "[1/10,000,000]" (hud\digit_test.png)
    res := GlyphRarity(A_ScriptDir "\hud\digit_test.png", seenShapes)
    return "digit samples loaded: " n ", self check " okSelf "/" n ", 0 vs 1 difference " d01
        . "`r`ndigit reader test picture: " seenShapes " -> " res ((res = "1/10,000,000") ? " (OK)" : " (PROBLEM: should be 1/10,000,000)")
}

SortNums(arr) {
    n := arr.Length(), i := 2
    while (i <= n) {
        v := arr[i], j := i - 1
        while (j >= 1 && arr[j] > v) {
            arr[j + 1] := arr[j]
            j--
        }
        arr[j + 1] := v
        i++
    }
}

; "[1/10,000,000]" (or misreads such as "[I/10.000.000]" or "[1 10,000,000]") -> "1/10,000,000"
RareFromBracket(t) {
    s := RegExReplace(t, "\s+", " ")
    s := RegExReplace(s, "[Oo]", "0")
    if (!RegExMatch(s, "[1Il|!\[]\s*[/\\]\s*([1-9][0-9,. ]*[0-9KMBkmb]|[1-9])", m))
        if (!RegExMatch(s, "(?<![\d,.])([1-9]\d{0,2}(?:\s?[,.]\s?\d{3})+)(?!\d)", m))
            return ""
    num := RegExReplace(m1, "\s")
    num := RegExReplace(num, "\.(?=\d{3}(\D|$))", ",")
    num := RegExReplace(num, "[,.]+$")
    return "1/" num
}

; splits "<Block> JUST SPAWNED FOR <Player> [1/xxx]". complete = the closing bracket was read too.
ParseRare(text, ByRef block, ByRef who, ByRef rarity, ByRef complete := "") {
    static num := "([1Il|!]\s*/\s*[0-9OoIl][0-9OoIl,.\s]*[0-9OoIlKMBkmb])"
    lines := StrSplit(text, "`n")
    complete := false
    for i, line in lines {
        line := Trim(RegExReplace(line, "\s+", " "))
        ; "JUST" is often misread (OUST, JU5T ...), so any short word ending in UST is accepted
        if (!RegExMatch(line, "i)^(.*?)\s*\b(?:HAS\W+)?(?:\S{0,2}[UV]\s?[S5]\s?T\W+)?SPAWN\w*\W+F[O0]R\W+(.+)$", m))
            continue
        block := RegExReplace(RegExReplace(m1, "i)\s+HAS$"), "^[^A-Za-z0-9]+|[^A-Za-z0-9]+$")
        ; the last sign of the name can stick to JUST ("RELIX" + omega + "JUST" was read as "REL(XOZUST"): cut it off
        if (StrLen(block) > 6 && !RegExMatch(line, "i)\s\S{0,2}[UV]\s?[S5]\s?T\W+SPAWN") && RegExMatch(block, "i)^(.{2,}?)[^\sA-Za-z]?\S[UV][S5]T$", mj))
            block := RegExReplace(mj1, "[^A-Za-z0-9]+$")
        rest := m2
        rarity := ""
        ; the chance inside the brackets, e.g. [1/10,000,000]
        p := RegExMatch(rest, "[\[\(\{|]\s*" num "\s*([\]\)\}|]?)", rx)
        if (!p)
            p := RegExMatch(rest, num "()", rx)
        if (p) {
            who := SubStr(rest, 1, p - 1)
            rarity := RareNum(rx1)
            complete := (rx2 != "")
        } else {
            who := rest
            if (RegExMatch(lines[i + 1], num "\s*([\]\)\}|]?)", rx)) {
                rarity := RareNum(rx1)
                complete := (rx2 != "")
            }
        }
        who := Trim(RegExReplace(who, "[\[\]\(\)\{\}:|]"), " ")
        if (block = "" || who = "")
            return false
        if (rarity = "")
            rarity := "Unknown rarity"
        return true
    }
    return false
}

; "I / 10.000.000" -> "1/10,000,000" (fixes letters OCR mistakes for digits)
RareNum(raw) {
    s := RegExReplace(raw, "\s")
    s := SubStr(s, InStr(s, "/") + 1)
    s := RegExReplace(s, "[Oo]", "0")
    s := RegExReplace(s, "[Il]", "1")
    s := RegExReplace(s, "\.(?=\d{3}(\D|$))", ",")
    return "1/" s
}

; display name check that forgives a couple of OCR mistakes
NameMatch(seen, mine) {
    if (RegExMatch(mine, "[,;]")) {                    ; more than one name: display name and username
        for _, one in StrSplit(mine, [",", ";"])
            if (NameMatch(seen, one))
                return true
        return false
    }
    a := StrReplace(BlockKey(seen), "|"), b := StrReplace(BlockKey(mine), "|")      ; I l 1 | and O 0 look the same on screen
    if (a = "" || b = "")
        return false
    if (a = b || InStr(a, b) = 1)
        return true
    return Lev(a, b) <= (StrLen(b) >= 6 ? 2 : 1)
}

Lev(a, b) {
    la := StrLen(a), lb := StrLen(b)
    prev := []
    Loop, % lb + 1
        prev[A_Index] := A_Index - 1
    Loop, %la%
    {
        i := A_Index
        cur := [i]
        ca := SubStr(a, i, 1)
        Loop, %lb%
        {
            j := A_Index
            cost := (ca == SubStr(b, j, 1)) ? 0 : 1
            v := prev[j] + cost
            v := (prev[j + 1] + 1 < v) ? prev[j + 1] + 1 : v
            v := (cur[j] + 1 < v) ? cur[j] + 1 : v
            cur[j + 1] := v
        }
        prev := cur
    }
    return prev[lb + 1]
}

OnRare(block, rarity, seenT := 0) {
    global lifeRares, Opt, DetectMin, running, restartReq, restartAt
    ; the message is queued before anything else, so nothing that goes wrong below can lose it
    note := "message queued"
    wantPing := Opt["pings_master"] && Opt["ping_rareblock"]
    wantMsg := Opt["msgs_master"] && Opt["msg_rareblock"]
    if (BelowDetectMin(rarity))          ; Detect Minimum (Webhook tab): blocks more common than this are not sent
        note := "not sent: below Detect Minimum (1/" Commas(DetectMin) ")"
    else if (!wantPing && !wantMsg)
        note := "not sent: 'Notify when a rare block spawns' and 'Message when a rare block spawns' are both off (Alerts tab)"
    else
        QueueRareReport(block, rarity, wantPing, false, seenT)
    if (running)                     ; a rare block was found: start a new cycle (after its message is sent)
        restartReq := true, restartAt := 0
    lifeRares++
    FindsAdd(block, rarity)
    DebugLog("rare find: " block " (" rarity ") - " note)
    try SaveStats()
    UpdateStatsUI()
    JS("rareFound", block, rarity)
}

; true when the rarity is known and more common than Detect Minimum (unknown rarities are always sent)
BelowDetectMin(rarity) {
    global DetectMin
    if (DetectMin <= 0 || !RegExMatch(rarity, "1/([\d,]+)", m))
        return false
    return (StrReplace(m1, ",") + 0) < DetectMin
}

; A rare find is sent 8 seconds after it appears: by then the announcement has gone and the
; bottom-right icons (weather, time of day, luck, biome) can be read. Anything still unreadable is tried
; again (up to 6 reads, 1 second apart); after that the last good reading is used.
QueueRareReport(block, rarity, ping, test, seenT := 0) {
    global RareQueue
    static lastKey := "", lastT := 0
    ; the same find is never queued twice (one message per rare block)
    if (block "|" rarity = lastKey && A_TickCount - lastT < 30000)
        return
    lastKey := block "|" rarity, lastT := A_TickCount
    clip := ""
    try clip := ClipStart(seenT ? seenT : A_TickCount, rarity)      ; presses the clip hotkey 5 seconds after the find (Clips tab)
    RareQueue.Push({clip: clip, block: block, rarity: rarity, ping: ping, test: test, found: UnixNow(), due: A_TickCount + 8000, tries: 0})
    SetTimer, RareReportLabel, 250
}

RareReportTick() {
    global RareQueue, ocrBusy, LastHud, LastLuck, CurBiome, ClipWait
    if (RareQueue.Length() = 0) {
        SetTimer, RareReportLabel, Off
        return
    }
    job := RareQueue[1]
    if (A_TickCount < job.due || ocrBusy)        ; not yet, or another screen read is half-way through
        return
    hud := ReadHud(true)
    job.tries++
    if (hud.tod != "Unknown")
        LastHud := hud
    if (hud.luck != "")
        LastLuck := hud.luck
    if ((hud.tod = "Unknown" || hud.luck = "" || hud.biome = "") && job.tries < 6) {
        job.due := A_TickCount + 1000
        return
    }
    ; fill anything still missing from the last good readings
    if (hud.tod = "Unknown" && IsObject(LastHud))
        hud.tod := LastHud.tod, hud.clock := LastHud.clock
    if (hud.weather = "Unknown" && IsObject(LastHud))
        hud.weather := LastHud.weather
    if (hud.luck = "" && LastLuck != "")
        hud.luck := LastLuck
    RareQueue.RemoveAt(1)
    bk := (hud.biome != "") ? hud.biome : CurBiome
    if (IsObject(job.clip)) {                    ; sent by ClipTick as soon as the clip is ready (or has failed)
        ClipWait.Push({clip: job.clip, block: job.block, rarity: job.rarity, hud: hud, ping: job.ping, test: job.test, biome: bk, found: job.found})
        SetTimer, ClipLabel, 50
        return
    }
    HookRare(job.block, job.rarity, hud, job.ping, job.test, bk, job.found)
}

; Navy normally, yellow-green for Inverted, red for Chromatic
HookRare(block, rarity, hud, ping, test, biomeKey := "", foundT := 0, clip := "") {
    global CurBiome, BName, PlayerName
    color := InStr(block, "Chromatic") ? 16723968 : (InStr(block, "Inverted") ? 10145074 : 1981066)
    now := foundT ? foundT : UnixNow()
    desc := "# YOU FOUND`n# " block "`n## " rarity
    bk := (biomeKey != "") ? biomeKey : CurBiome
    bn := (bk != "") ? BName[bk] : "Unknown"
    f := HookField("\ud83c\udf0d Biome", bn, true, true) "," HookField("\u2601\ufe0f Weather", hud.weather, true, true)
        . "," HookField("\ud83d\udd52 Time of day", TodText(hud), true, true) "," HookField("\ud83c\udf40 Luck", (hud.luck != "") ? hud.luck : "Unknown", true, true)
        . "," HookField("\u23f0 Found", "<t:" now ":R>", true, true)
    title := "\ud83c\udf89 RARE FIND" (test ? " (TEST)" : "")
    json := HookPayload(title, desc, color, f, ping ? BuildMention() : ""), label := test ? "Test rare find" : "Rare find: " block
    if (clip = "") {
        QueueHook(json, label, test)
        return
    }
    ; with a clip: first the box with the video inside; if Discord refuses that, the normal message with the video
    ; below it, and at last the message alone
    QueueHook(RareVideoJson(block, rarity, hud, bn, color, now, ping ? BuildMention() : "", test), label, test, clip, true, [{json: json, img: clip}, {json: json, img: ""}])
}

; ------------------------------ HUD: BIOME / WEATHER / TIME OF DAY / LUCK ------------------------------
; The bottom-right icons sit in a row, 109.45 px apart (on a 1440p screen). From right to left:
; Friend Luck, clover (luck), weather (only when there is weather), biome, time of day, the rest.
; The clover is found first and the others are looked for right next to it, so new icons at either
; end of the row do not matter. Every spot is cut into an 11 x 9 grid of average colours and compared
; with hud\icons.txt. The closest icon wins if it is close enough AND clearly closer than the runner-up
; (real icons score 0-10, wrong ones 25+), so a few odd pixels can not hide an icon.
HudScan() {
    global R, HudInfo
    static order := ["overworld", "arctic", "void", "hell", "heaven", "glitch", "golden", "day", "night", "rainy", "foggy"]
    h := {ok: false, clover: -1, tod: "", weather: "", biome: "", todSlot: -1}
    HudInfo := ""
    if (!IsObject(HudIcons()))
        return h
    S := HudGrab()
    ; the clover: one of the first 6 spots from the right
    k := 0
    while (k < 6) {
        sc := HudScore(HudCells(S, k, 0, 0), "clover", 22)
        if (sc < 22) {
            h.clover := k, h.ok := true
            HudInfo .= "spot " k ": clover (" Round(sc, 1) ")"
            break
        }
        k++
    }
    if (h.ok) {
        Loop, 3
        {
            k := h.clover + A_Index
            nm := HudBest(S, k, order, sc, sec)
            HudInfo .= "  |  spot " k ": " ((nm != "") ? nm : "not recognised") " (" Round(sc, 1) ", next " Round(sec, 1) ")"
            if (nm = "")
                continue
            if (nm = "day" || nm = "night") {
                h.tod := nm, h.todSlot := k
                break                                ; time of day is the last one of interest
            }
            if (nm = "rainy" || nm = "foggy")
                h.weather := nm
            else
                h.biome := nm
        }
    }
    DllCall("SelectObject", "Ptr", S.dc, "Ptr", S.obm)
    DllCall("DeleteObject", "Ptr", S.bm)
    DllCall("DeleteDC", "Ptr", S.dc)
    return h
}

; the closest icon for one spot, or "" when nothing is clearly right
HudBest(S, k, names, ByRef best, ByRef second) {
    static shifts := [[0, 0], [-4, 0], [4, 0], [0, -4], [0, 4]]
    for i, sh in shifts {                            ; a few px off is tried only when the exact spot fails
        cells := HudCells(S, k, sh[1], sh[2])
        b := 999, s2 := 999, nm := ""
        for _, n in names {
            sc := HudScore(cells, n, 999)
            if (sc < b)
                s2 := b, b := sc, nm := n
            else if (sc < s2)
                s2 := sc
        }
        if (i = 1)
            best := b, second := s2
        if (b < 22 && s2 - b >= 8) {
            best := b, second := s2
            return nm
        }
        if (b > 45)
            break
    }
    return ""
}

; average colour difference between a spot and an icon (0 = identical); stops early past "limit"
HudScore(cells, name, limit) {
    T := HudIcons()
    if (!T.HasKey(name))
        return 999
    sum := 0, n := T[name].Length(), mx := limit * 3 * n
    for _, q in T[name] {
        c := cells[q[1]]
        if (!IsObject(c))
            return 999
        sum += Abs(c[1] - q[2]) + Abs(c[2] - q[3]) + Abs(c[3] - q[4])
        if (sum > mx)
            return 999
    }
    return sum / (3 * n)
}

; copies the icon row into memory once
HudGrab(wd := 1010) {
    global R
    S := {}
    S.w := Round(wd * R), S.h := Round(150 * R)
    S.w := (S.w > A_ScreenWidth) ? A_ScreenWidth : S.w
    hdcS := ScrDC()
    S.dc := DllCall("CreateCompatibleDC", "Ptr", hdcS, "Ptr")
    VarSetCapacity(bi, 40, 0)
    NumPut(40, bi, 0, "UInt"), NumPut(S.w, bi, 4, "Int"), NumPut(-S.h, bi, 8, "Int"), NumPut(1, bi, 12, "UShort"), NumPut(32, bi, 14, "UShort")
    bits := 0
    S.bm := DllCall("CreateDIBSection", "Ptr", S.dc, "Ptr", &bi, "UInt", 0, "Ptr*", bits, "Ptr", 0, "UInt", 0, "Ptr")
    S.obm := DllCall("SelectObject", "Ptr", S.dc, "Ptr", S.bm, "Ptr")
    DllCall("BitBlt", "Ptr", S.dc, "Int", 0, "Int", 0, "Int", S.w, "Int", S.h, "Ptr", hdcS, "Int", A_ScreenWidth - S.w, "Int", A_ScreenHeight - S.h, "UInt", 0x00CC0020)
    ScrFree(hdcS)
    S.bits := bits
    return S
}

; 11 x 9 average colours (each from 3 x 3 pixels) of icon spot k, moved by dx, dy
HudCells(S, k, dx, dy) {
    global R
    out := [], bits := S.bits, sw := S.w, sh := S.h
    if (!bits)
        return out
    cx := sw - (68.5 + k * 109.45) * R
    Loop, 9
    {
        j := A_Index - 1
        Loop, 11
        {
            i := A_Index - 1
            sr := 0, sg := 0, sb := 0, n := 0
            Loop, 3
            {
                y := Floor(sh + (-145 + j * 10 + (A_Index - 0.5) * 10 / 3 + dy) * R)
                if (y < 0 || y >= sh)
                    continue
                Loop, 3
                {
                    x := Floor(cx + (-55 + i * 10 + (A_Index - 0.5) * 10 / 3 + dx) * R)
                    if (x < 0 || x >= sw)
                        continue
                    c := NumGet(bits + (y * sw + x) * 4, "UInt")
                    sr += (c >> 16) & 255, sg += (c >> 8) & 255, sb += c & 255, n++
                }
            }
            out.Push(n ? [sr / n, sg / n, sb / n] : "")
        }
    }
    return out
}

; hud\icons.txt: one icon per line - name, then "cell:RRGGBB" for every grid cell the icon covers fully
HudIcons() {
    static T := ""
    if (IsObject(T))
        return T
    f := A_ScriptDir "\hud\icons.txt"
    if (!FileExist(f))
        return ""
    FileRead, txt, %f%
    T := {}
    for _, ln in StrSplit(txt, "`n", "`r") {
        p := StrSplit(ln, " ")
        if (p.Length() < 5)
            continue
        a := []
        for i, e in p {
            if (i = 1)
                continue
            q := StrSplit(e, ":")
            a.Push([q[1] + 1, HexByte(q[2], 1), HexByte(q[2], 3), HexByte(q[2], 5)])
        }
        T[p[1]] := a
    }
    return T
}

HexByte(s, pos) {
    static d := "0123456789abcdef"
    return (InStr(d, SubStr(s, pos, 1)) - 1) * 16 + InStr(d, SubStr(s, pos + 1, 1)) - 1
}

; everything the bottom-right row shows. tod "Unknown" = the row is hidden right now.
ReadHud(withLuck := false) {
    s := HudScan()
    h := {weather: "Unknown", tod: "Unknown", clock: "", luck: "", biome: s.biome}
    if (!s.ok)
        return h
    h.weather := (s.weather = "rainy") ? "Rainy" : ((s.weather = "foggy") ? "Foggy" : "Clear")
    if (s.tod != "") {
        h.tod := (s.tod = "day") ? "Day" : "Night"
        if (RegExMatch(HudText(s.todSlot), "(\d{1,2})\s*[:.;]\s*(\d{2})", c))
            h.clock := Format("{:02}", c1 + 0) ":" c2
    }
    if (withLuck && RegExMatch(StrReplace(HudText(s.clover), " "), "[0-9][0-9,.]*[0-9]|[0-9]", l))
        h.luck := "x" l
    return h
}

; the small text under icon spot k (clock, luck)
HudText(k) {
    global R
    return OcrRegion(A_ScreenWidth - (68.5 + k * 109.45 + 54) * R, A_ScreenHeight - 58 * R, 108 * R, 36 * R, 3 / R)
}

TodText(hud) {
    if (hud.tod != "Day" && hud.tod != "Night")
        return "Unknown"
    return hud.tod (hud.clock != "" ? " (" hud.clock ")" : "")
}

DebugLog(text) {
    try FileAppend, % A_Now " - " text "`n", %A_ScriptDir%\BMR.log
}

; ---------- "Test screen reading" button: writes BMR_test.txt and debug_hud.png ----------
; writes each step straight away, so the report shows how far it got even if something fails
ScreenTest() {
    global R, ScreenLabel, HudInfo, BName
    f := A_ScriptDir "\BMR_test.txt"
    if (FileExist(f))
        FileDelete, %f%
    TestLine(f, "BMR screen test  " A_Now)
    TestLine(f, "AHK " A_AhkVersion " (" (A_PtrSize * 8) "-bit)  screen " A_ScreenWidth "x" A_ScreenHeight "  DPI " A_ScreenDPI "  setting " ScreenLabel)
    TestLine(f, "Roblox active: " (WinActive("ahk_exe RobloxPlayerBeta.exe") ? "yes" : "NO") "   icon list: " (IsObject(HudIcons()) ? "loaded" : "hud\icons.txt MISSING"))
    step := "screenshot"
    try {
        x1 := A_ScreenWidth - Round(800 * R), y1 := A_ScreenHeight - Round(150 * R)
        ok := CapturePng(x1, y1, A_ScreenWidth - x1, A_ScreenHeight - y1, A_ScriptDir "\debug_hud.png", 1)
        TestLine(f, "debug_hud.png saved: " (ok ? "yes" : "NO"))
        step := "bottom-right icons"
        t0 := A_TickCount
        s := HudScan()
        TestLine(f, "icons: " ((HudInfo != "") ? HudInfo : "clover not found - is the bottom-right row visible?") "   (" (A_TickCount - t0) " ms)")
        step := "HUD reading (incl. clock / luck text)"
        h := ReadHud(true)
        res := "Biome: " ((h.biome != "") ? BName[h.biome] : "Unknown") ", weather: " h.weather ", time: " h.tod " " h.clock ", luck: " h.luck
        TestLine(f, res)
        bagN := BagRead(), bagT := (bagN = "") ? "not seen" : Commas(bagN)
        TestLine(f, "inventory number: " bagT)
        res .= ", inventory number: " bagT
        step := "banner text"
        TestLine(f, "banner text: " RegExReplace(OcrRegion(A_ScreenWidth * 0.15, A_ScreenHeight * 0.18, A_ScreenWidth * 0.70, A_ScreenHeight * 0.50, 0.3), "\s+", " "))
        step := "crate text"
        cr := CrateRead(ct)
        TestLine(f, "crate text: " RegExReplace(ct, "\s+", " ") "   -> " (cr.Length() ? CrateNames(cr) : "no rare crate"))
        TestLine(f, "done")
        return res
    } catch e {
        msg := IsObject(e) ? e.Message " (line " e.Line ", " e.What ")" : e
        TestLine(f, "FAILED during " step ": " msg)
        return "Test stopped during " step ": " msg
    }
}

TestLine(f, text) {
    FileAppend, % text "`r`n", %f%
}

; ------------------------------ SCREEN CAPTURE + WINDOWS OCR ------------------------------
; words (optional) receives each word's box in SCREEN coordinates (ln = which text line it is on).
; Each capture gets a fresh file name from a small set: if Windows ever keeps one file locked, only that
; one is lost instead of every later read. Repeated failures restart the text reader and are logged.
OcrRegion(x, y, w, h, scale := 1, contrast := false, ByRef words := "") {
    global ocrBusy, ocrSince, OcrFile, OcrFails, OcrReads
    static num := 0
    words := []
    if (ocrBusy && A_TickCount - ocrSince < 20000)     ; another read is half-way through
        return ""
    x := Round(x), y := Round(y), w := Round(w), h := Round(h)
    x := (x < 0) ? 0 : x, y := (y < 0) ? 0 : y
    w := (x + w > A_ScreenWidth) ? A_ScreenWidth - x : w
    h := (y + h > A_ScreenHeight) ? A_ScreenHeight - y : h
    if (w < 4 || h < 4)
        return ""
    ocrBusy := true, ocrSince := A_TickCount
    t := "", good := false, why := "could not save the screen picture"
    Loop, 3
    {
        num := Mod(num + 1, 16)
        OcrFile := A_Temp "\bmr_ocr_" num ".png"
        saved := false
        try saved := CapturePng(x, y, w, h, OcrFile, scale, contrast)
        if (saved)
            break
    }
    if (saved) {
        why := "text recognition failed"
        try {
            t := Ocr(OcrFile, wl, good)
            if (IsObject(wl))
                for _, wd in wl
                    words.Push({t: wd.t, ln: wd.ln, x: x + wd.x / scale, y: y + wd.y / scale, w: wd.w / scale, h: wd.h / scale})
        } catch e
            why := IsObject(e) ? e.Message : e
    }
    ocrBusy := false
    if (good) {
        OcrFails := 0, OcrReads++
    } else {
        OcrFails++
        if (OcrFails = 5 || Mod(OcrFails, 200) = 0)
            DebugLog("screen text reading failed " OcrFails " times in a row (" why ") - restarting the text reader")
        if (Mod(OcrFails, 5) = 0)
            try Ocr("")                                ; next read starts a new reader
    }
    return t
}

GdipStart() {
    static token := 0
    if (!token) {
        DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
        VarSetCapacity(si, A_PtrSize = 8 ? 24 : 16, 0)
        NumPut(1, si, 0, "UInt")
        DllCall("gdiplus\GdiplusStartup", "UPtr*", token, "Ptr", &si, "Ptr", 0)
    }
    return token
}

; saves a screen area as PNG; scale > 1 enlarges it (small text reads better)
; contrast = true turns white text black on a plain white background (see HighContrast)
CapturePng(x, y, w, h, file, scale := 1, contrast := false) {
    GdipStart()
    dw := Round(w * scale), dh := Round(h * scale)
    hdcS := ScrDC()
    hdcM := DllCall("CreateCompatibleDC", "Ptr", hdcS, "Ptr")
    hbm := DllCall("CreateCompatibleBitmap", "Ptr", hdcS, "Int", dw, "Int", dh, "Ptr")
    obm := DllCall("SelectObject", "Ptr", hdcM, "Ptr", hbm, "Ptr")
    DllCall("SetStretchBltMode", "Ptr", hdcM, "Int", 4)
    DllCall("SetBrushOrgEx", "Ptr", hdcM, "Int", 0, "Int", 0, "Ptr", 0)
    DllCall("StretchBlt", "Ptr", hdcM, "Int", 0, "Int", 0, "Int", dw, "Int", dh, "Ptr", hdcS, "Int", x, "Int", y, "Int", w, "Int", h, "UInt", 0x00CC0020)
    DllCall("SelectObject", "Ptr", hdcM, "Ptr", obm)
    pBmp := 0
    DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "Ptr", hbm, "Ptr", 0, "Ptr*", pBmp)
    if (pBmp && contrast) {
        pHc := (contrast = 2) ? BrightOnly(pBmp, dw, dh) : HighContrast(pBmp, dw, dh, contrast = 3)
        if (pHc) {
            DllCall("gdiplus\GdipDisposeImage", "Ptr", pBmp)
            pBmp := pHc
        }
    }
    VarSetCapacity(clsid, 16, 0)
    DllCall("ole32\CLSIDFromString", "WStr", "{557CF40" (SubStr(file, -3) = ".jpg" ? "1" : "6") "-1A04-11D3-9A73-0000F81EF32E}", "Ptr", &clsid)
    rc := pBmp ? DllCall("gdiplus\GdipSaveImageToFile", "Ptr", pBmp, "WStr", file, "Ptr", &clsid, "Ptr", 0) : -1
    if (pBmp)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pBmp)
    DllCall("DeleteObject", "Ptr", hbm)
    DllCall("DeleteDC", "Ptr", hdcM)
    ScrFree(hdcS)
    return (rc = 0)
}

; bright (white) pixels -> black, everything darker -> white: out = 3.8 - 4 x brightness
; bright letters of ANY colour -> black on white (a letter's strongest colour part is always near full, whatever
; its colour; its dark outline and a dimmed background are not)
BrightOnly(pSrc, w, h) {
    pDst := 0
    DllCall("gdiplus\GdipCloneBitmapAreaI", "Int", 0, "Int", 0, "Int", w, "Int", h, "Int", 0x26200A, "Ptr", pSrc, "Ptr*", pDst)
    if (!pDst)
        return 0
    VarSetCapacity(rect, 16, 0), NumPut(w, rect, 8, "Int"), NumPut(h, rect, 12, "Int"), VarSetCapacity(bd, 16 + 2 * A_PtrSize, 0)
    if (DllCall("gdiplus\GdipBitmapLockBits", "Ptr", pDst, "Ptr", &rect, "UInt", 3, "Int", 0x26200A, "Ptr", &bd) != 0)
        return pDst
    stride := NumGet(bd, 8, "Int"), scan := NumGet(bd, 16, "Ptr"), y := 0
    while (y < h) {
        q := scan + y * stride, qe := q + w * 4, y++
        while (q < qe) {
            c := NumGet(q + 0, "UInt"), v := c >> 16 & 255
            if ((c >> 8 & 255) > v)
                v := c >> 8 & 255
            if ((c & 255) > v)
                v := c & 255
            v := (v < 196) ? 255 : ((v > 236) ? 0 : Round((236 - v) * 6.375))
            NumPut(0xFF000000 | v * 0x10101, q + 0, "UInt"), q += 4
        }
    }
    DllCall("gdiplus\GdipBitmapUnlockBits", "Ptr", pDst, "Ptr", &bd)
    return pDst
}

HighContrast(pSrc, w, h, red := false) {
    pDst := 0, g := 0, ia := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", w, "Int", h, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", pDst)
    if (!pDst)
        return 0
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pDst, "Ptr*", g)
    DllCall("gdiplus\GdipCreateImageAttributes", "Ptr*", ia)
    ; 5 x 5 colour matrix (rows = input R, G, B, A, offset; columns = output R, G, B, A, unused)
    VarSetCapacity(cm, 100, 0)
    k := red ? [-1.5, 0, 0] : [-1.2, -2.36, -0.44]      ; red: white and gold letters both have full red
    Loop, 3
    {
        row := A_Index
        Loop, 3
            NumPut(k[row], cm, ((row - 1) * 5 + A_Index - 1) * 4, "Float")
    }
    NumPut(1.0, cm, (3 * 5 + 3) * 4, "Float")
    Loop, 3
        NumPut(red ? 1.35 : 3.8, cm, (4 * 5 + A_Index - 1) * 4, "Float")
    DllCall("gdiplus\GdipSetImageAttributesColorMatrix", "Ptr", ia, "Int", 1, "Int", 1, "Ptr", &cm, "Ptr", 0, "Int", 0)
    DllCall("gdiplus\GdipDrawImageRectRectI", "Ptr", g, "Ptr", pSrc, "Int", 0, "Int", 0, "Int", w, "Int", h, "Int", 0, "Int", 0, "Int", w, "Int", h, "Int", 2, "Ptr", ia, "Ptr", 0, "Ptr", 0)
    DllCall("gdiplus\GdipDisposeImageAttributes", "Ptr", ia)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", g)
    return pDst
}

; Windows.Media.Ocr (Windows 10/11). Returns the recognised lines, or "" if unavailable.
; words (optional) receives every word with its box in image pixels: {t, x, y, w, h}
; good = true when the reader really ran (an empty picture is good, just no text). file "" = start over.
Ocr(file, ByRef words := "", ByRef good := false) {
    static engine := 0, decStatics := 0, ready := ""
    good := false
    if (file = "") {
        if (engine)
            ObjRelease(engine)
        if (decStatics)
            ObjRelease(decStatics)
        engine := 0, decStatics := 0, ready := ""
        return ""
    }
    if (ready = "") {
        ready := 0
        engStatics := 0
        if (WinRtFactory("Windows.Graphics.Imaging.BitmapDecoder", "{438CCB26-BCEF-4E95-BAD6-23A822E58D01}", decStatics)
            && WinRtFactory("Windows.Media.Ocr.OcrEngine", "{5BFFA85A-3384-3540-9940-699120D428A8}", engStatics)) {
            DllCall(NumGet(NumGet(engStatics + 0) + 10 * A_PtrSize), "Ptr", engStatics, "Ptr*", engine)  ; TryCreateFromUserProfileLanguages
            engine := OcrEnglish(engStatics, engine)
            ready := engine ? 1 : 0
        }
        if (engStatics)
            ObjRelease(engStatics)
    }
    if (!ready)
        return ""
    text := ""
    words := []
    stream := 0, decoder := 0, fsb := 0, sbmp := 0, res := 0, lines := 0
    try {
        VarSetCapacity(iid, 16, 0)
        DllCall("ole32\CLSIDFromString", "WStr", "{905A0FE1-BC53-11DF-8C49-001E4FC686DA}", "Ptr", &iid)   ; IRandomAccessStream
        DllCall("ShCore\CreateRandomAccessStreamOnFile", "WStr", file, "UInt", 0, "Ptr", &iid, "Ptr*", stream)
        if (stream) {
            op := 0
            DllCall(NumGet(NumGet(decStatics + 0) + 14 * A_PtrSize), "Ptr", decStatics, "Ptr", stream, "Ptr*", op)   ; CreateAsync
            decoder := AwaitWinRt(op)
            fsb := ComObjQuery(decoder, "{FE287C9A-420C-4963-87AD-691436E08383}")   ; IBitmapFrameWithSoftwareBitmap
            op := 0
            DllCall(NumGet(NumGet(fsb + 0) + 6 * A_PtrSize), "Ptr", fsb, "Ptr*", op)   ; GetSoftwareBitmapAsync
            sbmp := AwaitWinRt(op)
            op := 0
            DllCall(NumGet(NumGet(engine + 0) + 6 * A_PtrSize), "Ptr", engine, "Ptr", sbmp, "Ptr*", op)   ; RecognizeAsync
            res := AwaitWinRt(op)
            DllCall(NumGet(NumGet(res + 0) + 6 * A_PtrSize), "Ptr", res, "Ptr*", lines)   ; get_Lines
            count := 0
            DllCall(NumGet(NumGet(lines + 0) + 7 * A_PtrSize), "Ptr", lines, "UInt*", count)   ; get_Size
            Loop, %count%
            {
                li := A_Index
                line := 0, hs := 0, len := 0
                DllCall(NumGet(NumGet(lines + 0) + 6 * A_PtrSize), "Ptr", lines, "UInt", A_Index - 1, "Ptr*", line)   ; GetAt
                DllCall(NumGet(NumGet(line + 0) + 7 * A_PtrSize), "Ptr", line, "Ptr*", hs)   ; get_Text
                p := DllCall("combase\WindowsGetStringRawBuffer", "Ptr", hs, "UInt*", len, "Ptr")
                text .= StrGet(p, len, "UTF-16") "`n"
                DllCall("combase\WindowsDeleteString", "Ptr", hs)
                ; the words of this line, with their positions (used to find the [1/xxx] part)
                wv := 0, wc := 0
                DllCall(NumGet(NumGet(line + 0) + 6 * A_PtrSize), "Ptr", line, "Ptr*", wv)   ; get_Words
                if (wv) {
                    DllCall(NumGet(NumGet(wv + 0) + 7 * A_PtrSize), "Ptr", wv, "UInt*", wc)   ; get_Size
                    Loop, %wc%
                    {
                        wd := 0, whs := 0, wlen := 0
                        DllCall(NumGet(NumGet(wv + 0) + 6 * A_PtrSize), "Ptr", wv, "UInt", A_Index - 1, "Ptr*", wd)   ; GetAt
                        if (!wd)
                            continue
                        VarSetCapacity(rc4, 16, 0)
                        DllCall(NumGet(NumGet(wd + 0) + 6 * A_PtrSize), "Ptr", wd, "Ptr", &rc4)   ; get_BoundingRect
                        DllCall(NumGet(NumGet(wd + 0) + 7 * A_PtrSize), "Ptr", wd, "Ptr*", whs)   ; get_Text
                        wp := DllCall("combase\WindowsGetStringRawBuffer", "Ptr", whs, "UInt*", wlen, "Ptr")
                        words.Push({t: StrGet(wp, wlen, "UTF-16"), ln: li, x: NumGet(rc4, 0, "Float"), y: NumGet(rc4, 4, "Float"), w: NumGet(rc4, 8, "Float"), h: NumGet(rc4, 12, "Float")})
                        DllCall("combase\WindowsDeleteString", "Ptr", whs)
                        ObjRelease(wd)
                    }
                    ObjRelease(wv)
                }
                ObjRelease(line)
            }
            good := true, text := LatinText(text)
            for _, wd in words
                wd.t := LatinText(wd.t)
        }
    }
    if (lines)
        ObjRelease(lines)
    if (res)
        ObjRelease(res)
    if (sbmp) {
        cl := ComObjQuery(sbmp, "{30D5A829-7FA4-4026-83BB-D75BAE4EA99E}")   ; IClosable
        if (cl) {
            DllCall(NumGet(NumGet(cl + 0) + 6 * A_PtrSize), "Ptr", cl)
            ObjRelease(cl)
        }
        ObjRelease(sbmp)
    }
    if (fsb)
        ObjRelease(fsb)
    if (decoder)
        ObjRelease(decoder)
    if (stream) {
        cl := ComObjQuery(stream, "{30D5A829-7FA4-4026-83BB-D75BAE4EA99E}")
        if (cl) {
            DllCall(NumGet(NumGet(cl + 0) + 6 * A_PtrSize), "Ptr", cl)
            ObjRelease(cl)
        }
        ObjRelease(stream)
    }
    return text
}

WinRtFactory(cls, iid, ByRef out) {
    hs := 0
    DllCall("combase\WindowsCreateString", "WStr", cls, "UInt", StrLen(cls), "Ptr*", hs)
    VarSetCapacity(g, 16, 0)
    DllCall("ole32\CLSIDFromString", "WStr", iid, "Ptr", &g)
    out := 0
    rc := DllCall("combase\RoGetActivationFactory", "Ptr", hs, "Ptr", &g, "Ptr*", out, "UInt")
    DllCall("combase\WindowsDeleteString", "Ptr", hs)
    return (rc = 0 && out)
}

; waits for a WinRT async operation and returns its result (throws if it failed)
AwaitWinRt(op) {
    if (!op)
        throw "no operation"
    info := ComObjQuery(op, "{00000036-0000-0000-C000-000000000046}")   ; IAsyncInfo
    status := 0
    start := A_TickCount
    Loop
    {
        DllCall(NumGet(NumGet(info + 0) + 7 * A_PtrSize), "Ptr", info, "UInt*", status)   ; get_Status
        if (status != 0 || A_TickCount - start > 5000)
            break
        Sleep, 10
    }
    ObjRelease(info)
    if (status != 1) {
        ObjRelease(op)
        throw "async failed"
    }
    out := 0
    DllCall(NumGet(NumGet(op + 0) + 8 * A_PtrSize), "Ptr", op, "Ptr*", out)   ; GetResults
    ObjRelease(op)
    return out
}

; ------------------------------ WINDOW HTML / CSS / JS ------------------------------
; Written for the IE11 engine: plain ES5 JavaScript, no CSS variables.
; Effects level: body class fx2 (Max), fx1 (Balanced), fx0 (Low)
BuildHtml() {
    h := ""
part =
(LTrim Join`n %
<!DOCTYPE html>
<html><head>
<meta http-equiv="X-UA-Compatible" content="IE=edge">
<meta charset="utf-8">
<style>
html,body{margin:0;padding:0;border:0;overflow:hidden;background:#0a0c1c;}
body{font-family:Bahnschrift,"Segoe UI",Arial,sans-serif;font-size:14px;color:#eef1ff;cursor:default;-ms-user-select:none;user-select:none;}
*{box-sizing:border-box;}
svg{pointer-events:none;overflow:visible;}
#panel{position:relative;width:880px;height:572px;overflow:hidden;background:#0a0c1c;}
.glow{position:absolute;left:0;top:0;width:880px;height:572px;background:radial-gradient(circle at 90px 40px,rgba(86,98,255,.30) 0%,rgba(86,98,255,0) 300px),radial-gradient(circle at 820px 560px,rgba(86,98,255,.16) 0%,rgba(86,98,255,0) 340px);}
.cv,.edge{position:absolute;left:0;top:0;pointer-events:none;}
.edge{z-index:9;}
.edge .ln{fill:none;stroke-width:2;}
.edge .a{stroke:#7f8dff;}
body.st-running .edge .a{stroke:#4ff0a8;}
body.st-paused .edge .a{stroke:#ffc04d;}
.logo{position:absolute;left:20px;top:8px;width:66px;height:66px;}
.logo img{position:absolute;}
.logo .vx{left:0;top:0;width:66px;height:66px;border-radius:50%;animation:spin 14s linear infinite;}
.logo .cb{left:10px;top:10px;width:46px;height:46px;animation:turn 9s cubic-bezier(.7,0,.2,1) infinite;}
.logo .halo{position:absolute;left:-3px;top:-3px;width:72px;height:72px;border-radius:50%;border:2px solid rgba(127,141,255,.55);}
body.st-running .logo .vx{animation-duration:3.2s;}
body.st-running .logo .cb{animation-duration:4.5s;}
body.st-running .logo .halo{border-color:#4ff0a8;animation:halo 1.8s ease-out infinite;}
body.st-paused .logo .halo{border-color:#ffc04d;}
body.st-paused .logo img{animation-play-state:paused !important;}
@keyframes spin{from{transform:rotate(0deg)}to{transform:rotate(360deg)}}
@keyframes turn{0%,22%{transform:rotate(0deg)}33%,55%{transform:rotate(120deg)}66%,88%{transform:rotate(240deg)}100%{transform:rotate(360deg)}}
@keyframes halo{0%{transform:scale(1);opacity:1}100%{transform:scale(1.28);opacity:0}}
.name{position:absolute;left:101px;top:17px;font-size:44px;line-height:48px;font-weight:700;}
.ptitle{position:absolute;left:214px;top:39px;font-size:20px;line-height:28px;font-weight:600;color:#c9d0ff;}
.hr{position:absolute;right:16px;top:36px;display:flex;align-items:center;}
.chip{height:28px;line-height:28px;padding:0 13px 0 11px;margin-right:10px;border-radius:3px;font-size:13px;font-weight:600;background:#1a1f42;}
.chip.s-stopped{color:#ff8494;}
.chip.s-running{color:#4ff0a8;background:#12352f;}
.chip.s-paused{color:#ffc04d;background:#3a2d17;}
.dot{display:inline-block;width:8px;height:8px;margin:0 8px 1px 0;vertical-align:middle;transform:rotate(45deg);background:#ff6b7f;}
.s-running .dot{background:#4ff0a8;animation:blink 1.2s ease-in-out infinite;}
.s-paused .dot{background:#ffc04d;}
@keyframes blink{0%,100%{opacity:1}50%{opacity:.25}}
.wb{display:inline-block;width:34px;height:28px;margin-left:4px;border-radius:3px;cursor:pointer;color:#a3abd6;transition:background .15s,color .15s;}
.wb svg{display:block;margin:7px 10px;}
.wb:hover{background:#262c5c;color:#fff;}
.wb.x:hover{background:#e0364c;color:#fff;}
.nav{position:absolute;left:0;top:92px;width:178px;}
.tab{position:relative;overflow:hidden;height:33px;line-height:33px;padding-left:54px;margin:0 0 2px 14px;width:152px;font-size:15.5px;color:#a3abd6;cursor:pointer;transition:color .15s;}
.tab svg{position:absolute;left:19px;top:6px;}
.tab:hover{color:#fff;background:linear-gradient(-45deg,transparent 0,transparent 11px,#181d40 11.7px);}
.tab.on{color:#0a0c1c;font-weight:700;background:linear-gradient(-45deg,transparent 0,transparent 11px,#ffffff 11.7px);}
.page{display:none;position:absolute;left:196px;top:86px;width:664px;height:396px;}
.page.on{display:block;}
.pn{position:absolute;padding:16px 18px;background:linear-gradient(225deg,transparent 0,transparent 15px,#141834 15.7px);}
.h{font-size:16px;line-height:20px;font-weight:600;color:#fff;margin-bottom:10px;}
.small{color:#a3abd6;font-size:12.5px;line-height:17px;margin-top:8px;}
.code{font-family:Consolas,monospace;color:#c9d0ff;background:#0a0c1c;padding:1px 7px;border-radius:3px;}
.dock{position:absolute;left:0;top:492px;width:880px;height:80px;background:#111531;}
.btn{position:absolute;overflow:hidden;height:46px;line-height:46px;text-align:center;font-size:16px;font-weight:600;cursor:pointer;color:#eef1ff;background:linear-gradient(135deg,transparent 0,transparent 10px,#2a3166 10.7px);transition:color .15s;}
.btn:hover{background:linear-gradient(135deg,transparent 0,transparent 10px,#3b4590 10.7px);}
.btn:active{transform:translateY(1px);}
.btn .ic{display:inline-block;vertical-align:-1px;margin-right:9px;}
.btn .k{margin-left:12px;}
.k{display:inline-block;padding:0 6px;height:18px;line-height:18px;border-radius:3px;background:rgba(10,12,28,.42);color:inherit;font-size:12px;font-weight:600;vertical-align:1px;}
.k.hit{background:#7f8dff;color:#fff;}
.btn.go{color:#0a0c1c;font-weight:700;background:linear-gradient(135deg,transparent 0,transparent 10px,#ffffff 10.7px);}
.btn.go .k{background:rgba(10,12,28,.13);}
.btn.go:hover{background:linear-gradient(135deg,transparent 0,transparent 10px,#4ff0a8 10.7px);}
.btn.pa:hover{color:#251800;background:linear-gradient(135deg,transparent 0,transparent 10px,#ffc04d 10.7px);}
.btn.sp:hover{color:#fff;background:linear-gradient(135deg,transparent 0,transparent 10px,#e0364c 10.7px);}
.btn.off,.btn.off:hover,.btn.off:active{color:#5d659a;background:linear-gradient(135deg,transparent 0,transparent 10px,#191e40 10.7px);transform:none;cursor:default;}
.btn.in{position:relative;display:block;width:100%;height:38px;line-height:38px;font-size:14px;}
.btn.busy,.btn.busy:hover{color:#0a0c1c;background:linear-gradient(135deg,transparent 0,transparent 10px,#9aa6ff 10.7px);}
.dockr{position:absolute;right:46px;top:16px;text-align:right;}
.dockr .big{font-size:29px;line-height:30px;font-weight:600;}
.dockr .small{margin:2px 0 0;}
.hero{left:0;top:0;width:410px;height:216px;overflow:hidden;}
.hero .vx{position:absolute;left:8px;top:8px;width:200px;height:200px;border-radius:50%;opacity:.85;}
body.fx2 .hero .vx,body.fx1 .hero .vx{animation:spin 26s linear infinite;}
.hero .art{position:absolute;left:43px;top:43px;width:130px;height:130px;}
body.fx2 .hero .art{animation:bob 4s ease-in-out infinite;}
@keyframes bob{0%,100%{transform:translateY(-4px)}50%{transform:translateY(5px)}}
.hero .tx{position:absolute;left:226px;top:62px;width:176px;}
.hero .cbn{font-size:30px;line-height:36px;font-weight:700;}
.hero .cbn.wait{font-size:21px;line-height:26px;}
.hero .cbt{font-size:15px;color:#c9d0ff;margin-top:4px;height:20px;}
.tile{width:115px;height:102px;padding:15px 14px;}
.num{font-size:32px;line-height:36px;font-weight:700;}
.tl{font-size:13px;line-height:16px;color:#a3abd6;margin-top:6px;}
.feed div{height:23px;line-height:23px;font-size:13.5px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;color:#d5daf8;}
.feed i{font-style:normal;color:#8790c2;display:inline-block;width:66px;}
.feed .bad{color:#ff8494;}
.feed .none{color:#a3abd6;}
.row{display:flex;align-items:center;justify-content:space-between;height:37px;font-size:14px;color:#d5daf8;}
.row.master{height:40px;margin-bottom:3px;font-size:16px;font-weight:600;color:#fff;border-bottom:1px solid #2a3166;}
.sw{position:relative;width:46px;height:22px;border-radius:3px;background:#2a3166;cursor:pointer;transition:background .2s,opacity .2s;}
)
    h .= part "`n"
part =
(LTrim Join`n %
.sw .kn{position:absolute;top:3px;left:3px;width:18px;height:16px;border-radius:2px;background:#8790c2;transition:left .2s ease,background .2s;}
.sw:hover{background:#3b4590;}
.sw.on{background:#7f8dff;}
.sw.on .kn{left:25px;background:#fff;}
.sw.dim{opacity:.35;}
.bchips{display:flex;justify-content:space-between;transition:opacity .25s;}
.bchips.dim{opacity:.4;}
.bchip{position:relative;overflow:hidden;width:84px;height:92px;text-align:center;cursor:pointer;border:2px solid #2a3166;border-radius:4px;font-size:12.5px;color:#a3abd6;transition:border-color .15s,color .15s,background .15s;}
.bchip img{display:block;width:54px;height:54px;margin:6px auto 3px;opacity:.35;transition:opacity .15s;}
.bchip:hover{border-color:#5a66c4;}
.bchip.on{color:#fff;background:#1d2350;}
.bchip.on img{opacity:1;}
.inp{display:block;width:100%;height:40px;border:2px solid #2f3772;border-radius:3px;background:#0a0c1c;color:#fff;padding:0 11px;font-family:Bahnschrift,"Segoe UI",Arial,sans-serif;font-size:14px;outline:none;-ms-user-select:text;user-select:text;transition:border-color .15s;}
.inp:hover{border-color:#4d59b0;}
.inp:focus{border-color:#9aa6ff;}
.inp:-ms-input-placeholder{color:#8790c2;}
.inp::placeholder{color:#8790c2;}
.inp::-ms-clear{display:none;}
.fl{font-size:13px;color:#c9d0ff;margin:0 0 6px;}
.line{display:flex;align-items:center;}
.seg{position:relative;overflow:hidden;flex:1 1 auto;width:60px;height:40px;line-height:40px;text-align:center;border-radius:3px;margin-left:6px;background:#1f2550;color:#a3abd6;font-weight:600;cursor:pointer;transition:background .15s,color .15s;}
.seg.first{margin-left:0;}
.seg:hover{background:#2a3166;color:#fff;}
.seg.on,.seg.on:hover{background:#7f8dff;color:#0a0c1c;}
.res{font-size:13px;font-weight:600;line-height:18px;margin-top:9px;height:18px;overflow:hidden;}
.hs{display:inline-block;width:8px;height:8px;transform:rotate(45deg);background:#5d659a;margin-right:9px;}
.hs.ok{background:#4ff0a8;}
.hs.bad{background:#ff6b7f;}
.bstat{position:absolute;top:0;width:88px;height:242px;padding-top:12px;text-align:center;background:linear-gradient(225deg,transparent 0,transparent 10px,#141834 10.7px);}
.bstat img{display:block;width:74px;height:74px;margin:8px auto 12px;}
.bstat .n{font-size:14.5px;font-weight:700;height:20px;line-height:20px;}
.bstat .c{font-size:27px;font-weight:700;line-height:40px;}
.bar{position:absolute;left:12px;right:12px;bottom:14px;height:5px;background:#2a3166;}
.bar b{display:block;height:5px;width:0;}
.card{height:156px;width:212px;text-align:center;padding-top:26px;}
.cn{font-size:23px;line-height:30px;font-weight:700;}
.role{font-size:14px;color:#a3abd6;margin:4px 0 16px;}
.copy{position:relative;overflow:hidden;display:inline-block;padding:7px 14px;border-radius:3px;background:#2a3166;font-weight:600;font-size:14px;cursor:pointer;transition:background .15s;}
.copy:hover{background:#5865f2;}
.toast{position:absolute;right:226px;top:32px;max-width:355px;padding:0 14px;height:28px;line-height:28px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;border-radius:3px;background:#7f8dff;color:#0a0c1c;font-weight:600;font-size:13px;opacity:0;visibility:hidden;z-index:8;transition:opacity .2s,top .2s;}
.toast.show{opacity:1;visibility:visible;top:36px;}
.toast.bad{background:#ff6b7f;}
.rip{position:absolute;width:12px;height:12px;margin:-6px 0 0 -6px;border-radius:50%;background:rgba(160,172,255,.55);pointer-events:none;animation:rip .55s ease-out forwards;}
@keyframes rip{0%{transform:scale(1);opacity:.9}100%{transform:scale(24);opacity:0}}
.plus{position:absolute;z-index:7;font-weight:700;font-size:18px;color:#4ff0a8;pointer-events:none;animation:plus 1s ease-out forwards;}
@keyframes plus{0%{opacity:0;transform:translateY(6px)}20%{opacity:1;transform:translateY(0)}100%{opacity:0;transform:translateY(-30px)}}
@keyframes kArctic{0%,100%{color:#c1effe}50%{color:#55d3fa}}
@keyframes kOverworld{0%,100%{color:#7de676}50%{color:#35b52c}}
@keyframes kVoid{0%,100%{color:#a678e0}50%{color:#8f3dff}}
@keyframes kHell{0%,100%{color:#d63a1e}50%{color:#ff7a1a}}
@keyframes kHeaven{0%,100%{color:#fff941}50%{color:#fffedb}}
@keyframes kGlitch{0%,100%{color:#ffd4fc}33%{color:#a0ddfa}66%{color:#c2e1fc}}
@keyframes kGolden{0%,100%{color:#ffe680}25%{color:#d4a017}50%{color:#fff6c2}75%{color:#b8860b}}
@keyframes kChicken{0%,100%{color:#ffffff}33%{color:#ffd27a}66%{color:#ff9f45}}
@keyframes kMelon{0%,100%{color:#b8f5a0}33%{color:#ff8fa3}66%{color:#5ed36b}}
@keyframes kClaude{0%,100%{color:#d97757}50%{color:#f2c4a8}}
body.fx0 *{animation:none !important;transition:none !important;}
body.idle *{animation-play-state:paused !important;}
body.idle.fx1 .logo img,body.idle.fx2 .logo img{animation-play-state:running !important;}
body.st-paused .logo img,body.idle.st-paused .logo img{animation-play-state:paused !important;}
.cchips,#wping{display:flex;justify-content:space-between;transition:opacity .25s;}
.cchips.dim,#wping.dim{opacity:.45;}
.cchip{position:relative;width:98px;height:68px;text-align:center;cursor:pointer;border:2px solid #2a3166;border-radius:4px;font-size:12.5px;line-height:16px;color:#a3abd6;transition:border-color .15s,color .15s,background .15s;}
.cchip svg{display:block;margin:7px auto 3px;opacity:.4;transition:opacity .15s;}
.cchip:hover,.wchip:hover{border-color:#5a66c4;}
.cchip.on,.wchip.on{color:#fff;background:#1d2350;}
.cchip.on svg{opacity:1;}
.wchip{width:119px;height:40px;line-height:36px;text-align:center;cursor:pointer;border:2px solid #2a3166;border-radius:4px;font-weight:600;color:#a3abd6;transition:border-color .15s,background .15s;}
.small.warn{color:#ffc04d;}
.shopst{flex:1 1 auto;text-align:right;margin-right:16px;font-size:13.5px;color:#a3abd6;}
.shopst.go{color:#4ff0a8;}
.shopst.off{color:#ffc04d;}
#clA{transition:opacity .25s;}
#clA.dim{opacity:.4;}
.inp.ask{border-color:#ffc04d;}
.how{position:relative;padding-left:26px;margin-bottom:8px;font-size:13px;line-height:17px;color:#c3c9ec;}
.how b{position:absolute;left:0;top:0;color:#7f8cff;font-weight:700;}
.how0{font-size:13px;line-height:18px;color:#c3c9ec;margin-bottom:10px;}
.how0.warn{color:#ffc04d;}
.small.one{height:17px;overflow:hidden;}
.wrow{height:31px;font-size:14px;}
.wrow.dim{opacity:.4;}
#wline{margin-top:6px;}
#wline.warn{color:#ffc04d;}
#tour{display:none;position:absolute;left:0;top:0;width:0;height:0;z-index:20;}
#tour.on{display:block;}
.tdim{position:absolute;background:rgba(5,6,16,.80);}
#tring{position:absolute;border:2px solid #9aa6ff;border-radius:4px;pointer-events:none;box-shadow:0 0 18px rgba(127,141,255,.55);}
#tblock{position:absolute;background:rgba(0,0,0,.01);}
#tcard{position:absolute;padding:16px 20px 14px;background:#1d2350;border:1px solid #4d59b0;border-radius:4px;box-shadow:0 10px 40px rgba(0,0,0,.6);font-size:13.5px;line-height:18.5px;color:#d5daf8;}
#tcard p{margin:0 0 8px;}
#tcard b{color:#fff;}
#tcard .how b{color:#d5daf8;position:static;font-weight:700;}
#tcard .how>b:first-child{color:#9aa6ff;position:absolute;left:4px;}
#tcard .how{color:#d5daf8;font-size:13.5px;line-height:18.5px;margin-bottom:6px;}
#tchap{font-size:12.5px;line-height:16px;color:#a9b2ea;}
.tt{font-size:20px;line-height:26px;font-weight:700;color:#fff;margin:2px 0 8px;}
.tli{margin-bottom:7px;}
.tli b{display:block;}
.tnote{margin:10px 0 8px;padding:9px 12px;border-radius:3px;background:#3a2d17;color:#ffd68a;font-weight:600;}
#tlive{float:right;font-size:12px;line-height:16px;color:#7ff3bf;}
.tpic{float:right;border-radius:4px;}
)
    h .= part "`n"
part =
(LTrim Join`n %
.tside{margin-right:208px;min-height:210px;}
.tlogo{float:right;width:96px;height:96px;}
.tside2{margin-right:112px;min-height:96px;}
.tprog{clear:both;height:3px;background:#2f3772;margin:6px 0 12px;}
#tbar{height:3px;width:0;background:#7f8dff;transition:width .2s;}
.tfoot{display:flex;align-items:center;}
.tfoot .lk{color:#a9b2ea;font-size:13px;cursor:pointer;margin-right:14px;white-space:nowrap;}
.tfoot .lk:hover{color:#fff;text-decoration:underline;}
.tfoot .sp1{flex:1 1 auto;}
.tb{position:relative;overflow:hidden;height:34px;line-height:34px;padding:0 15px;border-radius:3px;font-weight:600;font-size:14px;cursor:pointer;background:#2f3772;color:#fff;margin-left:8px;white-space:nowrap;}
.tb:hover{background:#4350a0;}
.tb.pr{background:#fff;color:#0a0c1c;}
.tb.pr:hover{background:#4ff0a8;}
.tb.off,.tb.off:hover{background:#262c5c;color:#7780b5;cursor:default;}
.wb.q{font-size:18px;line-height:28px;font-weight:700;text-align:center;}
.toast{right:264px;max-width:330px;z-index:30;}
.ms .mt{position:absolute;left:18px;top:11px;font-size:16px;line-height:20px;font-weight:600;color:#fff;}
.ms .md{position:absolute;left:18px;top:33px;width:480px;margin:0;line-height:17px;}
.ms .mw{color:#ffc04d;}
.ms .mtag{position:absolute;right:84px;top:11px;width:150px;text-align:right;font-size:12.5px;line-height:20px;color:#ffc04d;}
.ms .sw{position:absolute;right:20px;top:10px;}
.ms .seg{position:absolute;right:20px;top:74px;width:150px;height:28px;line-height:28px;margin:0;font-size:13px;}
.ms .mz{position:absolute;right:20px;top:39px;width:150px;height:28px;}
.ms .mz span{position:absolute;left:0;top:0;line-height:28px;font-size:12.5px;color:#a3abd6;}
.ms .mz .inp{position:absolute;right:0;top:0;width:44px;height:28px;padding:0;text-align:center;}
#bProg{right:84px;top:16px;width:110px;}
.bstat{cursor:pointer;}
.bstat:hover{background:linear-gradient(225deg,transparent 0,transparent 10px,#1f2550 10.7px);}
.bstat .rf{font-size:13px;line-height:18px;color:#a3abd6;}
.bstat .rf b{color:#ffd257;font-size:16px;}
.bhint{font-size:12.5px;font-weight:400;color:#8790c2;margin-left:14px;}
.bold{font-size:12.5px;font-weight:400;color:#7f8dff;margin-left:14px;cursor:pointer;}
.bold:hover{color:#fff;}
#finds{display:none;position:absolute;left:0;top:0;width:664px;height:396px;background:#0a0c1c;z-index:5;}
#finds .fh{position:relative;height:44px;font-size:18px;font-weight:700;line-height:34px;}
#fback{position:absolute;right:0;top:0;padding:6px 18px;font-size:14px;line-height:18px;}
#flist{position:absolute;left:0;top:44px;width:664px;height:352px;overflow-y:auto;overflow-x:hidden;scrollbar-face-color:#3b4590;scrollbar-track-color:#141834;scrollbar-arrow-color:#a3abd6;scrollbar-shadow-color:#141834;scrollbar-highlight-color:#141834;scrollbar-3dlight-color:#141834;scrollbar-darkshadow-color:#141834;}
#flist .none{color:#8790c2;font-size:14px;padding:16px 4px;}
.fr{position:relative;height:36px;line-height:36px;margin:0 8px 4px 0;background:#141834;font-size:14.5px;}
.fr b{position:absolute;left:14px;font-weight:600;color:#fff;}
.fr b.inv{color:#c9a8ff;}
.fr b.chr{color:#ff9fd0;}
.fr i{position:absolute;left:290px;font-style:normal;color:#ffd257;}
.fr u{position:absolute;right:14px;text-decoration:none;color:#a3abd6;}
.small.good{color:#4ff0a8;}
.bugb{color:#c9d0ff;cursor:pointer;transition:background .15s,color .15s;}
.bugb:hover{background:#5865f2;color:#fff;}
.mdl{display:none;position:absolute;left:0;top:0;width:880px;height:572px;background:rgba(5,6,16,.78);z-index:12;}
.mdl.on{display:block;}
.mbox{position:absolute;left:160px;width:560px;background:#171c40;border:2px solid #3b4590;border-radius:5px;padding:20px 24px;}
#bugbox{top:20px;}
#updbox{top:120px;left:230px;width:420px;text-align:center;padding:24px;}
.mh{font-size:22px;line-height:28px;font-weight:700;margin-bottom:12px;}
.mx{position:absolute;right:14px;top:14px;padding:8px;height:30px;color:#a3abd6;cursor:pointer;z-index:2;}
.mx:hover{color:#fff;}
.dd{position:relative;height:40px;line-height:36px;border:2px solid #2f3772;border-radius:3px;background:#0a0c1c;padding:0 11px;color:#8790c2;cursor:pointer;margin-bottom:14px;}
.dd:hover{border-color:#4d59b0;}
.dd.set{color:#fff;}
.dd svg{position:absolute;right:13px;top:15px;color:#a3abd6;}
#buglist{display:none;position:absolute;left:24px;top:127px;width:508px;background:#0a0c1c;border:2px solid #5a66c4;border-radius:3px;z-index:3;}
#buglist div{height:34px;line-height:34px;padding:0 11px;cursor:pointer;}
#buglist div:hover{background:#2a3166;}
textarea.inp{height:118px;padding:9px 11px;line-height:19px;resize:none;overflow-y:auto;margin-bottom:14px;}
#bugadd{flex:none;width:190px;}
#bugadd.off,.tb.off{opacity:.45;cursor:default;}
#bugfl{max-height:84px;overflow-y:auto;margin-top:8px;}
.bf{position:relative;height:25px;line-height:25px;margin-bottom:3px;background:#0f1330;font-size:13px;}
.bf b{position:absolute;left:10px;width:360px;font-weight:400;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;}
.bf i{position:absolute;right:38px;font-style:normal;color:#a3abd6;}
.bf u{position:absolute;right:0;width:28px;text-align:center;text-decoration:none;color:#ff8494;font-weight:700;cursor:pointer;}
.dimt{color:#8790c2;font-size:12.5px;}
.mfoot{display:flex;align-items:center;margin-top:8px;}
#bugmsg{flex:1 1 auto;width:100px;font-size:13px;line-height:17px;color:#ffc04d;padding-right:12px;}
#bugmsg.bad{color:#ff8494;}
#bugok{display:none;text-align:center;padding:26px 0 14px;}
.mt2{font-size:15px;line-height:21px;color:#c9d0ff;margin-bottom:16px;}
#bugok .tlogo,#updbox .tlogo{display:block;float:none;width:84px;height:84px;margin:0 auto 14px;}
#bugok .tb,.mbtn .tb{display:inline-block;}
.mbtn{margin-top:20px;}
.lk2{color:#9aa6ff;font-size:15px;font-weight:600;text-decoration:underline;cursor:pointer;}
.lk2:hover{color:#fff;}
</style></head>
<body scroll="no" class="fx1 st-stopped idle">
<div id="panel">
<div class="glow"></div>
<canvas class="cv" id="cv" width="10" height="10"></canvas>
<div class="logo" id="logo"><div class="halo"></div><img class="vx" data-img="vortex" alt=""><img class="cb" data-img="cube" alt=""></div>
<div class="name">BMR</div>
<div class="ptitle" id="ptitle">Home</div>
<div class="hr"><span class="chip bugb" id="bBug" data-click="1" onclick="bugOpen()">Report a bug</span><span class="chip s-stopped" id="hst"><i class="dot"></i><span id="hstt">Stopped</span></span><span class="wb q" title="Tutorial" id="bTour" data-click="1" onclick="tourStart(0)">?</span><span class="wb" data-click="1" onclick="winMin()"><svg width="14" height="14" focusable="false"><path d="M1 11h12" stroke="currentColor" stroke-width="2"/></svg></span><span class="wb x" data-click="1" onclick="winClose()"><svg width="14" height="14" focusable="false"><path d="M2 2l10 10M12 2L2 12" stroke="currentColor" stroke-width="2"/></svg></span></div>
<div class="nav">
<div class="tab" id="t1" data-click="1" onclick="tab(1)"><svg width="20" height="20" viewBox="0 0 20 20" focusable="false" fill="none" stroke="currentColor" stroke-width="2"><path d="M10 1.5L18 6v8l-8 4.5L2 14V6z"/><path d="M2 6l8 4.5L18 6M10 10.5v8"/></svg>Home</div>
<div class="tab" id="t2" data-click="1" onclick="tab(2)"><svg width="20" height="20" viewBox="0 0 20 20" focusable="false" fill="none" stroke="currentColor" stroke-width="2"><path d="M4 14V9a6 6 0 0 1 12 0v5l1.5 1.5h-15z"/><path d="M8 18.5h4"/></svg>Alerts</div>
)
    h .= part "`n"
part =
(LTrim Join`n %
<div class="tab" id="t3" data-click="1" onclick="tab(3)"><svg width="20" height="20" viewBox="0 0 20 20" focusable="false" fill="none" stroke="currentColor" stroke-width="2"><path d="M2.500 4h15v13h-15z"/><path d="M2.500 8h15M2.500 13h15M7 8v5M13 8v5"/></svg>Crates</div>
<div class="tab" id="t11" data-click="1" onclick="tab(11)"><svg width="20" height="20" viewBox="0 0 20 20" focusable="false" fill="none" stroke="currentColor" stroke-width="2"><path d="M5 18.500V2M5 3h10.500l-3 4 3 4H5"/></svg>Milestones</div>
<div class="tab" id="t4" data-click="1" onclick="tab(4)"><svg width="20" height="20" viewBox="0 0 20 20" focusable="false" fill="none" stroke="currentColor" stroke-width="2"><path d="M16.500 7.500A7 7 0 1 0 17 11"/><path d="M17 3v5h-5"/></svg>Rejoin</div>
<div class="tab" id="t5" data-click="1" onclick="tab(5)"><svg width="20" height="20" viewBox="0 0 20 20" focusable="false" fill="none" stroke="currentColor" stroke-width="2"><path d="M2.500 5h10v10h-10zM12.500 9l5-3v8l-5-3"/></svg>Clips</div>
<div class="tab" id="t6" data-click="1" onclick="tab(6)"><svg width="20" height="20" viewBox="0 0 20 20" focusable="false" fill="none" stroke="currentColor" stroke-width="2"><path d="M2 3.5h16v11h-9L4.500 18v-3.500H2z"/></svg>Webhook</div>
<div class="tab" id="t7" data-click="1" onclick="tab(7)"><svg width="20" height="20" viewBox="0 0 20 20" focusable="false" fill="none" stroke="currentColor" stroke-width="2"><circle cx="10" cy="10" r="6.500"/><path d="M10 1v5M10 14v5M1 10h5M14 10h5"/></svg>Tests</div>
<div class="tab" id="t8" data-click="1" onclick="tab(8)"><svg width="20" height="20" viewBox="0 0 20 20" focusable="false" fill="none" stroke="currentColor" stroke-width="2"><path d="M3 18.500v-7M10 18.500v-16M17 18.500v-11"/></svg>Stats</div>
<div class="tab" id="t9" data-click="1" onclick="tab(9)"><svg width="20" height="20" viewBox="0 0 20 20" focusable="false" fill="none" stroke="currentColor" stroke-width="2"><path d="M2 5.500h9M15 5.500h3M2 14.500h3M9 14.500h9"/><path d="M11 3h4v5h-4zM5 12h4v5H5z"/></svg>Setup</div>
<div class="tab" id="t10" data-click="1" onclick="tab(10)"><svg width="20" height="20" viewBox="0 0 20 20" focusable="false" fill="none" stroke="currentColor" stroke-width="2"><circle cx="10" cy="6" r="4"/><path d="M2.500 18.500c.8-4 3.500-6 7.500-6s6.700 2 7.500 6"/></svg>Credits</div>
</div>
<div class="page" id="p1">
<div class="pn hero">
<img class="vx" data-img="vortex" alt="">
<img class="art" id="cbi" data-img="cube" alt="">
<div class="tx"><div class="tl" style="margin:0 0 2px">Current biome</div><div class="cbn wait" id="cb">Waiting for a change</div><div class="cbt" id="cbt"></div></div>
</div>
<div class="pn tile" style="left:422px;top:0px;width:115px"><div class="num " id="cy">0</div><div class="tl">Cycles</div></div>
<div class="pn tile" style="left:549px;top:0px;width:115px"><div class="num " id="sb">0</div><div class="tl">Biome changes</div></div>
<div class="pn tile" style="left:422px;top:114px;width:115px"><div class="num " id="sr">0</div><div class="tl">Rare finds</div></div>
<div class="pn tile" style="left:549px;top:114px;width:115px"><div class="num " id="sc">0</div><div class="tl">Rare crates</div></div>
<div class="pn " style="left:0px;top:228px;width:410px;height:168px">
<div class="h">Activity this session</div>
<div class="feed" id="feed"></div>
</div>
<div class="pn " style="left:422px;top:228px;width:242px;height:168px">
<div class="row wrow" id="rswcol"><span>Collect blocks</span><div class="sw" id="swcol" data-click="1" onclick="watchFlip('collect')"><span class="kn"></span></div></div>
<div class="row wrow" id="rswtrip"><span>Crate shop trips</span><div class="sw" id="swtrip" data-click="1" onclick="tripFlip()"><span class="kn"></span></div></div>
<div class="row wrow"><span>Santa's presents</span><div class="sw" id="swsanta" data-click="1" onclick="watchFlip('santa')"><span class="kn"></span></div></div>
<div class="row wrow" id="rswstay"><span>Stay connected</span><div class="sw" id="swstay" data-click="1" onclick="watchFlip('stay')"><span class="kn"></span></div></div>
<div class="small" id="wline"></div>
</div>
</div>
<div class="page" id="p2">
<div class="pn " style="left:0px;top:0px;width:326px;height:222px">
<div id="pingRows"></div>
</div>
<div class="pn " style="left:338px;top:0px;width:326px;height:222px">
<div id="msgRows"></div>
</div>
<div class="pn " style="left:0px;top:234px;width:664px;height:162px">
<div class="copy" id="bRst" data-click="1" onclick="resetDetect()" style="position:absolute;right:30px;top:10px;padding:5px 12px;font-size:13px">Reset biome tracking</div><div class="h">Biomes that ping you</div>
<div class="bchips" id="bchips"></div>
</div>
</div>
<div class="page" id="p3">
<div class="pn " style="left:0px;top:0px;width:664px;height:64px">
<div class="row" style="height:32px"><span class="h" style="margin:0">Buy crates automatically</span><span class="shopst" id="shopst"></span><div class="sw" id="swauto" data-click="1" onclick="shopFlip('auto')"><span class="kn"></span></div></div>
</div>
<div class="pn " style="left:0px;top:76px;width:664px;height:160px">
<div class="h">Crates to buy</div>
<div class="cchips" id="cbuy"></div>
<div class="small">At every restock (XX:X0): checks all crates, buys these with gems, then claims workers.</div>
</div>
<div class="pn " style="left:0px;top:248px;width:664px;height:148px">
<div class="row" style="height:24px;margin-bottom:12px"><span class="h" style="margin:0">Send every new worker to Discord, with a picture</span><div class="sw" id="swwmsg" data-click="1" onclick="shopFlip('msg')"><span class="kn"></span></div></div>
<div class="fl">Ping me when the worker is</div>
<div class="line" id="wping"></div>
</div>
</div>
<div class="page" id="p11">
<div class="pn ms" style="left:0px;top:0px;width:664px;height:62px">
<div class="mtag">Jump 10K, 100K, 10M</div>
<div class="mt">Jump whilst collecting</div>
<div class="small md">Holds Space the whole time while collecting, placing blocks or dying in Hell.</div>
<div class="sw" id="swm_jump" data-click="1" onclick="mileFlip(&quot;jump&quot;)"><span class="kn"></span></div>
</div>
<div class="pn ms" style="left:0px;top:71px;width:664px;height:62px">
<div class="mtag">Walk 10M, 1B studs</div>
<div class="mt">Walk studs whilst collecting</div>
<div class="small md">Shuffles left and right very fast. Can't be on together with jumping.</div>
<div class="sw" id="swm_studs" data-click="1" onclick="mileFlip(&quot;studs&quot;)"><span class="kn"></span></div>
</div>
<div class="pn ms" style="left:0px;top:142px;width:664px;height:112px">
<div class="mtag">Place 5K, 100K blocks</div>
<div class="mt">Place blocks</div>
<div class="small md">Places your first inventory block and picks it up again. Replaces collecting.<br><span class="mw">Orrery is the best block for this. Enter its name into your inventory's search bar to allow the macro to place it.</span></div>
<div class="mz"><span>Zoom in (0-12)</span><input class="inp" id="mzoom" type="text" onchange="setZoom()" onblur="setZoom()"></div><div class="seg" id="bPlace" data-click="1" onclick="placeTest()">Test</div>
<div class="sw" id="swm_place" data-click="1" onclick="mileFlip(&quot;place&quot;)"><span class="kn"></span></div>
</div>
<div class="pn ms" style="left:0px;top:263px;width:664px;height:62px">
<div class="mtag">Die 6,666,666 times</div>
<div class="mt">Die in Hell</div>
)
    h .= part "`n"
part =
(LTrim Join`n %
<div class="small md">In the Hell biome, walks to the bridge and holds A until the biome ends.</div>
<div class="sw" id="swm_hell" data-click="1" onclick="mileFlip(&quot;hell&quot;)"><span class="kn"></span></div>
</div>
<div class="pn ms" style="left:0px;top:334px;width:664px;height:62px">
<div class="mtag"></div>
<div class="mt">Progress page on Discord</div>
<div class="small md">Reads all your milestones every hour and shows the ones BMR works on.</div>
<div class="seg" id="bProg" data-click="1" onclick="progNow()">Test report</div>
<div class="sw" id="swm_prog" data-click="1" onclick="progFlip()"><span class="kn"></span></div>
</div>
</div>
<div class="page" id="p4">
<div class="pn " style="left:0px;top:0px;width:664px;height:64px">
<div class="row" style="height:32px"><span class="h" style="margin:0">Rejoin when Roblox closes or disconnects</span><div class="sw" id="swrj" data-click="1" onclick="rejFlip('on')"><span class="kn"></span></div></div>
</div>
<div class="pn " style="left:0px;top:76px;width:664px;height:176px">
<div class="h">Server link</div>
<input class="inp" id="rjlink" type="text" placeholder="https://www.roblox.com/share?code=...&amp;type=Server" oninput="rejChanged()" onkeyup="rejChanged()" onpaste="later(rejChanged)" oncut="later(rejChanged)">
<div class="small" id="rjtxt"></div>
<div class="btn in" id="bJoin" data-click="1" onclick="joinTest()" style="margin-top:12px;width:200px">Join now to test</div>
</div>
<div class="pn " style="left:0px;top:264px;width:664px;height:132px">
<div class="row" style="height:26px;margin-bottom:8px"><span class="h" style="margin:0">Ping me when it disconnects</span><div class="sw" id="swrjp" data-click="1" onclick="rejFlip('ping')"><span class="kn"></span></div></div>
<div class="small" style="margin:0">BMR stops all clicks at once, sends a Discord message with the reason, joins your server, waits until the game has loaded and carries on.</div>
<div class="small" style="margin-top:8px">It does not rejoin when you play on another device, because that would throw you out there.</div>
</div>
</div>
<div class="page" id="p5">
<div class="pn " style="left:0px;top:0px;width:664px;height:112px">
<div class="h">Clip my rare finds with</div>
<div class="line"><div class="seg first" id="cl_off" data-click="1" onclick="clipApp('off')">Off</div><div class="seg" id="cl_medal" data-click="1" onclick="clipApp('medal')">Medal</div><div class="seg" id="cl_obs" data-click="1" onclick="clipApp('obs')">OBS</div></div>
<div class="small one" id="cltxt"></div>
</div>
<div class="pn " style="left:0px;top:124px;width:326px;height:272px">
<div class="h">Clip hotkey</div>
<div class="line"><input class="inp" id="clkey" type="text" placeholder="F8" style="width:150px" onchange="clipKey()" onblur="clipKey()"><div class="seg" id="bClKey" data-click="1" onclick="clipAct('ClipKey','Press your clip hotkey now')" style="margin-left:8px">Press it</div></div>
<div class="h" style="margin-top:16px">Clips folder</div>
<div class="line"><input class="inp" id="cldir" type="text" placeholder="Not found" style="width:200px" onchange="clipDir()" onblur="clipDir()"><div class="seg" id="bClDir" data-click="1" onclick="clipAct('ClipBrowse','')" style="margin-left:8px">Browse</div></div>
<div class="btn in" id="bClTest" data-click="1" onclick="clipTest()" style="margin-top:18px">Test clip</div>
</div>
<div class="pn " style="left:338px;top:124px;width:326px;height:272px">
<div class="h" id="clh">How to set it up</div>
<div id="clhow"></div>
</div>
</div>
<div class="page" id="p6">
<div class="pn " style="left:0px;top:0px;width:664px;height:132px">
<div class="h">Discord webhook</div>
<input class="inp" id="url" type="text" placeholder="https://discord.com/api/webhooks/..." oninput="hookChanged()" onkeyup="hookChanged()" onpaste="later(hookChanged)" oncut="later(hookChanged)">
<div class="small" id="hookst"><i class="hs"></i>Last message: none sent yet</div>
</div>
<div class="pn " style="left:0px;top:144px;width:326px;height:252px">
<div class="h">Who to mention</div>
<div class="line" style="margin-bottom:10px"><div class="seg first" id="mU" data-click="1" onclick="setM('User',1)">User</div><div class="seg" id="mR" data-click="1" onclick="setM('Role',1)">Role</div></div>
<input class="inp" id="mid" type="text" placeholder="User or role ID" oninput="hookChanged()" onkeyup="hookChanged()" onpaste="later(hookChanged)" oncut="later(hookChanged)">
<div class="small">Preview: <span class="code" id="prev">none</span></div>
<div class="btn in" id="bTest" data-click="1" onclick="test()" style="margin-top:14px">Send test message</div>
</div>
<div class="pn " style="left:338px;top:144px;width:326px;height:252px">
<div class="h">Rare finds</div>
<div class="fl">Your Roblox display name, and username if different</div>
<input class="inp" id="pname" type="text" placeholder="Melon, MelonKing65" oninput="nameChanged()" onkeyup="nameChanged()" onpaste="later(nameChanged)" oncut="later(nameChanged)">
<div class="fl" style="margin-top:14px">Detect Minimum, for example 10m (empty = send all)</div>
<input class="inp" id="dmin" type="text" placeholder="Send every rare find" onchange="setDmin()" onkeyup="later(setDminLater)" onpaste="later(setDminLater)" onblur="setDmin(true)">
<div class="small" id="rarest"></div>
</div>
</div>
<div class="page" id="p7">
<div class="pn " style="left:0px;top:0px;width:326px;height:128px">
<div class="h" style="margin-bottom:4px">Screen reading</div>
<div class="small" style="margin:0 0 9px;height:34px">Reads biome, weather, time and luck. For tabbed out, open another window over Roblox within 5 seconds.</div>
<div class="line"><div class="seg first" id="bScr" data-click="1" onclick="screenTest()"><span id="bScr_t">Normal</span></div><div class="seg" id="bBack" data-click="1" onclick="backTest()">Tabbed out</div></div>
</div>
<div class="pn " style="left:338px;top:0px;width:326px;height:128px">
<div class="h" style="margin-bottom:4px">Rare block replay</div>
<div class="small" style="margin:0 0 9px;height:34px">Play a video of a rare find fullscreen. Reads the screen for 60 seconds.</div>
<div class="btn in" id="bWatchR" data-click="1" onclick="rareWatch()"><span id="bWatchR_t">Start replay test <span class="k">F4</span></span></div>
</div>
<div class="pn " style="left:0px;top:138px;width:326px;height:128px">
<div class="h" style="margin-bottom:4px">Crate detection</div>
<div class="small" style="margin:0 0 9px;height:34px">Show a crate message, in-game or as a picture. Reads the screen for 60 seconds.</div>
<div class="btn in" id="bWatchC" data-click="1" onclick="crateWatch()"><span id="bWatchC_t">Start crate test</span></div>
</div>
<div class="pn " style="left:338px;top:138px;width:326px;height:128px">
<div class="h" style="margin-bottom:4px">Crate shop and Santa</div>
<div class="small" style="margin:0 0 9px;height:34px">Walk to the shop, read the six crates in its open menu, or walk to Santa. These never buy.</div>
<div class="line"><div class="seg first" id="bWalk" data-click="1" onclick="walkTest()">Walk to shop</div><div class="seg" id="bShop" data-click="1" onclick="shopTest()">Check shop</div><div class="seg" id="bSanta" data-click="1" onclick="santaTest()">Santa</div></div>
</div>
<div class="pn " style="left:0px;top:276px;width:326px;height:120px">
<div class="h">Sample messages</div>
)
    h .= part "`n"
part =
(LTrim Join`n %
<div class="line"><div class="seg first" id="bTestR" data-click="1" onclick="testRare()">Rare find</div><div class="seg" id="bTestC" data-click="1" onclick="testCrate()">Rare crate</div><div class="seg" id="bTestW" data-click="1" onclick="testWorker()">Worker</div></div>
<div class="res" id="res"></div>
</div>
<div class="pn " style="left:338px;top:276px;width:326px;height:120px">
<div class="h">Latest result</div>
<div class="small" id="sttxt" style="margin:0;height:68px;overflow:hidden">Nothing tested yet. Reports are saved next to BMR.ahk.</div>
</div>
</div>
<div class="page" id="p8">
<div class="pn tile" style="left:0px;top:0px;width:188px"><div class="num " id="lr">0</div><div class="tl">Total runtime</div></div>
<div class="pn tile" style="left:200px;top:0px;width:107px"><div class="num cnt" id="lc">0</div><div class="tl">Cycles</div></div>
<div class="pn tile" style="left:319px;top:0px;width:107px"><div class="num cnt" id="lrb">0</div><div class="tl">Rare blocks</div></div>
<div class="pn tile" style="left:438px;top:0px;width:107px"><div class="num cnt" id="lk">0</div><div class="tl">Rare crates</div></div>
<div class="pn tile" style="left:557px;top:0px;width:107px"><div class="num cnt" id="lbo">0</div><div class="tl">Crates bought</div></div>
<div class="h" style="position:absolute;left:0;top:124px">Biomes found: <span class="cnt" id="btot">0</span><span class="bhint">Click a biome for its rare blocks</span><span class="bold" id="bold" data-click="1" onclick="findsOpen(&quot;?&quot;)"></span></div>
<div style="position:absolute;left:0;top:154px;width:664px">
<div class="bstat" id="bs_arctic" data-click="1" onclick="findsOpen(&quot;arctic&quot;)" style="left:0px"><img data-img="arctic" alt=""><div class="n" data-k="kArctic" data-t="Arctic"></div><div class="c cnt" id="bc_arctic">0</div><div class="rf"><b class="cnt" id="br_arctic">0</b> rare</div><div class="bar"><b id="bb_arctic" style="background:#7dd3fc"></b></div></div>
<div class="bstat" id="bs_overworld" data-click="1" onclick="findsOpen(&quot;overworld&quot;)" style="left:96px"><img data-img="overworld" alt=""><div class="n" data-k="kOverworld" data-t="Overworld"></div><div class="c cnt" id="bc_overworld">0</div><div class="rf"><b class="cnt" id="br_overworld">0</b> rare</div><div class="bar"><b id="bb_overworld" style="background:#4ccf43"></b></div></div>
<div class="bstat" id="bs_void" data-click="1" onclick="findsOpen(&quot;void&quot;)" style="left:192px"><img data-img="void" alt=""><div class="n" data-k="kVoid" data-t="Void"></div><div class="c cnt" id="bc_void">0</div><div class="rf"><b class="cnt" id="br_void">0</b> rare</div><div class="bar"><b id="bb_void" style="background:#a678ff"></b></div></div>
<div class="bstat" id="bs_hell" data-click="1" onclick="findsOpen(&quot;hell&quot;)" style="left:288px"><img data-img="hell" alt=""><div class="n" data-k="kHell" data-t="Hell"></div><div class="c cnt" id="bc_hell">0</div><div class="rf"><b class="cnt" id="br_hell">0</b> rare</div><div class="bar"><b id="bb_hell" style="background:#ff7a1a"></b></div></div>
<div class="bstat" id="bs_heaven" data-click="1" onclick="findsOpen(&quot;heaven&quot;)" style="left:384px"><img data-img="heaven" alt=""><div class="n" data-k="kHeaven" data-t="Heaven"></div><div class="c cnt" id="bc_heaven">0</div><div class="rf"><b class="cnt" id="br_heaven">0</b> rare</div><div class="bar"><b id="bb_heaven" style="background:#fff7a8"></b></div></div>
<div class="bstat" id="bs_glitch" data-click="1" onclick="findsOpen(&quot;glitch&quot;)" style="left:480px"><img data-img="glitch" alt=""><div class="n" data-k="kGlitch" data-t="Glitch"></div><div class="c cnt" id="bc_glitch">0</div><div class="rf"><b class="cnt" id="br_glitch">0</b> rare</div><div class="bar"><b id="bb_glitch" style="background:#8fe9ff"></b></div></div>
<div class="bstat" id="bs_golden" data-click="1" onclick="findsOpen(&quot;golden&quot;)" style="left:576px"><img data-img="golden" alt=""><div class="n" data-k="kGolden" data-t="Golden"></div><div class="c cnt" id="bc_golden">0</div><div class="rf"><b class="cnt" id="br_golden">0</b> rare</div><div class="bar"><b id="bb_golden" style="background:#ffd700"></b></div></div>
</div>
<div id="finds"><div class="fh"><span id="ftitle"></span><span class="copy" id="fback" data-click="1" onclick="findsClose()">Back</span></div><div id="flist"></div></div>
</div>
<div class="page" id="p9">
<div class="pn " style="left:0px;top:0px;width:326px;height:240px">
<div class="h">Collection</div>
<div class="line"><div style="width:90px"><div class="fl">Speed (x)</div><input class="inp" id="speed" type="text" onchange="setSpeed()" onkeyup="later(setSpeedLater)" onblur="setSpeed(true)"></div><div style="width:90px;margin-left:10px"><div class="fl">Camera turn</div><input class="inp" id="camturn" type="text" onchange="setCam()" onkeyup="later(setCamLater)"></div><div style="width:90px;margin-left:10px"><div class="fl">Camera tilt</div><input class="inp" id="camtilt" type="text" onchange="setCam()" onkeyup="later(setCamLater)"></div></div>
<div class="small warn">Warning: any speed multiplier higher than 10 may cause lag on lower end devices.</div>
<div class="small" style="margin-top:6px">1 = recorded speed. Negative turns the other way.</div>
<div class="btn in" id="bCam" data-click="1" onclick="testCam()" style="margin-top:9px">Test camera</div>
</div>
<div class="pn " style="left:338px;top:0px;width:326px;height:222px">
<div class="h">Screen size</div>
<div class="line"><div class="seg first" id="sc1440" data-click="1" onclick="pickScreen('1440')">2560 x 1440</div><div class="seg" id="sc1080" data-click="1" onclick="pickScreen('1080')">1920 x 1080</div><div class="seg" id="sccustom" data-click="1" onclick="pickScreen('custom')">Custom</div></div>
<div class="line" id="crow" style="margin-top:10px;display:none"><input class="inp" id="cw" type="text" placeholder="Width" style="width:92px"><input class="inp" id="ch" type="text" placeholder="Height" style="width:92px;margin-left:6px"><div class="seg" data-click="1" onclick="applyCustom()">Apply</div></div>
<div class="small" id="sctxt"></div>
</div>
<div class="pn " style="left:0px;top:252px;width:326px;height:144px">
<div class="h">Visual effects</div>
<div class="line"><div class="seg first" id="fx2" data-click="1" onclick="setFx(2,1)">Max</div><div class="seg" id="fx1" data-click="1" onclick="setFx(1,1)">Balanced</div><div class="seg" id="fx0" data-click="1" onclick="setFx(0,1)">Low</div></div>
<div class="small" id="fxtxt"></div>
</div>
<div class="pn " style="left:338px;top:234px;width:326px;height:162px">
<div class="row" style="height:26px;margin-bottom:6px"><span class="h" style="margin:0">Show BMR in screenshots</span><div class="sw" id="swcap" data-click="1" onclick="flipCap()"><span class="kn"></span></div></div>
<div class="small" style="margin:0">Also in recordings and streams. It still hides while the macro or a test is running, so it never blocks detection.</div>
<div class="small" style="margin-top:12px">Set Windows scaling to 100% and Roblox to fullscreen. Your own private server works best.</div>
</div>
</div>
<div class="page" id="p10">
)
    h .= part "`n"
part =
(LTrim Join`n %
<div class="pn" style="left:0;top:0;width:664px;height:228px;overflow:hidden"><img data-img="vortex" alt="" style="position:absolute;left:22px;top:16px;width:196px;height:196px"><img data-img="cube" alt="" style="position:absolute;left:53px;top:47px;width:134px;height:134px"><div style="position:absolute;left:252px;top:66px"><div style="font-size:44px;line-height:48px;font-weight:700">BMR</div><div style="font-size:16px;color:#c9d0ff;margin-top:6px">Block Mayhem macro, version <span id="cver"></span></div></div></div>
<div class="pn card" style="left:0px;top:240px"><div class="cn" data-k="kMelon" data-t="Melon" data-d="3"></div><div class="role">Owner</div><span class="copy" data-click="1" onclick="copyText('melonking665',this)">Copy Discord name</span></div>
<div class="pn card" style="left:226px;top:240px"><div class="cn" data-k="kChicken" data-t="Comedic Chicken" data-d="3"></div><div class="role">Contributor</div></div>
<div class="pn card" style="left:452px;top:240px"><div class="cn" data-k="kClaude" data-t="Claude" data-d="3"></div><div class="role">AI assistant</div></div>
</div>
<div class="dock">
<div class="btn go" id="bStart" data-click="1" onclick="press('start')" style="left:34px;top:17px;width:188px"><svg class="ic" width="12" height="14" focusable="false"><path d="M0 0l12 7-12 7z" fill="currentColor"/></svg>Start<span class="k" id="k1">F1</span></div>
<div class="btn pa off" id="bPause" data-click="1" onclick="press('pause')" style="left:232px;top:17px;width:156px"><svg class="ic" width="11" height="13" focusable="false"><path d="M0 0h4v13H0zM7 0h4v13H7z" fill="currentColor"/></svg><span id="bPauseT">Pause</span><span class="k" id="k2">F2</span></div>
<div class="btn sp off" id="bStop" data-click="1" onclick="press('stop')" style="left:398px;top:17px;width:140px"><svg class="ic" width="12" height="12" focusable="false"><path d="M0 0h12v12H0z" fill="currentColor"/></svg>Stop<span class="k" id="k3">F3</span></div>
<div class="dockr"><div class="big" id="rt">00:00:00</div><div class="small">Running time</div></div>
</div>
<div class="toast" id="toast"></div>
<svg class="edge" width="880" height="572" focusable="false"><polygon class="ln" stroke="#2f3772" points="2,34 34,2 316,2 338,24 852,24 878,50 878,538 846,570 26,570 2,546"/><path class="ln a" d="M2 120V34L34 2H316L338 24H470M878 450V538L846 570H730"/></svg>
<div class="mdl" id="bug"><div class="mbox" id="bugbox"><div class="mx" data-click="1" onclick="bugClose()"><svg width="14" height="14" focusable="false"><path d="M2 2l10 10M12 2L2 12" stroke="currentColor" stroke-width="2"/></svg></div>
<div id="bugform"><div class="mh">Report a bug</div>
<div class="fl">What is it about?</div><div class="dd" id="bugdd" data-click="1" onclick="bugDrop()"><span id="bugth">Pick one</span><svg width="12" height="8" focusable="false"><path d="M1 1l5 5 5-5" fill="none" stroke="currentColor" stroke-width="2"/></svg></div><div id="buglist"></div>
<div class="fl">What went wrong?</div><textarea class="inp" id="bugtxt" maxlength="2000" placeholder="What did BMR do, and what should it have done?"></textarea>
<div class="line"><div class="seg first" id="bugadd" data-click="1" onclick="bugPick()">Add pictures or videos</div><span class="small" style="margin:0 0 0 14px">Optional, up to 5 files</span></div><div id="bugfl"></div>
<div class="row" style="height:42px"><span>Include BMR's log files <span class="dimt">(webhook and server link are never sent)</span></span><div class="sw on" id="swlog" data-click="1" onclick="bugLog()"><span class="kn"></span></div></div>
<div class="mfoot"><span id="bugmsg"></span><div class="tb" data-click="1" onclick="bugClose()">Cancel</div><div class="tb pr" id="bugsend" data-click="1" onclick="bugSend()">Send report</div></div></div>
<div id="bugok"><img class="tlogo" data-img="cube" alt=""><div class="mh">Thanks for your help!</div><div class="mt2" id="bugokt"></div><div class="tb pr" data-click="1" onclick="bugClose()">Close</div></div>
</div></div>
<div class="mdl" id="upd"><div class="mbox" id="updbox"><img class="tlogo" data-img="cube" alt=""><div class="mh">New update available</div><div class="mt2" id="updt"></div><div class="lk2" data-click="1" onclick="updGo()">github.com/MelonKing65/BMR</div><div class="small">Replace BMR.ahk and keep your BMR.ini to keep your settings.</div>
<div class="mbtn"><div class="tb" data-click="1" onclick="updClose()">Later</div><div class="tb pr" data-click="1" onclick="updGo()">Open GitHub</div></div></div></div>
<div id="tour"><div class="tdim" id="td1"></div><div class="tdim" id="td2"></div><div class="tdim" id="td3"></div><div class="tdim" id="td4"></div><div id="tblock"></div><div id="tring"></div>
<div id="tcard"><div id="tlive">You can use the lit up part now</div><div id="tchap"></div><div id="tbody"></div><div class="tprog"><div id="tbar"></div></div><div class="tfoot"><span class="lk" id="tclose" data-click="1" onclick="tourEnd()">Close</span><span class="lk" id="tskipt" data-click="1" onclick="tourSkipTab()">Skip this tab</span><span class="sp1"></span><div class="tb" id="tback" data-click="1" onclick="tourBack()">Back</div><div class="tb pr" id="tnext" data-click="1" onclick="tourNext()">Next</div></div></div></div>
</div>
<script>
var S = {tab: 0, opts: {}, mtype: 'User', running: false, state: 'Stopped', cycles: 0};
var PINGS = [['ping_rareblock','Notify when a rare block spawns'],['ping_biome','Notify when a biome spawns'],['ping_crateshop','Notify when crate shop resets'],['ping_rarecrate','Notify when a rare crate spawns']];
var MSGS = [['msg_biome','Message when a biome spawns'],['msg_rareblock','Message when a rare block spawns']];
var BKEYS = ['arctic','overworld','void','hell','heaven','glitch','golden'];
var BNAMES = {arctic:'Arctic',overworld:'Overworld',void:'Void',hell:'Hell',heaven:'Heaven',glitch:'Glitch',golden:'Golden'};
var BCOL = {arctic:'#7dd3fc',overworld:'#22c55e',void:'#a78bfa',hell:'#f97316',heaven:'#ffffff',glitch:'#00ffff',golden:'#ffd700'};
var TITLES = ['', 'Home', 'Alerts', 'Crates', 'Rejoin', 'Clips', 'Webhook', 'Tests', 'Stats', 'Setup', 'Credits', 'Milestones'];
var IMG = {};
var SES = {b: 0, r: 0, c: 0, last: ''};
var FXTXT = ['Low: no animations. Lightest on your PC.', 'Balanced: smooth effects without background particles.', 'Max: particles and flowing colours (only while your mouse is over the window).'];
function $(id) { return document.getElementById(id); }
function A() { return window.ahk; }
function has(el, c) { return (' ' + el.className + ' ').indexOf(' ' + c + ' ') > -1; }
function cls(el, c, on) {
  if (!el) { return; }
  if (on && !has(el, c)) { el.className = el.className + ' ' + c; }
  if (!on && has(el, c)) { el.className = (' ' + el.className + ' ').replace(' ' + c + ' ', ' ').replace(/^\s+|\s+$/g, ''); }
}
function later(f) { setTimeout(f, 15); }
function txt(el, t) { if (el) { el.innerHTML = ''; el.appendChild(document.createTextNode(String(t))); } }
function now() { return new Date().getTime(); }
function rnd(a, b) { return a + Math.random() * (b - a); }
var GSTOPS = {kArctic:['#c1effe','#55d3fa'], kOverworld:['#7de676','#35b52c'], kVoid:['#a678e0','#8f3dff'], kHell:['#d63a1e','#ff7a1a'], kHeaven:['#fff941','#fffedb'], kGlitch:['#ffd4fc','#a0ddfa','#c2e1fc'], kGolden:['#ffe680','#d4a017','#fff6c2'], kMelon:['#b8f5a0','#ff8fa3','#5ed36b'], kChicken:['#ffffff','#ffd27a','#ff9f45'], kClaude:['#d97757','#f2c4a8']};
function mix(a, b, f) {
)
    h .= part "`n"
part =
(LTrim Join`n %
  var x = parseInt(a.substr(1), 16), y = parseInt(b.substr(1), 16), o = '#', sh = [16, 8, 0];
  for (var i = 0; i < 3; i++) { var c = Math.round(((x >> sh[i]) & 255) * (1 - f) + ((y >> sh[i]) & 255) * f); o += (c < 16 ? '0' : '') + c.toString(16); }
  return o;
}
function gradAt(st, f) {
  if (st.length == 1) { return st[0]; }
  var p = f * (st.length - 1), i = Math.min(st.length - 2, Math.floor(p));
  return mix(st[i], st[i + 1], p - i);
}
function grad(el) {
  var t = el.getAttribute('data-t'), k = el.getAttribute('data-k'), st = GSTOPS[k] || ['#ffffff'];
  var d = parseFloat(el.getAttribute('data-d') || '2.6'), s = parseFloat(el.getAttribute('data-s') || '0.15');
  el.innerHTML = '';
  for (var i = 0; i < t.length; i++) {
    var ch = t.charAt(i);
    if (ch == ' ') { el.appendChild(document.createTextNode(' ')); continue; }
    var sp = document.createElement('span');
    sp.appendChild(document.createTextNode(ch));
    sp.style.color = gradAt(st, t.length > 1 ? i / (t.length - 1) : 0);
    if (FX.lvl == 2) {
      sp.style.animationName = k;
      sp.style.animationDuration = d + 's';
      sp.style.animationTimingFunction = 'ease-in-out';
      sp.style.animationIterationCount = 'infinite';
      sp.style.animationDelay = (-((t.length - i) * s)) + 's';
    }
    el.appendChild(sp);
  }
}
function gradAll() { var g = document.querySelectorAll('[data-k]'); for (var i = 0; i < g.length; i++) { grad(g[i]); } }
function fit() {}
function tab(n) {
  if (n == S.tab) { return; }
  S.tab = n;
  for (var i = 1; i <= 11; i++) { cls($('t' + i), 'on', i == n); cls($('p' + i), 'on', i == n); }
  txt($('ptitle'), TITLES[n]);
  findsClose();
  if (n == 8) { countUp(); }
}
function setImg(name, data) {
  IMG[name] = data;
  if (name == 'cube' && TR.on) { tourShow(TR.i); }
  var g = document.querySelectorAll('[data-img="' + name + '"]');
  for (var i = 0; i < g.length; i++) { g[i].src = data; }
}
function heroImg(k) { var el = $('cbi'); el.setAttribute('data-img', k); if (IMG[k]) { el.src = IMG[k]; } }
function clock() { var d = new Date(), h = d.getHours(), m = d.getMinutes(); return (h < 10 ? '0' : '') + h + ':' + (m < 10 ? '0' : '') + m; }
var FEED = [];
function feed(m, bad) {
  FEED.unshift([clock(), String(m), bad]);
  if (FEED.length > 5) { FEED.length = 5; }
  var f = $('feed'); f.innerHTML = '';
  for (var i = 0; i < FEED.length; i++) {
    var d = document.createElement('div'), t = document.createElement('i');
    txt(t, FEED[i][0]); d.appendChild(t); d.appendChild(document.createTextNode(FEED[i][1]));
    if (FEED[i][2]) { d.className = 'bad'; }
    f.appendChild(d);
  }
}
function ses() { txt($('sb'), SES.b); txt($('sr'), SES.r); txt($('sc'), SES.c); }
function winMin() { try { A().Min(); } catch (e) {} }
function winClose() { try { A().Close(); } catch (e) {} }
function flashKey(n) {
  var k = $('k' + n); if (!k) { return; }
  cls(k, 'hit', true);
  setTimeout(function () { cls(k, 'hit', false); }, 180);
}
var FX = {lvl: 1, cv: null, cx: null, ps: [], bs: [], w: 0, h: 0, mx: -999, my: -999, last: 0, on: false, pal: null, hot: false};
var PAL = {Stopped: ['127,141,255','185,198,255','255,255,255'], Running: ['61,220,132','125,230,118','170,255,210','210,255,170'], Paused: ['255,176,32','255,210,122','255,236,170']};
FX.pal = PAL.Stopped;
function raf(f) { if (window.requestAnimationFrame) { return window.requestAnimationFrame(f); } return setTimeout(f, 33); }
function fxSize() {
  var p = $('panel'), w = p.offsetWidth, h = p.offsetHeight;
  if (w != FX.w || h != FX.h) { FX.w = w; FX.h = h; FX.cv.width = w; FX.cv.height = h; }
}
function mkP() {
  return {x: rnd(0, FX.w), y: rnd(0, FX.h), vx: rnd(-0.22, 0.22), vy: rnd(-0.38, -0.06), r: rnd(0.8, 2.3), t: rnd(0, 6.28), c: FX.pal[Math.floor(Math.random() * FX.pal.length)]};
}
function setFx(n, save) {
  n = parseInt(n, 10); if (n !== 0 && n !== 1) { n = 2; }
  FX.lvl = n;
  cls(document.body, 'fx0', n == 0); cls(document.body, 'fx1', n == 1); cls(document.body, 'fx2', n == 2);
  for (var i = 0; i <= 2; i++) { cls($('fx' + i), 'on', i == n); }
  txt($('fxtxt'), FXTXT[n]);
  fxSize();
  FX.ps = []; FX.bs = [];
  var count = n == 2 ? 24 : 0;
  for (var j = 0; j < count; j++) { FX.ps.push(mkP()); }
  FX.cx.clearRect(0, 0, FX.w, FX.h);
  gradAll();
  fxWake();
  if (save) { try { A().SetFx(n); } catch (e) {} if (n > 0) { burst($('fx' + n), 18); } }
}
function fxWanted() { return (FX.lvl == 2 && FX.hot && FX.ps.length > 0) || FX.bs.length > 0; }
function fxWake() { if (!FX.on && fxWanted()) { FX.on = true; raf(fxTick); } }
function fxTick() {
  if (!fxWanted()) { FX.on = false; FX.cx.clearRect(0, 0, FX.w, FX.h); return; }
  raf(fxTick);
  var t = now();
  if (t - FX.last < 40) { return; }
  FX.last = t;
  fxDraw();
}
function fxDraw() {
  fxSize();
  var c = FX.cx, w = FX.w, h = FX.h, ps = (FX.lvl == 2 && FX.hot) ? FX.ps : [], i, p, dx, dy, d2, d, f, a;
  c.clearRect(0, 0, w, h);
  for (i = 0; i < ps.length; i++) {
    p = ps[i]; p.t += 0.05; p.x += p.vx; p.y += p.vy;
    if (FX.lvl == 2) {
      dx = p.x - FX.mx; dy = p.y - FX.my; d2 = dx * dx + dy * dy;
      if (d2 < 8100 && d2 > 1) { d = Math.sqrt(d2); f = (1 - d / 90) * 1.4; p.x += dx / d * f; p.y += dy / d * f; }
    }
    if (p.y < -6) { p.y = h + 6; p.x = rnd(0, w); }
    if (p.y > h + 6) { p.y = -6; }
    if (p.x < -6) { p.x = w + 6; }
    if (p.x > w + 6) { p.x = -6; }
    a = 0.22 + 0.4 * (0.5 + 0.5 * Math.sin(p.t));
    c.fillStyle = 'rgba(' + p.c + ',' + a.toFixed(3) + ')';
    c.beginPath(); c.arc(p.x, p.y, p.r, 0, 6.2832); c.fill();
  }
  for (i = FX.bs.length - 1; i >= 0; i--) {
    p = FX.bs[i]; p.life -= 1;
    if (p.life <= 0) { FX.bs.splice(i, 1); continue; }
    p.x += p.vx; p.y += p.vy; p.vy += 0.07; p.vx *= 0.97;
    a = p.life / p.max;
    c.fillStyle = 'rgba(' + p.c + ',' + a.toFixed(3) + ')';
    c.beginPath(); c.arc(p.x, p.y, p.r * (0.4 + a * 0.6), 0, 6.2832); c.fill();
  }
}
function relPos(el) {
  var pr = $('panel').getBoundingClientRect(), r = el.getBoundingClientRect();
  if (r.right - r.left < 1) { return null; }
  return {x: (r.left + r.right) / 2 - pr.left, y: (r.top + r.bottom) / 2 - pr.top};
}
function burst(el, n, pal) {
  if (FX.lvl == 0 || !el) { return; }
  var o = relPos(el); if (!o) { return; }
  pal = pal || FX.pal;
  if (FX.lvl == 1) { n = Math.ceil(n / 2); }
  for (var i = 0; i < n; i++) {
    var ang = rnd(0, 6.2832), sp = rnd(1.2, 3.8), life = rnd(28, 52);
    FX.bs.push({x: o.x, y: o.y, vx: Math.cos(ang) * sp, vy: Math.sin(ang) * sp - 1.2, r: rnd(1.4, 3.2), c: pal[i % pal.length], life: life, max: life});
  }
  if (FX.bs.length > 160) { FX.bs.splice(0, FX.bs.length - 160); }
  fxWake();
}
function ripple(el, e) {
  if (FX.lvl == 0) { return; }
  var r = el.getBoundingClientRect(), s = document.createElement('span');
  s.className = 'rip';
  s.style.left = (e.clientX - r.left) + 'px'; s.style.top = (e.clientY - r.top) + 'px';
  el.appendChild(s);
  setTimeout(function () { if (s.parentNode) { s.parentNode.removeChild(s); } }, 650);
}
function plusOne(el) {
  if (FX.lvl == 0 || !el) { return; }
  var o = relPos(el); if (!o) { return; }
  var d = document.createElement('div');
  d.className = 'plus'; d.innerHTML = '+1';
  d.style.left = (o.x + 14) + 'px'; d.style.top = (o.y - 14) + 'px';
  $('panel').appendChild(d);
  setTimeout(function () { if (d.parentNode) { d.parentNode.removeChild(d); } }, 1050);
}
function countUp() {
  var els = document.querySelectorAll('.cnt'), i;
  if (FX.lvl == 0) { return; }
)
    h .= part "`n"
part =
(LTrim Join`n %
  var start = now(), dur = 600;
  for (i = 0; i < els.length; i++) { txt(els[i], 0); }
  function step() {
    var k = Math.min(1, (now() - start) / dur), e = 1 - Math.pow(1 - k, 3);
    for (var j = 0; j < els.length; j++) { txt(els[j], Math.round((parseFloat(els[j].getAttribute('data-v')) || 0) * e)); }
    if (k < 1 && S.tab == 8) { setTimeout(step, 30); } else { for (j = 0; j < els.length; j++) { txt(els[j], els[j].getAttribute('data-v') || 0); } }
  }
  step();
}
function setState(s) {
  s = String(s);
  var c = 's-' + s.toLowerCase();
  $('hst').className = 'chip ' + c; txt($('hstt'), s);
  cls(document.body, 'st-stopped', s == 'Stopped'); cls(document.body, 'st-running', s == 'Running'); cls(document.body, 'st-paused', s == 'Paused');
  if (s != S.state) {
    feed('Macro ' + s.toLowerCase());
    S.state = s;
    if (s == 'Running' && TR.on) { tourHide(); }
    FX.pal = PAL[s] || PAL.Stopped;
    for (var i = 0; i < FX.ps.length; i++) { FX.ps[i].c = FX.pal[Math.floor(Math.random() * FX.pal.length)]; }
    burst($('logo'), 26);
  }
}
function setButtons(r, p) {
  S.running = !!r;
  cls($('bStart'), 'off', S.running);
  cls($('bPause'), 'off', !S.running);
  cls($('bStop'), 'off', !S.running);
  txt($('bPauseT'), p ? 'Resume' : 'Pause');
}
function press(w) {
  var b = $(w == 'start' ? 'bStart' : (w == 'pause' ? 'bPause' : 'bStop'));
  if (has(b, 'off')) { return; }
  burst(b, w == 'start' ? 34 : 18, w == 'start' ? PAL.Running : (w == 'pause' ? PAL.Paused : ['255,92,92','255,150,150','255,200,200']));
  try { A().Click(w); } catch (e) {}
}
function setClock(run, life) { txt($('rt'), run); txt($('lr'), life); }
function setCycles(n) {
  n = parseInt(n, 10) || 0;
  txt($('cy'), n);
  if (n > S.cycles) { burst($('cy'), 26, PAL.Running); plusOne($('cy')); }
  if (n === 0) { SES.b = 0; SES.r = 0; SES.c = 0; ses(); }
  S.cycles = n;
}
function setStats(d) {
  if (typeof d == 'string') { d = JSON.parse(d); }
  txt($('lr'), d.runtime);
  function put(id, v) { var el = $(id); el.setAttribute('data-v', v); txt(el, v); }
  put('lc', d.cycles); put('lk', d.crates); put('lrb', d.rares || 0); put('lbo', d.bought || 0);
  var top = 1, i;
  for (i = 0; i < BKEYS.length; i++) { top = Math.max(top, d.b[BKEYS[i]] || 0); }
  for (i = 0; i < BKEYS.length; i++) { put('bc_' + BKEYS[i], d.b[BKEYS[i]] || 0); $('bb_' + BKEYS[i]).style.width = Math.round(100 * (d.b[BKEYS[i]] || 0) / top) + '%'; }
  put('btot', d.total);
  var f = d.f || {}, ord = BORD.slice(0);
  for (i = 0; i < ord.length; i++) { put('br_' + ord[i], f[ord[i]] || 0); }
  ord.sort(function (a, b) { return ((d.b[b] || 0) - (d.b[a] || 0)) || (BORD.indexOf(a) - BORD.indexOf(b)); });
  for (i = 0; i < ord.length; i++) { $('bs_' + ord[i]).style.left = (i * 96) + 'px'; }
  $('bold').style.display = f['?'] ? '' : 'none'; txt($('bold'), (f['?'] || 0) + ' older finds without a biome');
  if (FN.k && FN.on) { findsOpen(FN.k); }
}
var BORD = ['overworld', 'arctic', 'heaven', 'void', 'hell', 'glitch', 'golden'], FN = {k: '', on: false};
var MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
function findsOpen(k) {
  var L = [], i, h, d, q, box = $('flist'), n = k == '?' ? 'Older finds, biome not saved' : 'Rare blocks found in ' + BNAMES[k];
  try { L = JSON.parse(A().GetFinds(k) || '[]'); } catch (e) {}
  FN.k = k; FN.on = true;
  txt($('ftitle'), n + ' (' + L.length + ')'); $('ftitle').style.color = BCOL[k] || '#fff';
  box.innerHTML = L.length ? '' : '<div class="none">Nothing yet. New finds in this biome show up here.</div>';
  for (i = 0; i < L.length; i++) {
    q = L[i]; d = document.createElement('div'); d.className = 'fr';
    h = q[0];
    d.innerHTML = '<b></b><i></i><u></u>';
    txt(d.childNodes[0], q[1]); txt(d.childNodes[1], q[2]);
    txt(d.childNodes[2], parseInt(h.substr(6, 2), 10) + ' ' + MON[parseInt(h.substr(4, 2), 10) - 1] + ' ' + h.substr(0, 4) + ', ' + h.substr(8, 2) + ':' + h.substr(10, 2));
    if (/^Chromatic/.test(q[1])) { cls(d.childNodes[0], 'chr', true); }
    if (/^Inverted/.test(q[1])) { cls(d.childNodes[0], 'inv', true); }
    box.appendChild(d);
  }
  box.scrollTop = 0; $('finds').style.display = 'block';
}
function findsClose() { FN.on = false; $('finds').style.display = 'none'; }
function swHtml(k) {
  return '<div class="sw" data-click="1" id="sw_' + k + '" onclick="flip(\'' + k + '\')"><span class="kn"></span></div>';
}
function buildRows(id, master, list) {
  var h = '<div class="row master"><span>' + (master == 'pings_master' ? 'Pings' : 'Messages') + '</span>' + swHtml(master) + '</div>';
  for (var i = 0; i < list.length; i++) {
    h += '<div class="row"><span>' + list[i][1] + '</span>' + swHtml(list[i][0]) + '</div>';
  }
  $(id).innerHTML = h;
}
function buildChips() {
  var h = '';
  for (var i = 0; i < BKEYS.length; i++) {
    var k = BKEYS[i];
    h += '<div class="bchip" data-click="1" id="bp_' + k + '" onclick="bflip(\'' + k + '\')"><img alt="" data-img="' + k + '">' + BNAMES[k] + '</div>';
  }
  $('bchips').innerHTML = h;
}
function paintChips() {
  cls($('bchips'), 'dim', !(S.opts.pings_master && S.opts.ping_biome));
  for (var i = 0; i < BKEYS.length; i++) {
    var el = $('bp_' + BKEYS[i]), on = !!S.bping[BKEYS[i]];
    cls(el, 'on', on); el.style.borderColor = on ? BCOL[BKEYS[i]] : '';
  }
}
function bflip(k) {
  S.bping[k] = S.bping[k] ? 0 : 1;
  try { A().SetBPing(k, S.bping[k]); } catch (e) {}
  paintChips();
  if (S.bping[k]) { burst($('bp_' + k), 12, ['255,255,255', '154,215,255']); }
}
var CRATES = [['Common','#e8c4b4'],['Uncommon','#8fe07a'],['Rare','#6aa8ff'],['Epic','#ff7bf5'],['Legendary','#ffc24a'],['Mythical','#ff6a6a']];
var WRAR = [['Rare','#6aa8ff'],['Epic','#ff7bf5'],['Legendary','#ffc24a'],['Mythic','#ff6a6a'],['Godly','#c9a0ff']];
function buildShop() {
  var h = '', i;
  for (i = 0; i < CRATES.length; i++) {
    h += '<div class="cchip" data-click="1" id="cb_' + CRATES[i][0] + '" onclick="shopPick(\'buy\',' + i + ')"><svg width="34" height="34" viewBox="0 0 34 34" focusable="false"><path d="M17 2l13 7v16l-13 7L4 25V9z" fill="' + CRATES[i][1] + '"/><path d="M4 9l13 7 13-7M17 16v16" fill="none" stroke="#141834" stroke-width="2.4"/></svg>' + CRATES[i][0] + '</div>';
  }
  $('cbuy').innerHTML = h; h = '';
  for (i = 0; i < WRAR.length; i++) { h += '<div class="wchip" data-click="1" id="wp_' + WRAR[i][0] + '" onclick="shopPick(\'ping\',' + i + ')">' + WRAR[i][0] + '</div>'; }
  $('wping').innerHTML = h;
  paintShop();
}
function paintWatch() {
  cls($('swcol'), 'on', S.watch.collect); cls($('swstay'), 'on', S.watch.stay); cls($('swtrip'), 'on', S.shop.auto); cls($('swsanta'), 'on', S.watch.santa);
  cls($('rswstay'), 'dim', S.watch.collect);
}
function watchFlip(k) {
  S.watch[k] = S.watch[k] ? 0 : 1;
  try { A().SetWatch(k, S.watch[k]); } catch (e) {}
  paintWatch();
}
function paintMile() {
  var m = S.mile, k;
  for (k in m) { cls($('swm_' + k), 'on', m[k]); }
  cls($('swm_jump'), 'dim', m.studs); cls($('swm_studs'), 'dim', m.jump);
  cls($('rswcol'), 'dim', m.place);
}
function mileFlip(k) {
  var r = '', v = S.mile[k] ? 0 : 1;
  try { r = A().SetMile(k, v); } catch (e) {}
  if (r) { toast(r, 1); return; }
  S.mile[k] = v; paintMile();
  if (k == 'place' && v) { toast('Placing blocks replaces collecting'); }
}
function progFlip() { S.prog = S.prog ? 0 : 1; cls($('swm_prog'), 'on', S.prog); try { A().SetProg(S.prog); } catch (e) {} }
function progNow() {
  var r = '';
  saveHook();
)
    h .= part "`n"
part =
(LTrim Join`n %
  try { r = A().ProgNow(); } catch (e) {}
  toast(r ? r : 'Reading your milestones: switch to Roblox now', !!r);
}
function setZoom() { var r = ''; try { r = A().SetZoom($('mzoom').value); } catch (e) {} if (r !== '' && r !== undefined) { $('mzoom').value = r; } }
function placeTest() {
  setZoom();
  var r = '';
  try { r = A().PlaceTest(); } catch (e) {}
  toast(r ? r : 'Place test: switch to Roblox now', !!r);
}
function tripFlip() {
  var k, any = 0;
  shopFlip('auto');
  for (k in S.shop.buy) { if (S.shop.buy[k]) { any = 1; } }
  if (S.shop.auto && !any) { toast('Pick crates in the Crates tab first', 1); }
}
function setWatchLine(t) {
  if (S.wl === t) { return; }
  S.wl = t; txt($('wline'), t); cls($('wline'), 'warn', /can't|must/i.test(t));
}
function setRareLine(t) {
  if (S.rl === t) { return; }
  S.rl = t; txt($('rarest'), t || 'Ready: BMR will notice your rare finds.'); cls($('rarest'), 'warn', !!t); cls($('rarest'), 'good', !t);
}
function backTest() {
  var r = '';
  try { r = A().BackTest(); } catch (e) {}
  toast(r ? r : 'Background test: open another window over Roblox now', !!r);
}
function paintShop() {
  if (S.watch) { paintWatch(); }
  var i, s = S.shop, el, on;
  cls($('swauto'), 'on', s.auto); cls($('swwmsg'), 'on', s.msg);
  cls($('cbuy'), 'dim', !s.auto); cls($('wping'), 'dim', !s.msg);
  for (i = 0; i < CRATES.length; i++) { el = $('cb_' + CRATES[i][0]); on = !!s.buy[CRATES[i][0]]; cls(el, 'on', on); el.style.borderColor = on ? CRATES[i][1] : ''; }
  for (i = 0; i < WRAR.length; i++) { el = $('wp_' + WRAR[i][0]); on = !!s.ping[WRAR[i][0]]; cls(el, 'on', on); el.style.borderColor = on ? WRAR[i][1] : ''; el.style.color = on ? WRAR[i][1] : ''; }
}
function shopPick(kind, i) {
  var k = (kind == 'buy' ? CRATES : WRAR)[i][0];
  S.shop[kind][k] = S.shop[kind][k] ? 0 : 1;
  if (kind == 'buy' && S.shop.buy[k] && !S.shop.auto) { shopFlip('auto'); toast('Automatic buying is now on'); }
  try { A().SetShop(kind, k, S.shop[kind][k]); } catch (e) {}
  paintShop();
}
function setShopLine(t) {
  var el = $('shopst');
  if (S.shopl === t) { return; }
  S.shopl = t; txt(el, t); cls(el, 'off', /^(Off|Pick)/.test(t)); cls(el, 'go', /^(Next|Going|On a)/.test(t));
}
function shopFlip(k) {
  S.shop[k] = S.shop[k] ? 0 : 1;
  try { A().SetShop(k, k, S.shop[k]); } catch (e) {}
  paintShop();
}
function paintSw(k, dim) {
  var el = $('sw_' + k); if (!el) { return; }
  var on = !!S.opts[k];
  cls(el, 'on', on); cls(el, 'dim', dim);
}
function renderSw() {
  paintSw('pings_master', false); paintSw('msgs_master', false);
  for (var i = 0; i < PINGS.length; i++) { paintSw(PINGS[i][0], !S.opts.pings_master); }
  for (var j = 0; j < MSGS.length; j++) { paintSw(MSGS[j][0], !S.opts.msgs_master); }
  paintChips();
}
function flip(k) {
  S.opts[k] = !S.opts[k];
  try { A().SetOpt(k, S.opts[k] ? 1 : 0); } catch (e) {}
  renderSw();
  burst($('sw_' + k), S.opts[k] ? 14 : 6, S.opts[k] ? PAL.Running : ['255,92,92','255,150,150']);
}
var hookTimer = null;
function digits(s) { return String(s || '').replace(/\D/g, ''); }
function updPreview() {
  var id = digits($('mid').value);
  txt($('prev'), id ? (S.mtype == 'Role' ? '<@&' + id + '>' : '<@' + id + '>') : 'none');
}
function saveHook() { try { A().SetHook($('url').value, $('mid').value); } catch (e) {} }
function hookChanged() {
  updPreview();
  if (hookTimer) { clearTimeout(hookTimer); }
  hookTimer = setTimeout(saveHook, 300);
}
function setM(t, save) {
  S.mtype = t;
  cls($('mU'), 'on', t == 'User'); cls($('mR'), 'on', t == 'Role');
  updPreview();
  if (save) { try { A().SetMType(t); } catch (e) {} }
}
function hookStatus(msg, ok, info) {
  var el = $('hookst');
  el.innerHTML = '<i class="hs ' + (ok ? 'ok' : 'bad') + '"></i>';
  el.appendChild(document.createTextNode('Last message: "' + msg + '" ' + (ok ? 'sent' : 'failed' + (info ? ' (' + info + ')' : ''))));
  if (!ok) { toast('Webhook failed: ' + msg + (info ? ' (' + info + ')' : ''), 1); }
}
function sending(m) { var r = $('res'); r.style.color = '#ffc04d'; txt(r, m); }
function test() {
  sending('Sending...');
  saveHook();
  try { A().Test(); } catch (e) {}
}
function testResult(ok, info) {
  var r = $('res');
  r.style.color = ok ? '#4ff0a8' : '#ff8494';
  txt(r, ok ? 'Sent successfully' : 'Failed' + (info ? ' (' + info + ')' : '') + ' - check the webhook URL');
  if (ok) { toast('Test message sent'); burst($(S.tab == 7 ? 'res' : 'bTest'), 24); }
}
var CB = {since: 0};
function fmtDur(s) {
  var h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, x = s % 60;
  function p(n) { return n < 10 ? '0' + n : '' + n; }
  return h ? h + 'h ' + p(m) + 'm ' + p(x) + 's' : (m ? m + 'm ' + p(x) + 's' : x + 's');
}
function tickBiome() { if (CB.since) { txt($('cbt'), 'for ' + fmtDur(Math.max(0, Math.floor(now() / 1000 - CB.since)))); } }
function setBiome(k, name, since) {
  var el = $('cb');
  txt(el, name); el.style.color = BCOL[k] || '#ffffff'; cls(el, 'wait', false); heroImg(k);
  if (k != SES.last) {
    if (SES.last && S.running) { SES.b += 1; ses(); }
    SES.last = k; feed(name + ' biome');
  }
  CB.since = parseInt(since, 10) || 0;
  tickBiome();
  burst(el, 30, [hexRgb(BCOL[k] || '#ffffff'), '255,255,255']);
}
function hexRgb(h) { return parseInt(h.substr(1, 2), 16) + ',' + parseInt(h.substr(3, 2), 16) + ',' + parseInt(h.substr(5, 2), 16); }
setInterval(tickBiome, 1000);
function setDetect(t) {}
var SC = {mode: '1440', w: 0, h: 0, real: ''};
function paintScreen() {
  cls($('sc1440'), 'on', SC.mode == '1440'); cls($('sc1080'), 'on', SC.mode == '1080'); cls($('sccustom'), 'on', SC.mode == 'custom');
  $('crow').style.display = SC.mode == 'custom' ? '' : 'none';
  txt($('sctxt'), 'Your screen is ' + SC.real + '. BMR always uses that size, so run Roblox in fullscreen.');
}
function pickScreen(m) {
  SC.mode = m; paintScreen();
  if (m != 'custom') {
    var r = '';
    try { r = A().SetScreen(m, 0, 0); } catch (e) {}
    if (r != 'ok') { SC.mode = SC.real == '1920x1080' ? '1080' : (SC.real == '2560x1440' ? '1440' : 'custom'); paintScreen(); }
    toast(r == 'ok' ? 'Screen size saved' : (r || 'Could not save'), r != 'ok');
  }
}
function applyCustom() {
  var w = parseInt($('cw').value, 10) || 0, h = parseInt($('ch').value, 10) || 0, r = '';
  toast('Preparing ' + w + 'x' + h + '...');
  try { r = A().SetScreen('custom', w, h); } catch (e) {}
  toast(r == 'ok' ? 'Custom size saved' : (r || 'Could not save'), r != 'ok');
}
function paintCap() { cls($('swcap'), 'on', S.cap); }
function flipCap() {
  S.cap = !S.cap; paintCap();
  try { A().SetShowCap(S.cap ? 1 : 0); } catch (e) {}
  toast(S.cap ? 'BMR now shows in screenshots' : 'BMR is hidden from screenshots');
}
var nameTimer = null;
function nameChanged() {
  if (nameTimer) { clearTimeout(nameTimer); }
  nameTimer = setTimeout(function () { try { A().SetPlayer($('pname').value); } catch (e) {} }, 300);
}
var camTimer = null;
function setCam() { try { A().SetCam($('camturn').value, $('camtilt').value); } catch (e) {} }
function setCamLater() { if (camTimer) { clearTimeout(camTimer); } camTimer = setTimeout(setCam, 500); }
var spdTimer = null;
function setSpeed(fmt) { var r = ''; try { r = A().SetSpeed($('speed').value); } catch (e) {} if (fmt === true) { $('speed').value = r || '1'; } }
function setSpeedLater() { if (spdTimer) { clearTimeout(spdTimer); } spdTimer = setTimeout(setSpeed, 500); }
function testCam() {
  setCam();
  var r = '';
  try { r = A().TestCam(); } catch (e) {}
)
    h .= part "`n"
part =
(LTrim Join`n %
  toast(r ? r : 'Camera test: switch to Roblox now');
}
var dminTimer = null;
function setDmin(fmt) {
  var r = '';
  try { r = A().SetDetectMin($('dmin').value); } catch (e) {}
  if (fmt === true) { $('dmin').value = r || ''; }
}
function setDminLater() { if (dminTimer) { clearTimeout(dminTimer); } dminTimer = setTimeout(setDmin, 500); }
var WATCH = {};
function watchStart(id, label) {
  if (WATCH[id]) { clearInterval(WATCH[id]); }
  var end = now() + 60000, el = $(id + '_t'), old = el.getAttribute('data-old') || el.innerHTML;
  el.setAttribute('data-old', old);
  cls($(id), 'busy', true);
  function step() {
    var s = Math.ceil((end - now()) / 1000);
    if (s <= 0) { clearInterval(WATCH[id]); WATCH[id] = 0; el.innerHTML = old; cls($(id), 'busy', false); return; }
    txt(el, label + ', ' + s + 's left');
  }
  WATCH[id] = setInterval(step, 500); step();
}
function santaTest() {
  var r = '';
  try { r = A().SantaTest(); } catch (e) {}
  toast(r ? r : 'Santa test: switch to Roblox now', !!r);
}
function walkTest() {
  var r = '';
  try { r = A().WalkTest(); } catch (e) {}
  toast(r ? r : 'Walk test: switch to Roblox now', !!r);
}
var HOW = {
  off: ['Pick Medal or OBS above.', 'BMR then saves a clip of every rare find you get a message for, and puts it into that Discord message.', 'Clips are 15 seconds long, or 25 seconds for finds of 1 in 1,000,000,000 or rarer.'],
  medal: ['In Medal, open Settings, then the clip settings.', 'Set a clip hotkey (F8 by default) with a clip length of 30 seconds.', 'Enter the same hotkey on the left.', 'Keep Medal open and check that it is recording Roblox.', 'Press Test clip.'],
  obs: ['In OBS, open Settings, Output, turn on Replay Buffer, set 30 seconds, then press OK. The next hotkey only shows up after that.', 'Open Settings, Hotkeys and scroll down to the Replay Buffer part. Give Save Replay a key, for example F8 (not Start or Stop Replay Buffer).', 'Enter the same hotkey on the left.', 'On the main screen, press Start Replay Buffer. Do this every time you open OBS.', 'Press Test clip.']
};
function clipState(d) {
  var i, h = '', a, k = ['off', 'medal', 'obs'];
  if (typeof d == 'string') { try { d = JSON.parse(d); } catch (e) { return; } }
  if (!d) { return; }
  S.clip = d; a = HOW[d.app];
  for (i = 0; i < 3; i++) { cls($('cl_' + k[i]), 'on', d.app == k[i]); }
  for (i = 0; i < a.length; i++) { h += d.app == 'off' ? '<div class="how0">' + a[i] + '</div>' : '<div class="how"><b>' + (i + 1) + '</b>' + a[i] + '</div>'; }
  if (d.app != 'off' && !d.ff) { h += '<div class="how0 warn">Put ffmpeg.exe next to BMR.ahk, or clips are too big for Discord.</div>'; }
  $('clhow').innerHTML = h;
  txt($('clh'), d.app == 'off' ? 'How it works' : 'Set up ' + (d.app == 'obs' ? 'OBS' : 'Medal'));
  $('clkey').value = d.key || ''; $('cldir').value = d.dir || '';
  cls($('clA'), 'dim', d.app == 'off');
  txt($('cltxt'), d.txt); cls($('cltxt'), 'warn', d.app != 'off' && !/^Ready: /.test(d.txt));
  cls($('clkey'), 'ask', d.app != 'off' && !d.key);
}
function clipSet(k, v) { try { clipState(A().SetClip(k, v)); } catch (e) {} }
function clipApp(a) {
  clipSet('app', a);
  if (a != 'off' && S.clip && !S.clip.key) { toast('Enter your clip hotkey'); try { $('clkey').focus(); } catch (e) {} }
}
function clipKey() { if (S.clip && $('clkey').value !== (S.clip.key || '')) { clipSet('key', $('clkey').value); } }
function clipDir() { if (S.clip && $('cldir').value !== (S.clip.dir || '')) { clipSet('dir', $('cldir').value); } }
function clipAct(fn, msg) {
  var r = '';
  try { r = A()[fn](); } catch (e) {}
  if (r || msg) { toast(r ? r : msg, !!r); }
}
function clipTest() { clipKey(); clipDir(); clipAct('ClipTest', 'Test clip: making a clip, this can take half a minute'); }
function paintRej(t) {
  cls($('swrj'), 'on', S.rej.on); cls($('swrjp'), 'on', S.rej.ping);
  if (t) { txt($('rjtxt'), t); cls($('rjtxt'), 'warn', !/^(Private|Game)/.test(t)); }
}
function rejChanged() {
  var v = $('rjlink').value, r = '';
  if (v === S.rej.link) { return; }
  S.rej.link = v;
  try { r = A().SetRejoin('link', v); } catch (e) {}
  paintRej(r);
}
function rejFlip(k) {
  S.rej[k] = S.rej[k] ? 0 : 1;
  try { A().SetRejoin(k, S.rej[k]); } catch (e) {}
  paintRej('');
}
function joinTest() {
  var r = '';
  rejChanged();
  try { r = A().JoinTest(); } catch (e) {}
  toast(r ? r : 'Join test: leaving and joining your server', !!r);
}
function shopTest() {
  var r = '';
  try { r = A().ShopTest(); } catch (e) {}
  toast(r ? r : 'Shop test: switch to Roblox now', !!r);
}
function crateWatch() { saveHook(); try { A().CrateWatch(); } catch (e) {} }
function rareWatch() { saveHook(); try { A().SetPlayer($('pname').value); A().RareWatch(); } catch (e) {} }
function testCrate() { sending('Sending...'); saveHook(); try { A().TestCrate(); } catch (e) {} }
function testWorker() { sending('Sending...'); saveHook(); try { A().TestWorker(); } catch (e) {} }
function testRare() { sending('Reading the screen...'); saveHook(); try { A().SetPlayer($('pname').value); A().TestRare(); } catch (e) {} }
function crateFound(rar) { SES.c += 1; ses(); toast(rar + ' crate in the shop'); }
function rareFound(block, rarity) {
  SES.r += 1; ses(); plusOne($('sr'));
  toast('Rare find: ' + block + ' (' + rarity + ')');
  burst($('logo'), 60, ['255,215,0', '255,255,255', '127,141,255']);
}
function screenTest() { try { A().ScreenTest(); } catch (e) {} toast('Screen test in 3 seconds: switch to Roblox'); }
function testDone(r) { txt($('sttxt'), String(r) + (/^Background/.test(r) ? '' : '. Full report: BMR_test.txt')); }
function resetDetect() { try { A().ResetDetect(); } catch (e) {} SES.last = ''; CB.since = 0; txt($('cbt'), ''); var c = $('cb'); txt(c, 'Waiting for a change'); c.style.color = ''; cls(c, 'wait', true); heroImg('cube'); toast('Biome tracking reset'); }
var toastTimer = null;
function toast(m, bad) {
  m = String(m);
  if (/^Rare block test running/.test(m)) { watchStart('bWatchR', 'Reading'); }
  if (/^Crate test running/.test(m)) { watchStart('bWatchC', 'Reading'); }
  if (/test/i.test(m) && !/Test message sent|switch to Roblox/.test(m)) { txt($('sttxt'), m); }
  if (!/saved$|Copied|^(Camera|Walk|Shop|Join|Place|Background) test: switch|Test message sent/.test(m)) { feed(m, bad); }
  var t = $('toast'); txt(t, m); cls(t, 'bad', !!bad); cls(t, 'show', true);
  if (toastTimer) { clearTimeout(toastTimer); }
  toastTimer = setTimeout(function () { cls(t, 'show', false); }, 2600);
}
function copyText(t, el) { try { A().Copy(t); } catch (e) {} toast('Copied!'); burst(el, 20, ['88,101,242','154,215,255','255,255,255']); }
function openYT() { try { A().Open('yt'); } catch (e) {} }
document.onmousedown = function (e) {
  e = e || window.event;
  if (e.button !== 0) { return; }
  var t = e.target || e.srcElement;
  while (t && t.nodeType == 1) {
    if (t.getAttribute('data-click') !== null) {
      if (has(t, 'btn') || has(t, 'tab') || has(t, 'seg') || has(t, 'wb') || has(t, 'copy')) { if (!has(t, 'off')) { ripple(t, e); } }
      return;
    }
    if (String(t.tagName).toLowerCase() == 'input') { return; }
    t = t.parentNode;
  }
  try { A().Drag(); } catch (x) {}
};
var lastMove = 0;
function setHot(on) {
  if (FX.hot == on) { return; }
  FX.hot = on;
  cls(document.body, 'idle', !on);
  if (on) { fxWake(); }
}
document.onmousemove = function (e) {
  e = e || window.event;
  setHot(true);
  if (FX.lvl < 2) { return; }
  var t = now(); if (t - lastMove < 50) { return; } lastMove = t;
)
    h .= part "`n"
part =
(LTrim Join`n %
  var pr = $('panel').getBoundingClientRect();
  FX.mx = e.clientX - pr.left; FX.my = e.clientY - pr.top;
};
document.onmouseout = function (e) {
  e = e || window.event;
  var to = e.relatedTarget || e.toElement;
  if (!to || String(to.nodeName).toLowerCase() == 'html') { FX.mx = -999; FX.my = -999; setHot(false); }
};
document.oncontextmenu = function () { return false; };
document.onselectstart = function (e) {
  e = e || window.event;
  var t = e.target || e.srcElement;
  return !!(t && t.tagName && /^(input|textarea)$/i.test(t.tagName));
};
document.ondragstart = function () { return false; };
function boot(json) {
  var d = JSON.parse(json);
  FX.cv = $('cv'); FX.cx = FX.cv.getContext('2d');
  S.opts = d.opts; txt($('cver'), d.ver || '');
  S.bping = d.bping;
  buildRows('pingRows', 'pings_master', PINGS);
  buildRows('msgRows', 'msgs_master', MSGS);
  buildChips();
  S.shop = d.shop; buildShop();
  clipState(d.clip); S.watch = d.watch; paintWatch(); $('mzoom').value = d.mile.zoom; delete d.mile.zoom; S.mile = d.mile; paintMile(); S.prog = d.prog; cls($('swm_prog'), 'on', S.prog);
  S.rej = d.rejoin; $('rjlink').value = d.rejoin.link || ''; paintRej(d.rejoin.txt);
  $('feed').innerHTML = '<div class="none">Nothing yet. Press Start, then switch to Roblox.</div>';
  renderSw();
  $('url').value = d.url;
  $('mid').value = d.mid;
  setM(d.mtype, 0);
  setStats(d.stats);
  setDetect(d.detect);
  $('pname').value = d.player || '';
  $('dmin').value = d.dmin || '';
  $('speed').value = d.speed || '1';
  $('camturn').value = (d.camturn === undefined) ? 355 : d.camturn;
  $('camtilt').value = (d.camtilt === undefined) ? 250 : d.camtilt;
  S.cap = !!d.showcap; paintCap();
  SC = d.screen; $('cw').value = SC.w || ''; $('ch').value = SC.h || ''; paintScreen();
  tab(1);
  setFx(d.fx, 0);
  if (d.tour >= 0) { tourStart(d.tour); }
}
/* ---------- tutorial ----------
   t = tab, r = lit up area [x, y, w, h] (P = on the page, else on the window), live = can be used during the tutorial,
   h = title, b = text, w = card width, pic = drawing, n = important note */
function tl(a) { return '<div class="tli"><b>' + a[0] + '</b>' + a[1] + '</div>'; }
function tol(a) { var h = ''; for (var i = 0; i < a.length; i++) { h += '<div class="how"><b>' + (i + 1) + '</b>' + a[i] + '</div>'; } return h; }
var TOUR = [
 {t: 1, h: 'Welcome to BMR', w: 460, logo: 1, b: '<p>BMR plays Block Mayhem for you and sends you a Discord message when something good happens.</p><p>This tutorial goes through every tab and shows what everything does. It takes a few minutes.</p><p>You can close it at any time and open it again with the <span class="k">?</span> button at the top right.</p>'},
 {t: 1, r: [0, 0, 410, 216], P: 1, h: 'Current biome', b: '<p>The biome the game is in right now, and how long it has been there. BMR reads this from your screen while it runs.</p>'},
 {t: 1, r: [422, 0, 242, 216], P: 1, h: 'This session', b: tl(['Cycles', 'How many times BMR has reset your character and started collecting again.']) + tl(['Biome changes', 'How often the biome changed.']) + tl(['Rare finds', 'Rare blocks you found.']) + tl(['Rare crates', 'Rare or better crates that appeared.']) + '<p>These go back to 0 each time you press Start.</p>'},
 {t: 1, r: [0, 228, 410, 168], P: 1, h: 'Activity', b: '<p>A short list of what just happened, such as a new biome or a rare find. Problems show up in red.</p>'},
 {t: 1, r: [422, 228, 242, 168], P: 1, live: 1, h: 'What BMR should do', b: tl(['Collect blocks', 'Collects the blocks for you. Turn it off and BMR only watches for biomes and rare finds, even with another window over Roblox.']) + tl(['Crate shop trips', 'Goes to the crate shop at every restock. You pick the crates in the Crates tab.']) + tl(['Santa\'s presents', 'Fetches the free present whenever it is ready and shows the reward on Discord.']) + tl(['Stay connected', 'Only used while collecting is off. Stops Roblox from kicking you for doing nothing.'])},
 {t: 1, r: [20, 494, 832, 72], h: 'Start, Pause and Stop', b: '<p>Open Roblox first, then press Start. These keys also work while you are in the game:</p>' + '<p><span class="k">F1</span> &nbsp;Start<br><span class="k">F2</span> &nbsp;Pause or resume<br><span class="k">F3</span> &nbsp;Stop</p>' + '<p>Don\'t use your mouse or keyboard while BMR is collecting.</p>'},
 {t: 2, r: [0, 0, 326, 222], P: 1, live: 1, h: 'Pings', b: '<p>A ping is a Discord message that mentions you, so your phone or PC makes a sound.</p><p>The top switch turns all pings on or off. The ones below choose what pings you: rare blocks, biomes, crate shop restocks and rare crates.</p>', n: 'Everything here starts switched off. Turn on what you want to hear about.'},
 {t: 2, r: [338, 0, 326, 222], P: 1, live: 1, h: 'Messages', b: '<p>Messages are quiet: they show up in your Discord channel without mentioning you.</p><p>The top switch turns them all on or off. Below it you choose what gets a message: biomes and rare blocks.</p><p>Rare block messages start switched on for new users. BMR always sends a message when it starts, pauses and stops.</p>'},
 {t: 2, r: [0, 234, 664, 162], P: 1, live: 1, h: 'Biomes that ping you', w: 520, b: '<p>Click a biome to turn its ping on or off. This only works when Pings and "Notify when a biome spawns" are both on.</p><p><b>Reset biome tracking</b> makes BMR forget the current biome and look again. Use it if the wrong biome is shown.</p>'},
 {t: 3, r: [0, 0, 664, 236], P: 1, live: 1, h: 'Buying crates', w: 674, b: '<p>Turn on the switch and click every crate type you want. The shop restocks every 10 minutes (12:00, 12:10, 12:20...). BMR then walks there, checks all six crates, buys the ones you picked and claims finished workers.</p><p>It only spends gems, never Robux.</p>'},
 {t: 3, r: [0, 248, 664, 148], P: 1, live: 1, h: 'New workers', w: 560, b: '<p>With this switch on, every worker you claim is sent to Discord with a picture.</p><p>Below it, choose which worker rarities should also ping you.</p>'},
 {t: 11, r: [0, 0, 664, 133], P: 1, live: 1, h: 'Milestones: jump and walk', w: 674, b: '<p>These switches work on the long milestone quests while BMR runs.</p>' + tl(['Jump whilst collecting', 'Holds Space, so you keep jumping while BMR collects.']) + tl(['Walk studs whilst collecting', 'Tiny, fast steps left and right, so you stay in place. Only one of these two can be on.'])},
 {t: 11, r: [0, 152, 664, 173], P: 1, live: 1, h: 'Milestones: place and die', w: 674, b: tl(['Place blocks', 'Places and picks up your first inventory block. Search for Orrery first.']) + tl(['Die in Hell', 'Keeps falling off the bridge during Hell.'])},
 {t: 11, r: [0, 334, 664, 62], P: 1, live: 1, h: 'Milestones: progress page', w: 560, b: '<p>Every hour BMR opens Quests, reads your milestones and sends a picture to Discord. It shows a progress bar for each one BMR works on, what you gained and about how long it will take.</p><p><b>Test report</b> does it straight away.</p>'},
 {t: 4, r: [0, 0, 664, 64], P: 1, live: 1, h: 'Rejoining', w: 560, b: '<p>If Roblox closes or disconnects during a run, BMR can join your server again by itself and carry on. Turn it on here.</p><p>It also needs a link to your server, which is on the next page.</p>'},
)
    h .= part "`n"
part =
(LTrim Join`n %
 {t: 4, r: [0, 76, 664, 176], P: 1, live: 1, h: 'Server link', w: 674, b: '<p>To get your link: on the Roblox website, open the game\'s page, go to <b>Servers</b>, find your private server and copy its share link. Paste it in the box.</p><p><b>Join now to test</b> leaves your current game and joins with the link.</p>'},
 {t: 4, r: [0, 264, 664, 132], P: 1, live: 1, h: 'Disconnect ping', w: 520, b: '<p>Turn this on to be mentioned in Discord when you get disconnected. The message says why, with a picture.</p><p>BMR won\'t rejoin if you started playing on another device, so it never kicks you out there.</p>'},
 {t: 5, r: [0, 0, 664, 112], P: 1, live: 1, h: 'Clips of rare finds', w: 560, b: '<p>BMR can save a video of every rare find and put it in the Discord message. You need <b>Medal</b> or <b>OBS</b>, two free recording programs. Pick the one you use, or leave this off.</p><p>Clips are 15 seconds long, or 25 seconds for finds of 1 in 1 billion or rarer.</p>'},
 {t: 5, r: [0, 124, 326, 272], P: 1, h: 'Clip settings', b: tl(['Clip hotkey', 'The key that saves a clip in Medal or OBS. It must be the same key in both places.']) + tl(['Clips folder', 'Where your clips are saved. BMR usually finds it by itself.']) + tl(['Test clip', 'Makes a clip now, to check that it all works.'])},
 {t: 5, r: [338, 124, 326, 272], P: 1, h: 'Setup steps', b: '<p>Once you pick Medal or OBS, the exact steps for that program show up here. Follow them from top to bottom, then press <b>Test clip</b>.</p>'},
 {t: 6, h: 'What is a webhook?', w: 600, pic: 'msg', b: '<p>BMR sends its messages to Discord. If you want notifications and messages from the macro, you need your own Discord server with a channel that has a webhook.</p><p>A <b>webhook</b> is a secret web address that belongs to one channel. Anything BMR sends to that address shows up there as a message.</p><p>Never done this before? The next pages show every step. It\'s free and takes about 2 minutes. Use Discord on your PC.</p>'},
 {t: 6, h: 'Step 1: make a Discord server', w: 600, pic: 'plus', b: tol(['Open Discord and log in. No account yet? Make one for free at discord.com.', 'On the far left is a column of round icons. Click the <b>+</b> button there (Add a Server).', 'Click <b>Create My Own</b>.', 'Click <b>For me and my friends</b>.', 'Type any name, for example "BMR", and click <b>Create</b>.']) + '<p>That\'s your own private server. Nobody else can see it unless you invite them.</p>'},
 {t: 6, h: 'Step 2: make the webhook', w: 600, pic: 'gear', b: tol(['Your new server already has a text channel called <b>#general</b>. You can use that one.', 'Click your server\'s name at the top left, then <b>Server Settings</b>.', 'Click <b>Integrations</b> on the left.', 'Click <b>Create Webhook</b>. If you see "Webhooks" instead, click that, then <b>New Webhook</b>.', 'Click the new webhook and check that the channel is the one you want.', 'Click <b>Copy Webhook URL</b>. The address is now copied.'])},
 {t: 6, r: [0, 0, 664, 132], P: 1, live: 1, h: 'Step 3: paste it here', w: 600, b: '<p>Click the box above and press <b>Ctrl + V</b>. It should start with https://discord.com/api/webhooks/. You can do it right now. It saves by itself.</p><p>The line under the box shows whether the last message was sent.</p>', n: 'Never share this address. Anyone who has it can post in your channel.'},
 {t: 6, r: [0, 144, 326, 252], P: 1, live: 1, h: 'Who to mention', b: '<p>Pings need your Discord ID, which is a long number:</p>' + tol(['In Discord, click the gear next to your name at the bottom left, open <b>Advanced</b> and turn on <b>Developer Mode</b>.', 'Right-click your own name in your server and click <b>Copy User ID</b>.', 'Paste it in the box.']) + '<p>Pick <b>Role</b> to mention a group with a role ID instead.</p><p>Then press <b>Send test message</b> and look in Discord.</p>'},
 {t: 6, r: [338, 144, 326, 108], P: 1, live: 1, h: 'Your display name', b: '<p>Type your name here so BMR knows which rare finds are yours.</p><p>Your display name is the big name on your Roblox profile. The one under it with the @ is your username. If they are different, type both with a comma in between.</p>', n: 'Make sure your Roblox DISPLAY name is in here, as that is what rare finds announce your blocks with. The line below says if anything is missing.'},
 {t: 6, r: [338, 256, 326, 140], P: 1, live: 1, h: 'Detect Minimum', b: '<p>Only get messages for finds that are at least this rare. Type <b>10m</b> to skip everything more common than 1 in 10,000,000.</p><p>Leave it empty to get every rare find.</p>'},
 {t: 7, r: [0, 0, 326, 128], P: 1, h: 'Test: screen reading', b: '<p>The Tests tab checks that BMR can see your game. Nothing here buys anything.</p>' + tl(['Normal', 'Reads the biome, weather, time, luck and your inventory number.']) + tl(['Tabbed out', 'The same, but with another window over Roblox.'])},
 {t: 7, r: [338, 0, 326, 128], P: 1, h: 'Test: rare blocks', b: '<p>Play a video of a rare find in fullscreen and press this button or <span class="k">F4</span>. BMR watches the screen for 60 seconds and tells you if it saw the find.</p>'},
 {t: 7, r: [0, 138, 326, 128], P: 1, h: 'Test: crates', b: '<p>Checks that BMR notices the message for a rare crate. Show one in the game or as a picture. It watches for 60 seconds.</p>'},
 {t: 7, r: [338, 138, 326, 128], P: 1, h: 'Test: crate shop and Santa', b: tl(['Walk to shop', 'Resets you, walks to the crate shop and opens it. Try this before you turn on crate trips.']) + tl(['Check shop', 'Open the crate shop yourself first. BMR then reads all six crates.']) + tl(['Santa', 'Resets you, walks to Santa\'s pile and opens the present if it is ready. It never pays Robux to skip the wait.'])},
 {t: 7, r: [0, 276, 664, 120], P: 1, h: 'Sample messages and results', w: 560, b: '<p><b>Sample messages</b> sends an example to your Discord, so you can see what a rare find, rare crate or new worker looks like.</p><p><b>Latest result</b> shows how the last test went. Full reports are saved next to BMR.ahk. Send those if you ask for help.</p>'},
 {t: 8, r: [0, 0, 664, 102], P: 1, h: 'Your totals', w: 540, b: '<p>Everything since you first used BMR: how long it ran, how many cycles, rare blocks, rare crates and crates bought.</p><p>These are kept when you close BMR.</p>'},
 {t: 8, r: [0, 120, 664, 278], P: 1, h: 'Biomes found', w: 674, b: '<p>How often each biome came, and below it how many blocks of 1 in 1,000,000 or rarer you found there. Click a biome to see them.</p>'},
 {t: 9, r: [0, 0, 326, 240], P: 1, live: 1, h: 'Collection', b: tl(['Speed', '1 is normal speed and 2 is twice as fast. More than 10 can lag on slower PCs.']) + tl(['Camera turn and tilt', 'How far BMR turns the camera before collecting. Only the turn has to be roughly right. BMR straightens the rest, and on trips it always looks fully down.']) + tl(['Test camera', 'Shows where the camera ends up, without collecting.']), n: 'Make sure your mouse sensitivity is set to 1 before running the collection. In Roblox, press Esc and open Settings.'},
 {t: 9, r: [338, 0, 326, 222], P: 1, live: 1, h: 'Screen size', b: '<p>Pick the size of your screen. BMR shows the size it found under the buttons. If yours isn\'t listed, pick <b>Custom</b>, type it in and press <b>Apply</b>.</p><p>BMR can\'t find anything on screen if this is wrong.</p>'},
)
    h .= part "`n"
part =
(LTrim Join`n %
 {t: 9, r: [0, 252, 326, 144], P: 1, live: 1, h: 'Visual effects', b: '<p>How much this window moves and sparkles. Pick <b>Low</b> if your PC is slow. It doesn\'t change how BMR plays.</p>'},
 {t: 9, r: [338, 234, 326, 162], P: 1, live: 1, h: 'Screenshots and display', b: '<p>BMR is normally invisible in screenshots and recordings. Turn this on to show it.</p>', n: 'Set Windows scaling to 100% (Windows Settings, System, Display) and play Roblox in fullscreen.'},
 {t: 10, r: [0, 240, 664, 156], P: 1, live: 1, h: 'Credits', w: 480, b: '<p>The people behind BMR. Found a bug or need help? Copy Melon\'s Discord name here and send a message.</p>'},
 {t: 1, h: 'You\'re ready', w: 520, logo: 1, b: '<p>Before your first run, check these:</p>' + tol(['Mouse sensitivity is set to 1 in Roblox.', 'Roblox is in fullscreen, and Windows scaling is 100%.', 'Your screen size is right in the <b>Setup</b> tab.', 'Your webhook and <b>display name</b> are in the <b>Webhook</b> tab.', 'The alerts you want are on in the <b>Alerts</b> tab.']) + '<p>Then open Roblox, join the game and press <span class="k">F1</span>. Good luck!</p>'}
];
var PIC = {
 msg: '<rect width="190" height="210" fill="#1e2030"/><text x="14" y="26" fill="#c9d0ff" font-size="13" font-weight="700"># general</text><path d="M0 38h190" stroke="#2f3350"/><circle cx="28" cy="66" r="13" fill="#7f8dff"/><path d="M28 58l7 4v8l-7 4-7-4v-8z" fill="#fff"/><text x="49" y="63" fill="#fff" font-size="12" font-weight="700">BMR</text><rect x="49" y="71" width="126" height="118" rx="3" fill="#2a2d45"/><rect x="49" y="71" width="4" height="118" fill="#ffd700"/><text x="62" y="91" fill="#fff" font-size="12" font-weight="700">Rare block found!</text><rect x="62" y="102" width="92" height="7" rx="3" fill="#4a4f75"/><rect x="62" y="116" width="70" height="7" rx="3" fill="#4a4f75"/><rect x="62" y="134" width="40" height="7" rx="3" fill="#4a4f75"/><rect x="110" y="134" width="40" height="7" rx="3" fill="#4a4f75"/><rect x="62" y="152" width="100" height="26" rx="3" fill="#3a3e60"/>',
 plus: '<rect width="190" height="210" fill="#1e2030"/><rect width="58" height="210" fill="#14151f"/><rect x="13" y="14" width="32" height="32" rx="10" fill="#5a63c8"/><path d="M17 56h24" stroke="#2f3350" stroke-width="2"/><circle cx="29" cy="80" r="16" fill="#33364f"/><circle cx="29" cy="120" r="16" fill="#33364f"/><circle cx="29" cy="160" r="16" fill="#2c3a35"/><path d="M29 152v16M21 160h16" stroke="#4ff0a8" stroke-width="3"/><circle cx="29" cy="160" r="22" fill="none" stroke="#ffc04d" stroke-width="3"/><path d="M118 160H62M72 151l-10 9 10 9" fill="none" stroke="#ffc04d" stroke-width="3"/><text x="72" y="142" fill="#ffc04d" font-size="13" font-weight="700">Click this</text><rect x="72" y="18" width="100" height="8" rx="4" fill="#33364f"/><rect x="72" y="38" width="76" height="8" rx="4" fill="#33364f"/><rect x="72" y="58" width="88" height="8" rx="4" fill="#33364f"/>',
 gear: '<rect width="190" height="210" fill="#1e2030"/><rect width="190" height="34" fill="#282b41"/><text x="12" y="22" fill="#fff" font-size="13" font-weight="700">BMR</text><path d="M46 14l5 5 5-5" fill="none" stroke="#fff" stroke-width="2"/><rect x="5" y="4" width="62" height="26" rx="4" fill="none" stroke="#ffc04d" stroke-width="2.5"/><text x="78" y="22" fill="#ffc04d" font-size="12" font-weight="700">1. click here</text><rect x="10" y="42" width="170" height="52" rx="4" fill="#14151f"/><rect x="20" y="51" width="76" height="6" rx="3" fill="#33364f"/><rect x="14" y="64" width="162" height="24" rx="3" fill="#5a63c8"/><text x="22" y="80" fill="#fff" font-size="12">2. Server Settings</text><rect x="10" y="102" width="170" height="28" rx="4" fill="#282b41"/><text x="22" y="120" fill="#fff" font-size="12">3. Integrations</text><rect x="10" y="138" width="170" height="28" rx="4" fill="#282b41"/><text x="22" y="156" fill="#fff" font-size="12">4. Create Webhook</text><rect x="10" y="174" width="170" height="28" rx="4" fill="#5a63c8"/><text x="22" y="192" fill="#fff" font-size="12">6. Copy Webhook URL</text>'
};
var TR = {on: false, i: 0};
function put4(id, x, y, w, h) { var s = $(id).style; s.left = x + 'px'; s.top = y + 'px'; s.width = Math.max(0, w) + 'px'; s.height = Math.max(0, h) + 'px'; }
function tourShow(i) {
  var s, r, c = $('tcard'), W = 880, H = 572, x, y, w, h, cw, ch, g = 14, cx, cy, n, k, first;
  i = Math.max(0, Math.min(TOUR.length - 1, i)); TR.i = i; s = TOUR[i];
  tab(s.t);
  try { if (document.activeElement && document.activeElement.blur && document.activeElement != document.body) { document.activeElement.blur(); } } catch (e) {}
  if (s.r) { r = s.r; x = r[0] + (s.P ? 196 : 0) - 5; y = r[1] + (s.P ? 86 : 0) - 5; w = r[2] + 10; h = r[3] + 10; } else { x = W / 2; y = H / 2; w = 0; h = 0; }
  put4('td1', 0, 0, W, y); put4('td2', 0, y + h, W, H - y - h); put4('td3', 0, y, x, h); put4('td4', x + w, y, W - x - w, h);
  put4('tring', x, y, w, h); $('tring').style.display = s.r ? '' : 'none';
  put4('tblock', x, y, w, h); $('tblock').style.display = (s.r && !s.live) ? '' : 'none';
  for (first = i; first > 0 && TOUR[first - 1].t == s.t; first--) {}
  for (n = first; n < TOUR.length && TOUR[n].t == s.t; n++) {}
  k = i === 0 || i == TOUR.length - 1;
  txt($('tchap'), k ? 'Tutorial' : TITLES[s.t] + ' tab, ' + (i - (first === 0 ? 1 : first) + 1) + ' of ' + (n - (first === 0 ? 1 : first)));
  $('tbody').innerHTML = '<div class="tt">' + s.h + '</div>' + (s.logo ? '<img class="tlogo" alt="" src="' + (IMG.cube || '') + '">' : '') + (s.pic ? '<svg class="tpic" width="190" height="210" viewBox="0 0 190 210" focusable="false">' + PIC[s.pic] + '</svg>' : '') + '<div class="' + (s.pic ? 'tside' : (s.logo ? 'tside2' : '')) + '">' + s.b + '</div>' + (s.n ? '<div class="tnote">' + s.n + '</div>' : '');
  $('tlive').style.display = (s.live && s.r) ? '' : 'none';
  $('tbar').style.width = Math.round(100 * i / (TOUR.length - 1)) + '%';
  cls($('tback'), 'off', i === 0);
  txt($('tnext'), i === 0 ? 'Start tutorial' : (i == TOUR.length - 1 ? 'Finish' : 'Next'));
  $('tskipt').style.display = k ? 'none' : ''; $('tclose').style.display = i == TOUR.length - 1 ? 'none' : '';
  cw = s.w || 324; c.style.width = cw + 'px'; ch = c.offsetHeight;
  if (!s.r || s.over) { cx = (W - cw) / 2; cy = s.over ? H - ch - 24 : (H - ch) / 2; }
  else if (x + w + g + cw <= W - 12) { cx = x + w + g; cy = y; }
  else if (x - g - cw >= 8) { cx = x - g - cw; cy = y; }
  else if (y + h + g + ch <= H - 6) { cx = x + (w - cw) / 2; cy = y + h + g; }
  else { cx = x + (w - cw) / 2; cy = y - g - ch; }
  cx = Math.max(10, Math.min(W - cw - 10, cx)); cy = Math.max(8, Math.min(H - ch - 8, cy));
  c.style.left = Math.round(cx) + 'px'; c.style.top = Math.round(cy) + 'px';
  try { A().SetTour(i); } catch (e) {}
}
function tourStart(i) { TR.on = true; cls($('tour'), 'on', true); tourShow(i || 0); }
function tourHide() { TR.on = false; cls($('tour'), 'on', false); }
function tourEnd() {
  var done = TR.i == TOUR.length - 1;
  tourHide();
  try { A().SetTour('done'); } catch (e) {}
  tab(1);
  toast(done ? 'Have fun!' : 'Open the tutorial again with the ? button');
  if (UP) { updShow(UP[0], UP[1]); }
  if (done) { burst($('logo'), 60, ['255,215,0', '255,255,255', '127,141,255']); }
}
function tourNext() { if (TR.i >= TOUR.length - 1) { tourEnd(); } else { tourShow(TR.i + 1); } }
function tourBack() { if (TR.i > 0) { tourShow(TR.i - 1); } }
)
    h .= part "`n"
part =
(LTrim Join`n %
function tourSkipTab() { var t = TOUR[TR.i].t, i = TR.i; while (i < TOUR.length - 1 && TOUR[i].t == t) { i++; } tourShow(i); }
document.onkeydown = function (e) {
  e = e || window.event;
  if (!TR.on) { if (e.keyCode == 27) { bugClose(); updClose(); } return; }
  var a = document.activeElement, inp = a && a.tagName && String(a.tagName).toLowerCase() == 'input';
  if (e.keyCode == 9) { return false; }
  if (inp) { return; }
  if (e.keyCode == 39 || e.keyCode == 13) { tourNext(); return false; }
  if (e.keyCode == 37) { tourBack(); return false; }
};
var BUGS = ['Pathing', 'Resolution', 'Collection', 'Milestones', 'Crates', 'Biomes', 'Rare Blocks'], BG = {on: false, th: '', log: true, busy: false, n: 0};
function bugOpen() {
  var i, h = '';
  for (i = 0; i < BUGS.length; i++) { h += '<div data-click="1" onclick="bugTheme(' + i + ')">' + BUGS[i] + '</div>'; }
  $('buglist').innerHTML = h;
  if (!BG.busy) { bugSay('', 0); }
  $('bugform').style.display = 'block'; $('bugok').style.display = 'none';
  BG.on = true; cls($('bug'), 'on', true);
}
function bugClose() { BG.on = false; cls($('bug'), 'on', false); $('buglist').style.display = 'none'; }
function bugDrop() { var l = $('buglist'); if (!BG.busy) { l.style.display = l.style.display == 'block' ? 'none' : 'block'; } }
function bugTheme(i) { BG.th = BUGS[i]; txt($('bugth'), BG.th); cls($('bugdd'), 'set', true); $('buglist').style.display = 'none'; bugSay('', 0); }
function bugLog() { if (!BG.busy) { BG.log = !BG.log; cls($('swlog'), 'on', BG.log); } }
function bugPick() { if (!BG.busy) { $('buglist').style.display = 'none'; try { A().BugPick(); } catch (e) {} } }
function bugFiles(j) {
  var L = JSON.parse(j), b = $('bugfl'), i, d;
  b.innerHTML = ''; BG.n = L.length;
  for (i = 0; i < L.length; i++) {
    d = document.createElement('div'); d.className = 'bf';
    d.innerHTML = '<b></b><i></i><u data-click="1" onclick="bugDropFile(' + (i + 1) + ')">x</u>';
    txt(d.childNodes[0], L[i][0]); txt(d.childNodes[1], L[i][1]); d.title = L[i][0];
    b.appendChild(d);
  }
}
function bugDropFile(i) { if (!BG.busy) { try { A().BugDrop(i); } catch (e) {} } }
function bugSay(t, bad) { txt($('bugmsg'), t); cls($('bugmsg'), 'bad', !!bad && bad != '0'); }
function bugBusy(on) { BG.busy = on; cls($('bugsend'), 'off', on); cls($('bugadd'), 'off', on); $('bugtxt').readOnly = on; }
function bugSend() {
  var r;
  if (BG.busy) { return; }
  $('buglist').style.display = 'none';
  try { r = A().BugSend(BG.th, $('bugtxt').value, BG.log ? 1 : 0); } catch (e) { r = 'Could not send it'; }
  if (r) { bugSay(r, 1); return; }
  bugBusy(true); bugSay('Sending...', 0);
}
function bugDone(ok, why) {
  bugBusy(false);
  if (!ok || ok == '0') { bugSay(why || 'Could not send it', 1); if (!BG.on) { toast('Bug report not sent: ' + why, 1); } return; }
  bugOpen();
  $('bugtxt').value = ''; BG.th = ''; txt($('bugth'), 'Pick one'); cls($('bugdd'), 'set', false); bugSay('', 0);
  txt($('bugokt'), why ? 'Your report was sent, but not every file: ' + why + '.' : 'Your report was sent.');
  $('bugform').style.display = 'none'; $('bugok').style.display = 'block';
  burst($('bugok'), 50, ['255,215,0', '255,255,255', '127,141,255']);
}
var UP = null;
function updShow(v, mine) {
  UP = [v, mine];
  if (TR.on) { return; }
  txt($('updt'), 'BMR ' + v + ' is out. You have ' + mine + '.'); cls($('upd'), 'on', true);
}
function updClose() { UP = null; cls($('upd'), 'on', false); }
function updGo() { try { A().Open('github'); } catch (e) {} updClose(); }
</script>
</body></html>
)
    h .= part "`n"
    return h
}
; ------------------------------ SETTINGS / STATS ------------------------------
LoadSettings() {
    global iniFile, Opt, MasterOf, AllToggleKeys, PingList, MsgList
    global WebhookUrl, MentionId, MentionType
    global lifeRuntimeMs, lifeCycles, lifeCrates, lifeRares, Biome, BiomeKeys

    AllToggleKeys.Push("pings_master")
    AllToggleKeys.Push("msgs_master")
    for _, item in PingList {
        AllToggleKeys.Push(item[1])
        MasterOf[item[1]] := "pings_master"
    }
    for _, item in MsgList {
        AllToggleKeys.Push(item[1])
        MasterOf[item[1]] := "msgs_master"
    }
    for _, k in AllToggleKeys {
        dflt := (FirstRun && (k = "msgs_master" || k = "msg_rareblock")) ? 1 : 0      ; new users: rare finds are sent
        IniRead, v, %iniFile%, Misc, %k%, %dflt%
        Opt[k] := (v = 1) ? 1 : 0
    }

    IniRead, WebhookUrl, %iniFile%, Webhook, url, %A_Space%
    IniRead, MentionId, %iniFile%, Webhook, mention_id, %A_Space%
    IniRead, MentionType, %iniFile%, Webhook, mention_type, User
    WebhookUrl := Trim(WebhookUrl)
    MentionId := Trim(MentionId)
    if (MentionType != "Role")
        MentionType := "User"

    IniRead, lifeRuntimeMs, %iniFile%, Stats, runtime_ms, 0
    IniRead, lifeCycles, %iniFile%, Stats, cycles, 0
    IniRead, lifeCrates, %iniFile%, Stats, crates, 0
    IniRead, lifeRares, %iniFile%, Stats, rares, 0
    lifeRares += 0
    for _, k in BiomeKeys {
        IniRead, v, %iniFile%, Stats, biome_%k%, 0
        Biome[k] := v + 0
    }
    lifeRuntimeMs += 0
    lifeCycles += 0
    lifeCrates += 0
}

SaveStats() {
    global iniFile, lifeRuntimeMs, lifeCycles, lifeCrates, lifeRares, lifeBought, Biome, BiomeKeys
    IniWrite, %lifeRuntimeMs%, %iniFile%, Stats, runtime_ms
    IniWrite, %lifeCycles%, %iniFile%, Stats, cycles
    IniWrite, %lifeCrates%, %iniFile%, Stats, crates
    IniWrite, %lifeRares%, %iniFile%, Stats, rares
    IniWrite, %lifeBought%, %iniFile%, Stats, bought
    for _, k in BiomeKeys {
        v := Biome[k]
        IniWrite, %v%, %iniFile%, Stats, biome_%k%
    }
}

; ------------------------------ DISCORD WEBHOOK ------------------------------
JsonEsc(s) {
    s := StrReplace(s, "\", "\\")
    s := StrReplace(s, """", "\""")
    s := StrReplace(s, "`r", "")
    s := StrReplace(s, "`n", "\n")
    return s
}

; ------------------------------ COLLECTING ------------------------------
; reset the character, zoom all the way out, turn the camera 180 degrees and tilt it down. Then a look whether it
; worked: the player has to stand on the white spawn square. If not, once more.
; nav = true (shop, Santa, milestones): the camera has to look down as far as Roblox allows, whatever the tilt setting is
ResetAndAim(nav := false) {
    global CamTurn, CamTilt, TurnFix
    static miss := 0
    full := Round(Abs(CamTurn) * 0.8), tilt := CamTilt      ; 180 degrees = CamTurn pixels, so this is 144 degrees: always enough
    if (nav && Abs(CamTilt) < full)
        tilt := (CamTilt < 0) ? -full : full
    Loop, 2
    {
        EnsureRoblox()
        ShopCloseIfOpen("before a reset")
        MenusClose("before a reset")
        ResetPress()
        Wait(5000)
        if (ShopCloseIfOpen("after a reset"))        ; it was hidden by a spawning biome before
            Wait(500)
        if (MenusClose("after a reset"))
            Wait(300)
        MouseMove, % A_ScreenWidth // 2, % A_ScreenHeight // 2, 0
        ; zoom out: mouse wheel down (sent quickly; Roblox stops at its maximum distance)
        SetKeyDelay, 5, 5
        try KeySend("{WheelDown 60}")
        SetKeyDelay, 30, 30
        Wait(400)
        CameraDrag(CamTurn + TurnFix, 0)      ; turn round
        Wait(300)
        CameraDrag(0, tilt)      ; look down
        Wait(300)
        MenusClose("after aiming")
        if (AimCheck()) {
            miss := 0
            return true
        }
        ; not found. While collecting that is only a reason to try again when it normally is found
        if (A_Index = 2 || (!nav && (miss >= 2 || Abs(CamTilt) < full * 0.6)))
            break
        DebugLog("the reset or the camera did not work (no spawn square under the player) - once more")
        t0 := A_TickCount
        while (A_TickCount - t0 < 12000) {           ; a biome or a cutscene right now? Let it finish first
            h := HudScan()
            if (h.ok)
                break
            Wait(400)
        }
    }
    miss++
    return false
}

; Esc, R, Enter. Nothing may come in between: a second Esc would only close the menu again, without a reset.
ResetPress() {
    global stopRequested
    KeySend("{Esc}")
    up := true
    try {
        ShopWait(1000)
        KeySend("r")
        ShopWait(500)
        KeySend("{Enter}")
        up := false
    } finally {
        if (up)
            KeySend("{Esc}")
    }
}

; Is the spawn square under the player? Also straightens the view when the turn setting is not quite right for this PC.
AimCheck() {
    global CamTurn, TurnFix
    static goalA := -0.045                           ; how the click pattern was recorded (2.6 degrees short of 180)
    S := NavFindSquare(), was := 0
    Loop, 3
    {
        edge := IsObject(S) && (S.ang < -0.09 || S.ang > 0.1)      ; NavFindSquare only looks between -7 and +8 degrees
        if (!IsObject(S) || S.score < 960 || edge) {   ; perhaps the view is turned further than that
            q := NavFindWide()
            if (IsObject(q) && (!IsObject(S) || q.score > S.score + 40 || (edge && q.score > S.score - 60)))
                S := q
        }
        if (!IsObject(S))
            return false
        off := S.ang - goalA
        if (Abs(off) < 0.07)
            return true
        if (was && Abs(off) >= was) {                ; turning did not help: leave it alone
            TurnFix := 0
            return true
        }
        was := Abs(off), dx := Round(-off * Abs(CamTurn) / 3.14159)
        DebugLog("the camera is " Round(off * 57.3) " degrees off - turning it by " dx " pixels")
        TurnFix += dx
        CameraDrag(dx, 0)
        Wait(300)
        S := NavFindSquare()
    }
    return true
}

; holds the right mouse button and moves the mouse by dx, dy in small steps (rotates the Roblox camera)
CameraDrag(dx, dy) {
    if (!dx && !dy)
        return
    MouseMove, % A_ScreenWidth // 2, % A_ScreenHeight // 2, 0
    try {
        KeySend("{RButton down}")
        Sleep, 120
        steps := Ceil(Max(Abs(dx), Abs(dy)) / 8)
        mx0 := 0, my0 := 0
        Loop, %steps%
        {
            nx := Round(dx * A_Index / steps), ny := Round(dy * A_Index / steps)
            DllCall("mouse_event", "UInt", 0x0001, "Int", nx - mx0, "Int", ny - my0, "UInt", 0, "UPtr", 0)
            mx0 := nx, my0 := ny
            Sleep, 10
        }
        Sleep, 120
    } finally {
        KeySend("{RButton up}")
    }
}

; milliseconds from the precise clock (A_TickCount only moves in steps of about 15 ms)
ClockMs() {
    static f := 0
    if (!f)
        DllCall("QueryPerformanceFrequency", "Int64*", f)
    c := 0
    DllCall("QueryPerformanceCounter", "Int64*", c)
    return c * 1000 / f
}

; presses or releases a mouse button at x, y. Position and button go out as ONE event, so a click can't land
; next to its spot however fast they follow each other.
FastButton(msg, x, y) {
    global Held
    static flag := {0x201: 0x2, 0x202: 0x4, 0x204: 0x8, 0x205: 0x10}
    EnsureRoblox()
    if (!WinActive("ahk_exe RobloxPlayerBeta.exe") && (msg = 0x201 || msg = 0x204))   ; never click in another window
        return
    ax := Ceil(x * 65536 / A_ScreenWidth), ay := Ceil(y * 65536 / A_ScreenHeight)
    DllCall("mouse_event", "UInt", 0x8001 | flag[msg], "Int", ax, "Int", ay, "UInt", 0, "UPtr", 0)
    b := (msg < 0x204) ? "LButton" : "RButton"
    if (msg = 0x201 || msg = 0x204)
        Held[b] := 1
    else
        Held.Delete(b)
}

; Playback faster than recorded. Every click is played, in order and in its own place; mouse moves in between
; are only sent when there is time for them, so the usual pause after each mouse event does not limit the speed.
PlayFast(P, spd) {
    global R
    cx := A_ScreenWidth / 2, n := P.Length(), i := 1, start := ClockMs(), lastBtn := 0
    SetMouseDelay, -1
    SetKeyDelay, -1, -1
    DllCall("winmm\timeBeginPeriod", "UInt", 1)         ; 1 ms sleeps instead of about 15 ms
    try {
        while (i <= n) {
            now := ClockMs()
            if (now - start - P[i].t / spd > 100)       ; held up (screen reading): carry on from here, don't rush
                start := now - P[i].t / spd
            mv := ""
            while (i <= n && start + P[i].t / spd <= now) {
                e := P[i], i++
                if (e.m = 0x200) {
                    mv := e
                    continue
                }
                mv := ""
                FastButton(e.m, Round(cx + (e.x - 1280) * R), Round(e.y * R))
                lastBtn := ClockMs()
                break                                   ; one press or release at a time, so the game sees both
            }
            ; a move on its own only when no click is close, so it can never pull a click off its spot
            j := i
            while (j <= n && P[j].m = 0x200)
                j++
            if (IsObject(mv) && (j > n || start + P[j].t / spd - now > 12) && now - lastBtn > 12)
                MouseMove, % Round(cx + (mv.x - 1280) * R), % Round(mv.y * R), 0
            Wait(0)                                     ; screen checks, Stop, Pause
            DllCall("Sleep", "UInt", 1)
        }
        KeySend("{LButton up}")
    } finally {
        DllCall("winmm\timeEndPeriod", "UInt", 1)
        SetMouseDelay, 10
        SetKeyDelay, 30, 30
    }
    Wait(20)
}

; ClickPattern.rec (TinyTask): records of 20 bytes - message, x, y, time (ms), window.
; Mouse moves and button presses are kept; positions were recorded on a 2560 x 1440 screen.
LoadPattern() {
    global PatternFile
    static P := "", stamp := ""
    FileGetTime, mt, %PatternFile%
    if (IsObject(P) && mt = stamp)
        return P
    stamp := mt
    P := []
    if (!FileExist(PatternFile))
        return P
    FileGetSize, sz, %PatternFile%
    if (sz < 20 || sz > 20000000)
        return P
    FileRead, bin, *c %PatternFile%
    n := sz // 20, t0 := ""
    Loop, %n%
    {
        off := (A_Index - 1) * 20
        msg := NumGet(bin, off, "UInt")
        if (msg != 0x200 && msg != 0x201 && msg != 0x202 && msg != 0x204 && msg != 0x205)
            continue
        tm := NumGet(bin, off + 12, "UInt")
        if (t0 = "")
            t0 := tm
        P.Push({m: msg, x: NumGet(bin, off + 4, "Int"), y: NumGet(bin, off + 8, "Int"), t: tm - t0})
    }
    return P
}

; plays the click pattern once, with its recorded timing. Positions are scaled from 2560 x 1440 to the
; chosen screen size (centred). Screen checks run in the gaps between clicks; if one takes a moment,
; the rest of the pattern simply shifts later instead of rushing.
PlayPattern() {
    global R, PlaySpeed
    P := LoadPattern()
    if (!P.Length())
        return
    if (PlaySpeed > 1) {
        PlayFast(P, PlaySpeed)
        return
    }
    cx := A_ScreenWidth / 2
    start := A_TickCount
    for _, e in P {
        due := start + e.t / PlaySpeed
        late := A_TickCount - due
        if (late > 100)
            start += late, due += late
        if (due > A_TickCount)
            Wait(due - A_TickCount)
        px := Round(cx + (e.x - 1280) * R), py := Round(e.y * R)
        MouseMove, %px%, %py%, 0
        if (e.m = 0x201)
            KeySend("{LButton down}")
        else if (e.m = 0x202)
            KeySend("{LButton up}")
        else if (e.m = 0x204)
            KeySend("{RButton down}")
        else if (e.m = 0x205)
            KeySend("{RButton up}")
    }
    KeySend("{LButton up}")
    Wait(100)
}

; ------------------------------ WALKING TO THE CRATE SHOP ------------------------------
; The camera always keeps the player in the exact middle of the screen, looking down. So wherever the
; white spawn square is on screen tells where the player stands. The macro keeps looking at that square
; while it walks and steers along the route, so the random spawn spot, lag and walk speed do not matter.
; Map unit: 1 = one side of the spawn square. x = right, y = forward (up on screen), 0,0 = its middle.
; Made from Melon's drawing: NavRoute = red line, NavGoal = yellow circle, NavZones = blue boxes.
NavRoute() {
    static P := ""
    if (!IsObject(P))
        P := NavPoints("0.000,0.720|-0.020,1.200|-0.030,1.700|-0.050,2.400|-0.090,3.300|-0.120,3.820|-0.245,4.100|-0.750,4.620|-1.570,5.440|-1.690,5.740|-1.850,5.970|-1.980,6.080|-2.200,6.120|-2.600,6.100|-2.860,6.120", "|")
    return P
}

NavGoal() {
    static G := ""
    if (!IsObject(G))
        G := NavPoints("-3.187,6.261", "|")[1]
    return G
}

NavZones() {
    static B := ""
    if (IsObject(B))
        return B
    z := "0.33,6.19 -1.82,6.10 -1.88,7.05 0.30,7.14|2.80,4.75 0.84,4.67 0.80,6.34 2.82,6.42|0.21,5.69 -0.73,5.65 -0.75,5.94 0.20,5.97|-1.77,3.71 -3.36,3.65 -3.55,5.56 -1.90,5.62|0.53,4.64 -0"
    z .= ".40,4.61 -0.44,5.47 0.51,5.51|-1.14,3.68 -1.62,3.66 -1.69,4.63 -1.20,4.65|2.84,3.58 0.30,3.48 0.27,4.44 2.86,4.54|-0.72,3.77 -1.01,3.76 -1.03,4.17 -0.74,4.18|-0.28,2.58 -1.82,2.52 "
    z .= "-1.88,3.34 -0.32,3.40|1.84,2.55 0.27,2.48 0.24,3.35 1.84,3.42|-1.22,1.36 -1.47,1.79 -0.46,2.42 -0.21,1.98|-1.56,1.77 -1.95,1.76 -1.98,2.15 -1.58,2.16|1.55,1.04 0.40,0.99 0.37,2.12 "
    z .= "1.53,2.17|-1.77,-0.59 -2.28,-0.62 -2.48,1.67 -1.94,1.69|-1.00,0.26 -1.56,0.24 -1.66,1.59 -1.08,1.61|-1.07,1.38 -1.31,1.37 -1.33,1.60 -1.08,1.61|2.10,1.02 1.67,1.00 1.66,1.53 2.10,1"
    z .= ".55|1.34,-0.27 0.86,-0.29 0.83,0.92 1.32,0.94|2.15,-1.42 1.48,-1.45 1.45,0.87 2.15,0.90|-1.06,-0.60 -1.62,-0.62 -1.67,0.05 -1.10,0.07|1.21,-1.56 -1.06,-1.65 -1.12,-0.73 1.19,-0.64|"
    z .= "-1.18,-1.61 -1.92,-1.64 -1.99,-0.81 -1.23,-0.78|-3.07,5.00 -4.20,5.00 -4.20,7.60 -3.07,7.60|-1.95,6.45 -3.07,6.45 -3.07,7.60 -1.95,7.60"
    B := []
    for _, box in StrSplit(z, "|")
        B.Push(NavPoints(box, " "))
    return B
}

NavPoints(s, sep) {
    o := []
    for _, e in StrSplit(s, sep) {
        q := StrSplit(e, ",")
        o.Push([q[1] + 0, q[2] + 0])
    }
    return o
}

; lamp posts beside the path
NavLamps() {
    static L := ""
    if (!IsObject(L))
        L := NavPoints("0.19,1.28|-0.27,0.84|-0.33,3.99|-0.99,4.99|-2.07,5.85|-0.70,5.92|0.16,6.31", "|")
    return L
}

; is this spot inside (or within "pad" of) a no-go zone?
NavForbidden(x, y, pad := 0.04) {
    for _, q in NavLamps()
        if ((x - q[1]) ** 2 + (y - q[2]) ** 2 < (0.07 + pad) ** 2)
            return true
    for _, B in NavZones() {
        side := 0, inside := true
        Loop, 4
        {
            a := B[A_Index], c := B[Mod(A_Index, 4) + 1]
            dx := c[1] - a[1], dy := c[2] - a[2]
            cr := (dx * (y - a[2]) - dy * (x - a[1])) / Sqrt(dx * dx + dy * dy)
            if (A_Index = 1)
                o := B[3], side := ((dx * (o[2] - a[2]) - dy * (o[1] - a[1])) > 0) ? 1 : -1
            if (cr * side < -pad) {
                inside := false
                break
            }
        }
        if (inside)
            return true
    }
    return false
}

; ---------- finding the spawn square ----------
; Compiled helper (source: a brightness filter and a sliding outline match); plain AutoHotkey is too slow.
NavCode() {
    static p := 0
    if (p)
        return p
    if (A_PtrSize = 8) {
        b := "QVdFic9BVkFVQVRJidRVV1ZTSIHsiAAAAEyJhCTgAAAARIu0JAABAABIi5wkEAEAAIXJD4RSAwAAg/kCD4RJBAAAg/kDD4SlAwAAg/kED4ROBwAAg/kFD4TLCAAAg/kGD4QJDAAASIuEJAgBAABEi1AQi0AUiUQkMEiLhCQIAQAAi0AYSMcD"
        b .= "AAAAAEjHQwgAAAAAiUQkOEiLhCQIAQAARItgCEQ7YAwPjykDAABDjQR2RIlUJChFiedFjWn+jTQAi4Qk8AAAAEG7wL3w/0iJnCQQAQAARIlcJERMi5QkCAEAAIPoAol0JEiJRCRQRIm0JAABAABEi6QkAAEAAEWJzkWLCkU7SgQPj1gCAABM"
        b .= "iZQkCAEAAESLRCRQZg8fRAAARYXkD45LAwAAx0QkCAAAAAAxyUSJxUiLlCT4AAAAx0QkQAAAAADHRCQQAAAAAMdEJCAAAAAAZi4PH4QAAAAAAA+/Mg+/QgJEAc5EAfiD/gEPjloBAACD+AEPjlEBAABBOfUPjkgBAAA5xQ+OQAEAAEQPv1II"
        b .= "D796CkWNHDJEjQQHRInbRAnDD4gjAQAAifNEKdNBicJBKfqJ30QJ1w+IDQEAAEE524nfQQ9N+0Q59w+N+wAAAEU50ESJ10EPTfg7vCTwAAAAD43kAAAAQQ+vxkhj9g+/egRImEgB8A+/cgZIA4Qk4AAAAEEPr/YB/khj/ol0JBgPtjAPtjw4"
        b .= "QDo4D0L+i3QkGPfeSGP2D7YEMDnHD03HRQ+v1kiLvCTgAAAARQ+vxkEB2k1j0kUB2EYPthwXRItUJDhNY8BGD7YEB0WF0g+E+AEAAEGJyr+TJEmSQdHqTA+v10nB6iJBg+oBQYP6AUUPRsODRCRAAUQpwDlEJDAPj7cBAACDRCQgAUG47P//"
        b .= "/0Q5wEEPTMBBuDwAAABEOcBBD0/AAUQkEItEJAgBwEQ54A+PoQEAAA8fRAAAg8EBSIPCDEE5zA+FgP7//4tEJAhBiegBwEE5xHxWi0QkQIt8JEiNBIABwDn4fEWLXCQQaUQkIOgDAACNDJsByYtcJECZi3wkRPf7icaJyJn3+2vWZAHCOfp+"
        b .= "GUiLvCQQAQAAiVQkRESJD0SJfwSJdwiJRwyLRCQoQQHBSIuEJAgBAABEOUgED43D/f//TIuUJAgBAACLRCQoQQHHRTl6DA+Niv3//0SLXCRERTHAQYH7wb3w/0EPncDrTouUJPAAAAAxwEEPr9FMi4wk4AAAAExjwoXSfi9mDx+EAAAAAABB"
        b .= "D7ZMhAFBD7YUhI0USkEPtkyEAgHKwfoCQYgUAUiDwAFJOcB12kUxwEiBxIgAAABEicBbXl9dQVxBXUFeQV/DRYX2fk5Mi4wk4AAAAEyLlCT4AAAATWPGMckx0g8fQABBD79CAkUPvxoByEEPr8cB0EQB2EiYQQ+2BARBiAQRSIPCAUk50HXY"
        b .= "g8EBTQHBQTnOdcdBuAEAAADrjg8fRAAAg0QkCAHpRP7//2YPH0QAAEU52EUPTMPpG/7//0GJ6OnQ/v//D4W/DAAAx0QkQAAAAAAxyTHA6YX+//9Ii4QkCAEAAESJ8YPBAot4CItQDEGNRgUPScGJfCRAwfgCD6/AicE51w+PUA0AAEiLhCQI"
        b .= "AQAAjWoBSWP+x0QkGP///3/HRCQoAAAAAEKNFL0AAAAAvv///39FifhMYxhEi1AESIl8JEhMY+rHRCQgAAAAAEKNBLUAAAAAiWwkcEGNUgFImEyJpCTYAAAATIlcJFhIiZwkEAEAAEiLnCT4AAAAiUwkYInxRIlUJFBFidqLfCRQQTn6D4+U"
        b .= "AQAAi3wkQEgPvzNEiVQkRESJ1UQPv0sCSImcJPgAAABJifNEAdZBAflEic/B7x9Bif9DjTwxQYPBAUUPr8iJfCQQSIt8JFhJAftIi7wk4AAAAE1jyU0B2UwBz0GJyUSJ+esZDx+AAAAAAIPFAYPGAUiDxwE51Q+ECwEAAIX2eOqEyXXmRY0U"
        b .= "NkU50Hzdi1wkEDucJPAAAAB/0EGD/gEPjjYDAACLXCQYiEwkMEmJ+0G8AQAAAESJTCQ4ielBOdlBid9Ii1wkSEUPTflIA5wk2AAAAEUx0g8fQABEiWQkCEG5AQAAAA8fRAAARw+2JAtCD7YsC0Qp5UGJ7EH33EQPSOVJg8EERQHiRTnOf91E"
        b .= "i2QkCEU5+n8PQYPEBEgBw00B60U55n+0ic1Ei0wkOA+2TCQwRTnKD43IAAAAi1wkIESLfCRAQYnrRItkJChBKdtEiftEKeNFD6/bD6/bQQHbQYP7EA+P2gAAAIlsJCCDxQFFidGDxgFEiXwkKEiDxwE51Q+F9f7//0SLVCRESIucJPgAAABE"
        b .= "icmDRCRAAYt0JHCLfCRAOfcPhUr+//+JyInOi0wkYEUxwD3///9/SIucJBABAABBD5XAhckPhE8FAACZ9/mJxot8JBi45wMAAIH/////f3QFifiZ9/mLfCQgiXMIiUMMiTuLfCQoiXsE6ZD8//9Ei3wkGEU5+g+NWf7//4tcJCBBietEi2Qk"
        b .= "KEEp24tcJEBFD6/bRCnjD6/bQQHbQYP7EUUPTNdEiVQkGOkn/v//i1wkQESJTCQYRYnRiWwkIIlcJCjpDv7//0iLhCQIAQAAi0AQSMcDAAAAAIlEJAiNaAFIi4QkCAEAAESLWAhEOVgMD4zkAAAATIusJOAAAABEi6Qk8AAAAEiJnCQQAQAA"
        b .= "SInDRIsTRDlTBA+MNwoAAEWF9g+OKQcAAGYPH0QAAEiJXCQIMfYx/0UxwEiLlCT4AAAA60NmkEE5z35UQTnEfk9BD6/HAchImEEPtkQFAGZFhckPhI4AAAA9vQAAAH42Dx+AAAAAAEGDwAFIg8IGRTnGD4SSAAAAD78KD79CAkQPt0oERAHR"
        b .= "RAHYicsJw3mnZkWFyXTRg8cBOf1/ykiLXCQIRTnGfmiLUxRBAdJEOVMED41o////QQHTRDlbDA+NP////0iLnCQQAQAASIuEJAgBAABFMcCJawg5aBBBD53A6Qr7//+QPYIAAAAPjnX///+DxgE59X6kQYPAAUiDwgZFOcYPhW7///9Ii1wk"
        b .= "CDn3SIuEJBABAAAPTfdEiRBEiVgEifWF9g+Fev///0iJw+kcBgAAZpBFMdLpUP3//0SLnCTwAAAATIusJOAAAAAx0kUPr9lJY8NMjQyFAAAAAEiLhCTgAAAATAHITo00CEiJRCQgS408DkqNNA9OjQQOS40sCEWF2345QQ+2BBRBD7ZcFAJF"
        b .= "D7ZUFAEBwInZKdhEKdFIi1wkIEQp0MHhBMHgA0GJTBUAiQQTSIPCBEk50XXHi4Qk8AAAAEmJ8kSJ/kUx5EyLrCTgAAAASIn7TInBg+gBQQ+vx4lEJEREAfhNifdEi7Qk8AAAAIlEJBBMiUwkSEUxwEiJXCRQRIlcJHBIiXwkWEyJVCRgSIls"
        b .= "JDBMiWwkaESJZCR0SIlMJChMicFIi4QkCAEAAEiFyUSLDIhIi0QkMEgPREQkKEeNVAkBSIlEJDhFhfYPjr4AAABEicpIiUwkGEyLZCRoMdtEibQk8AAAAPfaRTHbideNLB451n52SGPFRIlcJAiJ0UUxwIlUJEBNjXSE/EWNLBnrRGYPH4QA"
        b .= "AAAAAEGNRA0ASJhFAwSEichEKciFwH4KjQQPSJhFK0SE/IXJeBJEicBEjRwLmU1j20H3+kOJBJ+DwQE5znQNQY0ECTnGf71FAwbrw0SLXCQIi1QkQEGDwwGJ6wH3RDmcJPAAAAAPhW3///9Ii0wkGESLtCTwAAAAhfYPjsAAAABEictEi2wk"
        b .= "RESJz0GJ9PfbRQ+v4ffXSIlMJHiJ2A+v/kSJ6g+vxkQp6EyLbCQ4iUQkGEE53n53SGPCiVQkCInZRTHASY0sh4tEJBiJXCRARI0cEOtCDx+AAAAAAEONBBxImEUDBIeJyEQpyIXAfgpCjQQfSJhFKwSHhcl4D0SJwElj25lB9/pBiUSdAIPB"
        b .= "AUEB80E5znQPQY0ECUE5xn+8RANFAOvAi1QkCItcJECDwgE5VCQQD4V3////SItMJHhIhcl1CrkBAAAA6T7+//9Ei1wkcEyLTCRIMcBIi1wkUEiLfCRYTItUJGBIi0wkKEiLbCQwRItkJHRFhdt+PkSLBAFEK0QFALrwAAAAQYH4wwMAAH8b"
        b .= "RYXAQY1QA0EPSdBBuBD////B+gJEOcJBD0zQiRQDSIPABEk5wXXCQYP8AQ+E+gIAAEyLbCQgQbwBAAAATInT6YH9//+5AQAAAOms+v//RIuMJPAAAABFD6/PRYXJD450AgAASIuEJOAAAABJY8lIjRSIg+EBdBdIi4Qk4AAAAMcA////P0iD"
        b .= "wARIOcJ0FscA////P0iDwAjHQPz///8/SDnCdepIi4Qk+AAAAEWNaf9FMcBFicpIi5wk+AAAAESJwQ+/QAIPvxNIi5wk4AAAAEEPr8dJid4B0EiYxwSDAAAAAESJ602J5YnIRTHkx0QkRAAAAABFidOD4AFEiWQkCEGJ3IlEJCiJTCRI6xKD"
        b .= "RCQIAYtEJAhEOdgPhHUBAACLfCQIi1wkKESJ4Cn4hdsPRMdIY9BBD7ZsFQBJjRyWiwtAhO11BIXJdcSZiUwkOInOQbj/////Qff/SIlcJDBAiGwkIESJ20SJ5USNUP9BidGNev9FD6/XiXwkQIn6uf////9FjRwAQYncictECcN1CIPCAbkB"
        b .= "AAAAidNECdsPiJcAAABBOdcPjo4AAABEOZwk8AAAAA+OgAAAAEKNHBJIY9tBizyeiXwkEIH/////P3RpQQ+2XB0AiFwkGITbdQSF/3VXhckPhNQAAABFhcAPhMsAAACJw0EPr99EAcsBy0hj20GAfB0AAHQwQ40cCkhj20GAfB0AAHQhD7Z8"
        b .= "JCAPtlwkGAH7id+7BwAAAA+v34t8JBAB+zneD0/zg8EBg8IBg/kCD4VA////QYPAAYt8JEBEieNFAfpBg/gCD4UW////i0wkOEWJ40iLXCQwQYnsOc4PjZX+//+DRCQIAYtEJAiJM8dEJEQBAAAARDnYD4WL/v//i0wkSEWJ2kSJ44PBAYH5"
        b .= "xwAAAH8ORItcJERFhdsPhTH+//9Bicjp+fT//w+2fCQgD7ZcJBgB+4nfuwUAAADpVf///0iLhCT4AAAASIucJPgAAAAPv0ACD78TSIucJOAAAABBD6/HAdBImMcEgwAAAADpGPX//0iLnCQQAQAARIkTRIlbBMdDCAAAAABBuAEAAADpjfT/"
        b .= "/02J/kmJyEGJ9zHATInWRYXbfkVMi1QkIEiLnCTgAAAAixQHiwwGidUPr+oPr9HB/QSJLAOJzQ+v6Y1KD8H9BIXSD0jRQYksAsH6BEGJFABIg8AESTnBdchMiUwkGEiLtCTgAAAAMclEiVwkKEyJRCQQSIuEJAgBAACLvCTwAAAARItICEeN"
        b .= "XAkBhf8PjpMAAABEicqJTCRARYnNMdv32onViddBOf9+ZolcJAhBifpFjSQpiflFKcpFMcBmDx+EAAAAAABBjQQJQTnHfgtBjUQNAEiYRAMEhkWF0n4LjUQNAEiYRCtEhvyFyXgSRInAQY0cDJlIY9tB9/tBiQSeg8EBQYPCAUE5z3W6i1wk"
        b .= "CIPDAUQB/UUB/TmcJPAAAAB1g4tMJEBFhf8PjqUAAAC4AQAAAESJy0SJzUWJ/EQpyPfb99WJTCQwQQ+vx0GJ3Yu8JPAAAABFD6/vRQ+v4YlEJEBBD6/vRYnoidlFMdI5335TRIlsJAgPH4AAAAAAQY0ECTnHfgpDjQQESJhFAxSGichEKciF"
        b .= "wH4LQo1EBQBImEUrFIaFyXgORInQTWPomUH3+0KJBK6DwQFFAfg5z3W+RItsJAhBg8UBRDlsJEB1lotMJDCDwQGD+QN0LUiLdCQgg/kBSA9FdCQQ6YT+//9Mi5QkCAEAAItEJChBAcFFO0oEfvPpEvL//0SLXCQoTItMJBhMi0QkEEWF2w+O"
        b .= "2PL//0iLfCQgSIucJOAAAAAx9kSLLDNEiyQ3QYssMEU55UWJ4kUPTtUPr+0xyeslZg8fhAAAAAAAQo1EEQFEiepFiePR+CnCQSnDQQ+v0znqfEqJwUE5yn/fweECQbsIAAAAQbqAAAAAMdJmDx9EAABCjQQSicUPr+g5zQ9O0EHR+kGD6wF1"
        b .= "6YkUM0iDxgRJOfEPhXv////pP/L//0SNUP/rsoXAdSrHRCQgAAAAAEUxwL7///9/uOcDAADHRCQoAAAAAOkB9f//i1MU6Wj2//+4////fzHSRTHAx0QkIAAAAAD3+cdEJCgAAAAAica45wMAAOnR9P//"
    } else {
        b := "VVdWU4PsWItEJGyLvCSEAAAAhcAPhE8DAACD+AIPhC4EAACD+AMPhIgDAACD+AQPhOAGAACD+AUPhLAIAACD+AYPhLsLAACLhCSIAAAAi0AQiUQkLIuEJIgAAACLQBSJRCQwi4QkiAAAAItAGIlEJDSLhCSMAAAAx0AIAAAAAMdADAAAAADH"
        b .= "QAQAAAAAxwAAAAAAi4QkiAAAAItoCDtoDA+PAgMAAI0Ef8dEJDjAvfD/i7QkiAAAAAHAiWwkBIlEJDyLRCR4ibwkhAAAAIPoAolEJAiLLjtuBA+PXgIAAIksJIm0JIgAAACNtCYAAAAAi4QkhAAAAIXAD447AwAAi0QkfMdEJBwAAAAAMcnH"
        b .= "RCQgAAAAAIucJIAAAACD6ALHRCQkAAAAAMdEJCgAAAAAiUQkFC6NdCYAiwQkD78Ti3wkBAHCD79DAgH4g/oBD45NAQAAg/gBD45EAQAAOVQkCA+OOgEAADlEJBQPjjABAAAPv3sID79zCo0sF4l8JBiNPAaJbCQMCf2JfCQQD4gOAQAAi3wk"
        b .= "GInVKf2Jxyn3ie4J/g+I+AAAAIt0JAw57g9M9Tt0JHgPjeUAAACLdCQQOf4PTPc7dCR8D43SAAAAD69EJHgPv3MEAdAPv1MGD69UJHgDRCR0AfIPtjQQiVQkGInyOhAPthAPQvKJ8g+28otUJBj32g+2BBCLVCQMOcYPTcYDVCR0A2wkdIlE"
        b .= "JBiLRCQQD69EJHgPtjQCi0QkeItUJDQPr8cPtnwFAIXSD4TtAQAAicq4kyRJktHq9+LB6gKD6gGD+gEPRveLRCQYg0QkIAEp8DlEJDAPj7EBAACDRCQoAbrs////OdAPTMK6PAAAADnQD0/CAUQkJItEJBwBwDuEJIQAAAAPj30AAACQg8EB"
        b .= "g8MMOYwkhAAAAA+Fhf7//4tEJBwBwDmEJIQAAAB8WotEJCCLXCQ8jQSAAcA52HxJi1wkJGlEJCjoAwAAjRybAduLfCQgmff/icGJ2ItcJDiZ9/9r0WQBwjnafh2LnCSMAAAAizQkiVQkOIt8JASJM4l7BIlLCIlDDItcJCwBHCSLnCSIAAAA"
        b .= "iwQkOUMED426/f//i7QkiAAAAItcJCwBXCQEi0QkBDlGDA+Ngv3//zHJgXwkOMG98P8PncGDxFhbicheX13Di1QkeA+vVCR8hdJ+MotEJHCLTCR0jTSQjbQmAAAAAA+2WAEPthCDwASDwQGNFFoPtlj+AdrB+gKIUf85xnXgMcmDxFiJyFte"
        b .= "X13Dhf8PjiEFAACJvCSEAAAAi2wkdDH2i5wkgAAAADHAjbYAAAAAD79TAotMJHAPvzsB8g+vVCR4AcEB0Q+2FDmIVAUAicKDwAE5hCSEAAAAddSNRgEDrCSEAAAAOfIPhMcEAACJxuu2jbYAAAAAg0QkHAHpSv7//422AAAAADn+D0z36SD+"
        b .= "//8PhV0KAADHRCQgAAAAADHbMcDpk/7//4uEJIgAAACJ+oPCAotwCItIDI1HBQ9Jwol0JBzB+AIPr8CJwznOD4/dDAAAi4QkiAAAAI1pAY0MvQAAAADHRCQk////f4lMJAiLTCR4izCLQATHRCQY////f8HhAsdEJCwAAAAAiUQkQIPAAYlM"
        b .= "JAzHRCQoAAAAAIlEJBCJXCRIiWwkRIn9i0QkQDnGD49mAQAAi4QkgAAAAItcJByJdCQ8D79AAgHYicPB6x+JXCQUjRwog8ABiVwkIIucJIAAAAAPr0QkeANEJHQPvxOJRCQwjQwyifLrGY20JgAAAACLRCQQg8IBg8EBOcIPhAMBAACFyXjq"
        b .= "gHwkFAB1441EDQA5RCR4fNmLRCQgO0QkfH/Pg/0BD459AwAAi1wkGItEJCSJVCQ0i3wkcIlMJDg5ww9NwwHvMduJRCQEi0QkMI00CLgBAAAALo20JgAAAACQiQQkugEAAAAujbQmAAAAAA+2DBYPtgQXKciJwffZD0jIg8IEAcs51X/mi0wk"
        b .= "BIsEJDnLfxOLTCQIg8AEAc+LTCQMAc45xX+4i1QkNItMJDiLRCQYOcMPjcEAAACLdCQoidCLfCQcKfCJ/okEJItEJCwpxosEJA+v9g+vwAHwg/gQD4/RAAAAi0QkEIlUJCiDwgGDwQGJXCQYiXwkLDnCD4X9/v//i3QkPINEJBwBi1wkRItE"
        b .= "JBw52A+Fef7//4tEJBiLXCRIMck9////fw+VwYXbD4SABQAAmff7iUQkGIt8JCS45wMAAIH/////f3QFifiZ9/uLnCSMAAAAi3wkKIt0JCyJO4t8JBiJQwyJcwSJewiDxFiJyFteX13Di3wkJDn7D41n/v//i3QkKInQKfCLdCQciQQki0Qk"
        b .= "LCnGiwQkD6/2D6/AAfCD+BEPTN+JXCQk6Tj+//+LRCQYiVQkKIlcJBiJRCQki0QkHIlEJCzpG/7//4uEJIgAAACLnCSIAAAAi0AQg8ABiUQkDIuEJIwAAADHQAQAAAAAxwAAAAAAi4QkiAAAAItACIkEJDlDDA+M5AAAAIm8JIQAAACJ2osq"
        b .= "OWoED4wXCgAAi4QkhAAAAIXAD45GAQAAjbYAAAAAiVQkEIuMJIAAAAAx28dEJAgAAAAAx0QkBAAAAADrRJA5RCR4flU5VCR8fk8Pr1QkeANEJHQPtgQQZoX2D4SeAAAAPb0AAAB+N420JgAAAACDwwGDwQY5nCSEAAAAD4SsAAAAD78Bizwk"
        b .= "D79RAg+3cQQB6AH6iccJ13mlZoX2dNCDRCQEAYt0JAyLRCQEOfB8v4tUJBA5nCSEAAAAfnWLQhQBxTlqBA+NVP///wEEJIscJDlaDA+NJf///4ucJIwAAACLRCQMMcmJQwiLnCSIAAAAOUMQD53B6U37//+NdgA9ggAAAA+OZf///4NEJAgB"
        b .= "i3QkDItEJAg58H2Vg8MBg8EGOZwkhAAAAA+FVP///4tUJBCLXCQIi0QkBIs0JDnDD03Di5wkjAAAAIlEJAyJK4lzBIXAD4Vj////6xKNdgCLhCSMAAAAixwkiSiJWASLhCSMAAAAx0AIAAAAALkBAAAA6cP6//8x2+kC/f//i1wkeA+vXCR8"
        b .= "MdKLfCR0jQSdAAAAAIlcJBwBx4l8JCABx40sB4l8JDCNfAUAjTQHAfCJdCQoiUQkLIXbfkiJLCSJfCQEi3wkcA+2BJcPtnSXAg+2XJcBi2wkdAHAifEp8CnZKdiLXCQgweEEweADiUyVAIkEk4PCATlUJBx1yossJIt8JASLRCR8i1wkeIls"
        b .= "JESJ7jHJweMCg+gBD69EJHiJHCSLXCQwiUQkQI0Eg4lEJDyLRCR0iUQkOIuEJIgAAADHRCQ0AAAAAIl0JEiLKItEJCiJfCRMiUwkUIlEJCSNXC0Ai3wkfI1DAYlEJASF/w+OpwAAAInoi3QkOIt8JDCJXCRU99gx0olEJBiNBK0AAAAAKcaJ"
        b .= "fCQIi3wkeI0E7olEJAyLRCR4AeiJRCQQi0QkGDHbicE5x35JiVQkFOstkItEJAwDHIiJyCnohcB+BCtcjvyFyXgOidiZ93wkBItUJAiJBIqDwQE5z3QSjUQNADnHf8yLRCQQA1yG/OvJi1QkFIsEJIPCAQFEJAgBRCQMAcY5VCR8dZWLXCRU"
        b .= "i3QkeIX2D47KAAAAiwQkie6LfCQkMdL33g+vxol0JBQBx4nwi3QkQCnoiXwkEIPoAQ+vRCR4KfDB4AKJRCQkjUMBD69EJHiJRCQMi0QkPIlEJAiLRCQUOUQkfH5ii1wkCItEJCSJVCQYi3wkEItMJBSNNBgx2+syjXQmAItEJAwDHIaJyCno"
        b .= "hcB+Aisehcl4CYnYmfd8JASJB4sEJIPBAQHHAcY5TCR8dBGNBCk5RCR8f8mLRCQIAxjryItUJBiDRCQIBIPCAYNEJBAEOVQkeA+Fff///4N8JDQBdB+LhCSIAAAAx0QkNAEAAACLaASLRCQsiUQkJOlG/v//i1wkHIt0JEgxwIt8JEyLTCRQ"
        b .= "hdt+PYtcJCiLbCQsixSDK1SFAL3wAAAAgfrDAwAAfxWF0o1qAw9I1b0Q////wfoCOeoPTeqJLIaDwAE5RCQcdceD+QEPhNMCAACLRCQguQEAAACJ/olEJDjpsf3//7sBAAAA6X36//+LXCR4D69cJHyLRCR0iVwkMI0MmIXbfi6JyinCg+IE"
        b .= "dBGLRCR0xwD///8/g8AEOcF0FMcA////P4PACMdA/P///z85wXXsi4QkgAAAAIucJIAAAAAxyQ+/QAIPr0QkeA+/E4tcJHQB0McEgwAAAACLXCQwhdsPjmD8//+JyIlMJDSLXCQwvgEAAACD4AHHRCQsAAAAAIlEJBzrDY1GATnzD4STAQAA"
        b .= "icaLTCQcidiNVv+LfCR0KfCFyYtMJHAPRMIPtgwBjSyHi30AiEwkGITJdQSF/3XFmYl8JBD3fCR4iXQkJIlcJCiJbCQgif2NSP+JRCQMD69MJHiJVCQIAdG6/////4tcJAy4/////4nvAdOJHCSJw4lUJAQJ07sBAAAAD0TDixwki3QkCIna"
        b .= "AcYJ8g+IJwEAADt0JHgPjR0BAAA7XCR8D40TAQAAi3QkdI00jossholsJBSB/f///z8PhPkAAACLdCRwAc4PtjQGifKE0nUIhe0PheEAAACFwA+E4gAAAItsJASF7Q+E1gAAAItsJAwPr2wkeItUJAgB1QNsJHCAfAUAAA+E1QAAAItUJHCA"
        b .= "PAoAD4THAAAAD7ZsJBiLVCQEiRwkifMPtvMB9b4HAAAAD6/1i1wkFAHei1wkEDnzD07ziXQkEIPAAYP4Ag+FHf///4n9g8IBA0wkeIP6Ag+F+/7//4tEJBCJ74t0JCSLbCQgi1wkKDnHD454/v//iUUAjUYBx0QkLAEAAAA58w+Fbf7//4tM"
        b .= "JDSDwQGB+ccAAAAPj1z1//+LXCQshdsPhSP+///pS/X//5CJHCSLVCQE64QPtmwkGItUJASJHCSJ8w+28wH1vgUAAADpUf///4P4AXULi1QkBIn96WX///8xwOmM/v//iywki7QkiAAAAItEJCwBxTtuBH716Yb0//+LVCQci2wkRDHAhdJ+"
        b .= "Q4tUhQCLDIeLdCR0idMPr9oPr9HB+wSJHIaJy4t0JCAPr9mNSg/B+wSF0g9JyokchotcJCjB+QSJDIODwAE5RCQcdb2LVCR0MduJ2YnWi4QkiAAAAItoCI1ELQCJRCQYg8ABiUQkBItEJHyFwA+OnwAAAItEJDCJ94nqiUwkLPfaiXQkJDHb"
        b .= "i3QkeIlEJAiNBK0AAAAAKceJVCQUidqNBO+JRCQMi0QkFDHbicE5xn5DiVQkEI20JgAAAACNRA0AOcZ+B4tEJAwDHIiJyCnohcB+BCtcj/yFyXgOidiZ93wkBItUJAiJBIqDwQE5znXMi1QkEIsEJIPCAQFEJAgBRCQMAcc5VCR8dZuLdCQk"
        b .= "i0wkLIt8JHiF/w+OsQAAAIs8JInriUwkJDHS99uJ+IlcJBQPr8MB8IlEJBCJ2ItcJDAp6IPoAQ+vxwHYiUQkDItEJBiDwAEPr0QkeIlEJAiLRCQUOUQkfH5Qi3QkDIt8JBCJVCQYMduLTCQUZpCNRA0AOUQkfH4Hi0QkCAMchonIKeiFwH4C"
        b .= "Kx6FyXgJidiZ93wkBIkHiwQkg8EBAccBxjlMJHx1yItUJBiDRCQQBIPCAYNEJAwEOVQkeHWTi0wkJIPBAYP5A3QRi3QkIIP5AQ9FdCQo6Wb+//+LdCQchfYPjiX4//8xwIlEJASLdCQEi1wkIItEJHSLLLOLBLA56IkEJA9PxTHJicOLRCQo"
        b .= "izywD6//6yAujbQmAAAAAIsUJI1EGQGJ7tH4KcIpxg+v1jn6fE+JwTnLf+TB4QK/CAAAALuAAAAAMdIujXQmAI0EGonFD6/oOc0PTtDR+4PvAXXsi0QkBItcJHSJFIODwAGJRCQEOUQkHA+Fbv///+mI9///jVj/666FwHUsx0QkKAAAAAAx"
        b .= "ybjnAwAAx0QkLAAAAADHRCQY////f+kT9f//i0IU6aL2//+4////fzHSMcnHRCQoAAAAAPf7x0QkLAAAAACJRCQYuOcDAADp4vT//5CQkJCQkJCQkJCQkJA="
    }
    len := 0
    DllCall("crypt32\CryptStringToBinaryW", "WStr", b, "UInt", 0, "UInt", 1, "Ptr", 0, "UInt*", len, "Ptr", 0, "Ptr", 0)
    mem := DllCall("VirtualAlloc", "Ptr", 0, "UPtr", len, "UInt", 0x3000, "UInt", 0x40, "Ptr")
    if (!mem || !DllCall("crypt32\CryptStringToBinaryW", "WStr", b, "UInt", 0, "UInt", 1, "Ptr", mem, "UInt*", len, "Ptr", 0, "Ptr", 0))
        return 0
    return p := mem
}

; screen offset from the middle (pixels, down = +) <-> ground position seen from the player.
; D = camera distance. Roblox: 70 degree view, and 80 degrees is the furthest it can look down.
; NavZf: the game widens its view while the player walks (everything gets up to 1/5 smaller). 1 = standing still.
NavF() {
    global NavZf
    static k := 1.42814800674211                        ; 1 / tan(35)
    return A_ScreenHeight / 2 * k * NavZf
}

NavToGround(dx, dy, D, ByRef gx, ByRef gy) {
    static c := 0.17364817766693, s := 0.984807753012208
    F := NavF()
    gy := -dy * D / (F * s + dy * c)
    gx := dx * (D + gy * c) / F
}

NavToScreen(gx, gy, D, ByRef dx, ByRef dy) {
    static c := 0.17364817766693, s := 0.984807753012208
    F := NavF(), q := D + gy * c
    dx := F * gx / q, dy := -F * gy * s / q
}

; the 56 outline points of the square when its middle is at screen offset u,v (side = its size in pixels)
NavOutline(ByRef buf, side, ang, u, v) {
    static T := [0.03, 0.1, 0.17, 0.24, 0.31, 0.38, 0.45, 0.55, 0.62, 0.69, 0.76, 0.83, 0.9, 0.97]
        , E := [[-0.5, 0.5, 1, 0], [0.5, 0.5, 0, -1], [0.5, -0.5, -1, 0], [-0.5, -0.5, 0, 1]]
    D := NavF() / side
    NavToGround(u, v, D, X0, Y0)
    ca := Cos(ang), sa := Sin(ang), w := Max(3, Round(side * 0.05)), i := 0
    VarSetCapacity(buf, 56 * 12, 0)
    for k, q in E {
        hz := (k = 1 || k = 3)
        for _, t0 in T {
            a := q[1] + q[3] * t0, b := q[2] + q[4] * t0
            NavToScreen(X0 + ca * a - sa * b, Y0 + sa * a + ca * b, D, x, y)
            NumPut(Round(x - u), buf, i, "Short"), NumPut(Round(y - v), buf, i + 2, "Short")
            NumPut(hz ? 0 : 1, buf, i + 4, "Short"), NumPut(hz ? 1 : 0, buf, i + 6, "Short")
            NumPut(hz ? 0 : w, buf, i + 8, "Short"), NumPut(hz ? w : 0, buf, i + 10, "Short")
            i += 12
        }
    }
}

; copies part of the screen as 8-bit brightness: {x, y, w, h, g}
NavGrab(x, y, w, h) {
    static gray, size := 0
    x := Round(x), y := Round(y), w := Round(w), h := Round(h)
    if (x < 0)
        w += x, x := 0
    if (y < 0)
        h += y, y := 0
    w := Min(w, A_ScreenWidth - x), h := Min(h, A_ScreenHeight - y)
    if (w < 20 || h < 20)
        return ""
    if (w * h > size)
        size := w * h, VarSetCapacity(gray, size, 0)
    hdcS := ScrDC(), hdcM := DllCall("CreateCompatibleDC", "Ptr", hdcS, "Ptr")
    VarSetCapacity(bi, 40, 0), bits := 0
    NumPut(40, bi, 0, "UInt"), NumPut(w, bi, 4, "Int"), NumPut(-h, bi, 8, "Int"), NumPut(1, bi, 12, "UShort"), NumPut(32, bi, 14, "UShort")
    hbm := DllCall("CreateDIBSection", "Ptr", hdcM, "Ptr", &bi, "UInt", 0, "Ptr*", bits, "Ptr", 0, "UInt", 0, "Ptr")
    obm := DllCall("SelectObject", "Ptr", hdcM, "Ptr", hbm, "Ptr")
    DllCall("BitBlt", "Ptr", hdcM, "Int", 0, "Int", 0, "Int", w, "Int", h, "Ptr", hdcS, "Int", x, "Int", y, "UInt", 0x00CC0020)
    if (bits)
        DllCall(NavCode(), "Int", 0, "Ptr", bits, "Ptr", &gray, "Int", w, "Int", h, "Ptr", 0, "Int", 0, "Ptr", 0, "Ptr", 0, "Cdecl Int")
    DllCall("SelectObject", "Ptr", hdcM, "Ptr", obm), DllCall("DeleteObject", "Ptr", hbm)
    DllCall("DeleteDC", "Ptr", hdcM), ScrFree(hdcS)
    return bits ? {x: x, y: y, w: w, h: h, g: &gray} : ""
}

; slides the outline over a window of screen offsets; returns the score (share of the outline seen, 0-1000)
NavMatch(img, ByRef outline, u0, u1, v0, v1, step, ByRef u, ByRef v, ByRef sum, inner := 0) {
    ox := A_ScreenWidth / 2 - img.x, oy := A_ScreenHeight / 2 - img.y
    VarSetCapacity(win, 28, 0), VarSetCapacity(out, 16, 0)
    for i, n in [Round(u0 + ox), Round(u1 + ox), Round(v0 + oy), Round(v1 + oy), step, 6, inner]
        NumPut(n, win, (i - 1) * 4, "Int")
    ok := DllCall(NavCode(), "Int", 1, "Ptr", 0, "Ptr", img.g, "Int", img.w, "Int", img.h, "Ptr", &outline, "Int", 56, "Ptr", &win, "Ptr", &out, "Cdecl Int")
    u := NumGet(out, 0, "Int") - ox, v := NumGet(out, 4, "Int") - oy, sum := NumGet(out, 12, "Int")
    return ok ? NumGet(out, 8, "Int") : 0
}

; First look, standing somewhere on the square: finds its place, size (zoom) and slant.
; Returns {side, ang, D, x, y, u, v, score} (x, y = where the player is on the map) or "".
; inner = 1: snow. Bright snow right next to the white outline hides it, so there the outline only has to be
; brighter than the dark inside of the square; that needs a nearly perfect match to count.
NavFindSquare() {
    S := NavFindSquare_(0)
    if (IsObject(S) && S.score >= 900)
        return S
    q := NavFindSquare_(1)
    return IsObject(q) ? q : S
}

; the same for a view that is turned up to 45 degrees too far or not far enough (zoomed out all the way)
NavFindWide() {
    global NavZf
    NavZf := 1, k := A_ScreenHeight / 1440, best := {t: 0}
    img := NavGrab(A_ScreenWidth / 2 - 190 * k, A_ScreenHeight / 2 - 190 * k, 380 * k, 380 * k)
    if (!IsObject(img))
        return ""
    Loop, 53
    {
        ang := -0.78 + 0.03 * (A_Index - 1)
        Loop, 4
        {
            side := (55 + 2 * A_Index) * k
            NavOutline(ol, side, ang, 0, 0)
            sc := NavMatch(img, ol, -37 * k, 37 * k, -37 * k, 37 * k, 2, u, v, sm)
            if (sc * 10 + sm > best.t)
                best := {t: sc * 10 + sm, side: side, ang: ang, u: u, v: v, score: sc}
        }
    }
    return (best.t && best.score >= 750) ? best : ""
}

NavFindSquare_(inner) {
    global NavZf
    NavZf := 1, k := A_ScreenHeight / 1440
    img := NavGrab(A_ScreenWidth / 2 - 190 * k, A_ScreenHeight / 2 - 190 * k, 380 * k, 380 * k)
    if (!IsObject(img))
        return ""
    best := {t: 0}
    Loop, 40                                            ; size 44 ... 142 px (on a 1440p screen)
    {
        side := (41.5 + 2.5 * A_Index) * k, rr := side * 0.62
        Loop, 6
        {
            ang := -0.12 + 0.03 * A_Index
            NavOutline(ol, side, ang, 0, 0)
            sc := NavMatch(img, ol, -rr, rr, -rr, rr, 2, u, v, sm, inner)
            if (sc * 10 + sm > best.t)
                best := {t: sc * 10 + sm, side: side, ang: ang, u: u, v: v, score: sc}
        }
    }
    if (!best.t)
        return ""
    b0 := best
    Loop, 9                                             ; fine tuning
    {
        side := b0.side + (A_Index - 5) * 0.6 * k
        Loop, 7
        {
            ang := b0.ang + (A_Index - 4) * 0.01
            NavOutline(ol, side, ang, b0.u, b0.v)
            sc := NavMatch(img, ol, b0.u - 4, b0.u + 4, b0.v - 4, b0.v + 4, 1, u, v, sm, inner)
            if (sc * 10 + sm > best.t)
                best := {t: sc * 10 + sm, side: side, ang: ang, u: u, v: v, score: sc}
        }
    }
    if (best.score < (inner ? 900 : 680))
        return ""
    best.inner := inner
    if (inner)                                          ; this way it measures the dark part, slightly smaller
        best.side *= 1.035
    ; zoomed out all the way the square is always 60 px (at 1440p). One look can be off by a pixel, which adds up
    ; to a wrong position far away at the shop, so a near match gets the exact size
    if (Abs(best.side / k - 59.4) < 2.6)
        best.side := 60 * k
    ; between 46 and 57: the same camera distance, but the view is still a bit wide from walking
    best.side0 := (best.side >= 46 * k && best.side < 62 * k) ? 60 * k : best.side
    best.D := NavF() / best.side0, best.ms := best.side, NavZf := best.side / best.side0
    NavPlace(best)
    return best
}

; square on screen -> player on the map
NavPlace(S) {
    NavToGround(S.u, S.v, S.D, X, Y)
    ca := Cos(S.ang), sa := Sin(S.ang)
    S.x := -(ca * X + sa * Y), S.y := -(-sa * X + ca * Y)
}

; Next look while walking: searches "reach" pixels around where the square should be now.
NavTrack(S, reach, ms := 0, full := false) {
    global NavZf
    ox := S.x, oy := S.y, ou := S.u, ov := S.v, os := S.score, oms := S.ms
    k := A_ScreenHeight / 1440
    ca := Cos(S.ang), sa := Sin(S.ang)
    NavToScreen(-(ca * S.x - sa * S.y), -(sa * S.x + ca * S.y), S.D, u, v)
    h := S.side * 0.75 + reach
    img := NavGrab(A_ScreenWidth / 2 + u - h, A_ScreenHeight / 2 + v - h, 2 * h, 2 * h)
    if (!IsObject(img))
        return false
    f := S.inner ? 1 / 1.035 : 1, step := (reach > 30 * k) ? 2 : 1, bt := 0
    NavOutline(ol, S.ms * f, S.ang, u, v)
    sc := NavMatch(img, ol, u - reach, u + reach, v - reach, v + reach, step, nu, nv, sm, S.inner)
    if (sc >= 600)
        bt := sc * 10 + sm, bs := S.ms, bu := nu, bv := nv, bc := sc
    if (sc < 850 || full) {                                     ; the size does not fit any more: look through all of them
        Loop, 10
        {
            s1 := (45 + 1.7 * A_Index) * k * S.side0 / (60 * k)
            NavOutline(ol, s1 * f, S.ang, u, v)
            sc := NavMatch(img, ol, u - reach, u + reach, v - reach, v + reach, 2, nu, nv, sm, S.inner)
            if (sc >= 600 && sc * 10 + sm > bt + 200)
                bt := sc * 10 + sm, bs := s1, bu := nu, bv := nv, bc := sc
        }
    }
    if (!bt)
        return false
    ; a little bigger or smaller than before? Several sizes fit almost equally well: the middle of them is right
    b0 := bs, u0 := bu, v0 := bv, bt := 0, fit := []
    for _, d in [0, -0.8, 0.8, -1.6, 1.6, -2.4, 2.4, -3.2, 3.2] {
        NavOutline(ol, (b0 + d * k) * f, S.ang, u0, v0)
        sc := NavMatch(img, ol, u0 - 3, u0 + 3, v0 - 3, v0 + 3, 1, nu, nv, sm, S.inner)
        fit.Push([sc * 10 + sm, b0 + d * k])
        if (sc * 10 + sm > bt)
            bt := sc * 10 + sm, bu := nu, bv := nv, bc := sc
    }
    sw := 0, sx := 0
    for _, q in fit
        if (q[1] > bt - 260)
            w1 := (q[1] - bt + 260) ** 2, sw += w1, sx += w1 * q[2]
    S.ms := Min(1.04 * S.side0, Max(0.74 * S.side0, sx / sw)), nu := bu, nv := bv, sc := bc
    ; for the position: quick changes at once, single-pixel noise smoothed (matches come out about 1% small)
    m1 := S.ms * 1.01, S.side += (Abs(m1 - S.side) > 1.2 * k ? 0.9 : 0.2) * (m1 - S.side), NavZf := S.side / S.side0
    S.u := nu, S.v := nv, S.score := sc
    NavPlace(S)
    ; a half-hidden square can be mixed up with other bright edges near the shop: a weak match only counts
    ; when it is where the player can really be by now
    if (ms && sc < 850 && Sqrt((S.x - ox) ** 2 + (S.y - oy) ** 2) > 0.08 + ms * 0.0022) {
        S.x := ox, S.y := oy, S.u := ou, S.v := ov, S.score := os, S.ms := oms
        return false
    }
    return true
}

; ---------- backup: following the ground texture ----------
; Remembers a patch of ground ahead of the player (NavGroundKey) and measures how far it has moved on
; screen (NavGroundStep). A new patch is taken after some distance, so errors stay small.
NavGroundKey(S) {
    global NavGK
    static last := 0
    if (IsObject(NavGK) && A_TickCount - last < 90)
        return
    k := A_ScreenHeight / 1440, n := Round(168 * k)
    img := NavGrab(A_ScreenWidth / 2 - n / 2, A_ScreenHeight / 2 - 60 * k - n, n + 2, n + 2)
    if (IsObject(img) && img.w >= n && img.h >= n)
        NavKeep(S, img, img.x, img.y, n), last := A_TickCount
}

; keeps the n x n patch of img whose top-left corner is at screen position sx, sy
NavKeep(S, img, sx, sy, n) {
    global NavGK
    static pic
    VarSetCapacity(pic, n * n + 16, 0), VarSetCapacity(o, 4, 0)
    NumPut(sx - img.x, o, 0, "Short"), NumPut(sy - img.y, o, 2, "Short")
    DllCall(NavCode(), "Int", 3, "Ptr", img.g, "Ptr", &pic, "Int", img.w, "Int", img.h, "Ptr", &o, "Int", n, "Ptr", 0, "Ptr", 0, "Cdecl Int")
    NavGK := {p: &pic, n: n, sx: sx, sy: sy, x: S.x, y: S.y}
}

NavGroundStep(S) {
    global NavGK
    K0 := NavGK
    if (!IsObject(K0))
        return false
    k := A_ScreenHeight / 1440, rr := Round(56 * k), n := K0.n
    img := NavGrab(K0.sx - rr, K0.sy - rr, n + 2 * rr, n + 2 * rr)
    if (!IsObject(img))
        return false
    VarSetCapacity(o, 4, 0), NumPut(K0.sx - img.x, o, 0, "Short"), NumPut(K0.sy - img.y, o, 2, "Short")
    VarSetCapacity(win, 24, 0), VarSetCapacity(out, 16, 0)
    NumPut(-rr, win, 0, "Int"), NumPut(rr, win, 4, "Int"), NumPut(-rr, win, 8, "Int"), NumPut(rr, win, 12, "Int")
    if (!DllCall(NavCode(), "Int", 2, "Ptr", K0.p, "Ptr", img.g, "Int", img.w, "Int", img.h, "Ptr", &o, "Int", n, "Ptr", &win, "Ptr", &out, "Cdecl Int"))
        return false
    mx := NumGet(out, 0, "Int"), my := NumGet(out, 4, "Int"), er := NumGet(out, 8, "Int"), er2 := NumGet(out, 12, "Int")
    if (er * 10 > er2 * 8 && er2 - er < 3)                ; no clear match (plain ground)
        return false
    u := K0.sx + n / 2 - A_ScreenWidth / 2, v := K0.sy + n / 2 - A_ScreenHeight / 2
    NavToGround(u, v, S.D, x0, y0), NavToGround(u + mx, v + my, S.D, x1, y1)
    ca := Cos(S.ang), sa := Sin(S.ang), X := x0 - x1, Y := y0 - y1
    gx := K0.x + ca * X + sa * Y - S.x, gy := K0.y - sa * X + ca * Y - S.y
    if (gx * gx + gy * gy > 0.16)                         ; no player is that fast: an old or wrong patch
        return false
    S.x := K0.x + ca * X + sa * Y, S.y := K0.y - sa * X + ca * Y
    if (Abs(mx) > 24 * k || Abs(my) > 24 * k)
        NavKeep(S, img, K0.sx, K0.sy, n)             ; same picture, so nothing is lost in between
    return true
}

; ---------- walking ----------
; holds exactly these movement keys ("" = none), e.g. "wa"
NavKeys(want) {
    static cur := ""
    if (want == cur)
        return
    EnsureRoblox()
    SetKeyDelay, -1
    for _, k in ["w", "a", "s", "d"] {
        if (InStr(cur, k) && !InStr(want, k))
            Send, {%k% up}
        else if (!InStr(cur, k) && InStr(want, k))
            Send, {%k% down}
    }
    SetKeyDelay, 30, 30
    cur := want
}

; ---------- the "E ..." bubble ----------
; Reads the word next to the E: "view" (the crate shop), "talk" (the NPC next to it) or "" (no bubble).
; E is only ever pressed when this says "view".
NavPrompt() {
    static W := {}, last := 1, hs := 0, turn := 0
    if (hs != A_ScreenHeight)
        W := {}, hs := A_ScreenHeight
    q := A_ScreenHeight / 1440
    img := NavGrab(A_ScreenWidth / 2 - 340 * q, A_ScreenHeight / 2 - 260 * q, 680 * q, 420 * q)
    if (!IsObject(img))
        return ""
    ; the bubble is not the same size on every screen: try the size that fitted last time first,
    ; then a few others, different ones at every look, so one look stays quick
    k0 := 13
    Loop, 6
    {
        z := (A_Index = 1) ? last : Round(0.85 + 0.05 * (turn := Mod(turn + 1, 15)), 2)
        if (!IsObject(W[z]))
            W[z] := [NavWord(1, z), NavWord(2, z)]
        if (NavWordMiss(img, W[z][1]) <= 6 && NavWordMiss(img, W[z][2]) > 9) {
            last := z
            return "view"
        }
        if (NavWordMiss(img, W[z][2]) <= 6 && k0 > 6)
            k0 := 6, zt := z
    }
    if (k0 <= 6) {
        last := zt
        return "talk"
    }
    return ""
}

; how many of the 60 white or 60 dark check points of the word are wrong, at the best place (10 = not there)
NavWordMiss(img, W) {
    VarSetCapacity(win, 24, 0), VarSetCapacity(out, 16, 0)
    for i, n in [0, img.w - 1, 0, img.h - 1, 9, 2]          ; every 2nd pixel is enough, the check points sit well inside the letters
        NumPut(n, win, (i - 1) * 4, "Int")
    ok := DllCall(NavCode(), "Int", 4, "Ptr", 0, "Ptr", img.g, "Int", img.w, "Int", img.h, "Ptr", W.GetAddress("p"), "Int", 120, "Ptr", &win, "Ptr", &out, "Cdecl Int")
    return ok ? NumGet(out, 8, "Int") : 10
}

; check points of the word (x, y from its middle at 1440p, 1 = white / 0 = dark), scaled to this screen
NavWord(which, z) {
    if (which = 3) {                                ; PRESENTS
        s := "56,6,1 -73,24,0 -124,-14,1 134,-24,0 -38,13,1 37,27,0 124,8,1 -134,-24,0 7,-14,1 -17,-24,0 -78,-14,1 72,-24,0 91,-14,1 103,27,0 24,13,1 -125,27,0 -23,-13,1 -21,27,0 -91,1"
        s .= "3,1 -84,-24,0 -9,12,1 28,-22,0 83,13,1 70,12,0 -122,13,1 134,11,0 -50,-14,1 -51,-23,0 38,-14,1 -100,7,0 115,-14,1 103,-21,0 -103,-6,1 8,22,0 -57,5,1 -47,22,0 59,-14,1 -13"
        s .= "3,2,0 103,10,1 94,3,0 -75,4,1 -109,-23,0 8,4,1 50,-17,0 39,4,1 6,-24,0 75,-13,1 -94,27,0 22,-14,1 57,27,0 -43,-1,1 83,27,0 -89,-2,1 123,27,0 103,-6,1 131,-7,0 -9,-11,1 -3"
        s .= "4,-22,0 -24,11,1 -68,-20,0 83,-1,1 -110,20,0 -115,1,1 72,-4,0 21,0,1 88,-24,0 -18,-1,1 118,-24,0 114,0,1 -7,21,0 -91,-14,1 23,22,0 -112,-14,1 48,16,0 114,14,1 -134,16,0 -"
        s .= "70,-6,1 93,17,0 -39,-14,1 -33,21,0 -49,13,1 -60,27,0 45,-5,1 70,26,0 -57,-6,1 -134,-11,0 13,13,1 40,-24,0 58,-4,1 -96,-22,0 -8,2,1 -121,-24,0 -124,-4,1 60,-24,0 -71,13,1 "
        s .= "-5,-20,0 6,-5,1 134,23,0 38,13,1 -84,21,0 83,-10,1 17,-23,0 -26,-5,1 113,23,0 -124,5,1 -113,10,0 107,-13,1 -99,18,0 60,13,1 47,26,0 -57,13,1 93,27,0 -51,-1,1 126,-19,0 -8"
        s .= "2,1,1 -104,27,0 -17,14,1 0,27,0 -91,5,1 132,2,0"
    } else if (which = 4) {                                ; UNLOCK
        s := "-96,10,1 -88,-21,0 97,15,1 109,29,0 4,-5,1 18,-25,0 55,-15,1 -33,29,0 -45,7,1 80,-25,0 -74,-14,1 47,29,0 53,16,1 -108,29,0 -24,-15,1 -35,-24,0 95,-14,1 7,23,0 -17,15,1 -7"
        s .= "0,18,0 26,12,1 109,-6,0 76,2,1 53,-5,0 -98,-14,1 -8,-6,0 26,-10,1 78,25,0 -75,8,1 -108,0,0 42,0,1 -62,-25,0 -56,-9,1 17,0,0 8,13,1 41,-25,0 77,-15,1 -86,2,0 -60,15,1 101,"
        s .= "-25,0 -40,-12,1 -108,-25,0 -26,1,1 -87,29,0 78,15,1 -13,26,0 64,9,1 27,26,0 89,5,1 -15,-25,0 13,-14,1 -50,17,0 -85,16,1 60,-23,0 -61,2,1 106,11,0 -97,-2,1 2,-20,0 64,-8,1"
        s .= " -49,-16,0 29,1,1 62,24,0 44,-11,1 94,25,0 -77,-3,1 -59,29,0 43,11,1 -104,15,0 -6,14,1 97,0,0 88,-6,1 -75,-23,0 -38,-1,1 -46,29,0 -38,15,1 30,-19,0 -26,11,1 38,20,0 17,16"
        s .= ",1 -13,5,0 -51,-1,1 -107,-13,0 6,4,1 -75,29,0 79,-6,1 -86,-10,0 -22,-7,1 -97,24,0 83,0,1 52,6,0 -61,-14,1 109,-17,0 20,-14,1 -2,29,0 -38,6,1 16,29,0 79,8,1 90,-22,0 8,-10"
        s .= ",1 -8,-17,0 -61,-5,1 -24,24,0 -22,6,1 -98,-23,0 93,10,1 70,-21,0 -79,13,1 -25,-25,0 59,13,1 -45,-25,0 -95,-8,1 86,20,0 40,-6,1 51,-25,0 -59,8,1 36,29,0 -91,14,1 107,20,0 "
        s .= "-98,4,1 70,29,0"
    } else if (which = 5) {                                ; OPEN
        s := "-97,5,1 76,28,0 98,-29,1 -103,-19,0 5,12,1 -20,29,0 -44,-16,1 100,-35,0 71,16,1 26,-20,0 -39,30,1 -46,-21,0 45,-16,1 -77,30,0 -80,-30,1 28,27,0 -65,10,1 64,-21,0 15,-16,1"
        s .= " 104,3,0 -15,-10,1 -8,-6,0 94,-1,1 -50,12,0 45,11,1 -75,-35,0 71,-14,1 -103,13,0 -20,14,1 -48,43,0 -42,7,1 56,7,0 -66,-13,1 -72,-6,0 -97,-17,1 15,5,0 28,0,1 102,28,0 -82,"
        s .= "16,1 87,-14,0 98,16,1 4,26,0 22,16,1 -31,-2,0 2,-5,1 51,29,0 77,1,1 82,7,0 -29,-15,1 -24,-22,0 92,-16,1 37,-2,0 51,-3,1 6,-19,0 -67,-27,1 45,-21,0 -59,-2,1 -10,13,0 15,-1"
        s .= ",1 104,-18,0 -13,3,1 -54,-5,0 -91,-6,1 -92,-32,0 -45,19,1 40,15,0 58,-13,1 -34,20,0 -39,-5,1 -82,-19,0 27,-12,1 -93,26,0 -32,14,1 -84,5,0 -91,-26,1 -65,19,0 -91,13,1 -60,"
        s .= "-29,0 -72,16,1 -104,-3,0 98,-9,1 -33,38,0 6,3,1 -51,28,0 13,16,1 86,-29,0 -61,-20,1 64,-6,0 7,-12,1 89,21,0 29,11,1 65,18,0 -67,1,1 17,-9,0 71,-5,1 16,22,0 71,7,1 -86,-7,"
        s .= "0 92,10,1 104,16,0 -19,-3,1 -13,-17,0 45,3,1 27,6,0 92,-24,1 76,-18,0 -21,-15,1 -35,-18,0 45,-8,1 93,5,0 51,16,1 40,27,0 -36,-12,1 82,-4,0 -59,-10,1 -27,8,0 -98,-9,1 34,-"
        s .= "13,0 -45,0,1 0,16,0"
    } else if (which = 6) {                                ; THANKS
        s := "-18,20,1 -53,14,0 143,-23,1 149,-25,0 -143,-23,1 56,36,0 56,-25,1 -149,-26,0 -89,24,1 -119,36,0 98,22,1 10,-15,0 35,23,1 121,34,0 -92,-25,1 85,-15,0 143,23,1 -91,-30,0 -1"
        s .= "28,15,1 -1,36,0 -59,-2,1 48,-30,0 7,-10,1 -29,-16,0 111,-10,1 -115,-1,0 66,8,1 -82,36,0 -28,-11,1 149,11,0 33,-4,1 88,21,0 -120,-10,1 41,4,0 8,17,1 116,0,0 -62,24,1 -32,3"
        s .= "7,0 -85,-1,1 -64,-15,0 121,12,1 -8,8,0 -41,13,1 27,29,0 141,0,1 -120,-29,0 79,-10,1 -80,8,0 95,2,1 146,36,0 78,24,1 -134,16,0 55,24,1 62,-8,0 52,-6,1 15,9,0 -14,1,1 -30,1"
        s .= "4,0 -110,-24,1 -59,36,0 -127,-24,1 -137,-7,0 -42,-4,1 -98,21,0 -72,-10,1 31,-15,0 51,9,1 62,16,0 -28,6,1 132,-13,0 113,24,1 129,15,0 2,4,1 101,36,0 29,10,1 -98,-11,0 -32,"
        s .= "24,1 78,4,0 108,7,1 105,-16,0 -128,1,1 107,17,0 21,-10,1 76,36,0 -65,10,1 -48,-5,0 -92,11,1 44,22,0 -85,-14,1 -12,-10,0 137,-12,1 149,-7,0 69,-4,1 -17,28,0 100,-8,1 -115,"
        s .= "17,0 -122,24,1 -70,22,0 -120,8,1 -80,-18,0 120,-5,1 63,-24,0 51,-16,1 -98,5,0 72,16,1 -45,28,0 -19,10,1 134,-29,0 -19,-8,1 -134,32,0 -135,-18,1 -26,-1,0 -118,-19,1 12,28,"
        s .= "0 -92,-8,1 45,-11,0 57,2,1 -135,-29,0 137,16,1 -4,22,0"
    } else if (which = 1) {
        s := "-20,13,1 63,8,0 56,-14,1 -62,-21,0 -55,-14,1 -7,26,0 13,-14,1 -55,26,0 33,14,1 -11,-21,0 -17,-14,1 34,-21,0 -47,12,1 30,25,0 7,13,1 -29,6,0 -36,-6,1 65,-21,0 52,6,1 -62,3"
        s .= ",0 29,-4,1 -39,-21,0 -2,-3,1 52,26,0 14,0,1 -34,26,0 -51,-1,1 11,24,0 -20,-1,1 65,-6,0 42,-5,1 48,-21,0 -5,9,1 65,22,0 1,-14,1 -21,24,0 -38,5,1 41,18,0 26,-14,1 -62,16,0 "
        s .= "36,4,1 -29,17,0 54,-4,1 -45,24,0 -32,-14,1 -62,-7,0 49,14,1 21,21,0 15,14,1 41,-15,0 6,0,1 2,25,0 -17,6,1 -48,-21,0 45,4,1 -43,-13,0 -5,-10,1 39,26,0 29,5,1 -54,18,0 -40,"
        s .= "13,1 -57,9,0 0,14,1 60,16,0 -52,-8,1 -14,22,0 -20,-8,1 -62,24,0 -48,5,1 64,1,0 7,-13,1 65,-14,0 -4,3,1 59,26,0 -43,8,1 46,22,0 -36,0,1 -28,24,0 40,0,1 17,26,0 47,9,1 40,-"
        s .= "21,0 27,-9,1 -34,20,0 53,-9,1 24,26,0 51,1,1 -31,12,0 34,9,1 65,13,0 1,1,1 57,21,0 -34,-10,1 -39,24,0 -17,-5,1 -61,-2,0 30,11,1 -62,10,0 52,11,1 -50,23,0 -4,-14,1 -44,-18"
        s .= ",0 28,0,1 -57,14,0 -39,9,1 -59,20,0 -4,13,1 36,22,0 -2,-7,1 44,-19,0 10,0,1 36,-17,0 -17,2,1 -9,22,0 -20,9,1 26,22,0 11,13,1 -3,24,0 -20,-12,1 -17,26,0"
    } else {
        s := "12,13,1 22,24,0 -58,-14,1 -65,-20,0 54,-14,1 65,-20,0 -29,14,1 -34,27,0 -16,-14,1 -8,-20,0 55,14,1 65,27,0 9,-12,1 28,-19,0 35,1,1 -65,14,0 -9,6,1 -33,-4,0 -37,-12,1 -6,2"
        s .= "5,0 -48,6,1 58,3,0 -25,-1,1 18,1,0 38,-14,1 44,21,0 6,1,1 46,-20,0 38,14,1 -52,27,0 25,13,1 -57,-2,0 47,4,1 -27,-20,0 -48,-7,1 -21,18,0 -12,-4,1 -3,-6,0 -20,8,1 8,27,0 47"
        s .= ",-6,1 -65,27,0 -5,14,1 18,-12,0 -46,14,1 65,-7,0 -22,-9,1 34,27,0 -45,-14,1 65,12,0 35,-7,1 54,26,0 -27,6,1 -43,22,0 6,9,1 -16,27,0 42,-1,1 26,-6,0 6,-6,1 -65,4,0 -45,-1,"
        s .= "1 -56,18,0 38,7,1 -57,9,0 51,9,1 -25,27,0 -52,-12,1 -65,-6,0 18,14,1 -36,4,0 -14,-9,1 26,4,0 -14,8,1 16,-20,0 -11,1,1 -3,-14,0 7,14,1 2,22,0 50,-10,1 -13,20,0 9,5,1 65,1,"
        s .= "0 37,-3,1 15,25,0 -7,10,1 58,-4,0 9,-3,1 65,20,0 -45,9,1 25,-13,0 35,10,1 -62,21,0 -41,-13,1 41,27,0 -20,-13,1 30,22,0 -23,-5,1 -1,-20,0 46,-2,1 19,-6,0 39,2,1 -58,26,0 -"
        s .= "28,10,1 48,27,0 -48,-11,1 22,-20,0 35,-11,1 65,-14,0 -48,2,1 -37,22,0 6,-14,1 60,24,0 -18,-10,1 -46,27,0 6,-10,1 -40,27,0 -45,-9,1 27,27,0 38,-9,1 62,7,0"
    }
    q := A_ScreenHeight / 1440 * z, o := {}, i := 0
    VarSetCapacity(b, 720, 0)
    for _, e in StrSplit(s, " ") {
        c := StrSplit(e, ",")
        NumPut(Round(c[1] * q), b, i, "Short"), NumPut(Round(c[2] * q), b, i + 2, "Short"), NumPut(c[3], b, i + 4, "Short")
        i += 6
    }
    o.SetCapacity("p", 720)
    DllCall("RtlMoveMemory", "Ptr", o.GetAddress("p"), "Ptr", &b, "Ptr", 720)
    return o
}

; standing still with "E VIEW" on screen: looks once more, presses E and waits for the crate menu
NavPressView(logFile) {
    global stopRequested
    Loop, 3
    {
        Sleep, 70                                       ; (it has stopped now: the bubble can not change any more)
        if (IsObject(ShopFindX()))
            return true
        if (NavPrompt() != "view")
            return false
        KeySend("e")
        NavLog(logFile, "E VIEW is there - pressed E")
        t0 := A_TickCount
        while (A_TickCount - t0 < 1300) {
            if (stopRequested)
                return false
            Sleep, 80
            if (IsObject(ShopFindX()))
                return true
        }
    }
    return false
}

; best of the 8 walking directions towards dx, dy (map) that does not lead into a no-go zone
NavDir(S, dx, dy, ahead := 0.1) {
    static dirs := [["w", 0, 1], ["wd", 0.7071, 0.7071], ["d", 1, 0], ["sd", 0.7071, -0.7071], ["s", 0, -1], ["sa", -0.7071, -0.7071], ["a", -1, 0], ["wa", -0.7071, 0.7071]]
    len := Sqrt(dx * dx + dy * dy)
    if (len < 0.001)
        return ""
    ca := Cos(S.ang), sa := Sin(S.ang), best := "", bv := 0.3
    here := NavForbidden(S.x, S.y, 0)
    for _, q in dirs {
        mx := ca * q[2] + sa * q[3], my := -sa * q[2] + ca * q[3]       ; key direction -> map direction
        v := (mx * dx + my * dy) / len
        if (v > bv && (here || !(NavForbidden(S.x + mx * ahead, S.y + my * ahead) || NavForbidden(S.x + mx * ahead / 2, S.y + my * ahead / 2))))
            bv := v, best := q[1]
    }
    return best
}

; Walks the route. Returns "ok" or what went wrong. Everything goes to logFile.
NavWalk(logFile) {
    global stopRequested, NavGK, paused, running, PlayerName
    P := NavRoute(), G := NavGoal(), n := P.Length(), NavGK := ""
    NavKeys("")
    S := "", t0 := A_TickCount
    while (!IsObject(S) && A_TickCount - t0 < 8000) {
        if (stopRequested)
            return "stopped"
        S := NavFindSquare()
        if (!IsObject(S)) {
            if (IsObject(ShopFindX()))                  ; the crate menu is (still) open: it hides everything
                return "the crate menu was open"
            Sleep, 300
        }
    }
    if (!IsObject(S)) {
        try CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, A_ScriptDir "\debug_nosquare.png", (A_ScreenHeight > 1100) ? 0.5 : 1)
        return "could not find the white spawn square around the player"
    }
    NavLog(logFile, "square found: " Round(S.score / 10) "% of its outline" (S.inner ? " (bright ground)" : "") ", size " Round(S.side, 1) " px, slant " Round(S.ang * 57.3, 1) " deg, player at " Round(S.x, 2) ", " Round(S.y, 2))
    seg := 1, t0 := A_TickCount, seenT := t0, speed := 0, keys := "", keyT := t0
    markX := S.x, markY := S.y, markT := t0, tries := 0, logT := 0, spX := S.x, spY := S.y, spT := t0, byGround := false
    res := "", dGoal := 99, lookT := 0, opened := false, talkSeen := false, arrived := false, fails := 0, wide := false
    far := 0, farT := t0, cum := [0], onRoute := true
    Loop, % n - 1
        cum.Push(cum[A_Index] + Sqrt((P[A_Index + 1][1] - P[A_Index][1]) ** 2 + (P[A_Index + 1][2] - P[A_Index][2]) ** 2))
    spots := [[-2.72, 6.00], [-2.92, 6.40], [-2.70, 6.20]], endR := 0.1      ; places along the counter to try when E VIEW does not show
    while (res = "") {
        if (stopRequested) {
            res := "stopped"
            break
        }
        if (paused) {
            NavKeys(""), keys := "", hold := A_TickCount
            while (paused && !stopRequested)
                Sleep, 50
            hold := A_TickCount - hold, t0 += hold, seenT += hold, markT += hold, spT += hold, farT += hold
            continue
        }
        now := A_TickCount
        if (now - t0 > 60000) {
            res := "took longer than 60 seconds"
            break
        }
        ; --- where am I ---
        reach := (wide ? 90 : Min(90, 22 + (now - seenT) * 0.12)) * A_ScreenHeight / 1440
        if (NavTrack(S, reach, wide ? 0 : Max(1, now - seenT), wide)) {
            seenT := A_TickCount, byGround := false, wide := false
            NavGroundKey(S)
        } else if (NavGroundStep(S)) {              ; square hidden or off screen: follow the ground instead
            seenT := A_TickCount
            if (!byGround)
                NavLog(logFile, "spawn square out of view at " Round(S.x, 2) ", " Round(S.y, 2) " - following the ground texture")
            byGround := true, S.score := 0
        } else {
            if (now - seenT > 350)
                NavKeys(""), keys := ""
            if (running && PlayerName != "" && now - seenT > 350 && CutsceneUp()) {
                hold := A_TickCount                     ; a rare block cutscene hides the map: read it and wait
                while (!stopRequested && A_TickCount - hold < 30000 && CutsceneUp())
                    ShopWait(400)
                hold := A_TickCount - hold, t0 += hold, seenT += hold, markT += hold, spT += hold
                continue
            }
            if (now - seenT > 1500 && Sqrt((G[1] - S.x) ** 2 + (G[2] - S.y) ** 2) < 0.6) {
                NavLog(logFile, "map out of view, but next to the shop already")
                res := "ok"
                break
            }
            if (now - seenT > 4000) {
                res := "lost sight of the spawn square at " Round(S.x, 2) ", " Round(S.y, 2)
                break
            }
            Sleep, 20
            markT := now, farT := now
            continue
        }
        ; --- where on the route: nearest point from here on, never backwards ---
        bd := 99, bi := seg, bt := 0
        i := seg
        while (i < n && i <= seg + 2) {
            a := P[i], b := P[i + 1], ex := b[1] - a[1], ey := b[2] - a[2]
            t := ((S.x - a[1]) * ex + (S.y - a[2]) * ey) / (ex * ex + ey * ey), t := (t < 0) ? 0 : ((t > 1) ? 1 : t)
            d := Sqrt((S.x - a[1] - ex * t) ** 2 + (S.y - a[2] - ey * t) ** 2)
            if (d < bd - 0.001)
                bd := d, bi := i, bt := t
            i++
        }
        if (bi > seg && bd < 0.2)
            seg := bi
        else if (bi > seg)
            bi := seg, a := P[seg], b := P[seg + 1], ex := b[1] - a[1], ey := b[2] - a[2], t := ((S.x - a[1]) * ex + (S.y - a[2]) * ey) / (ex * ex + ey * ey), bt := (t < 0) ? 0 : ((t > 1) ? 1 : t)
        ; --- aim a little ahead of that point ---
        left := (bd > 0.25) ? 0.05 : 0.13 + Min(0.1, speed * 45), i := bi, t := bt
        Loop
        {
            a := P[i], b := P[i + 1], ex := b[1] - a[1], ey := b[2] - a[2], l := Sqrt(ex * ex + ey * ey)
            if (left <= l * (1 - t) || i = n - 1) {
                t := Min(1, t + left / l)
                break
            }
            left -= l * (1 - t), i++, t := 0
        }
        ax := a[1] + ex * t, ay := a[2] + ey * t
        E := P[n], dEnd := Sqrt((E[1] - S.x) ** 2 + (E[2] - S.y) ** 2), dGoal := Sqrt((G[1] - S.x) ** 2 + (G[2] - S.y) ** 2)
        if (now - logT > 400) {
            logT := now
            NavLog(logFile, Round((now - t0) / 1000, 1) "s  at " Round(S.x, 2) ", " Round(S.y, 2) "  off route " Round(bd, 2) "  keys " (keys = "" ? "-" : keys) (byGround ? "  by ground" : "  seen " Round(S.score / 10) "%"))
        }
        ; --- close to the shop: E is only pressed when the bubble says VIEW ---
        if (dGoal < 1.4 && now - lookT > 40 && fails < 4) {
            lookT := now, pr := NavPrompt()
            if (pr = "view") {
                NavKeys(""), keys := "", NavGK := "", wide := true
                if (NavPressView(logFile)) {
                    opened := true, res := "ok"
                    break
                }
                fails++, markT := A_TickCount, seenT := markT
                continue
            }
            if (pr = "talk" && !talkSeen)
                talkSeen := true, NavLog(logFile, "E TALK is there at " Round(S.x, 2) ", " Round(S.y, 2) " - not pressing it")
        }
        if (arrived || dEnd < endR || (bi = n - 1 && bt > 0.97)) {       ; at the counter: never any further
            NavKeys(""), keys := "", arrived := false, t1 := A_TickCount, pr := ""
            while (pr != "view" && A_TickCount - t1 < 700 && !stopRequested) {      ; the bubble needs a moment to show
                Sleep, 15
                NavTrack(S, 40 * A_ScreenHeight / 1440)         ; the view narrows again now: keep up with it
                pr := NavPrompt()
            }
            NavGK := "", wide := true
            if (pr = "view" && fails < 4) {
                lookT := 0, seenT := A_TickCount
                continue
            }
            to := ""
            while (spots.Length() && !IsObject(to)) {
                to := spots.RemoveAt(1)
                if (Sqrt((to[1] - S.x) ** 2 + (to[2] - S.y) ** 2) < 0.08)
                    to := ""
            }
            if (!IsObject(to)) {
                res := "ok"
                break
            }
            NavLog(logFile, "no E VIEW at " Round(S.x, 2) ", " Round(S.y, 2) (pr = "talk" ? " (E TALK instead)" : "") " - trying " to[1] ", " to[2])
            NavTrack(S, 90 * A_ScreenHeight / 1440, 0, true)
            P := [[S.x, S.y], to], n := 2, seg := 1, endR := 0.07, onRoute := false
            markT := A_TickCount, seenT := markT, markX := S.x, markY := S.y
            continue
        }
        ; --- stuck? (a player or a lamp in the way) ---
        ; pushed back again and again: moving, but not getting any further
        if (onRoute) {
            w := cum[bi] + bt * (cum[bi + 1] - cum[bi])
            if (w > far + 0.08)
                far := w, farT := now
            else if (now - farT > 3500 && dGoal >= 0.7 && keys != "")
                markX := S.x, markY := S.y, markT := now - 9999
        }
        if (Sqrt((S.x - markX) ** 2 + (S.y - markY) ** 2) > 0.08)
            markX := S.x, markY := S.y, markT := now
        else if (now - markT > 600 && keys != "") {
            if (dGoal < 0.7) {                         ; against the counter
                arrived := true
                continue
            }
            tries++
            NavLog(logFile, "blocked at " Round(S.x, 2) ", " Round(S.y, 2) " - jumping (try " tries ")")
            if (tries > 6) {
                res := "blocked at " Round(S.x, 2) ", " Round(S.y, 2)
                break
            }
            farT := now
            if (S.y > 1.75 && S.y < 3.6 && dGoal > 2) {     ; on the bridge: a step aside would be a fall, so back a bit and jump
                if (tries > 1) {
                    NavKeys("s")
                    Sleep, 220
                    NavKeys("w")
                    Sleep, 120
                }
                Send, {Space down}
                Sleep, 60
                Send, {Space up}
                markT := A_TickCount, farT := markT, markX := S.x, markY := S.y
                continue
            }
            Send, {Space down}
            Sleep, 60
            Send, {Space up}
            nearL := ""
            for _, lp in NavLamps()
                if ((S.x - lp[1]) ** 2 + (S.y - lp[2]) ** 2 < 0.04)
                    nearL := lp
            if (IsObject(nearL) && Mod(tries, 3)) {     ; a lamp: step away from it
                q := NavDir(S, S.x - nearL[1], S.y - nearL[2])
                if (q != "") {
                    NavKeys(q)
                    Sleep, 130
                }
            } else if (tries > 1) {                     ; something else: step aside, left and right in turn
                q := NavDir(S, Mod(tries, 2) ? -(ay - S.y) : (ay - S.y), Mod(tries, 2) ? (ax - S.x) : -(ax - S.x))
                if (q != "") {
                    NavKeys(q)
                    Sleep, 250
                }
            }
            markT := A_TickCount
        }
        ; --- walk ---
        ahead := 0.06 + speed * 70
        keys := NavDir(S, ax - S.x, ay - S.y, ahead)
        if (keys = "")
            keys := NavDir(S, P[bi + 1][1] - S.x, P[bi + 1][2] - S.y, ahead / 2)
        if (now - spT > 500) {
            v := Sqrt((S.x - spX) ** 2 + (S.y - spY) ** 2) / (now - spT)
            speed := Max(v, speed * 0.9), spX := S.x, spY := S.y, spT := now
        }
        NavKeys(keys)
        Sleep, 12
    }
    NavKeys("")
    if (opened)
        NavLog(logFile, "crate menu open")
    NavLog(logFile, "result: " res "  (at " Round(S.x, 2) ", " Round(S.y, 2) ", " Round((A_TickCount - t0) / 1000, 1) " s)")
    return res
}

NavLog(f, text) {
    try FileAppend, % text "`r`n", %f%
}

; ---------- "Walk to the crate shop" button (Tests tab) ----------
NavTestLabel:
    if (running || NavBusy)
        return
    NavBusy := true, stopRequested := false, restartReq := false, paused := false
    ApplyCapture()
    JS("setButtons", 1, 0)
    navLogF := A_ScriptDir "\BMR_walktest.txt"
    try FileDelete, %navLogF%
    NavLog(navLogF, "BMR walk test  " A_Now "  screen " A_ScreenWidth "x" A_ScreenHeight)
    MoveOutOfTheWay()
    WinActivate, ahk_exe RobloxPlayerBeta.exe
    Sleep, 500
    navRes := "", navOpen := false
    try {
        ResetAndAim(true)
        navRes := NavWalk(navLogF)
    } catch navErr
        navRes := IsObject(navErr) ? "error: " navErr.Message " (line " navErr.Line ")" : navErr
    NavKeys("")
    ReleaseKeys()
    if (navRes = "ok") {
        try navOpen := ShopOpen(navLogF)
        Sleep, 900
    }
    ; a picture of where it ended up, for checking
    try CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, A_ScriptDir "\debug_walk.png", (A_ScreenHeight > 1100) ? 0.5 : 1)
    NavLog(navLogF, (navRes = "ok") ? (navOpen ? "arrived, crate menu open" : "arrived, but the crate menu did not open") : "did not arrive: " navRes)
    JS("toast", (navRes = "ok") ? (navOpen ? "Walk test: the crate shop is open" : "Walk test: arrived, but E VIEW did not show up or did not open the shop") : "Walk test: " navRes, (navRes = "ok") ? 0 : 1)
    NavBusy := false
    RefreshButtons()
return

UI_WalkTest() {
    global running, NavBusy
    if (running || NavBusy)
        return "Stop the macro first"
    SetTimer, NavTestLabel, -10
    return ""
}
; ------------------------------ CRATE SHOP: BUYING CRATES AND CLAIMING WORKERS ------------------------------
; The shop also sells things for Robux, so a click only ever happens on the wide green button in the right
; panel, and only when it is certain what that button is:
;   Buy    = wide green + the blue gem inside it + a crate name that was picked in the Crates tab
;   Claim  = wide green + no gem inside it + the words "Claim" / "Ready" in the panel
; Pink, blue, grey and small green buttons are never clicked.
; Positions are measured at 2560x1440 and scaled by R: the panel and the red X from the right edge,
; the page number from the bottom centre.

ShopTypeList() {
    return ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythical"]
}

WorkerTypeList() {
    return ["Rare", "Epic", "Legendary", "Mythic", "Godly"]
}

LoadShop() {
    global
    local k, v
    IniRead, v, %iniFile%, Shop, worker_msg, 1
    ShopMsg := (v = 0) ? 0 : 1
    for _, k in ShopTypeList() {
        IniRead, v, %iniFile%, Shop, buy_%k%, 0
        ShopBuy[k] := (v = 1) ? 1 : 0
    }
    IniRead, v, %iniFile%, Shop, auto, -1              ; never set: on as soon as a crate is picked
    ShopAuto := (v = -1) ? (ShopPicked() ? 1 : 0) : ((v = 1) ? 1 : 0)
    for _, k in WorkerTypeList() {
        IniRead, v, %iniFile%, Shop, ping_%k%, 0
        WorkerPing[k] := (v = 1) ? 1 : 0
    }
    IniRead, lifeBought, %iniFile%, Stats, bought, 0
    lifeBought += 0
}

UI_SetShop(kind, key, val) {
    global ShopAuto, ShopMsg, ShopBuy, WorkerPing, ShopNextAt, ShopTries, iniFile
    val := val ? 1 : 0
    if (kind = "auto")
        ShopAuto := val, name := "auto"
    else if (kind = "msg")
        ShopMsg := val, name := "worker_msg"
    else if (kind = "buy" && ShopBuy.HasKey(key))
        ShopBuy[key] := val, name := "buy_" key
    else if (kind = "ping" && WorkerPing.HasKey(key))
        WorkerPing[key] := val, name := "ping_" key
    else
        return
    IniWrite, %val%, %iniFile%, Shop, %name%
    if (val && (kind = "auto" || kind = "buy"))      ; a new choice: visit the shop again soon
        ShopNextAt := ShopNextRestock(), ShopTries := 0
}

ShopJson() {
    global ShopAuto, ShopMsg, ShopBuy, WorkerPing
    b := "", p := ""
    for _, k in ShopTypeList()
        b .= (b = "" ? "" : ",") """" k """:" (ShopBuy[k] ? 1 : 0)
    for _, k in WorkerTypeList()
        p .= (p = "" ? "" : ",") """" k """:" (WorkerPing[k] ? 1 : 0)
    return "{""auto"":" (ShopAuto ? 1 : 0) ",""msg"":" (ShopMsg ? 1 : 0) ",""buy"":{" b "},""ping"":{" p "}}"
}

; true when it is time to visit the shop: at every restock (never just because Start was pressed)
ShopDue() {
    global ShopAuto, ShopNow, ShopNextAt
    return ShopAuto && !ShopNow && UnixNow() >= ShopNextAt && ShopPicked()
}

ShopPicked() {
    global ShopBuy
    for _, v in ShopBuy
        if (v)
            return true
    return false
}

; the shop restocks every 10 minutes, exactly at XX:00, XX:10, XX:20 ... (UTC seconds of the next one)
ShopNextRestock() {
    t := UnixNow()
    return t - Mod(t, 600) + 600
}

; one line for the Crates tab: what happens next, or why nothing happens
ShopStatus() {
    global ShopAuto, ShopNow, PresNow, MpNow, ShopNextAt, running, paused
    if (!ShopAuto)
        return "Off: BMR will not go to the shop"
    if (!ShopPicked())
        return "Pick at least one crate below"
    if (!running)
        return "Goes at every restock (XX:X0) while running"
    if (MpNow)
        return "Reading your milestones"
    if (PresNow)
        return "Fetching Santa's present"
    if (ShopNow)
        return "On a shop trip now"
    if (paused)
        return "Paused"
    left := ShopNextAt - UnixNow()
    return (left <= 0) ? "Going to the shop" : "Next trip in " Format("{:d}:{:02d}", left // 60, Mod(left, 60))
}

; one whole trip: reset, walk there, zoom in, open the menu, check all crates, buy, claim, close.
; If it misses the shop or the menu does not open (again), the whole trip is repeated.
ShopTrip() {
    global ShopNow, ShopNextAt, ShopTries, CycleStart, CurBiome, BName, restartReq
    static cut := 0
    logF := A_ScriptDir "\BMR_shop.txt"
    sz := 0
    try FileGetSize, sz, %logF%                       ; (missing on the first trip)
    if (sz > 300000)
        try FileDelete, %logF%
    nextOne := ShopNextRestock(), ShopNow := true, res := "", sum := "", biome0 := CurBiome
    NavLog(logF, "`r`n=== " A_Now "  trip to the crate shop" (ShopTries ? ", retry " ShopTries : "") ", screen " A_ScreenWidth "x" A_ScreenHeight ", biome " BName[CurBiome])
    JS("toast", ShopTries ? "Missed the crate shop - trying again" : "Going to the crate shop")
    try {
        CycleStart := A_TickCount
        ResetAndAim(true)
        res := NavWalk(logF)
        if (res = "stopped")
            throw "stopped"
        if (res = "ok") {
            res := ShopOpen(logF) ? ShopVisit(false, logF, sum) : "missed the shop: E VIEW did not show up or did not open the menu"
        }
    } catch e {
        if (!IsObject(e))
            throw e
        res := "error: " e.Message " (line " e.Line ")"
    } finally {
        ShopNow := false
        NavKeys("")
        ReleaseKeys()
        CycleStart := A_TickCount
    }
    NavLog(logF, "trip result: " res)
    if (res = "ok")
        ShopNextAt := nextOne, ShopTries := 0, cut := 0
    else if ((InStr(res, "interrupted") || CurBiome != biome0 || restartReq) && cut < 6) {
        cut++                                          ; a biome came in between: start over, not a failed try
        DebugLog("crate shop trip " res " - starting the crate check again")
        return
    } else {
        ShopTries++
        DebugLog("crate shop try " ShopTries " failed: " res)
        if (ShopTries >= 3) {                          ; three tries per restock, then back to collecting
            ShopNextAt := nextOne, ShopTries := 0, cut := 0
            JS("toast", "Crate shop: gave up until the next restock", 1)
        }
        return
    }
    JS("toast", "Crate shop: " sum)
}

; brings the camera closer to the player, once, when standing at the shop (the next reset zooms out again).
; Five steps: close, but far from first person, which would lock the mouse.
ShopZoomIn() {
    MouseMove, % A_ScreenWidth // 2, % A_ScreenHeight // 2, 0
    Sleep, 50
    KeySend("{WheelUp 5}")
    Sleep, 600
}

; a wait that still obeys Stop and Pause, and keeps an eye out for rare block cutscenes
ShopWait(ms) {
    global stopRequested, paused, running, PlayerName, RarePend
    static tCut := 0
    endT := A_TickCount + ms
    Loop
    {
        if (stopRequested)
            throw "stopped"
        if (paused) {
            left := endT - A_TickCount
            while (paused && !stopRequested)
                Sleep, 50
            endT := A_TickCount + ((left > 0) ? left : 0)
            continue
        }
        LinkCheck()
        if (running && PlayerName != "" && A_TickCount - tCut > 350) {
            tCut := A_TickCount
            try {
                if (CutsceneUp() || IsObject(RarePend))
                    RareScan()
            }
        }
        left := endT - A_TickCount
        if (left <= 0)
            return
        Sleep, % (left > 40) ? 40 : left
    }
}

; ---------- LOOKING AT THE SHOP ----------
; copies a piece of the screen into buf (4 bytes per pixel)
ShopGrab(x, y, w, h, ByRef buf) {
    x := Round(x), y := Round(y), w := Round(w), h := Round(h)
    w := Min(w, A_ScreenWidth - x), h := Min(h, A_ScreenHeight - y)      ; rounding may put it a pixel over the edge
    if (x < 0 || y < 0 || w < 1 || h < 1)
        return ""
    hdcS := ScrDC(), hdcM := DllCall("CreateCompatibleDC", "Ptr", hdcS, "Ptr")
    VarSetCapacity(bi, 40, 0), bits := 0
    NumPut(40, bi, 0, "UInt"), NumPut(w, bi, 4, "Int"), NumPut(-h, bi, 8, "Int"), NumPut(1, bi, 12, "UShort"), NumPut(32, bi, 14, "UShort")
    hbm := DllCall("CreateDIBSection", "Ptr", hdcM, "Ptr", &bi, "UInt", 0, "Ptr*", bits, "Ptr", 0, "UInt", 0, "Ptr")
    obm := DllCall("SelectObject", "Ptr", hdcM, "Ptr", hbm, "Ptr")
    DllCall("BitBlt", "Ptr", hdcM, "Int", 0, "Int", 0, "Int", w, "Int", h, "Ptr", hdcS, "Int", x, "Int", y, "UInt", 0x00CC0020)
    VarSetCapacity(buf, w * h * 4, 0)
    if (bits)
        DllCall("RtlMoveMemory", "Ptr", &buf, "Ptr", bits, "UPtr", w * h * 4)
    DllCall("SelectObject", "Ptr", hdcM, "Ptr", obm), DllCall("DeleteObject", "Ptr", hbm)
    DllCall("DeleteDC", "Ptr", hdcM), ScrFree(hdcS)
    return bits ? {x: x, y: y, w: w, h: h} : ""
}

; the menu is open when the red X (top right) and the white page arrows (bottom) are there.
; Returns the middle of the X, or "" when the menu is closed.
ShopFindX() {
    global R
    ; page arrows: something white in a small box on at least one side
    arrows := false
    for _, sx in [-168, 168] {
        g := ShopGrab(A_ScreenWidth / 2 + (sx - 14) * R, A_ScreenHeight - 119 * R, 28 * R, 28 * R, buf)
        if (!IsObject(g))
            continue
        white := 0, i := 0, n := g.w * g.h
        while (i < n) {
            c := NumGet(buf, i * 4, "UInt")
            if ((c >> 16 & 255) > 235 && (c >> 8 & 255) > 235 && (c & 255) > 235)
                white++
            i += 3
        }
        if (white * 3 > 0.12 * n)
            arrows := true
    }
    if (!arrows)
        return ""
    g := ShopGrab(A_ScreenWidth - 270 * R, 0, 270 * R, 300 * R, buf)
    if (!IsObject(g))
        return ""
    st := Max(2, Round(5 * R)), x0 := 9999, x1 := -1, y0 := 9999, y1 := -1, cnt := 0, rowN := {}, colN := {}
    y := 0
    while (y < g.h) {
        x := 0
        while (x < g.w) {
            c := NumGet(buf, (y * g.w + x) * 4, "UInt"), cr := c >> 16 & 255, cg := c >> 8 & 255, cb := c & 255
            if (cr > 200 && cg < 125 && cb < 125 && cr - cg > 105 && Abs(cg - cb) < 30)
                rowN[y] := (rowN[y] ? rowN[y] : 0) + 1, colN[x] := (colN[x] ? colN[x] : 0) + 1
            x += st
        }
        y += st
    }
    ; only rows and columns with a good amount of red belong to the button (ignores red scenery specks)
    need := 40 * R / st
    for k, v in rowN
        if (v >= need)
            y0 := Min(y0, k), y1 := Max(y1, k)
    for k, v in colN
        if (v >= need)
            x0 := Min(x0, k), x1 := Max(x1, k)
    bw := x1 - x0, bh := y1 - y0
    if (bw < 95 * R || bw > 165 * R || bh < 85 * R || bh > 165 * R)
        return ""
    return [g.x + Round((x0 + x1) / 2), g.y + Round((y0 + y1) / 2)]
}

; the wide green button in the right panel: {x, y, gem} or "". gem = the blue gem is drawn inside it (a price in gems)
ShopButton() {
    global R
    gx := A_ScreenWidth - 640 * R, gy := A_ScreenHeight / 2 - 60 * R
    g := ShopGrab(gx, gy, 500 * R, 460 * R, buf)
    if (!IsObject(g))
        return ""
    cols := [Round(30 * R), Round(60 * R), Round(435 * R), Round(465 * R)]    ; left and right end of the button
    run0 := -1, by0 := -1, by1 := -1, y := 0
    while (y <= g.h) {
        all := (y < g.h)
        if (all)
            for _, x in cols {
                c := NumGet(buf, (y * g.w + x) * 4, "UInt")
                if (!((c >> 8 & 255) > 145 && (c >> 8 & 255) - (c & 255) > 70 && (c >> 8 & 255) - (c >> 16 & 255) > 25)) {
                    all := false
                    break
                }
            }
        if (all && run0 < 0)
            run0 := y
        else if (!all && run0 >= 0) {
            if (y - run0 > by1 - by0)
                by0 := run0, by1 := y
            run0 := -1
        }
        y++
    }
    bh := by1 - by0
    if (by0 < 0 || bh < 50 * R || bh > 120 * R)
        return ""
    ; gem blue in the middle of the button
    gem := 0, y := by0, st := Max(1, Round(2 * R))
    while (y < by1) {
        x := Round(150 * R)
        while (x < 370 * R) {
            c := NumGet(buf, (y * g.w + x) * 4, "UInt")
            if ((c & 255) > 150 && (c & 255) - (c >> 16 & 255) > 80)
                gem++
            x += st
        }
        y += st
    }
    return {x: Round(A_ScreenWidth - 392 * R), y: g.y + by0 + bh // 2, gem: (gem * st * st > 450 * R * R)}
}

; a grey Buy button: the blue gem of the price is there, but nothing green or bright around it
ShopGreyBuy() {
    global R
    g := ShopGrab(A_ScreenWidth - 610 * R, A_ScreenHeight / 2 + 50 * R, 440 * R, 170 * R, buf)
    if (!IsObject(g))
        return false
    gem := 0, st := Max(1, Round(2 * R)), y := 0
    while (y < g.h) {
        x := Round(120 * R)
        while (x < 330 * R) {
            c := NumGet(buf, (y * g.w + x) * 4, "UInt")
            if ((c & 255) > 150 && (c & 255) - (c >> 16 & 255) > 80)
                gem++
            x += st
        }
        y += st
    }
    return gem * st * st > 450 * R * R
}

; average colour angle of the title letters (0 = red, 90 = green, 220 = blue, 300 = pink), -1 = unclear
ShopHue(x, y, w, h) {
    g := ShopGrab(x, y, w, h, buf)
    if (!IsObject(g))
        return -1
    sx := 0, sy := 0, n := 0, i := 0, tot := g.w * g.h, st := Max(1, tot // 9000)
    while (i < tot) {
        c := NumGet(buf, i * 4, "UInt"), cr := c >> 16 & 255, cg := c >> 8 & 255, cb := c & 255
        mx := Max(cr, cg, cb), mn := Min(cr, cg, cb), i += st
        if (mx < 160 || mx - mn < 22)
            continue
        d := mx - mn
        a := (mx = cr) ? (cg - cb) / d : ((mx = cg) ? 2 + (cb - cr) / d : 4 + (cr - cg) / d)
        a *= 1.0471975512                              ; 60 degrees
        sx += Cos(a), sy += Sin(a), n++
    }
    if (n < 40 || Sqrt(sx * sx + sy * sy) / n < 0.8)
        return -1
    a := DllCall("msvcrt\atan2", "Double", sy, "Double", sx, "Cdecl Double") * 57.29577951
    return Round((a < 0) ? a + 360 : a)
}

; does this title colour fit that crate? (measured from screenshots; Epic from its chat message)
ShopHueFits(crate, hue) {
    static T := {Common: [6, 23], Uncommon: [60, 150], Rare: [190, 245], Epic: [255, 342], Legendary: [23, 60]}
    if (crate = "Mythical")
        return hue >= 342 || hue <= 9
    return hue >= T[crate][1] && hue <= T[crate][2]
}

; crate name from the panel text. The line must end in "Crate": the panel also says "Rare worker".
ShopTitle(words, ByRef hue, ByRef raw) {
    hue := -1, raw := "", L := {}
    for _, wd in words {
        if (!L.HasKey(wd.ln))
            L[wd.ln] := {t: "", x0: 99999, y0: 99999, x1: 0, y1: 0}
        q := L[wd.ln]
        q.t .= wd.t
        q.x0 := Min(q.x0, wd.x), q.y0 := Min(q.y0, wd.y), q.x1 := Max(q.x1, wd.x + wd.w), q.y1 := Max(q.y1, wd.y + wd.h)
    }
    for _, q in L {
        t := Format("{:U}", RegExReplace(StrReplace(StrReplace(q.t, "0", "O"), "1", "l"), "[^A-Za-z]"))
        if (StrLen(t) < 8 || StrLen(t) > 16 || Lev(SubStr(t, -4), "CRATE") > 1)
            continue
        t := SubStr(t, 1, -5), raw := t
        hue := ShopHue(q.x0, q.y0, q.x1 - q.x0, q.y1 - q.y0)
        best := "", bd := 99, tie := false
        for _, k in ShopTypeList() {
            d := Lev(t, Format("{:U}", k))
            if (d < bd)
                bd := d, best := k, tie := false
            else if (d = bd)
                tie := true
        }
        if (hue < 0)                                   ; colour unclear: only a perfect name counts
            return (bd = 0) ? best : ""
        if (ShopHueFits(best, hue) && !tie && bd <= 2)
            return best
        ; perfect name, unexpected colour: fine, except that "Uncommon" with its start cut off reads as "Common"
        if (bd = 0 && !(best = "Common" && ShopHueFits("Uncommon", hue)))
            return best
        return ""
    }
    return ""
}

; the "3/6" at the bottom: page number or ""
ShopPage() {
    global R
    x := A_ScreenWidth / 2 - 95 * R, y := A_ScreenHeight - 145 * R, w := 190 * R, h := 80 * R
    f := A_Temp "\bmr_page.png"
    if (CapturePng(Round(x), Round(y), Round(w), Round(h), f, 1.0 / R, true)) {
        GlyphRarity(f, shapes)                         ; own digit reader first: it is quick and good with short numbers
        if (RegExMatch(shapes, "^\D*([1-6])/6\D*$", m))
            return m1 + 0
    }
    for _, contrast in [false, true] {
        t := OcrRegion(x, y, w, h, 1.0 / R, contrast)
        if (RegExMatch(RegExReplace(t, "\s"), "([1-6])[/|\\Il]6", m))
            return m1 + 0
    }
    return ""
}

; everything about the crate on screen:
; {open, x: [x, y], page, name, state: buy / claim / none, btn, why}
ShopRead() {
    global R
    s := {open: false, x: "", page: "", name: "", state: "none", btn: "", why: "", hue: -1}
    s.x := ShopFindX()
    if (!IsObject(s.x))
        return s
    s.open := true, s.page := ShopPage()
    for _, contrast in [false, true] {
        t := OcrRegion(A_ScreenWidth - 690 * R, A_ScreenHeight / 2 - 345 * R, 605 * R, 750 * R, 0.7 / R, contrast, words)
        s.name := ShopTitle(words, hue, raw), s.hue := hue, s.raw := raw
        if (s.name != "")
            break
    }
    s.btn := ShopButton()
    flat := RegExReplace(t, "\s")
    if (!IsObject(s.btn))
        s.why := (s.name = "") ? "empty or locked slot" : (RegExMatch(flat, "i)skip|luck") ? "still opening" : (ShopGreyBuy() ? "not enough gems, Buy is grey" : "no green Buy button"))
    else if (s.btn.gem) {
        if (RegExMatch(flat, "i)unlock|locked|slot"))
            s.why := "a slot to unlock, not a crate"
        else
            s.state := "buy"
    } else if (RegExMatch(flat, "i)claim|ready") && !RegExMatch(flat, "i)skip"))
        s.state := "claim"
    else
        s.why := "a green button that is not Buy or Claim"
    return s
}

ShopSay(s) {
    return "slot " (s.page ? s.page : "?") ": " (s.name != "" ? s.name " Crate" : "no crate name" (s.raw != "" ? " ('" s.raw "')" : "")) ", " (s.state = "none" ? s.why : s.state) ", colour " s.hue
}

; ---------- USING THE SHOP ----------
; clicks the wide green button after a last look that it is still the same button in the same place
ShopClick(btn) {
    global R
    EnsureRoblox()
    MouseMove, % btn.x, % btn.y - 3, 2
    ShopWait(120)
    MouseMove, % btn.x, % btn.y, 2                      ; a second small move: Roblox needs to see the mouse move
    ShopWait(120)
    b := ShopButton()
    MouseGetPos, mx, my
    if (!IsObject(b) || b.gem != btn.gem || Abs(b.y - btn.y) > 12 * R || Abs(mx - btn.x) > 6 || Abs(my - btn.y) > 6)
        return false
    KeySend("{LButton down}")
    Sleep, 60
    KeySend("{LButton up}")
    ShopWait(150)
    MouseMove, % A_ScreenWidth // 2, % A_ScreenHeight // 2, 2
    return true
}

; presses E until the menu is open
ShopOpen(logF) {
    if (IsObject(ShopFindX())) {                        ; opened on the way already
        ShopWait(700)                                   ; let it finish sliding in
        return true
    }
    Loop, 6
    {
        t0 := A_TickCount
        while (CutsceneUp() && A_TickCount - t0 < 30000)     ; a rare block cutscene: let it finish
            ShopWait(400)
        t0 := A_TickCount, pr := ""
        while (pr != "view" && A_TickCount - t0 < 600) {
            if (IsObject(ShopFindX())) {
                ShopWait(700)
                return true
            }
            ShopWait(60)
            pr := NavPrompt()
        }
        if (pr = "" && A_Index > 1 && ShopReadView(logF)) {      ; the letters look different on this screen: read them with Windows
            KeySend("e")
            t0 := A_TickCount
            while (A_TickCount - t0 < 1500) {
                ShopWait(80)
                if (IsObject(ShopFindX())) {
                    ShopWait(700)
                    return true
                }
            }
        }
        if (pr = "view") {
            if (NavPressView(logF)) {
                ShopWait(700)
                return true
            }
            continue
        }
        ; no E VIEW here: one small step, away from the NPC when that shows E TALK. Never press E for it.
        k := (pr = "talk") ? "s" : ["a", "s", "a", "w", "s", "a"][A_Index]
        NavLog(logF, (pr = "talk" ? "E TALK here" : "no E VIEW here") " - small step (" k ")")
        KeySend("{" k " down}")
        try ShopWait(150)
        finally
            KeySend("{" k " up}")
    }
    try CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, A_ScriptDir "\debug_noview.png", (A_ScreenHeight > 1100) ? 0.5 : 1)
    return false
}

; the bubble read as text: true only when "View" is there and nothing like "Talk", on two looks
ShopReadView(logF) {
    global R
    Loop, 2
    {
        t := Format("{:U}", OcrRegion(A_ScreenWidth / 2 - 340 * R, A_ScreenHeight / 2 - 260 * R, 680 * R, 420 * R, 1, A_Index = 2))
        if (!RegExMatch(t, "(^|[^A-Z])V[I1L|]E[WV]+([^A-Z]|$)") || RegExMatch(t, "TA[L1I|]K|PRESENT|UN[L1I|]OCK")) {
            if (A_Index = 2 || InStr(t, "TALK"))
                NavLog(logF, "read around the player: " SubStr(RegExReplace(t, "\s+", " "), 1, 120))
            return false
        }
        if (NavPrompt() = "talk")
            return false
    }
    NavLog(logF, "read E VIEW with Windows - pressing E")
    return true
}

; closes the menu with its red X, and makes sure that it is really gone: a spawning biome hides the menu for a
; while, but it comes back afterwards. Gone = the normal icons at the bottom right are visible again.
ShopClose(logF) {
    t0 := A_TickCount, clicks := 0, clear := 0, goneT := A_TickCount
    while (A_TickCount - t0 < 90000) {
        p := ShopFindX()
        if (IsObject(p)) {
            clear := 0
            if (clicks >= 12)
                break
            ShopClickX(p), clicks++
            ShopWait(900)
            goneT := A_TickCount
            continue
        }
        h := HudScan()
        if (h.ok) {
            clear++
            if (clear >= 2)
                return true
        } else {
            clear := 0
            try BannerScan()                           ; no icons: probably a biome spawning right now
            if (A_TickCount - goneT > 20000)           ; no menu for 20 seconds: gone, even if the icons can't be read
                return true
        }
        ShopWait(300)
    }
    NavLog(logF, "the menu did not close")
    return false
}

ShopClickX(p) {
    EnsureRoblox()
    MouseMove, % p[1], % p[2] - 3, 2
    ShopWait(100)
    MouseMove, % p[1], % p[2], 2
    ShopWait(100)
    if (!IsObject(ShopFindX()))
        return
    KeySend("{LButton down}")
    Sleep, 60
    KeySend("{LButton up}")
    MouseMove, % A_ScreenWidth // 2, % A_ScreenHeight // 2, 2
}

; the menu disappeared by itself: a biome is spawning. Waits until that is over (the menu is back and stays, or
; the normal screen is back). True = the menu is open again.
ShopWaitBiome(logF) {
    global CurBiome, BName
    was := CurBiome, t0 := A_TickCount, back := 0, clear := 0
    NavLog(logF, "the menu disappeared - waiting for the biome to finish spawning")
    while (A_TickCount - t0 < 90000) {
        if (IsObject(ShopFindX())) {
            clear := 0, back++
            if (back >= 5)                             ; there for about 2 seconds
                break
        } else {
            back := 0, h := HudScan()
            if (h.ok) {
                clear++
                if (clear >= 5)
                    break
            } else {
                clear := 0
                try BannerScan()                       ; reads which biome it is (Discord message, stats)
            }
        }
        ShopWait(400)
    }
    NavLog(logF, "waited " Round((A_TickCount - t0) / 1000) " s" (CurBiome != was ? ", new biome: " BName[CurBiome] : "") ", menu " (back ? "is back" : "is closed"))
    return back > 0
}

; interrupted by a biome: wait for it, close the menu with the red X; the caller then starts the check again
ShopInterrupted(logF) {
    if (ShopWaitBiome(logF))
        ShopClose(logF)
    return "interrupted by a biome"
}

; used by every reset and while collecting: the menu must never stay open
ShopCloseIfOpen(why) {
    if (PresCloseIfOpen(why))
        return true
    if (!IsObject(ShopFindX()))
        return false
    logF := A_ScriptDir "\BMR_shop.txt"
    NavLog(logF, A_Now "  crate menu open " why " - closing it")
    DebugLog("crate menu open " why " - closing it")
    ShopClose(logF)
    return true
}

; one page further. W remembers the direction and how often the page did not change.
ShopTurn(was, W) {
    KeySend(W.key)
    t0 := A_TickCount, now := ""
    ShopWait(350)
    while (was && A_TickCount - t0 < 1500) {
        now := ShopPage()
        if (now != "" && now != was)
            break
        ShopWait(120)
    }
    if (was && now = was) {                            ; the page did not change: try again, then the other way round
        W.stuck++
        if (Mod(W.stuck, 2) = 0)
            W.key := (W.key = "d") ? "a" : "d"
    } else
        W.stuck := 0
    ShopWait(was ? 300 : 700)                          ; let the new page finish sliding in
}

; step 1: looks at all crates without clicking anything. Fills list with {page, name, state}.
ShopScan(logF, list, W) {
    global ShopBuy
    seen := {}, n := 0, moves := 0, known := false
    Loop, 40
    {
        s := ShopRead()
        if (!s.open)
            return false
        if (s.page)
            known := true
        if (!s.page || !seen.HasKey(s.page)) {
            if (s.name != "" && ShopBuy[s.name] && InStr(s.why, "no green")) {   ; wanted, but no button: look again
                ShopWait(1200)
                q := ShopRead()
                if (q.open && q.name = s.name && q.page = s.page)
                    s := q
                if (InStr(s.why, "no green"))
                    try CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, A_ScriptDir "\debug_shop.png", (A_ScreenHeight > 1100) ? 0.5 : 1)
            }
            if (s.name != "" && ShopBuy[s.name] && InStr(s.why, "not enough"))
                W.poor .= (W.poor = "" ? "" : ", ") s.name
            NavLog(logF, ShopSay(s) (s.state = "buy" && !ShopBuy[s.name] ? " - not picked" : ""))
            if (s.state = "buy" && s.name = "")
                try CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, A_ScriptDir "\debug_shop.png", (A_ScreenHeight > 1100) ? 0.5 : 1)
            list.Push({page: s.page, name: s.name, state: s.state})
            if (s.page)
                seen[s.page] := 1, n++
        }
        if (n >= 6 || moves >= (known ? 13 : 5))
            return true
        ShopTurn(s.page, W), moves++
    }
    return true
}

; goes back to a crate from the list and reads it again; "" when it is not there any more
ShopFind(item, W) {
    Loop, 14
    {
        p := ShopPage()
        if (!IsObject(ShopFindX()))
            return ""
        if (item.page && p && p != item.page) {        ; page numbers known: the shortest way there
            if (!W.stuck)
                W.key := (Mod(item.page - p + 6, 6) <= 3) ? "d" : "a"
            ShopTurn(p, W)
            continue
        }
        s := ShopRead()
        if (s.state = item.state && s.name = item.name && (!item.page || !s.page || s.page = item.page))
            return s
        if (item.page && s.page = item.page)
            return ""
        ShopTurn(s.page, W)
    }
    return ""
}

; goes through the open menu: 1. check all crates  2. buy  3. claim. Claiming comes last because the
; spot where E works can move after a worker is claimed. dry = only step 1 (the test button).
ShopVisit(dry, logF, ByRef sum) {
    global ShopBuy, CurBiome
    W := {key: "d", stuck: 0, poor: ""}, list := [], bought := 0, claims := 0, sum := ""
    if (!ShopScan(logF, list, W))
        return dry ? "the crate menu is not open" : ShopInterrupted(logF)
    buys := [], ready := []
    for _, c in list {
        if (dry)
            sum .= (sum = "" ? "" : ", ") (c.page ? c.page : "?") " " (c.name != "" ? c.name : "none") (c.state != "none" ? " (" c.state ")" : "")
        else if (c.state = "buy" && c.name != "" && ShopBuy[c.name])
            buys.Push(c)
        else if (c.state = "claim")
            ready.Push(c)
    }
    if (dry)
        return "ok"
    NavLog(logF, "checked all: " buys.Length() " to buy, " ready.Length() " to claim")
    for _, c in buys {
        W.stuck := 0, s := ShopFind(c, W)
        if (IsObject(s) && ShopBuyCrate(s, logF))
            bought++
        else if (!IsObject(ShopFindX()))
            return ShopInterrupted(logF)
    }
    for i, c in ready {
        if (i > 1 && !ShopOpen(logF))                  ; still workers to claim: the caller walks here again
            return "missed the shop after claiming (" (ready.Length() - i + 1) " left)"
        W.stuck := 0, s := ShopFind(c, W)
        if (!IsObject(s) && !IsObject(ShopFindX()))
            return ShopInterrupted(logF)
        biome0 := CurBiome
        got := IsObject(s) ? ShopClaim(s, logF) : false
        if (got && got != "again")
            claims++
        if (got = "again" || CurBiome != biome0)
            return ShopInterrupted(logF)
    }
    ShopClose(logF)
    sum := "bought " bought ", claimed " claims (W.poor != "" ? ". Not enough gems for: " W.poor : "")
    NavLog(logF, sum)
    return "ok"
}

ShopBuyCrate(s, logF) {
    Loop, 2
    {
        c := ShopRead()                                ; a second, separate look has to agree before any gems are spent
        if (!c.open || c.state != "buy" || c.name != s.name || c.page != s.page) {
            NavLog(logF, "second look was different (" ShopSay(c) ") - not buying")
            return false
        }
        if (!ShopClick(c.btn)) {
            NavLog(logF, "the button changed before the click - not clicked")
            return false
        }
        t0 := A_TickCount
        while (A_TickCount - t0 < 3500) {
            ShopWait(250)
            b := ShopButton()
            if ((!IsObject(b) || !b.gem) && IsObject(ShopFindX())) {
                ShopCount(s, logF)
                return true
            }
        }
        if (!IsObject(ShopFindX())) {                  ; a biome came right after the click: look again when it is over
            if (ShopWaitBiome(logF)) {
                c := ShopRead()
                if (c.open && c.page && c.page = s.page && c.state != "buy") {
                    ShopCount(s, logF)
                    return true
                }
            }
            return false
        }
        NavLog(logF, "clicked Buy, but the button is still there" (A_Index = 1 ? " - one more try" : ""))
    }
    return false
}

ShopCount(s, logF) {
    global lifeBought
    lifeBought++
    NavLog(logF, "BOUGHT " s.name " Crate")
    DebugLog("bought: " s.name " Crate")
    try SaveStats()
    UpdateStatsUI()
    JS("toast", "Bought: " s.name " Crate")
}

; clicks Claim Worker, waits for the worker to appear, sends it to Discord, waits until the animation is over
ShopClaim(s, logF) {
    global CurBiome
    static num := 0
    looks := 0
    clicked := false
    Loop, 2
    {
        c := ShopRead()
        if (!c.open || c.state != "claim")
            return false
        if (!ShopClick(c.btn))
            continue
        t0 := A_TickCount
        while (A_TickCount - t0 < 4000) {
            if (!IsObject(ShopFindX())) {
                clicked := true
                break 2
            }
            ShopWait(150)
        }
    }
    if (!clicked) {
        NavLog(logF, "clicked Claim Worker, but nothing happened")
        return false
    }
    num := Mod(num + 1, 12)
    f := A_Temp "\bmr_worker_" num ".jpg"
    try FileDelete, %f%
    t0 := A_TickCount, W := "", last := "", gone := 0, sent := false, backup := false, bag := {}
    Loop
    {
        el := A_TickCount - t0
        if (el > 30000 || (!sent && el > 20000))
            break
        if (!sent && el > 9000 && Mod(++looks, 3) = 0) {   ; no worker for a long time: is it a biome instead?
            was := CurBiome
            try BannerScan()
            if (CurBiome != was)
                return true
        }
        if (el > 1500 && IsObject(ShopFindX()))        ; the menu came back by itself
            break
        q := WorkerRead(bag)
        if (!sent) {
            if (IsObject(q) && IsObject(last) && q.name = last.name && q.rarity = last.rarity) {
                W := q
                WorkerShot(f)
                WorkerSend(W, s.name, f, logF)
                sent := true
            } else if (!backup && el > 5000)           ; in case the name can't be read: a picture anyway
                backup := WorkerShot(f)
            last := q
        } else {
            gone := IsObject(q) ? 0 : gone + 1
            if (gone >= 2)
                break
        }
        ShopWait(200)
    }
    if (!sent && IsObject(ShopFindX())) {              ; menu back without a worker: was it only a biome that hid it?
        ShopWait(800)
        c := ShopRead()
        if (c.open && c.state = "claim" && c.page = s.page && c.name = s.name) {
            NavLog(logF, "a biome came in between, the worker is not claimed yet")
            return "again"
        }
    }
    if (!sent) {
        if (!FileExist(f))
            WorkerShot(f)
        NavLog(logF, "last text seen there: '" bag.raw "'")
        try FileCopy, %f%, %A_ScriptDir%\debug_worker.png, 1
        WorkerSend("", s.name, f, logF)
    }
    ShopWait(800)
    return true
}

; "Zombie" with "Rare  1 in 6" below it, near the bottom of the screen. What one look misses, another may
; catch, so name, rarity and chance are collected over several looks (bag).
WorkerRead(bag) {
    global R
    for _, look in [[0.6, false], [1.0, false], [0.6, true]] {
        t := OcrRegion(A_ScreenWidth / 2 - 520 * R, A_ScreenHeight - 300 * R, 1040 * R, 225 * R, look[1] / R, look[2], words)
        if (RegExReplace(t, "\s") != "")
            bag.raw := SubStr(RegExReplace(t, "\s+", " "), 1, 120)
        q := ParseWorker(words)
        if (IsObject(q)) {
            if (q.rarity != "" && q.chance != "")
                return q
            if (q.rarity = "" && bag.rarity != "" && bag.name = q.name)
                q.rarity := bag.rarity
            if (q.chance = "" && bag.chance != "" && bag.name = q.name)
                q.chance := bag.chance
            if (q.rarity != "")
                bag.rarity := q.rarity
            if (q.chance != "")
                bag.chance := q.chance
            bag.name := q.name
            if (q.rarity != "")
                best := q
        }
    }
    return IsObject(best) ? best : ""
}

; words -> {name, rarity, chance}. Words are put in rows by their place on screen, because the text reader
; may return "Rare" and "1 in 6" as separate lines (there is a wide gap between them).
ParseWorker(words) {
    rows := []
    for _, wd in words {
        if (RegExReplace(wd.t, "[^A-Za-z0-9|]") = "")
            continue
        cy := wd.y + wd.h / 2, hit := ""
        for _, q in rows
            if (Abs(q.cy - cy) < 0.5 * Max(q.h, wd.h))
                hit := q
        if (!IsObject(hit))
            hit := {cy: cy, h: wd.h, w: {}}, rows.Push(hit)
        hit.w[Round(wd.x) * 100 + hit.w.Count()] := wd   ; sorted from left to right
    }
    low := ""
    for _, q in rows {
        q.t := ""
        for _, wd in q.w
            q.t .= (q.t = "" ? "" : " ") wd.t
        q.rarity := "", q.chance := "", q.x := 0
        if (RegExMatch(q.t, "i)(?:^|[^A-Za-z0-9])[1Il|]\s?[il1]n\s?([\dOolIS][\dOolIS,.]*\s?[KMB]?)\b", m)) {
            n := RegExReplace(m1, "[Oo]", "0"), n := RegExReplace(n, "[lI]", "1"), n := StrReplace(StrReplace(n, "S", "5"), " ")
            q.chance := "1 in " RTrim(n, ".,")
        }
        for _, wd in q.w {
            u := Format("{:U}", RegExReplace(wd.t, "[^A-Za-z]"))
            for _, k in ["Rare", "Epic", "Legendary", "Mythic", "Mythical", "Godly", "Common", "Uncommon"]
                if (StrLen(u) >= 4 && Lev(u, Format("{:U}", k)) <= StrLen(k) // 5)
                    q.rarity := (k = "Mythical") ? "Mythic" : k
        }
        if ((q.chance != "" || q.rarity != "") && (!IsObject(low) || q.cy > low.cy))
            low := q
    }
    if (!IsObject(low))
        return ""
    if (low.rarity = "" && low.chance != "")
        low.rarity := WorkerHue(low)
    up := ""
    for _, q in rows                                   ; the name = the nearest row above
        if (q.cy < low.cy - 0.5 * low.h && StrLen(RegExReplace(q.t, "[^A-Za-z]")) >= 2 && (!IsObject(up) || q.cy > up.cy))
            up := q
    if (!IsObject(up) || up.h < 0.8 * low.h || low.cy - up.cy > 4 * up.h)
        return ""
    name := Trim(RegExReplace(up.t, "[^A-Za-z0-9 .'&-]"))
    return (name = "") ? "" : {name: name, rarity: low.rarity, chance: low.chance}
}

; the rarity word was not read: its colour says it too (it stands left of "1 in 6")
WorkerHue(row) {
    global R
    for _, wd in row.w {
        x := wd.x
        break
    }
    h := ShopHue(x - 190 * R, row.cy - 20 * R, 170 * R, 40 * R)
    if (h < 0)
        return ""
    return (h >= 195 && h <= 235) ? "Rare" : ((h >= 285 && h <= 325) ? "Epic" : ((h >= 30 && h <= 58) ? "Legendary" : ((h >= 345 || h <= 12) ? "Mythic" : "")))
}

; the middle of the screen, where the worker stands (leaves out chat and overlays at the sides)
WorkerShot(f) {
    return CapturePng(Round(A_ScreenWidth * 0.2), 0, Round(A_ScreenWidth * 0.6), A_ScreenHeight, f, Min(1, 860 / A_ScreenHeight))
}

WorkerSend(W, crate, f, logF, test := false) {
    global ShopMsg, WorkerPing
    ping := IsObject(W) && WorkerPing[W.rarity]
    NavLog(logF, "WORKER from " crate " Crate: " (IsObject(W) ? W.name ", " W.rarity " " W.chance : "name could not be read") (ShopMsg ? "" : " (message switched off)"))
    JS("toast", IsObject(W) ? "New worker: " W.name " (" W.rarity ")" : "Claimed a worker")
    if (ShopMsg || test)
        HookWorker(W, crate, ping, f, test)
}

HookWorker(W, crate, ping, img, test := false) {
    global CurBiome, BName
    static col := {Common: 10987431, Uncommon: 5763719, Rare: 4033535, Epic: 12603120, Legendary: 16751135, Mythic: 16723311, Godly: 16711935}
    now := UnixNow()
    known := IsObject(W)
    desc := known ? "# " Format("{:U}", W.name) "`n**" W.rarity "**" (W.chance != "" ? " \u2022 " W.chance : "") : "# NEW WORKER`nThe name could not be read, see the picture."
    f := HookField("\ud83d\udce6 Opened from", (crate != "") ? crate " Crate" : "Unknown", true, true)
    f .= "," HookField("\ud83c\udfb2 Rarity", known ? W.rarity : "Unknown", true, true)
    f .= "," HookField("\u23f0 Claimed", "<t:" now ":T> (<t:" now ":R>)", true, true)
    m := ping ? BuildMention() : ""
    title := "\ud83d\udc77 " (known ? W.rarity " Worker Claimed!" : "Worker Claimed!") (test ? " (TEST)" : "")
    pic := (img != "" && FileExist(img))
    json := HookPayload(title, StrReplace(desc, "\u2022", Chr(8226)), (known && col.HasKey(W.rarity)) ? col[W.rarity] : 5793266, f, m, (m != "") ? "You got **" JsonEsc_Name(W.name) "** (" W.rarity ")!" : "", true, false, pic)
    QueueHook(json, test ? "Test worker" : "Worker", test, pic ? img : "")
}

JsonEsc_Name(t) {
    return RegExReplace(t, "[^A-Za-z0-9 .'&-]")
}

; ---------- "Check open shop" button (Tests tab): looks at all six crates, never clicks ----------
ShopTestLabel:
    if (running || NavBusy)
        return
    NavBusy := true, stopRequested := false, restartReq := false, paused := false
    ApplyCapture()
    JS("setButtons", 1, 0)
    shopLogF := A_ScriptDir "\BMR_shop.txt"
    NavLog(shopLogF, "`r`n=== " A_Now "  shop check (no clicks), screen " A_ScreenWidth "x" A_ScreenHeight)
    WinActivate, ahk_exe RobloxPlayerBeta.exe
    shopRes := "", shopSum := ""
    try {
        ShopWait(800)
        shopRes := ShopVisit(true, shopLogF, shopSum)
    } catch shopErr
        shopRes := IsObject(shopErr) ? "error: " shopErr.Message " (line " shopErr.Line ")" : shopErr
    try CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, A_ScriptDir "\debug_shop.png", (A_ScreenHeight > 1100) ? 0.5 : 1)
    NavLog(shopLogF, "result: " shopRes)
    ReleaseKeys()
    JS("toast", "Shop test: " (shopRes = "ok" ? shopSum : shopRes), (shopRes = "ok") ? 0 : 1)
    NavBusy := false
    RefreshButtons()
return

UI_ShopTest() {
    global running, NavBusy
    if (running || NavBusy)
        return "Stop the macro first"
    SetTimer, ShopTestLabel, -10
    return ""
}

; "Worker" sample message: a made-up worker with a picture of whatever is on screen now
UI_TestWorker() {
    global WorkerPing
    f := A_Temp "\bmr_worker_test.jpg"
    WorkerShot(f)
    HookWorker({name: "Zombie", rarity: "Rare", chance: "1 in 6"}, "Common", WorkerPing["Rare"], f, true)
}
; ------------------------------ REJOIN: ROBLOX CLOSED OR DISCONNECTED ------------------------------
; Notices when the Roblox window is gone, or when Roblox shows its "Disconnected" box. Then: stop all input, tell
; Discord, open the server link from the Rejoin tab, wait until the game has really loaded, carry on as normal.

LoadRejoin() {
    global
    local v
    IniRead, v, %iniFile%, Rejoin, on, 1
    RejoinOn := (v = 0) ? 0 : 1
    IniRead, v, %iniFile%, Rejoin, ping, 0
    RejoinPing := (v = 1) ? 1 : 0
    IniRead, RejoinLink, %iniFile%, Rejoin, link, %A_Space%
}

UI_SetRejoin(kind, val) {
    global RejoinOn, RejoinPing, RejoinLink, iniFile
    if (kind = "on")
        RejoinOn := val ? 1 : 0, val := RejoinOn
    else if (kind = "ping")
        RejoinPing := val ? 1 : 0, val := RejoinPing
    else if (kind = "link")
        RejoinLink := Trim(val), val := RejoinLink
    else
        return ""
    IniWrite, %val%, %iniFile%, Rejoin, %kind%
    return RejoinStatus()
}

RejoinJson() {
    global RejoinOn, RejoinPing, RejoinLink
    return "{""on"":" (RejoinOn ? 1 : 0) ",""ping"":" (RejoinPing ? 1 : 0) ",""link"":""" JsonEsc(RejoinLink) """,""txt"":""" JsonEsc(RejoinStatus()) """}"
}

RejoinStatus() {
    global RejoinLink
    if (Trim(RejoinLink) = "")
        return "No link yet: BMR will stop and tell you instead of rejoining."
    q := ServerLink(RejoinLink)
    return IsObject(q) ? q.label : "This is not a Roblox server link."
}

; turns a link from the browser into one that starts Roblox directly: {uri, label}, or "" when it is no server link.
; Only letters, digits, - and _ from the pasted text are ever passed on.
ServerLink(t) {
    t := Trim(t)
    if (!RegExMatch(t, "i)^(https?://)?([\w-]+\.)*roblox\.com/") && !RegExMatch(t, "i)^roblox://"))
        return ""
    if (RegExMatch(t, "i)(/share\?|share_links\?|/share-links\?)")) {
        if (RegExMatch(t, "i)[?&]type=([A-Za-z]+)", y) && y1 != "Server")
            return ""
        if (RegExMatch(t, "i)[?&]code=([A-Za-z0-9_-]+)", c))
            return {uri: "roblox://navigation/share_links?code=" c1 "&type=Server", label: "Private server link found."}
        return ""
    }
    if (!RegExMatch(t, "i)/games/(\d+)", p) && !RegExMatch(t, "i)placeId=(\d+)", p))
        return ""
    if (RegExMatch(t, "i)(?:privateServerLinkCode|linkCode)=([A-Za-z0-9_-]+)", c))
        return {uri: "roblox://placeId=" p1 "&linkCode=" c1, label: "Private server link found."}
    return {uri: "roblox://placeId=" p1, label: "Game link found: this joins any public server."}
}

RobloxOpen() {
    return WinExist("ahk_exe RobloxPlayerBeta.exe") ? true : false
}

RobloxFull() {
    WinGetPos, , , w, h, ahk_exe RobloxPlayerBeta.exe
    return w >= A_ScreenWidth - 6 && h >= A_ScreenHeight - 6
}

; called all the time while the macro runs; throws "lost" when Roblox is gone or disconnected
LinkCheck() {
    global running, paused, Rejoining, LostWhy
    static tC := 0, goneT := 0, tBox := 0, hits := 0
    if (!running || paused || Rejoining || A_IsCritical)
        return
    now := A_TickCount
    if (now - tC < 400)
        return
    tC := now
    if (!RobloxOpen()) {
        if (!goneT)
            goneT := now
        if (now - goneT < 3000)
            return
        goneT := 0, hits := 0
        LostWhy := {kind: "closed", code: "", text: "Roblox closed or crashed"}
        throw "lost"
    }
    goneT := 0
    if (now - tBox < (hits ? 900 : 6000) || KeysHeld() || (!WinActive("ahk_exe RobloxPlayerBeta.exe") && !(Watching() && BackOk())))
        return
    tBox := now
    q := DisconnectBox()
    if (!IsObject(q)) {
        hits := 0
        return
    }
    hits++
    if (hits >= 2) {                                   ; seen twice in a row
        hits := 0, LostWhy := q
        throw "lost"
    }
}

; Roblox's own box in the middle of the screen: "Disconnected ... (Error Code: 277)". It does not grow with the
; screen size, only with Windows scaling.
DisconnectBox() {
    k := Max(1, A_ScreenDPI / 96), w := Min(A_ScreenWidth, 760 * k), h := Min(A_ScreenHeight, 520 * k)
    for _, sc in [1.5 / k, 1.0 / k] {
        t := OcrRegion((A_ScreenWidth - w) / 2, (A_ScreenHeight - h) / 2, w, h, sc)
        q := ParseDisconnect(t)
        if (IsObject(q) || !RegExMatch(t, "i)connect|error|leave|retry"))
            return q
    }
    return ""
}

ParseDisconnect(t) {
    static known := {264: "The account joined from another device", 266: "The connection timed out", 267: "Kicked from the game", 268: "Kicked by the server", 273: "The account joined from another device", 277: "Lost the connection to the server", 278: "Idle for 20 minutes", 279: "Could not connect to the server", 288: "The server shut down", 292: "Roblox needs an update", 529: "Roblox has technical problems"}
    flat := RegExReplace(t, "\s+", " ")
    title := RegExMatch(flat, "i)d[il1]sconnected|connection (error|lost|failed)|join error|reconnect")
    if (RegExMatch(flat, "i)err[o0]r\s*c[o0]de\W{0,3}(\d{3})\b", m))
        return {kind: "disconnected", code: m1, text: known.HasKey(m1 + 0) ? known[m1 + 0] : "Disconnected"}
    if (title && RegExMatch(flat, "i)\b(leave|retry)\b"))
        return {kind: "disconnected", code: "", text: "Disconnected"}
    return ""
}

; the actual opening of the link
OpenServer(uri) {
    try Run, %uri%
    catch
        return false
    return true
}

LeaveRoblox() {
    if (!RobloxOpen())
        return
    WinGet, pid, PID, ahk_exe RobloxPlayerBeta.exe
    try WinClose, ahk_exe RobloxPlayerBeta.exe
    t0 := A_TickCount
    while (RobloxOpen() && A_TickCount - t0 < 6000)
        ShopWait(200)
    if (RobloxOpen())
        try Process, Close, %pid%
    ShopWait(2000)
}

; opens the server and waits until the game has loaded: "" = fine, otherwise what went wrong
JoinServer(uri) {
    LeaveRoblox()
    if (!OpenServer(uri))
        return "Windows could not open the Roblox link"
    t0 := A_TickCount
    while (!RobloxOpen()) {
        if (A_TickCount - t0 > 120000)
            return "Roblox did not start"
        ShopWait(500)
    }
    ; loaded = the icons at the bottom right are there and stay: they are hidden on every loading screen
    t0 := A_TickCount, good := 0, tBox := 0, goneT := 0
    Loop
    {
        el := A_TickCount - t0
        if (!RobloxOpen()) {
            if (!goneT)
                goneT := A_TickCount
            if (A_TickCount - goneT > 20000)           ; Roblox may restart itself once, for example to update
                return "Roblox closed while loading"
            ShopWait(500)
            continue
        }
        goneT := 0
        if (!WinActive("ahk_exe RobloxPlayerBeta.exe"))
            EnsureRoblox()
        if (el > 8000 && !RobloxFull() && !triedFull) { ; the macro needs Roblox in fullscreen
            triedFull := true
            KeySend("{F11}")
            ShopWait(2500)
        }
        h := HudScan()
        good := h.ok ? good + 1 : 0
        if (good >= 5)
            break
        if (A_TickCount - tBox > 5000) {
            tBox := A_TickCount, q := DisconnectBox()
            if (IsObject(q))
                return q.text (q.code != "" ? " (error " q.code ")" : "")
        }
        if (el > 240000) {
            try CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, A_ScriptDir "\debug_rejoin.png", 0.5)
            return "the game did not finish loading within 4 minutes"
        }
        ShopWait(700)
    }
    ShopWait(4000)                                     ; let the character land
    return ""
}

; after "lost": true = back in the game, false = the macro has to stop (StopReason says why)
Rejoin() {
    global Rejoining, LostWhy, RejoinOn, RejoinLink, StopReason, CycleStart, ShopTries, restartReq, CollectOn
    q := LostWhy, t0 := UnixNow(), backWin := CollectOn ? 0 : WinExist("A")
    why := q.text (q.code != "" ? " (error " q.code ")" : "")
    DebugLog("ROBLOX LOST: " why)
    JS("toast", why, 1)
    img := ""
    if (q.kind = "disconnected") {
        img := A_Temp "\bmr_lost_" t0 ".png"
        try CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, img, Min(1, 720 / A_ScreenHeight))
        try FileCopy, %img%, %A_ScriptDir%\debug_disconnect.png, 1
    }
    s := ServerLink(RejoinLink)
    stay := (q.code = 273 || q.code = 264)             ; playing on another device: rejoining would throw that one out
    go := RejoinOn && IsObject(s) && !stay
    HookLost(why, t0, go ? "Rejoining now" : (stay ? "Stopped: the account is in use on another device" : (RejoinOn ? "Stopped: no server link in the Rejoin tab" : "Stopped: rejoining is switched off")), img)
    if (!go) {
        StopReason := why
        return false
    }
    Rejoining := true
    try {
        Loop, 40
        {
            DebugLog("rejoin try " A_Index)
            JS("toast", "Rejoining your server (try " A_Index ")")
            res := JoinServer(s.uri)
            if (res = "") {
                DebugLog("back in the game after " (UnixNow() - t0) " s")
                HookBack(t0, A_Index)
                JS("toast", "Back in the game")
                CycleStart := A_TickCount, ShopTries := 0, restartReq := false
                ReturnTo(backWin)
                return true
            }
            DebugLog("rejoin try " A_Index " failed: " res)
            JS("toast", "Rejoin failed: " res, 1)
            ShopWait(Min(300, 15 * A_Index) * 1000)    ; 15 s, 30 s, 45 s ... at most 5 minutes in between
        }
        StopReason := why ", and rejoining failed 40 times (" res ")"
        return false
    } catch e {
        if (IsObject(e)) {
            StopReason := "Rejoin error: " e.Message " (line " e.Line ")"
            DebugLog(StopReason)
        }
        return false                                   ; stopped by hand
    } finally {
        Rejoining := false
    }
}

HookLost(why, t, next, img) {
    global RejoinPing
    pic := (img != "" && FileExist(img)), m := RejoinPing ? BuildMention() : ""
    f := HookField("Reason", why, false) "," HookField("When", "<t:" t ":T> (<t:" t ":R>)") "," HookField("What now", next)
    QueueHook(HookPayload("\ud83d\udd0c Roblox Disconnected", "", 15680580, f, m, (m != "") ? "Roblox disconnected!" : "", false, false, pic), "Disconnect", false, pic ? img : "")
}

HookBack(t, tries) {
    now := UnixNow()
    f := HookField("Away for", FmtDur(now - t)) "," HookField("Tries", tries) "," HookField("Back since", "<t:" now ":T>")
    QueueHook(HookPayload("\u2705 Back In The Game", "Rejoined the server and farming again.", 5763719, f, "", "", false), "Rejoined", false, "")
}

; "Join now" button: does the same without the macro, to try the link
RejoinTestLabel:
    if (running || NavBusy)
        return
    NavBusy := true, stopRequested := false, paused := false, Rejoining := true
    ApplyCapture()
    JS("setButtons", 1, 0)
    joinT := A_TickCount
    try {
        joinQ := ServerLink(RejoinLink)
        joinRes := JoinServer(joinQ.uri)
    } catch joinErr
        joinRes := IsObject(joinErr) ? "error: " joinErr.Message " (line " joinErr.Line ")" : joinErr
    DebugLog("join test: " (joinRes = "" ? "loaded after " Round((A_TickCount - joinT) / 1000) " s" : joinRes))
    JS("toast", (joinRes = "") ? "Join test: game loaded after " Round((A_TickCount - joinT) / 1000) " seconds" : "Join test: " joinRes, (joinRes = "") ? 0 : 1)
    Rejoining := false, NavBusy := false
    RefreshButtons()
return

UI_JoinTest() {
    global running, NavBusy, RejoinLink
    if (running || NavBusy)
        return "Stop the macro first"
    if (!IsObject(ServerLink(RejoinLink)))
        return "Paste a Roblox server link first"
    SetTimer, RejoinTestLabel, -10
    return ""
}
; ------------------------------ CLIPS OF RARE FINDS (MEDAL / OBS) ------------------------------
; 5 seconds after the block's name is first seen, the clip hotkey of Medal or OBS is pressed. The new video that
; then appears in the clips folder is made small enough for Discord (ffmpeg.exe) and put into the rare find message.
; Everything runs in small steps on a timer, so the macro and the screen reading carry on meanwhile. Whatever goes
; wrong with the clip, the message itself is always sent.

LoadClips() {
    global
    local a, v
    IniRead, v, %iniFile%, Clips, app, off
    ClipApp := (v = "medal" || v = "obs") ? v : "off"
    for _, a in ["medal", "obs"] {
        IniRead, v, %iniFile%, Clips, key_%a%, %A_Space%
        ClipKeys[a] := Trim(v)
        IniRead, v, %iniFile%, Clips, dir_%a%, %A_Space%
        ClipDirs[a] := Trim(v)
    }
}

UI_SetClip(kind, val) {
    global ClipApp, ClipKeys, ClipDirs, iniFile
    val := Trim(val)
    if (kind = "app" && (val = "off" || val = "medal" || val = "obs")) {
        ClipApp := val
        IniWrite, %val%, %iniFile%, Clips, app
    } else if (ClipApp != "off" && kind = "key") {
        q := ClipHotkey(val)
        ClipKeys[ClipApp] := IsObject(q) ? q.name : val, val := ClipKeys[ClipApp]
        IniWrite, %val%, %iniFile%, Clips, key_%ClipApp%
    } else if (ClipApp != "off" && kind = "dir") {
        ClipDirs[ClipApp] := val
        IniWrite, %val%, %iniFile%, Clips, dir_%ClipApp%
    }
    return ClipJson()
}

ClipJson() {
    global ClipApp, ClipKeys
    return "{""app"":""" ClipApp """,""key"":""" JsonEsc(ClipKeys[ClipApp]) """,""dir"":""" JsonEsc(ClipDir()) """,""ff"":" (FfmpegPath() != "" ? 1 : 0) ",""txt"":""" JsonEsc(ClipStatus()) """}"
}

ClipStatus() {
    global ClipApp, ClipKeys
    if (ClipApp = "off")
        return "Off: rare find messages are sent without a clip."
    if (ClipKeys[ClipApp] = "")
        return "Enter the hotkey that saves a clip in " (ClipApp = "obs" ? "OBS" : "Medal") "."
    q := ClipHotkey(ClipKeys[ClipApp])
    if (!IsObject(q))
        return q
    if (ClipDir() = "" || !InStr(FileExist(ClipDir()), "D"))
        return "Clips folder not found: choose the folder your clips are saved in."
    if (FfmpegPath() = "")
        return "Ready, but ffmpeg.exe is missing: clips over 7 MB can not be sent."
    return "Ready: presses " q.name " 5 seconds after a rare find."
}

; "ctrl + f8" -> {name: "Ctrl+F8", mods: ["Ctrl"], key: "F8"}, or a text that says what is wrong
ClipHotkey(t) {
    mods := [], key := "", name := ""
    for _, p in StrSplit(StrReplace(t, " "), "+") {
        if (p = "")
            continue
        if (p = "ctrl" || p = "control" || p = "strg")
            mods.Push("Ctrl"), name .= "Ctrl+"
        else if (p = "alt")
            mods.Push("Alt"), name .= "Alt+"
        else if (p = "shift")
            mods.Push("Shift"), name .= "Shift+"
        else if (p = "win" || p = "windows")
            mods.Push("LWin"), name .= "Win+"
        else if (key = "")
            key := p
        else
            return "Only one key plus Ctrl, Alt, Shift or Win."
    }
    if (key = "")
        return "Enter a key, for example F8 or Ctrl+F8."
    if (!RegExMatch(key, "i)^([A-Z0-9]|F([1-9]|1[0-9]|2[0-4])|Numpad([0-9]|Add|Sub|Mult|Div|Dot|Enter)|Home|End|PgUp|PgDn|Insert|Delete|PrintScreen|Pause|ScrollLock|Space|Enter|Tab|Esc|Escape|Backspace|Up|Down|Left|Right)$"))
        return "'" key "' is not a key I know. Try F8 or Ctrl+F8."
    StringUpper, key, key, T
    if (RegExMatch(key, "i)^f\d+$"))
        StringUpper, key, key
    if (!mods.Length() && RegExMatch(key, "i)^F[1-4]$"))
        return "F1 to F4 are used by BMR. Pick another key."
    if (!mods.Length() && (StrLen(key) = 1 || RegExMatch(key, "i)^(space|enter|esc|escape|tab|up|down|left|right)$")))
        return key " would also do something in the game. Use an F key or add Ctrl."
    return {name: name key, mods: mods, key: key}
}

ClipPress(q) {
    down := "", up := ""
    for _, m in q.mods
        down .= "{" m " down}", up := "{" m " up}" up
    SendEvent, % down "{" q.key " down}"
    Sleep, 150                                         ; OBS only looks at the keyboard every few milliseconds
    SendEvent, % "{" q.key " up}" up
}

; the folder new clips appear in: the one typed in, otherwise the usual place of that app
ClipDir() {
    global ClipApp, ClipDirs
    if (ClipApp = "off")
        return ""
    if (ClipDirs[ClipApp] != "")
        return RTrim(ClipDirs[ClipApp], "\/")
    if (ClipApp = "medal") {
        for _, d in ["C:\Medal\Clips", A_MyDocuments "\..\Videos\Medal\Clips", A_MyDocuments "\..\Videos\Medal"]
            if (InStr(FileExist(d), "D"))
                return d
        return ""
    }
    return ObsDir()
}

; OBS keeps its recording folder in the settings of the profile in use
ObsDir() {
    static memo := "", memoT := 0
    if (memoT && A_TickCount - memoT < 10000)
        return memo
    memoT := A_TickCount, memo := "", root := A_AppData "\obs-studio", prof := ""
    for _, f in ["user.ini", "global.ini"] {
        IniRead, prof, %root%\%f%, Basic, ProfileDir, %A_Space%
        if (prof != "")
            break
    }
    best := "", bt := 0
    Loop, Files, %root%\basic\profiles\*, D
    {
        ini := A_LoopFileFullPath "\basic.ini"
        if (!FileExist(ini))
            continue
        IniRead, md, %ini%, Output, Mode, Simple
        if (md = "Advanced") {
            IniRead, d, %ini%, AdvOut, RecFilePath, %A_Space%
        } else
            IniRead, d, %ini%, SimpleOutput, FilePath, %A_Space%
        d := RTrim(StrReplace(StrReplace(d, "\\", "\"), "/", "\"), "\")
        FileGetTime, ft, %ini%
        if (A_LoopFileName = prof)
            ft := 99999999999999
        if (d != "" && ft > bt)
            best := d, bt := ft
    }
    if (best = "" && InStr(FileExist(root), "D")) {   ; nothing set: OBS uses the Videos folder
        RegRead, best, HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders, My Video
    }
    return memo := best
}

FfmpegPath() {
    static memo := "", memoT := 0
    if (memo != "" && FileExist(memo))
        return memo
    if (memoT && A_TickCount - memoT < 3000)
        return ""
    memoT := A_TickCount
    for _, f in [A_ScriptDir "\ffmpeg.exe", A_ScriptDir "\ffmpeg\ffmpeg.exe"]
        if (FileExist(f))
            return memo := f
    EnvGet, pth, PATH
    for _, d in StrSplit(pth, ";", " """)
        if (d != "" && FileExist(RTrim(d, "\") "\ffmpeg.exe"))
            return memo := RTrim(d, "\") "\ffmpeg.exe"
    return ""
}

ClipFiles(dir) {
    list := {}
    Loop, Files, %dir%\*, FR
        if A_LoopFileExt in mp4,mkv,mov,flv,ts,m4v
            list[A_LoopFileFullPath] := A_LoopFileSize
    return list
}

; how much of the clip is kept: 25 seconds for a find of 1 in 1,000,000,000 or rarer, otherwise 15
ClipSecs(rarity) {
    return (RegExMatch(rarity, "1/([\d,]+)", m) && StrReplace(m1, ",") + 0 >= 1000000000) ? 25 : 15
}

; starts a clip for a find whose name was first seen at t0 (tick count). Returns the clip, or "" when clips are off.
ClipStart(t0, rarity := "") {
    global ClipApp, ClipKeys, ClipJobs
    if (ClipApp = "off")
        return ""
    q := ClipHotkey(ClipKeys[ClipApp])
    c := {state: "wait", press: t0 + 5000, hot: q, dir: ClipDir(), began: A_TickCount, file: "", src: "", why: "", pass: 1, secs: ClipSecs(rarity)}
    if (!IsObject(q))
        c.state := "failed", c.why := "no clip hotkey set"
    else
        c.before := (c.dir != "") ? ClipFiles(c.dir) : {}   ; to know afterwards which video is new
    ClipJobs.Push(c)
    SetTimer, ClipLabel, 50
    return c
}

ClipFail(c, why) {
    c.state := "failed", c.why := why
    DebugLog("clip: " why)
}

ClipStep(c) {
    global ClipApp
    now := A_TickCount
    if (c.state = "wait") {
        if (now < c.press)
            return
        ClipPress(c.hot)
        c.state := "find", c.t := A_TickCount, c.look := 0
        DebugLog("clip: pressed " c.hot.name ", " Round((A_TickCount - c.press + 5000) / 1000, 1) " s after the find")
        if (c.dir = "" || !InStr(FileExist(c.dir), "D"))
            ClipFail(c, "clips folder not found")
        return
    }
    if (c.state = "find") {
        if (now < c.look)
            return
        c.look := now + 700
        if (c.src = "") {
            for f, sz in ClipFiles(c.dir)
                if (!c.before.HasKey(f) && sz > 50000 && (c.src = "" || sz < c.size))   ; (a split long recording is bigger)
                    c.src := f, c.size := sz, c.since := now
            if (c.src = "" && now - c.t > 45000)
                ClipFail(c, "no new video appeared in " c.dir (ClipApp = "obs" ? " - is the Replay Buffer started in OBS?" : " - is Medal running and recording Roblox?"))
            return
        }
        FileGetSize, sz, % c.src
        if (sz != c.size) {
            c.size := sz, c.since := now
        } else if (now - c.since > 1500) {             ; finished: not growing, and nobody is writing to it any more
            h := FileOpen(c.src, "r-w")
            if (IsObject(h)) {
                h.Close()
                ClipShrink(c)
                return
            }
        }
        if (now - c.t > 90000)
            ClipFail(c, "the clip was never finished: " c.src)
        return
    }
    if (c.state = "shrink") {
        Process, Exist, % c.pid
        if (ErrorLevel) {
            if (now - c.t > 120000) {
                Process, Close, % c.pid
                ClipFail(c, "shrinking the clip took too long")
            }
            return
        }
        FileGetSize, sz, % c.out
        if (sz > 7800000 && c.pass < 3) {
            c.pass++
            ClipShrink(c)
        } else if (sz > 20000 && sz <= 7800000) {
            c.file := c.out, c.state := "done"
            DebugLog("clip: ready (last " c.secs " s), " Round(sz / 1000000, 1) " MB, " Round((now - c.press) / 1000) " s after the hotkey (" c.src ")")
        } else
            ClipFail(c, "ffmpeg could not make a small copy of " c.src)
    }
}

; the last 15 (or 25) seconds, at most 720p high, small enough for any Discord server (8 MB)
ClipShrink(c) {
    static num := 0
    ff := FfmpegPath()
    if (ff = "") {
        FileGetSize, sz, % c.src
        if (sz <= 7800000 && RegExMatch(c.src, "i)\.mp4$"))
            c.file := c.src, c.state := "done"
        else
            ClipFail(c, "ffmpeg.exe is missing next to BMR.ahk, and the clip is too big without it (" Round(sz / 1000000) " MB)")
        return
    }
    num := Mod(num + 1, 6)
    c.out := A_Temp "\bmr_clip_" num "_" c.pass ".mp4", src := c.src, out := c.out
    if (FileExist(out))
        FileDelete, %out%
    br := Round(Min(3500, 58000 / c.secs - 170) * 0.7 ** (c.pass - 1))      ; a longer clip gets fewer bits per second, for the same size
    cmd := """" ff """ -hide_banner -loglevel error -nostdin -y -sseof -" c.secs + 0.3 " -i """ src """ -map 0:v:0 -map 0:a:0? -vf ""scale=-2:'min(720,ih)',fps=60"" -c:v libx264 -preset veryfast -threads 4 -b:v " br "k -maxrate " Round(br * 1.1) "k -bufsize " br "k -pix_fmt yuv420p -c:a aac -b:a 128k -ac 2 -movflags +faststart """ out """"
    Run, %cmd%, %A_Temp%, Hide UseErrorLevel, pid
    if (ErrorLevel || !pid) {
        ClipFail(c, "ffmpeg.exe could not be started")
        return
    }
    Process, Priority, %pid%, BelowNormal
    c.pid := pid, c.state := "shrink", c.t := A_TickCount
}

ClipLabel:
    ClipTick()
return

ClipTick() {
    global ClipJobs, ClipWait
    static busy := false
    if (busy)
        return
    busy := true, i := 1
    while (i <= ClipJobs.Length()) {
        c := ClipJobs[i]
        try ClipStep(c)
        catch e
            ClipFail(c, "error: " (IsObject(e) ? e.Message " (line " e.Line ")" : e))
        if (c.state = "done" || c.state = "failed")
            ClipJobs.RemoveAt(i)
        else
            i++
    }
    ; messages that were waiting for their clip
    i := 1
    while (i <= ClipWait.Length()) {
        w := ClipWait[i], c := w.clip
        if (c.state = "done" || c.state = "failed" || A_TickCount - c.began > 240000) {
            ClipWait.RemoveAt(i)
            if (c.state != "done")
                JS("toast", "No clip: " (c.why != "" ? c.why : "it took too long"), 1)
            HookRare(w.block, w.rarity, w.hud, w.ping, w.test, w.biome, w.found, (c.state = "done") ? c.file : "")
        } else
            i++
    }
    if (!ClipJobs.Length() && !ClipWait.Length())
        SetTimer, ClipLabel, Off
    busy := false
}

; the rare find message with the video inside the box. Only Discord's newer message layout can do that.
RareVideoJson(block, rarity, hud, bio, color, foundT, mention, test) {
    icon := IconOK(), dot := "  \u2022  "
    head := "**BMR**\n\ud83c\udf89 **RARE FIND" (test ? " (TEST)" : "") "**"
    big := "# YOU FOUND\n# " JsonEsc(block) "\n## " JsonEsc(rarity)
    info := "\ud83c\udf0d **Biome** " JsonEsc(bio) dot "\u2601\ufe0f **Weather** " JsonEsc(hud.weather) dot "\ud83d\udd52 **Time of day** " JsonEsc(TodText(hud))
        . "\n\ud83c\udf40 **Luck** " JsonEsc((hud.luck != "") ? hud.luck : "Unknown") dot "\u23f0 **Found** <t:" foundT ":R>"
    top := "{""type"":10,""content"":""" head """},{""type"":10,""content"":""" big """}"
    if (icon)
        top := "{""type"":9,""components"":[" top "],""accessory"":{""type"":11,""media"":{""url"":""attachment://bmr.png""}}}"
    box := top ",{""type"":10,""content"":""" info """},{""type"":12,""items"":[{""media"":{""url"":""attachment://rare.mp4""}}]}"
        . ",{""type"":10,""content"":""-# BMR v" BmrVer " \u2022 by melonking665 \u2022 [github.com/MelonKing65/BMR](https://github.com/MelonKing65/BMR) \u2022 <t:" UnixNow() ":f>""}"
    p := "{""username"":""BMR"",""flags"":32768,""allowed_mentions"":{""parse"":[""users"",""roles""]},""components"":["
    if (mention != "")
        p .= "{""type"":10,""content"":""" JsonEsc(mention) """},"
    return p "{""type"":17,""accent_color"":" color ",""components"":[" box "]}]}"
}

; ---------- buttons in the Clips tab ----------
; "Press it": waits for the next key and fills it in
UI_ClipKey() {
    global ClipApp
    if (ClipApp = "off")
        return "Pick Medal or OBS first"
    SetTimer, ClipKeyLabel, -50
    return ""
}

ClipKeyLabel:
    clipEnds := "{Esc}{Home}{End}{PgUp}{PgDn}{Insert}{Delete}{PrintScreen}{Pause}{NumpadAdd}{NumpadSub}{NumpadMult}{NumpadDiv}{NumpadDot}"
    Loop, 24
        clipEnds .= "{F" A_Index "}"
    Loop, 10
        clipEnds .= "{Numpad" (A_Index - 1) "}"
    Input, clipK, L1 T8 M, %clipEnds%
    clipE := ErrorLevel
    clipN := InStr(clipE, "EndKey:") ? SubStr(clipE, 8) : ((clipE = "Max") ? clipK : "")
    if (clipN = "" || clipN = "Escape" || clipN = "Esc") {
        JS("toast", "No key pressed", 1)
        return
    }
    clipM := (GetKeyState("Ctrl", "P") ? "Ctrl+" : "") (GetKeyState("Alt", "P") ? "Alt+" : "") (GetKeyState("Shift", "P") ? "Shift+" : "") ((GetKeyState("LWin", "P") || GetKeyState("RWin", "P")) ? "Win+" : "")
    if (Asc(clipN) > 0 && Asc(clipN) < 27 && StrLen(clipN) = 1)     ; Ctrl+letter arrives as a control character
        clipN := Chr(Asc(clipN) + 64)
    UI_SetClip("key", clipM clipN)
    JS("clipState", ClipJson())
return

UI_ClipBrowse() {
    global ClipApp
    if (ClipApp = "off")
        return "Pick Medal or OBS first"
    SetTimer, ClipBrowseLabel, -50
    return ""
}

ClipBrowseLabel:
    clipStartDir := ClipDir()
    FileSelectFolder, clipD, *%clipStartDir%, 0, The folder where your clips are saved
    if (clipD != "") {
        UI_SetClip("dir", clipD)
        JS("clipState", ClipJson())
    }
return

; "Test clip": presses the hotkey now and sends a test message with whatever was clipped
UI_ClipTest() {
    global ClipApp, ClipKeys, ClipWait
    if (ClipApp = "off")
        return "Pick Medal or OBS first"
    q := ClipHotkey(ClipKeys[ClipApp])
    if (!IsObject(q))
        return q
    if (!HookValid())
        return "Enter your webhook in the Webhook tab first"
    if (ClipWait.Length())
        return "A clip is already being made"
    c := ClipStart(A_TickCount - 4500)
    lk := BlockLookup("Geode")
    ClipWait.Push({clip: c, block: IsObject(lk) ? lk.name : "Geode", rarity: IsObject(lk) ? lk.rarity : "1/4,750,000", hud: {weather: "Clear", tod: "Night", clock: "00:29", luck: "x3.36", biome: "overworld"}, ping: false, test: true, biome: "overworld", found: UnixNow()})
    return ""
}
; ------------------------------ WATCH ONLY: NO COLLECTING, READING IN THE BACKGROUND ------------------------------
; "Collect blocks" off: BMR only looks. It never clicks or brings Roblox to the front, and reads the picture of
; the Roblox window itself, so other windows may cover it. (A minimised Roblox draws nothing, so nothing can be read.)

LoadWatch() {
    global
    local v
    IniRead, v, %iniFile%, Macro, collect, 1
    CollectOn := (v = 0) ? 0 : 1
    IniRead, v, %iniFile%, Macro, stay, 1
    StayOn := (v = 0) ? 0 : 1
}

UI_SetWatch(kind, val) {
    global CollectOn, StayOn, iniFile
    val := val ? 1 : 0
    if (kind = "collect")
        CollectOn := val
    else if (kind = "stay")
        StayOn := val
    else if (kind = "santa") {
        UI_SetPres(val)
        return
    } else
        return
    IniWrite, %val%, %iniFile%, Macro, %kind%
}

WatchJson() {
    global CollectOn, StayOn, PresOn
    return "{""collect"":" (CollectOn ? 1 : 0) ",""stay"":" (StayOn ? 1 : 0) ",""santa"":" (PresOn ? 1 : 0) "}"
}

; true while BMR only looks (not collecting, not on a shop trip, not rejoining)
Watching() {
    global running, NowMode, Collecting, ShopNow, Rejoining
    return running && NowMode = "watch" && !Collecting && !ShopNow && !Rejoining
}

WatchStatus() {
    global running, paused, CollectOn, BackState, MsPlace, MsHalt, MsMode, NowMode, MpNow
    if (!running && MsPlace)
        return "Places blocks when started."
    if (!running)
        return CollectOn ? "Collects blocks when started." : "Only watches when started."
    if (paused)
        return "Paused."
    if (MpNow)
        return "Reading your milestones."
    if (MsPlace && MsHalt)
        return "Placing stopped: block not picked up."
    if (MsMode = "hell")
        return "Dying in Hell."
    if (NowMode = "place" && MsMode = "place")
        return "Placing blocks."
    if (!Watching())
        return (NowMode = "collect") ? "Collecting blocks." : "Busy in the game."
    if (WinActive("ahk_exe RobloxPlayerBeta.exe"))
        return "Watching Roblox."
    if (BackState = "min")
        return "Roblox is minimised: can't read it."
    if (BackState = "size")
        return "Roblox must be fullscreen to read it."
    if (BackState = "black" || BackState = "hung")
        return "Can't see the Roblox window."
    return "Watching in the background."
}

; the main loop's part when it is not collecting
WatchLoop() {
    global CycleStart
    StayConnected(true)
    Loop
    {
        CycleStart := A_TickCount                      ; no resets here, so no failsafe either
        if (ActMode() != "watch")
            return
        Wait(500)
        StayConnected()
    }
}

; Roblox disconnects after 20 minutes without input. After 15 minutes Roblox gets a tiny camera nudge (left, right)
; and the window that was in use comes back straight away. Waits for a moment without typing, at most 3 minutes.
StayConnected(reset := false) {
    global StayOn, paused
    static last := 0
    if (reset || !last || (WinActive("ahk_exe RobloxPlayerBeta.exe") && A_TimeIdlePhysical < 1000)) {
        last := A_TickCount                            ; playing by hand counts too
        return
    }
    idle := A_TickCount - last
    if (!StayOn || paused || idle < 900000 || (A_TimeIdlePhysical < 3000 && idle < 1080000))
        return
    last := A_TickCount
    back := WinExist("A")
    WinGet, mm, MinMax, ahk_exe RobloxPlayerBeta.exe
    EnsureRoblox()
    if (!WinActive("ahk_exe RobloxPlayerBeta.exe"))
        return
    for _, k in ["Left", "Right"] {
        KeySend("{" k " down}")
        Sleep, 60
        KeySend("{" k " up}")
        Sleep, 40
    }
    if (mm = -1)
        WinMinimize, ahk_exe RobloxPlayerBeta.exe
    ReturnTo(back)
    DebugLog("stay connected: nudged the camera")
}

ReturnTo(hwnd) {
    if (hwnd && WinExist("ahk_id " hwnd) && !WinActive("ahk_id " hwnd))
        try WinActivate, ahk_id %hwnd%
}

; ---------- where every screen read gets its picture from ----------
; normally the screen; while watching with another window in front: the picture of the Roblox window
ScrDC() {
    global BackForce, BackDC, BackT
    if (BackForce || (Watching() && !WinActive("ahk_exe RobloxPlayerBeta.exe"))) {
        if (!BackDC || A_TickCount - BackT > 150)
            BackGrab()
        if (BackDC)
            return BackDC
    }
    return DllCall("GetDC", "Ptr", 0, "Ptr")
}

ScrFree(dc) {
    global BackDC
    if (dc != BackDC)
        DllCall("ReleaseDC", "Ptr", 0, "Ptr", dc)
}

; is there a usable picture of the covered Roblox window?
BackOk() {
    global BackState, BackT
    static said := ""
    if (A_TickCount - BackT > 150)
        BackGrab()
    if (BackState != said) {
        said := BackState
        DebugLog("background reading: " (BackState = "ok" ? "the Roblox window can be read" : (BackState = "min" ? "Roblox is minimised" : (BackState = "size" ? "Roblox is not fullscreen" : "the Roblox window can not be read (" BackState ")"))))
        if (BackState != "ok" && BackState != "none")
            JS("toast", WatchStatus(), 1)
    }
    return BackState = "ok"
}

; copies the Roblox window into BackDC, brought to screen size. BackState: ok / min / size / black / hung / none
BackGrab() {
    global BackDC, BackT, BackState
    static bmp := 0, bits := 0, dark := 0
    if (!BackDC) {
        BackDC := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
        bmp := BackBitmap(BackDC, A_ScreenWidth, A_ScreenHeight, bits)
        DllCall("SelectObject", "Ptr", BackDC, "Ptr", bmp, "Ptr")
    }
    BackT := A_TickCount
    hw := WinExist("ahk_exe RobloxPlayerBeta.exe")
    if (!hw)
        return BackState := "none"
    if (DllCall("IsIconic", "Ptr", hw))
        return BackState := "min"
    if (DllCall("IsHungAppWindow", "Ptr", hw))
        return BackState := "hung"
    VarSetCapacity(rc, 16, 0)
    DllCall("GetClientRect", "Ptr", hw, "Ptr", &rc)
    cw := NumGet(rc, 8, "Int"), ch := NumGet(rc, 12, "Int")
    if (cw < 640 || ch < 360 || Abs(cw / ch - A_ScreenWidth / A_ScreenHeight) > 0.03)
        return BackState := "size"
    if (cw = A_ScreenWidth && ch = A_ScreenHeight)
        got := PrintGame(hw, BackDC)
    else {
        dcT := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr"), bitsT := 0
        bmT := BackBitmap(dcT, cw, ch, bitsT), obT := DllCall("SelectObject", "Ptr", dcT, "Ptr", bmT, "Ptr")
        got := PrintGame(hw, dcT)
        DllCall("SetStretchBltMode", "Ptr", BackDC, "Int", 4), DllCall("SetBrushOrgEx", "Ptr", BackDC, "Int", 0, "Int", 0, "Ptr", 0)
        DllCall("StretchBlt", "Ptr", BackDC, "Int", 0, "Int", 0, "Int", A_ScreenWidth, "Int", A_ScreenHeight, "Ptr", dcT, "Int", 0, "Int", 0, "Int", cw, "Int", ch, "UInt", 0x00CC0020)
        DllCall("SelectObject", "Ptr", dcT, "Ptr", obT), DllCall("DeleteObject", "Ptr", bmT), DllCall("DeleteDC", "Ptr", dcT)
    }
    DllCall("GdiFlush")
    ; a completely black picture means that Windows could not get at the game's picture
    lit := false, n := A_ScreenWidth * A_ScreenHeight, i := n // 400
    while (i < n) {
        if (NumGet(bits + i * 4, "UInt") & 0xFFFFFF) {
            lit := true
            break
        }
        i += n // 397
    }
    dark := (got && lit) ? 0 : dark + 1
    if (!dark)
        return BackState := "ok"
    return BackState := (dark >= 5) ? "black" : "wait"         ; a loading screen may be black for a moment
}

; Windows copies the window's picture, also when it is covered. 3 = only the inside, including 3D content.
PrintGame(hw, dc) {
    return DllCall("PrintWindow", "Ptr", hw, "Ptr", dc, "UInt", 3)
}

BackBitmap(dc, w, h, ByRef bits) {
    VarSetCapacity(bi, 40, 0), bits := 0
    NumPut(40, bi, 0, "UInt"), NumPut(w, bi, 4, "Int"), NumPut(-h, bi, 8, "Int"), NumPut(1, bi, 12, "UShort"), NumPut(32, bi, 14, "UShort")
    return DllCall("CreateDIBSection", "Ptr", dc, "Ptr", &bi, "UInt", 0, "Ptr*", bits, "Ptr", 0, "UInt", 0, "Ptr")
}

; ---------- "While tabbed out" button (Tests tab) ----------
UI_BackTest() {
    global running, NavBusy, TestBusy
    if (running || NavBusy || TestBusy)
        return "Stop the macro first"
    SetTimer, BackTestLabel, -5000
    return ""
}

BackTestLabel:
    TestBusy := true, BackForce := true
    try {
        Loop, 6
        {
            BackT := 0
            BackGrab()
            if (BackState != "wait")
                break
            Sleep, 200
        }
        backWhere := WinActive("ahk_exe RobloxPlayerBeta.exe") ? "Roblox was in front" : "Roblox was in the background"
        if (BackState = "ok") {
            CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, A_ScriptDir "\debug_background.png", 0.5)
            backH := ReadHud(true)
            backR := (backH.biome != "" || backH.tod != "Unknown") ? "works. Biome: " (backH.biome != "" ? BName[backH.biome] : "Unknown") ", weather: " backH.weather ", time: " TodText(backH) ", luck: " (backH.luck != "" ? backH.luck : "Unknown") : "got a picture, but could not read the icons (see debug_background.png)"
        } else
            backR := {none: "Roblox is not open", min: "Roblox is minimised, that can not be read", size: "Roblox must be fullscreen"}[BackState]
        if (backR = "")
            backR := "Windows does not show BMR the Roblox window (" BackState ")"
    } catch backE
        backR := "error: " (IsObject(backE) ? backE.Message " (line " backE.Line ")" : backE)
    BackForce := false, TestBusy := false
    DebugLog("background test (" backWhere "): " backR)
    JS("toast", "Background test: " backR, InStr(backR, "works") ? 0 : 1)
    JS("testDone", "Background test, " backWhere ": " backR)
return
; ------------------------------ BLOCKS COLLECTED (the red number on the inventory) ------------------------------
; The number goes up by 1 for every block picked up, and starts again when the inventory is looked at. So it is
; followed during the whole session: every increase is added up, and after a restart it counts on from there.

BagReset() {
    global BagLast, BagTotal, BagSeen, BagNext, BagMiss, BagCand, BagHits
    BagLast := "", BagTotal := 0, BagSeen := false, BagNext := 0, BagMiss := 0, BagCand := "", BagHits := 0
}

; reads the number once: 1335, or "" when it can not be read (hidden behind a menu, fading, ...)
BagRead() {
    q := A_ScreenHeight / 1440
    ; the red just above the digits must be there
    g := ShopGrab(472 * q, 590 * q, 38 * q, Max(2, 4 * q), buf)
    if (!IsObject(g))
        return ""
    red := 0, n := g.w * g.h
    Loop, %n%
    {
        c := NumGet(buf, A_Index * 4 - 4, "UInt")
        if ((c >> 16 & 255) > 170 && (c >> 8 & 255) < 125 && (c & 255) < 130)
            red++
    }
    if (red < 0.8 * n)
        return ""
    img := NavGrab(Round(380 * q), Round(588 * q), Round(222 * q), Round(52 * q))
    if (!IsObject(img))
        return ""
    w := img.w, h := img.h, p := img.g, N1 := w * h
    ; every white shape on its own: pixels that touch each other (a comma can sit right under the next digit)
    VarSetCapacity(mk, N1, 0), VarSetCapacity(st, N1 * 4 + 64, 0), all := []
    i := 0
    while (i < N1) {
        if (NumGet(p + i, "UChar") > 185)
            NumPut(1, mk, i, "UChar")
        i++
    }
    i := 0
    while (i < N1) {
        if (NumGet(mk, i, "UChar") != 1) {
            i++
            continue
        }
        e := {x0: w, x1: 0, y0: h, y1: 0, px: []}, top := 1, NumPut(i, st, 0, "UInt"), NumPut(2, mk, i, "UChar")
        while (top) {
            top--, k := NumGet(st, top * 4, "UInt"), y := k // w, x := k - y * w, e.px.Push(k)
            e.x0 := (x < e.x0) ? x : e.x0, e.x1 := (x >= e.x1) ? x + 1 : e.x1, e.y0 := (y < e.y0) ? y : e.y0, e.y1 := (y >= e.y1) ? y + 1 : e.y1
            if (x > 0 && NumGet(mk, k - 1, "UChar") = 1)
                NumPut(2, mk, k - 1, "UChar"), NumPut(k - 1, st, top * 4, "UInt"), top++
            if (x < w - 1 && NumGet(mk, k + 1, "UChar") = 1)
                NumPut(2, mk, k + 1, "UChar"), NumPut(k + 1, st, top * 4, "UInt"), top++
            if (y > 0 && NumGet(mk, k - w, "UChar") = 1)
                NumPut(2, mk, k - w, "UChar"), NumPut(k - w, st, top * 4, "UInt"), top++
            if (y < h - 1 && NumGet(mk, k + w, "UChar") = 1)
                NumPut(2, mk, k + w, "UChar"), NumPut(k + w, st, top * 4, "UInt"), top++
        }
        e.c := (e.x0 + e.x1) / 2
        if (e.px.Length() > 8 * q * q && e.y1 - e.y0 <= 36 * q) {        ; (bright scenery beside the badge is bigger)
            k := all.Length() + 1
            while (k > 1 && all[k - 1].c > e.c)
                k--
            all.InsertAt(k, e)
        }
        i++
    }
    ; the text sits in the middle of the badge: start there and go outwards until there is a wide gap
    mid := 110.5 * q, gap := 13 * q, s0 := 0
    for k, e in all
        if (e.x0 - mid <= gap && mid - e.x1 <= gap && (!s0 || Abs(e.c - mid) < Abs(all[s0].c - mid)))
            s0 := k
    if (!s0)
        return ""
    s1 := s0
    while (s0 > 1 && all[s0].x0 - all[s0 - 1].x1 <= gap)
        s0--
    while (s1 < all.Length() && all[s1 + 1].x0 - all[s1].x1 <= gap)
        s1++
    gl := [], dh := 0
    VarSetCapacity(mk, N1, 0), DllCall("RtlZeroMemory", "Ptr", &mk, "UPtr", N1)
    Loop, % s1 - s0 + 1
        e := all[s0 + A_Index - 1], gl.Push(e), dh := Max(dh, e.y1 - e.y0)
    if (dh < 16 * q || gl.Length() > 9)
        return ""
    for _, e in gl
        if (e.y1 - e.y0 >= 0.6 * dh)                   ; only the digits, without the commas
            for _, k in e.px
                NumPut(1, mk, k, "UChar")
    t := "", tpl := BagDigits()
    for _, e in gl {
        if (e.y1 - e.y0 < 0.6 * dh)
            t .= ","
        else {
            t .= GlyphDigit(mk, w, e, tpl, far)
            if (far > 7)                               ; not like any digit
                return ""
        }
    }
    return RegExMatch(t, "^(0|[1-9]\d{0,2}(,\d{3})*)$") ? StrReplace(t, ",") + 0 : ""
}

; one look, about every 10 seconds while the macro runs. A number only counts when the next look agrees with it.
; Returns true when a number was accepted.
BagStep() {
    global BagLast, BagTotal, BagSeen, BagNext, BagMiss, BagCand, BagHits
    n := BagRead()
    if (n = "") {
        BagCand := "", BagHits := 0, BagNext := A_TickCount + 1500
        if (BagLast = "" && ++BagMiss >= 3) {          ; the icons are there but no red number: nothing in it yet
            BagMiss := 0, s := HudScan()
            if (s.ok)
                BagLast := 0
        }
        return false
    }
    BagHits := (BagCand != "" && n >= BagCand && n - BagCand <= 300) ? BagHits + 1 : 1
    BagCand := n
    if (BagHits < ((BagLast != "" && n < BagLast) ? 4 : 2)) {
        BagNext := A_TickCount + 200
        return false
    }
    if (BagLast = "")
        DebugLog("blocks: the inventory shows " n " at the start")
    else if (n < BagLast) {
        DebugLog("blocks: the inventory number started again (" BagLast " -> " n ")")
        BagTotal += n
    } else
        BagTotal += n - BagLast
    BagLast := n, BagSeen := true, BagCand := "", BagHits := 0, BagNext := A_TickCount + 10000
    return true
}

; the last look when the macro stops (at most 1.5 seconds), for the "Macro Stopped" message
BagFinal() {
    global BagLast, BagTotal, BagSeen, BagCand, BagHits, BackForce, BackState
    BagCand := "", BagHits := 0, was := BackForce, ok := false
    if (RobloxOpen()) {
        try {
            if (!WinActive("ahk_exe RobloxPlayerBeta.exe"))
                BackForce := true, BackGrab()          ; another window is in front: read the covered game
            t0 := A_TickCount
            while (!ok && A_TickCount - t0 < 1500 && !(BackForce && BackState != "ok")) {
                ok := BagStep()
                Sleep, 60
            }
        } catch e
            DebugLog("blocks: last look failed: " (IsObject(e) ? e.Message : e))
        BackForce := was
    }
    DebugLog("blocks collected this session: " (BagSeen ? BagTotal : "could not be read") (ok ? ", the inventory shows " BagLast : " (no last look possible)"))
}

BagText() {
    global BagTotal, BagSeen
    return BagSeen ? Commas(BagTotal) : "Could not be read"
}

; digit samples from the badge: digit, width/height x10, 8 x 12 ink levels (like hud\digits.txt)
BagDigits() {
    static T := ""
    if (IsObject(T))
        return T
    s := ""
    s .= "0900afff000bfffff34ffb8ffabfd008fdffa005ffffa005ffffa005ffffa005ffbfa005ff8ff84dfa0bfffff300affd40|"
    s .= "08000ff0000bffffb00ffffff88ff40bfbfff008ffff8008ffff8008ffff8008ffbfb008ff8ff008ff4ffbbff804ffffb0|"
    s .= "08000ff80004ffffb40ffffff88ff408fffff000fffff000fffff000fffff000fffff008ff0ff80fff0bfffff4008bfb40|"
    s .= "0803bfff500dfffff34ffa8ffabff304fffff000fffff000fffff000fffff000fffff004ff8ff80bfd0ffffff805afff80|"
    s .= "1600004fff000bffff04bfffff8fffffff8ffb0fff03300fff00000fff00000fff00000fff00000fff00000fff00000fff|"
    s .= "160000bffb004fffff08ffffffffffbfff0bb08fff00008fff00008fff00008fff00008fff00008fff00008fff00004ffb|"
    s .= "160008fff800bfffff8bfffffffffbffff8f400fff00000fff00000fff00000fff00000fff00000fff00000fff00000ffb|"
    s .= "1600000ff8000bfffb00fffff88bfffff80ff80ff808800ff800000ff800000ff800000ff800000ff800000ff800000ffb|"
    s .= "28008dfa400dfffff54ffdbffabff30aff88800aff00003df80005ffb0004ffd0008fff3004fff8000ffffffffffffffff|"
    s .= "280008f80004ffffb00ffffff8fff40bfffff008ff00000ff80004bfb0000fff0000bff40008ff80008fffb888ffffffff|"
    s .= "280000800004ffffb00ffbbff8fff008ff888008ff00004ff80000fff0004bfb4004ffb0000fff8000ffffffffffffffff|"
    s .= "28000ff80008ffffb00ffffff88ff40ff88f8008f800004ff80004ffb0000fff0004bff4000fff80008fffbffbbfffffff|"
    s .= "388ffffff58ffffff50888dff30003ff80000dfb00008fff80008ffff800000bfd000008ffffb00bffbffffffa08dfff82|"
    s .= "388ffffff08ffffff08ffffff00004ff40000ff80000bff80000fffff400000ff800000ffbff000ff8fff8bff44bffff80|"
    s .= "380ffffff80ffffff80ffffff80000bfb00008ff00004fff4000488ffb000008ff884004fffff008ff8ffffffb048ffb40|"
    s .= "388ffffffa8ffffffa00008ff30003ff40004ffa0000ffffb300888ffd000005ff884005fffff54dff4ffffff805fffd80|"
    s .= "490000ff800004fff0000ffff0008ffff000ff8ff00bf48ff04fb08ff0fffffffaffffffffffffffff00008ff000004fb0|"
    s .= "4a0003ff500008ff50003fff50008faf5003fa5f5008f35f504fd05f80bfd8dffdffffffff8888dfd800005f5000005f50|"
    s .= "490000fff00004fff0000ffff0008ffff000ff8ff00bf88ff04fb08ff0ff808ff0ffffffffffffffff8888bff800008ff0|"
    s .= "4a0003ff50000dff50003fff5000dfdf5003f8af500df3af503fa0af50afa8dfd5ffffffffffffffff0000af800000af50|"
    s .= "580ffffff50ffffff50ff888804ff000008ffaff508ffffff348833ffa000008fd884008fdfff30ffabffffff808dffd80|"
    s .= "5808fffff808fffff80ffffff80ff000000ff000000ffffff40bf88bfb000008ff884000fffff008ff8ffb8ffb04ffffb0|"
    s .= "5808fffff808fffff808fffff80ff000000ff0ff000ffffff408840bff000000ff888004fffff80fff0ffffff8008ffb40|"
    s .= "5808fffff00ffffff00ffffff00ff000000ff0f8000fffffb008844bfb000008ff884008fffff00ff88ffffff4048ff840|"
    s .= "680008ff30000df80000bfd00003ff80000dffff504ffffff3bff85ffdffb004ffff8004fffff30bfd8ffffff807dfff80|"
    s .= "690000ff80000bfb00000ff80000bfb00008fff8000bffffb38ffb8bfa8ff008fabf8000ff8ff008fa4ffb8ff804ffffb0|"
    s .= "680008ff00000bfb00008ff00004ffb00008fff0004fffffb0bff88ffbff8008ffff8008ffff8008ffbffbbffb08ffff80|"
    s .= "680005ff30000dfb0000bff00003ffa0000dffffa04ffffff8bffa3bffffb000ffff8000fffff30bff4ffffffa05dfff82|"
    s .= "78ffffffffffffffff48888dff00000dfa00000ff500008ff30000ffb00008ff40000ffd00003ffa00008ff50000dfd000|"
    s .= "77ffffffffffffffffffffffff00000ff800000ff80000fff00008ff80000fff00000ffb00008ff80000bff00004ff8000|"
    s .= "78ffffffffffffffff00000dfd00000ff800004ff30000bfb00004ff80000bff00003ffa00005ff50000aff00000ff8000|"
    s .= "77ffffffffffffffffffffffff000008fb00000ff800008ff00004ff800008ff80000fff00008ff800008ff40000ff8000|"
    s .= "8903dfff500dfffff27ff65df88fd00af83ff87df50afffff25ffddff8cfc008fdffa005ffcfd10afb3ffffff605cffd80|"
    s .= "88000ff0000bffffb08ffffff88fb008f88ff00ff80ffffff04ffbbff4ff8008ffff8008ffff8008ff8ff88ffb08ffffb0|"
    s .= "88000ff8000bfffff40fff0ff80ff004ff0ff008f80bffbff40fff8ffbfff008ffff8000fffff008ff8fffbffb008ffb80|"
    s .= "88008ff8000bffffb08ff88ff88f800bf88f800ff84ffbffb04ffbbff4ff8008f8ff8008ffff800ff88ffbbff4048ff840|"
    s .= "98008dfb5008fffff84fffaffd8ff304fffff000ff8ff508ff0dfffffa03fffff30000ffa00008ff30000dfb0000dfa000|"
    s .= "98008ff0000bffffb08ffffff8ffb00ff8ff8008ffff800bfbbffbbff40ffffff0008bff40000fff00004ff40004ff8000|"
    s .= "980008800008ffffb04ffb8ffb8ff008ffff8008ff8ff40bff8ffffff808fffff00008ff40000fff00004ff40000ff4000|"
    s .= "98000ff80008fffff40ffffffffff40bffff8000ffffb004ff8fffbffb08fffff80048ffb00008ff00000ffb0000bfb000|"
    T := []
    for _, ln in StrSplit(RTrim(s, "|"), "|") {
        o := {d: SubStr(ln, 1, 1), ar: InStr("0123456789abcdef", SubStr(ln, 2, 1)) - 1, q: []}
        Loop, 96
            o.q.Push(InStr("0123456789abcdef", SubStr(ln, 2 + A_Index, 1)) - 1)
        T.Push(o)
    }
    return T
}
; ------------------------------ SANTA'S PRESENTS ------------------------------
; Every 30 minutes a present can be opened at Santa's pile. The present icon at the bottom right says "Ready!" then.
; The pile is somewhere else in every biome, so it is looked for on the map: it is the only place where many
; different colours sit right next to each other. The walk avoids lamps, rocks and edges.
; The big green button is only clicked when it is the free "Open!": the word itself has to be there, and nothing
; else. The "Skip" button (Robux) has a price, a Robux sign and red digits on it, and is never clicked.

LoadPres() {
    global PresOn, iniFile
    IniRead, v, %iniFile%, Presents, on, 1
    PresOn := (v = 0) ? 0 : 1
}

UI_SetPres(val) {
    global PresOn, PresNextTry, PresTries, iniFile
    PresOn := val ? 1 : 0, PresNextTry := 0, PresTries := 0
    IniWrite, %PresOn%, %iniFile%, Presents, on
}

; true when a present is waiting
PresDue() {
    global PresOn, PresReady, PresNextTry, ShopNow
    return PresOn && PresReady && !ShopNow && A_TickCount >= PresNextTry
}

; ---------- the icon ----------
; looks through the whole icon row, because other icons push the present along: "ready", "timer" or "" (no present icon)
PresLook() {
    global R
    static icon := "26:7b6f47 27:968648 28:7d565f 29:71515a 30:a99749 31:605745 36:453448 37:e8a333 38:fcc438 39:fdba32 40:fdbf34 41:fbbc35 42:d49739 46:6d4b5a 47:fba176 48:fab538 49:faaa2c 50:f57529 51:f67c29 52:f89b24 53:fbab2f 54:f27261 55:4c2b44 57:7e525e 58:fdc374 59:fdd746 60:fd8d59 61:fe8374 62:f96f69 63:f4653d 64:fdbf25 65:f17343 66:5b2d48 69:ee9d5c 70:fddb51 71:fd8864 72:fc8174 73:ea3a4f 74:ed4d3d 75:fdc026 76:ba462b 80:e99963 81:fde359 82:fa6449 83:f96460 84:da203c 85:df362b 86:fcbb1f 87:b23e30 91:e38053 92:fdd13e 93:f86b4f 94:f5575a 95:d1223c 96:df4132 97:fbae0e 98:a83332"
    T := HudIcons()
    if (!IsObject(T))
        return ""
    if (!T.HasKey("present")) {
        c := []
        for _, e in StrSplit(icon, " ") {
            q := StrSplit(e, ":"), v := "0x" q[2]
            c.Push([q[1] + 0, v >> 16 & 255, v >> 8 & 255, v & 255])
        }
        T["present"] := c
    }
    S := HudGrab(1720), res := "", sw := S.w, sh := S.h
    Loop, 15
    {
        k := 15 - A_Index                              ; usually the leftmost one
        cx := sw - (68.5 + k * 109.45) * R
        if (cx < 50 * R)
            continue
        hit := false
        for _, sft in [[0, 0], [0, -4], [0, 4], [-4, 0], [4, 0]] {
            sc := HudScore(HudCells(S, k, sft[1], sft[2]), "present", 22)
            if (sc < 22) {
                hit := true
                break
            }
            if (sc = 999 && A_Index = 1)
                break
        }
        if (!hit)
            continue
        ; the text under it: green letters = "Ready!", white digits = the countdown
        green := 0, white := 0, y := Round(sh - 60 * R)
        while (y < sh - 20 * R) {
            x := Round(cx - 54 * R)
            while (x < cx + 54 * R) {
                c := NumGet(S.bits + (y * sw + x) * 4, "UInt"), cr := c >> 16 & 255, cg := c >> 8 & 255, cb := c & 255
                if (cg > 190 && cg - cb > 70 && cg - cr > 25)
                    green++
                else if (cr > 220 && cg > 220 && cb > 220)
                    white++
                x++
            }
            y++
        }
        res := (green > 500 * R * R && white < 200 * R * R) ? "ready" : ((white > 300 * R * R) ? "timer" : "")
        break
    }
    DllCall("SelectObject", "Ptr", S.dc, "Ptr", S.obm), DllCall("DeleteObject", "Ptr", S.bm), DllCall("DeleteDC", "Ptr", S.dc)
    return res
}

; one look, every 5 seconds while the macro runs; "Ready!" counts when it is there twice in a row
PresStep() {
    global PresReady, PresNext, PresHits, PresOn
    PresNext := A_TickCount + 5000
    if (!PresOn)
        return
    st := PresLook()
    if (st = "ready") {
        PresHits++, PresNext := A_TickCount + (PresHits < 2 ? 900 : 5000)
        if (PresHits >= 2 && !PresReady)
            PresReady := true, DebugLog("santa: a present is ready")
    } else if (st = "timer")
        PresHits := 0, PresReady := false
}

; ---------- one whole trip ----------
PresTrip() {
    global ShopNow, PresNow, PresReady, PresNextTry, PresTries, PresHits, PresNext, CycleStart, CurBiome, BName, restartReq
    static cut := 0
    logF := A_ScriptDir "\BMR_santa.txt", sz := 0
    try FileGetSize, sz, %logF%
    if (sz > 300000)
        try FileDelete, %logF%
    ShopNow := true, PresNow := true, res := "", biome0 := CurBiome
    NavLog(logF, "`r`n=== " A_Now "  trip to Santa's presents" (PresTries ? ", retry " PresTries : "") ", screen " A_ScreenWidth "x" A_ScreenHeight ", biome " BName[CurBiome])
    JS("toast", "Going to Santa's presents")
    try {
        CycleStart := A_TickCount
        ResetAndAim(true)
        res := PresWalk(logF)
        if (res = "stopped")
            throw "stopped"
        if (res = "ok")
            res := PresVisit(logF)
    } catch e {
        if (!IsObject(e))
            throw e
        res := "error: " e.Message " (line " e.Line ")"
    } finally {
        ShopNow := false, PresNow := false
        NavKeys("")
        ReleaseKeys()
        CycleStart := A_TickCount
    }
    NavLog(logF, "trip result: " res)
    PresHits := 0, PresNext := 0
    if (res = "ok" || res = "not ready") {
        PresReady := false, PresTries := 0, cut := 0, PresNextTry := A_TickCount + 20000
        if (res = "ok")
            DebugLog("santa: present opened"), JS("toast", "Santa's present opened")
        return
    }
    if ((CurBiome != biome0 || restartReq) && cut < 5) {
        cut++                                          ; the bio changed, so the pile has moved: just start over
        return
    }
    PresTries++
    DebugLog("santa try " PresTries " failed: " res)
    if (PresTries >= 3) {
        PresTries := 0, cut := 0, PresNextTry := A_TickCount + 300000
        JS("toast", "Santa's presents: trying again in 5 minutes", 1)
    }
}

; ---------- finding the pile ----------
; may the pile be here? The main island up to the collecting area, without the crate shop.
PresPlace(x, y) {
    return y > 3.6 && y < 8.2 && x > -3 && x < 4.4 && !(x < -1.95 && y > 4.9 && y < 7.7)
}

; colour variety around a map area: list of {s: strength, x, y} (map), strongest first
PresFind(S, x0, y0, x1, y1, most := 4) {
    k := A_ScreenHeight / 1440, ca := Cos(S.ang), sa := Sin(S.ang)
    u0 := 99999, v0 := 99999, u1 := -99999, v1 := -99999
    for _, c in [[x0, y0], [x1, y0], [x0, y1], [x1, y1]] {
        ox := c[1] - S.x, oy := c[2] - S.y
        NavToScreen(ca * ox - sa * oy, sa * ox + ca * oy, S.D, u, v)
        u0 := Min(u0, u), u1 := Max(u1, u), v0 := Min(v0, v), v1 := Max(v1, v)
    }
    m := 28 * k, hx := A_ScreenWidth / 2, hy := A_ScreenHeight / 2
    gx0 := Max(600 * k, hx + u0 - m), gy0 := Max(60 * k, hy + v0 - m), gx1 := Min(A_ScreenWidth - 60 * k, hx + u1 + m), gy1 := Min(A_ScreenHeight - 200 * k, hy + v1 + m)
    if (gx1 - gx0 < 3 * m || gy1 - gy0 < 3 * m)
        return []
    g := ShopGrab(gx0, gy0, gx1 - gx0, gy1 - gy0, buf)
    if (!IsObject(g))
        return []
    w := g.w, h := g.h
    VarSetCapacity(wk, w * h * 28 + 64, 0), VarSetCapacity(win, 12, 0)
    NumPut(Max(0, Round(k - 0.3)), win, 0, "Int"), NumPut(Round(9 * k), win, 4, "Int"), NumPut(Round(16 * k), win, 8, "Int")
    DllCall(NavCode(), "Int", 5, "Ptr", &buf, "Ptr", &wk, "Int", w, "Int", h, "Ptr", 0, "Int", 0, "Ptr", &win, "Ptr", 0, "Cdecl Int")
    st := Max(2, Round(4 * k)), pts := [], y := Round(20 * k)
    while (y < h - 20 * k) {
        x := Round(20 * k)
        while (x < w - 20 * k) {
            q := NumGet(wk, (y * w + x) * 4, "Int")
            if (q >= 4) {
                NavToGround(g.x + x - hx, g.y + y - hy, S.D, ox, oy)
                mx := S.x + ca * ox + sa * oy, my := S.y - sa * ox + ca * oy
                if (PresPlace(mx, my) && mx >= x0 && mx <= x1 && my >= y0 && my <= y1)
                    pts.Push([q, mx, my])
            }
            x += st
        }
        y += st
    }
    out := [], look := Max(most, 3) + 4
    Loop, % look
    {
        b := 0
        for _, p in pts
            if (p[1] > b)
                b := p[1], pkx := p[2], pky := p[3]
        if (!b)
            break
        ; the middle of the strong spots around the best one
        sm := 0, sx := 0, sy := 0, keep := []
        for _, p in pts {
            d := (p[2] - pkx) ** 2 + (p[3] - pky) ** 2
            if (d < 0.2 && p[1] >= 0.75 * b)
                sm += p[1], sx += p[1] * p[2], sy += p[1] * p[3]
            if (d >= 0.36)
                keep.Push(p)
        }
        ox := sx / sm - S.x, oy := sy / sm - S.y
        NavToScreen(ca * ox - sa * oy, sa * ox + ca * oy, S.D, u, v)
        c := {s: b * PresMix(buf, w, h, hx + u - g.x, hy + v - g.y, 13 * k), x: sx / sm, y: sy / sm}, pts := keep
        i := out.Length() + 1
        while (i > 1 && out[i - 1].s < c.s)
            i--
        out.InsertAt(i, c)
    }
    while (out.Length() > most)
        out.Pop()
    return out
}

; presents have warm AND cold colours next to each other. Lava, fire and lamps are only warm, ice and
; water only cold: those count for much less. 0.04 - 1
PresMix(ByRef buf, w, h, mx, my, rad) {
    y := Max(0, Round(my - rad)), y1 := Min(h - 1, Round(my + rad)), x0 := Max(0, Round(mx - rad)), x1 := Min(w - 1, Round(mx + rad))
    n := 0, cold := 0, warm := 0
    while (y <= y1) {
        x := x0
        while (x <= x1) {
            c := NumGet(buf, (y * w + x) * 4, "UInt"), cr := c >> 16 & 255, cg := c >> 8 & 255, cb := c & 255
            n++, x++, mx2 := (cg > cb) ? cg : cb
            if (mx2 > 45 && mx2 - cr > 14)
                cold++
            else if (cr > 60 && cr >= cg && cr - cb > 22)
                warm++
        }
        y++
    }
    return n ? (0.2 + 0.8 * Min(1, cold / n / 0.06)) * (0.2 + 0.8 * Min(1, warm / n / 0.10)) : 0.04
}

; lava pits: [x, y, radius]. Never walked into, and never taken for the pile.
PresLava(bio) {
    return (bio = "hell") ? [[2.1, 5.5, 0.72], [-3.4, 9.4, 0.7]] : []
}

; places that are known already: the last one that worked in this biome, or where it was seen on screenshots
PresKnown(bio) {
    global iniFile
    static def := {overworld: "1.36,5.68", arctic: "-0.10,5.50", hell: "0.82,5.98"}
    if (bio = "")
        return ""
    IniRead, v, %iniFile%, PresentSpots, %bio%, %A_Space%
    v := Trim(v)
    if (v = "")
        v := def[bio]
    return RegExMatch(v, "^(-?[\d.]+),(-?[\d.]+)$", m) ? [m1 + 0, m2 + 0] : ""
}

; where the pile can be, best first
PresCandidates(S, bio, logF) {
    known := PresKnown(bio), L := []
    Loop, 3
    {
        for _, c in PresFind(S, -3, 3.6, 4.4, 8.2) {
            hit := false
            for _, q in L
                if ((q.x - c.x) ** 2 + (q.y - c.y) ** 2 < 0.09) {
                    q.s += c.s, q.n++, hit := true
                    break
                }
            if (!hit)
                L.Push({s: c.s, n: 1, x: c.x, y: c.y})
        }
        Sleep, 180
        NavTrack(S, 14 * A_ScreenHeight / 1440)
    }
    out := []
    for _, q in L {
        hit := false
        for _, lv in PresLava(bio)
            if ((q.x - lv[1]) ** 2 + (q.y - lv[2]) ** 2 < lv[3] ** 2)
                hit := true
        if (hit)
            continue
        if (q.n < 2)                                   ; only there for a moment: a player or an effect
            continue
        q.s := q.s / 3
        for _, lp in NavLamps()                        ; a lamp and its glow
            if ((q.x - lp[1]) ** 2 + (q.y - lp[2]) ** 2 < 0.07)
                q.s *= 0.5
        if (IsObject(known) && (q.x - known[1]) ** 2 + (q.y - known[2]) ** 2 < 0.25)
            q.s *= 1.6
        i := out.Length() + 1
        while (i > 1 && out[i - 1].s < q.s)
            i--
        out.InsertAt(i, q)
    }
    txt := ""
    for i, q in out
        txt .= (i > 1 ? ",  " : "") Round(q.x, 2) "," Round(q.y, 2) " (" Round(q.s, 1) ")"
    NavLog(logF, "colourful places on the map: " (txt = "" ? "none" : txt) (IsObject(known) ? "   known for " bio ": " known[1] "," known[2] : ""))
    if (out.Length() && out[1].s < 5)
        out := []
    while (out.Length() > 3)
        out.Pop()
    if (IsObject(known)) {
        hit := false
        for _, q in out
            if ((q.x - known[1]) ** 2 + (q.y - known[2]) ** 2 < 0.25)
                hit := true
        if (!hit) {                                    ; nothing really stands out: the known place first
            clear := out.Length() && out[1].s >= 9 && (out.Length() < 2 || out[1].s >= 1.6 * out[2].s)
            out.InsertAt(clear ? 2 : 1, {s: 0, x: known[1], y: known[2]})
        }
    }
    return out
}

; ---------- the way there ----------
; cost of walking over every 0.1 x 0.1 piece of the map (0 = never, 1 = good ... 8 = only if there is no other way);
; 100 x 100 pieces from -4.6, -0.9 on
PresCosts() {
    static s := ""
    if (s = "") {
        s := "00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000002222111111111111220000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000022221111111111112200000000000000000000000000000000000000000000000000000000000000000000000000000000002222111111111111220000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000022221111111111112200000000000000000000000000000000000000000000000000000000000000000000000000000000002222111111111111220000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000022221111111111112200000000000000000000000000000000000000000000000000000000000000000000000000000000002222111111111111220000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000022221111111111112200000000000000000000000000000000000000000000000000000000000000000000000000000000002222111111111111220000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000022221111111111112200000000000000000000000000000000000000000000000000000000000000000000000000000000002222111111111111220000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000022221111111111112200000000000000000000000000000000000000000000000000000000000000000000000000000000002222255552222222220000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000022222500552222222200000000000000000000000000000000000000000000000000000000000000000000000000000000002222250005222222220000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000022222500552222222200000000000000000000000000000000000000000000000000000000000000000000000000000000002222225552555200000000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000022222222215005000000000000000000000000000000000000000000000000000000000000000000000000000000000000002222222215500500000000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000002222222155000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000022211555000000000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000000000022111220000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000211122000000000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000000000002111220000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000011122000000000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000000000000111220000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000011150000000000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000000000000111500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000011150000000000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000000000000111500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000011150000000000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000000000000111500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000011150000000000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000000000000111500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000011150000000000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000000000000111500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000011150000000000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000000000000111500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000011150000000000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000000000000111500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000011150000000000000000000000000000000000000000000000000000"
        s .= "00000000000000000000000000000000000000000000111500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000011150000000000000000000000000000000000000000000000000000"
        s .= "00000000000000004444444444442244444222222255111524444444444444444444444444220000000000000000000000000000000000000004444444444444224444224442555551152444444444444444444444444422200000000000000000000000"
        s .= "00000000000000444444444444442244442244425000512224444444444444444444444444222220000000000000000000000000000000000044444444444444224444224442500052222444444444444444444444444422222200000000000000000000"
        s .= "00000000000004444444444444442444442244425555522224444444444444444444444444422222200000000000000000000000000000000444444444444444244444222222115522222444444444444444444444444442222222000000000000000000"
        s .= "00000000000004444444444444442444442222211112222224444444888444444444444444422222222222000000000000000000000000004444444444444444244444222211112222777777774888884444444444444442222222222222200000000000"
        s .= "00000000000044444444444444442444442221111222227777777778888822222222222222222222222222222000000000000000000000004444444444444444222222221111224444774442777888882222222222222222222222222222200000000000"
        s .= "00000000000444444444444444442222222551122244447744422748888844444444444444222222222222222000000000000000000000044444444444444444222222555522224444774442224488844444444444444422222222222222200000000000"
        s .= "00000000000444444444444444422222255005522244447744422246664444444444444444222222222222222200000000000000000000000004444444444442222211500552624444774442224666644444444444444422222222222222220000000000"
        s .= "00000000000000044444444444422221115555266644444774422246664444444444444444222222222222222200000000000000000000000004444444444442221111255222664444477442224444444444444444444422222222222222220000000000"
        s .= "00000000000000000000004444422111122222226664444774422244444444444444444444222222222222222200000000000000000000000000000000444442211122222222266444444442224444444444444444444422222222222222220000000000"
        s .= "00000000000000000000004444421112222222222222222255522244444444444444444444222222222222222200000000000000000000000000000000225552111222222222222222222522224444444444444444444422222222222222220000000000"
        s .= "00000000000000000000002500551122222225555444444422222244444444444444444444222222222222222220000000000000000000000000000000250005112222225500554444442222224444444444444444444422222222222222222220000000"
        s .= "00000000000000000000002500552222222255005544444422222244444444444444444444222222222222222222220000000000000000000000000000225552222222222555522222252227724444444444444444444422222222222222222222200000"
        s .= "00000000000000000000002222224444444444552222255555777774444444444444444444222222222222222222222220000000000000000000000000222222444444444444444445000777777444444444444444444422222222222222222222222200"
        s .= "00000000000000000000002222224444444444444444450007777772244444444444444444222222222222222222222222200000000000000000000000000022444444444444444445505577777222222222222222222222222222222222222222222220"
        s .= "00000000000000000000000000224444444444444444445552277222222222222222222222222222222222222222222222200000000000000000000000000024444444444444444444444222222222222222222222222222222222222222222222222220"
        s .= "00000000000000000000000000244444444444444444444442222222222222222222222222222222222222222222222222200000000000000000000000000024444444444444444444444222222222222222222222222222222222222222222222222220"
        s .= "00000000000000000000000000244444444444444444444442222222222222222222222222222222222222222222222222200000000000000000000000000024444444444444444444444222222222222222222222222222222222222222222222222220"
        s .= "00000000000000000000000000222222222222222222222222222222222222222222222222222222222222222222222222200000000000000000000000000022222222222222222222222222222222222222222222222222222222222222222222222220"
        s .= "00000000000000000000000000222222222222222222222222222222222222222222222222222222222222222222222222200000000000000000000000000022222222222222222222222222222222222222222222222222222222222222222222222220"
        s .= "00000000000000000000000000222222222222222222222222222222222222222222222222222222222222222222222222200000022000000000000000000022222222222222222222222222222222222222222222222222222222222222222222222220"
        s .= "00000220000000000000000000222222222222222222222222222222222222222222222222222222222222222222222222200000222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222220"
        s .= "00002222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222200000222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222220"
        s .= "00002222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222200000222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222220"
        s .= "00022222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222200002222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222220"
        s .= "00022222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222200002222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222220"
        s .= "00022222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222200002222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222220"
        s .= "00222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222200022222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222222220"
    }
    return s
}

; distance to the goal from everywhere. bumps = places where it got stuck before.
PresField(gx, gy, bumps, bio := "") {
    static cost, F, c0 := [0, 10, 14, 20, 30, 45, 70, 110, 170]
    s := PresCosts()
    VarSetCapacity(cost, 10000, 0), VarSetCapacity(F, 40000, 0)
    Loop, Parse, s
        NumPut(c0[A_LoopField + 1], cost, A_Index - 1, "UChar")
    for _, b in PresLava(bio)
        PresDisc(cost, b[1], b[2], b[3], 0)
    for _, b in bumps
        PresDisc(cost, b[1], b[2], 0.13, 250)
    PresDisc(cost, gx, gy, 0.3, 10)                    ; the pile itself can always be reached
    VarSetCapacity(c, 4, 0), NumPut(PresCell(gx, -4.6), c, 0, "Short"), NumPut(PresCell(gy, -0.9), c, 2, "Short")
    DllCall(NavCode(), "Int", 6, "Ptr", &cost, "Ptr", &F, "Int", 100, "Int", 100, "Ptr", &c, "Int", 0, "Ptr", 0, "Ptr", 0, "Cdecl Int")
    return &F
}

PresCell(v, from) {
    return Min(99, Max(0, Floor((v - from) * 10)))
}

PresDisc(ByRef cost, x, y, rad, val) {
    Loop, 100
    {
        cy := A_Index - 1, my := -0.85 + cy * 0.1
        if (Abs(my - y) > rad)
            continue
        Loop, 100
        {
            cx := A_Index - 1, mx := -4.55 + cx * 0.1
            if ((mx - x) ** 2 + (my - y) ** 2 <= rad * rad)
                NumPut(val, cost, cy * 100 + cx, "UChar")
        }
    }
}

; distance at a map position, in between the pieces
PresDist(F, x, y) {
    fx := (x + 4.55) * 10, fy := (y + 0.85) * 10, ix := Floor(fx), iy := Floor(fy), fx -= ix, fy -= iy
    if (ix < 0 || iy < 0 || ix > 98 || iy > 98)
        return 1000000000
    sum := 0, ws := 0
    for _, q in [[0, 0, (1 - fx) * (1 - fy)], [1, 0, fx * (1 - fy)], [0, 1, (1 - fx) * fy], [1, 1, fx * fy]] {
        v := NumGet(F + 0, ((iy + q[2]) * 100 + ix + q[1]) * 4, "Int")
        if (v < 0x3fffffff)
            sum += v * q[3], ws += q[3]
        else if (q[3] > 0.45)
            return 1000000000
    }
    return ws ? sum / ws + (1 - ws) * 400 : 1000000000
}

; the walking keys that lead there fastest; stays with the keys in use unless others are clearly better
PresDir(S, F, now, goal) {
    static dirs := [["w", 0, 1], ["wd", 0.7071, 0.7071], ["d", 1, 0], ["sd", 0.7071, -0.7071], ["s", 0, -1], ["sa", -0.7071, -0.7071], ["a", -1, 0], ["wa", -0.7071, 0.7071]]
    ca := Cos(S.ang), sa := Sin(S.ang), best := "", bv := 1000000000, dx := goal[1] - S.x, dy := goal[2] - S.y, len := Sqrt(dx * dx + dy * dy)
    reach := Min(0.24, Max(0.1, len))
    for _, q in dirs {
        mx := ca * q[2] + sa * q[3], my := -sa * q[2] + ca * q[3]
        if (len < 0.35)                                ; right in front of it: straight on
            v := -(mx * dx + my * dy)
        else {
            v := PresDist(F, S.x + mx * reach, S.y + my * reach)
            if (v < 1000000000)
                v := Max(v, PresDist(F, S.x + mx * reach / 2, S.y + my * reach / 2) - reach * 500)
        }
        if (q[1] == now)
            v -= (len < 0.35) ? 0.02 : 18
        if (v < bv)
            bv := v, best := q[1]
    }
    return best
}

; the word in the "E ..." bubble: "presents", "view", "talk", "unlock" or ""
PresBubble() {
    static W := {}, last := 1, hs := 0, turn := 0, names := ["view", "talk", "presents", "unlock"]
    if (hs != A_ScreenHeight)
        W := {}, hs := A_ScreenHeight
    q := A_ScreenHeight / 1440
    img := NavGrab(A_ScreenWidth / 2 - 340 * q, A_ScreenHeight / 2 - 260 * q, 680 * q, 420 * q)
    if (!IsObject(img))
        return ""
    Loop, 5
    {
        z := (A_Index = 1) ? last : Round(0.85 + 0.05 * (turn := Mod(turn + 1, 15)), 2)
        if (!IsObject(W[z]))
            W[z] := [NavWord(1, z), NavWord(2, z), NavWord(3, z), NavWord(4, z)]
        b := 7, nm := ""
        for i, n in names {
            m := NavWordMiss(img, W[z][i])
            if (m < b)
                b := m, nm := n
        }
        if (nm != "") {
            last := z
            return nm
        }
    }
    return ""
}

; walks to the pile and opens its menu. "ok" = the menu is open.
PresWalk(logF) {
    global stopRequested, NavGK, paused, running, PlayerName, CurBiome
    NavKeys(""), NavGK := "", S := "", t0 := A_TickCount
    while (!IsObject(S) && A_TickCount - t0 < 8000) {
        if (stopRequested)
            return "stopped"
        S := NavFindSquare()
        if (!IsObject(S))
            Sleep, 300
    }
    if (!IsObject(S)) {
        try CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, A_ScriptDir "\debug_nosquare.png", (A_ScreenHeight > 1100) ? 0.5 : 1)
        return "could not find the white spawn square around the player"
    }
    bio := CurBiome
    if (bio = "") {
        h := HudScan()
        bio := h.biome
    }
    NavLog(logF, "square found: " Round(S.score / 10) "%, size " Round(S.side, 1) " px, slant " Round(S.ang * 57.3, 1) " deg, player at " Round(S.x, 2) ", " Round(S.y, 2) ", biome " (bio = "" ? "unknown" : bio))
    L := PresCandidates(S, bio, logF)
    try CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, A_ScriptDir "\debug_santa.png", (A_ScreenHeight > 1100) ? 0.5 : 1)
    if (!L.Length())
        return "could not see Santa's pile on the map"
    bumps := [], cand := 0, goal := "", aim := "", around := [], F := 0, keys := "", taps := 0, tapT := 0, lookT := 0, seeT := 0, menuT := 0, other := "", firm := false
    t0 := A_TickCount, seenT := t0, markX := S.x, markY := S.y, markT := t0, tries := 0, logT := 0, wide := false, arrived := false, res := "", byGround := false
    while (res = "") {
        if (stopRequested) {
            res := "stopped"
            break
        }
        if (paused) {
            NavKeys(""), keys := "", hold := A_TickCount
            while (paused && !stopRequested)
                Sleep, 50
            hold := A_TickCount - hold, t0 += hold, seenT += hold, markT += hold
            continue
        }
        if (!IsObject(goal)) {                         ; the next place to try
            cand++
            if (cand > L.Length()) {
                res := "E PRESENTS did not show up anywhere"
                break
            }
            goal := [L[cand].x, L[cand].y], aim := goal, bumps := [], firm := false, tries := 0
            around := [[0, -0.3], [-0.3, 0], [0.3, 0], [0, 0.3]]
            F := PresField(goal[1], goal[2], bumps, bio)
            NavLog(logF, "walking to " Round(goal[1], 2) ", " Round(goal[2], 2))
            markT := A_TickCount, seenT := markT
        }
        now := A_TickCount
        if (now - t0 > 90000) {
            res := "took longer than 90 seconds"
            break
        }
        ; --- did one of the E taps open the menu already? ---
        if (taps && now - menuT > 130) {
            menuT := now
            if (IsObject(PresMenu())) {
                res := "ok"
                break
            }
        }
        ; --- where am I ---
        reach := (wide ? 90 : Min(90, 22 + (now - seenT) * 0.12)) * A_ScreenHeight / 1440
        if (NavTrack(S, reach, wide ? 0 : Max(1, now - seenT), wide)) {
            seenT := A_TickCount, wide := false, byGround := false
            NavGroundKey(S)
        } else if (NavGroundStep(S)) {
            seenT := A_TickCount, byGround := true
        } else {
            if (now - seenT > (taps ? 120 : 350))
                NavKeys(""), keys := ""
            if (running && PlayerName != "" && now - seenT > 350 && CutsceneUp()) {
                hold := A_TickCount
                while (!stopRequested && A_TickCount - hold < 30000 && CutsceneUp())
                    ShopWait(400)
                hold := A_TickCount - hold, t0 += hold, seenT += hold, markT += hold
                continue
            }
            if (now - seenT > 4000) {
                res := "lost sight of the map at " Round(S.x, 2) ", " Round(S.y, 2)
                break
            }
            Sleep, 20
            markT := A_TickCount
            continue
        }
        dx := goal[1] - S.x, dy := goal[2] - S.y, dist := Sqrt(dx * dx + dy * dy)
        ; --- closer by, look again exactly where the pile is ---
        if (dist < 2.6 && dist > 0.45 && now - seeT > 400) {
            seeT := now
            C := PresFind(S, goal[1] - 0.55, goal[2] - 0.55, goal[1] + 0.55, goal[2] + 0.55, 1)
            if (C.Length() && C[1].s >= 5) {
                nx := C[1].x, ny := C[1].y, firm := true
                if ((nx - goal[1]) ** 2 + (ny - goal[2]) ** 2 > 0.0064) {
                    goal := [goal[1] + 0.6 * (nx - goal[1]), goal[2] + 0.6 * (ny - goal[2])], aim := goal
                    F := PresField(goal[1], goal[2], bumps, bio)
                }
            }
        }
        if (now - logT > 400) {
            logT := now
            NavLog(logF, Round((now - t0) / 1000, 1) "s  at " Round(S.x, 2) ", " Round(S.y, 2) "  to go " Round(dist, 2) "  keys " (keys = "" ? "-" : keys) (byGround ? "  by ground" : "  seen " Round(S.score / 10) "%"))
        }
        ; --- the bubble. E is never pressed when it belongs to somebody else ---
        if (dist < 1.4 && now - lookT > 50) {
            lookT := now, b := PresBubble()
            if (b = "presents") {
                NavKeys(""), keys := "", NavGK := "", wide := true
                NavLog(logF, "E PRESENTS is there at " Round(S.x, 2) ", " Round(S.y, 2) " - pressing E")
                Loop, 3
                {
                    KeySend("e"), taps++
                    t1 := A_TickCount
                    while (A_TickCount - t1 < 1300 && !stopRequested && res = "") {
                        Sleep, 70
                        if (IsObject(PresMenu()))
                            res := "ok"
                    }
                    if (res != "" || PresBubble() != "presents")
                        break
                }
                if (res != "")
                    break
                markT := A_TickCount, seenT := markT
                continue
            }
            if (b != "" && b != other)
                other := b, NavLog(logF, "the bubble says E " Format("{:U}", b) " - not pressing it")
            if (b != "")
                tapT := A_TickCount + 400              ; somebody else's bubble: keep E alone for a while
            else if (dist < 0.8 && now - tapT > 330) {  ; no bubble (seen) yet: tap E while walking up to it
                tapT := now, taps++
                KeySend("e")
            }
        }
        ax := aim[1] - S.x, ay := aim[2] - S.y
        if (arrived || Sqrt(ax * ax + ay * ay) < 0.1) {
            NavKeys(""), keys := "", arrived := false, t1 := A_TickCount, b := "", n := 0
            while (A_TickCount - t1 < 900 && !stopRequested) {
                NavTrack(S, 40 * A_ScreenHeight / 1440)
                b := PresBubble()
                if (b = "presents" || IsObject(PresMenu()))
                    break
                if (b = "" && A_TickCount - t1 > 250 * (n + 1) && n < 2)
                    n++, taps++, KeySend("e")
                Sleep, 40
            }
            NavGK := "", wide := true, lookT := 0, menuT := 0, markT := A_TickCount, seenT := markT
            if (b = "presents" || IsObject(PresMenu()))
                continue
            if (around.Length()) {
                q := around.RemoveAt(1), aim := [goal[1] + q[1], goal[2] + q[2]]
                markX := S.x, markY := S.y
            } else {
                NavLog(logF, "no E PRESENTS at " Round(S.x, 2) ", " Round(S.y, 2) (b != "" ? " (E " Format("{:U}", b) " instead)" : ""))
                goal := ""
            }
            continue
        }
        ; --- stuck? ---
        if (Sqrt((S.x - markX) ** 2 + (S.y - markY) ** 2) > 0.08)
            markX := S.x, markY := S.y, markT := now
        else if (now - markT > 550 && keys != "") {
            if (dist < 0.5) {
                arrived := true
                continue
            }
            tries++
            NavLog(logF, "blocked at " Round(S.x, 2) ", " Round(S.y, 2) " (keys " keys "), try " tries)
            if (tries > 14) {
                res := "stuck at " Round(S.x, 2) ", " Round(S.y, 2)
                break
            }
            if (Mod(tries, 2)) {                       ; jump first: most of it is just a step
                KeySend("{Space}")
                Sleep, 350
            } else {                                   ; remember this place and take another way
                for _, q in [["w", 0, 1], ["wd", 0.7, 0.7], ["d", 1, 0], ["sd", 0.7, -0.7], ["s", 0, -1], ["sa", -0.7, -0.7], ["a", -1, 0], ["wa", -0.7, 0.7]]
                    if (q[1] == keys)
                        bumps.Push([S.x + 0.17 * q[2], S.y + 0.17 * q[3]])
                F := PresField(goal[1], goal[2], bumps, bio)
            }
            markX := S.x, markY := S.y, markT := A_TickCount
            continue
        }
        want := PresDir(S, F, keys, aim)
        if (want != keys)
            NavKeys(want), keys := want
        Sleep, 8
    }
    NavKeys("")
    if (res = "ok") {
        NavLog(logF, "the presents menu is open, " Round((A_TickCount - t0) / 1000, 1) " s")
        if (firm && bio != "") {                     ; remember this bio's place for the next time
            v := Round(goal[1], 2) "," Round(goal[2], 2)
            IniWrite, %v%, %iniFile%, PresentSpots, %bio%
        }
    } else
        try CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, A_ScriptDir "\debug_santa2.png", (A_ScreenHeight > 1100) ? 0.5 : 1)
    return res
}

; ---------- the menu ----------
; is there a big red X with its middle here? (offsets from the middle / top of the screen at 1440p)
PresRedX(ox, oy) {
    global R
    g := ShopGrab(A_ScreenWidth / 2 + (ox - 60) * R, (oy - 52) * R, 120 * R, 104 * R, buf)
    if (!IsObject(g))
        return ""
    i := 0, n := 0, red := 0, white := 0, tot := g.w * g.h
    while (i < tot) {
        c := NumGet(buf, i * 4, "UInt"), cr := c >> 16 & 255, cg := c >> 8 & 255, cb := c & 255, n++, i += 7
        if (cr > 185 && cg < 130 && cb < 130 && cr - cg > 90 && Abs(cg - cb) < 35)
            red++
        else if (cr > 235 && cg > 235 && cb > 235)
            white++
    }
    return (red > 0.5 * n && white > 0.04 * n && white < 0.35 * n) ? [Round(A_ScreenWidth / 2 + ox * R), Round(oy * R)] : ""
}

; the presents menu: the place of its red X, or "" when it is not open
PresMenu() {
    return PresRedX(980, 116)
}

; what is the big green button here? "open" / "thanks" = exactly that word and nothing else on it,
; "robux" = anything with a price on it, "?" = some other green button, "" = no green button
PresButton(kind) {
    global R
    static W := {}, hs := 0
    ox := (kind = "open") ? 657 : 0, oy := (kind = "open") ? 1211 : 1265, side := (kind = "open") ? 132 : 182
    if (hs != A_ScreenHeight)
        W := {}, hs := A_ScreenHeight
    cx := A_ScreenWidth / 2 + ox * R, cy := oy * R
    g := ShopGrab(cx - 250 * R, cy - 40 * R, 500 * R, 80 * R, buf)
    if (!IsObject(g))
        return ""
    MouseGetPos, mx, my
    green := 0, red := 0, black := 0, outer := 0, n := 0, y := 0
    while (y < g.h) {
        x := 0
        while (x < g.w) {
            c := NumGet(buf, (y * g.w + x) * 4, "UInt"), cr := c >> 16 & 255, cg := c >> 8 & 255, cb := c & 255
            if (Abs(g.x + x - mx) > 46 * R || Abs(g.y + y - my) > 46 * R) {       ; (not where the mouse pointer is)
                n++
                if (cg > 145 && cg - cb > 60 && cg - cr > 18)
                    green++
                else if (Abs(g.x + x - cx) > side * R)
                    outer++
                if (cr > 170 && cg < 110)
                    red++
                if (cr < 25 && cg < 25 && cb < 25)
                    black++
            }
            x += 2
        }
        y += 2
    }
    if (green < 0.5 * n)
        return ""
    if (red > 0.001 * n || black > 0.002 * n || outer > 0.004 * n)
        return "robux"
    img := NavGrab(cx - 200 * R, cy - 62 * R, 400 * R, 124 * R)
    if (!IsObject(img))
        return "?"
    for _, z in [1, 0.95, 1.05, 0.9, 1.1, 1.15] {
        if (!IsObject(W[kind z]))
            W[kind z] := NavWord((kind = "open") ? 5 : 6, z)
        if (NavWordMiss(img, W[kind z]) <= 6)
            return kind
    }
    ; no red, no black, nothing else on it, but the letters look a bit different here: read the word with Windows.
    ; two looks have to say exactly that word, and a digit (a price) or "Skip" in any of them rules it out
    hits := 0
    for _, z in ((kind = "open") ? [[1, 1, 75], [0.5, 1, 75], [0.35, 1, 75], [0.7, 1, 75], [0.7, 0, 75]] : [[1, 1, 50], [1, 0, 50], [0.5, 1, 50], [0.5, 2, 50], [0.35, 1, 50]]) {
        t := Format("{:U}", OcrRegion(cx - 200 * R, cy - z[3] * R, 400 * R, 2 * z[3] * R, z[1], z[2]))
        if (kind = "open" && RegExMatch(t, "[2-9]|SK|KIP"))
            return "?"
        if (RegExMatch(t, "(^|[^A-Z])" ((kind = "open") ? "[O0]PEN" : "THANKS") "([^A-Z]|$)"))
            hits++
    }
    return (hits >= 2) ? kind : "?"
}

; clicks "Open!" or "Thanks!" after three separate looks that it is really that button
PresClick(kind) {
    global R
    Loop, 2
    {
        if (PresButton(kind) != kind)
            return false
        ShopWait(120)
    }
    x := Round(A_ScreenWidth / 2 + ((kind = "open") ? 657 : 0) * R + 200 * R), y := Round(((kind = "open") ? 1211 : 1265) * R)
    EnsureRoblox()
    MouseMove, % x, % y - 3, 2
    ShopWait(100)
    MouseMove, % x, % y, 2                             ; next to the word, so the pointer never hides anything on the button
    ShopWait(120)
    MouseGetPos, mx, my
    if ((kind != "thanks" && PresButton(kind) != kind) || Abs(mx - x) > 6 || Abs(my - y) > 6)
        return false
    KeySend("{LButton down}")
    Sleep, 60
    KeySend("{LButton up}")
    ShopWait(150)
    MouseMove, % A_ScreenWidth // 2, % A_ScreenHeight // 2, 2
    return true
}

PresClickAt(p) {
    EnsureRoblox()
    MouseMove, % p[1], % p[2] - 3, 2
    ShopWait(90)
    MouseMove, % p[1], % p[2], 2
    ShopWait(90)
    KeySend("{LButton down}")
    Sleep, 60
    KeySend("{LButton up}")
    MouseMove, % A_ScreenWidth // 2, % A_ScreenHeight // 2, 2
}

; in the open menu: Open! -> the present opens -> Thanks! -> everything closed again
PresVisit(logF) {
    ShopWait(700)                                      ; let the menu finish sliding in
    t0 := A_TickCount, b := "", res := "", clicked := false
    while (A_TickCount - t0 < 6000 && !clicked) {
        b := PresButton("open")
        if (b = "open")
            clicked := PresClick("open")
        else if (b = "robux" && A_TickCount - t0 > 1500)
            break
        else if (!IsObject(PresMenu()) && A_TickCount - t0 > 1500)
            break
        ShopWait(200)
    }
    if (clicked) {
        NavLog(logF, "clicked Open!")
        t0 := A_TickCount, thanks := false, told := false
        while (A_TickCount - t0 < 20000 && !thanks) {
            ShopWait(250)
            if (PresButton("thanks") = "thanks") {
                if (!told) {                           ; once per present, however often the click has to be tried
                    told := true
                    ShopWait(600)                      ; let the reward finish popping up
                    try PresReward(logF)
                    catch e
                        NavLog(logF, "reading the reward failed: " (IsObject(e) ? e.Message " (line " e.Line ")" : e))
                }
                thanks := PresClick("thanks")
            } else if (told) {                         ; the pointer can make the button look different: away with it
                MouseMove, % A_ScreenWidth // 2, % A_ScreenHeight // 2, 2
                h := HudScan()
                if (h.ok)                              ; closed already
                    thanks := true
            }
        }
        NavLog(logF, thanks ? "clicked Thanks!" : "the Thanks! button did not show up")
        res := "ok"
    } else {
        NavLog(logF, (b = "robux") ? "the button costs Robux (Skip) - not clicked" : ("no Open! button (" (b = "" ? "nothing green" : b) ")"))
        res := (b = "robux") ? "not ready" : "the Open! button did not show up"
        try CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, A_ScriptDir "\debug_santa2.png", (A_ScreenHeight > 1100) ? 0.5 : 1)
    }
    PresClose(logF)
    return res
}

; ---------- the reward: read it and send it to Discord ----------
PresReward(logF) {
    img := A_Temp "\bmr_present.jpg", k := A_ScreenHeight / 1440
    try FileDelete, %img%
    try CapturePng(A_ScreenWidth / 2 - 740 * k, 100 * k, 1480 * k, 1250 * k, img, Min(1, 860 / (1250 * k)))
    try FileCopy, %img%, %A_ScriptDir%\debug_present.jpg, 1
    P := PresRead()
    NavLog(logF, "reward: " (P.name = "" ? "?" : P.name) (P.time != "" ? " " P.time : "") ", " (P.rarity = "" ? "?" : P.rarity) (P.chance != "" ? " " P.chance : "") ", present " (P.serial = "" ? "?" : "#" P.serial) "   [" P.raw "]")
    static lastNo := "", lastAt := 0
    if (P.serial != "" && P.serial = lastNo && A_TickCount - lastAt < 900000)
        return                                         ; this present was sent already
    lastNo := P.serial, lastAt := A_TickCount
    HookPresent(P, img)
    if (P.name != "")
        JS("toast", "Santa's present: " JsonEsc_Name(P.name))
}

; {serial, rarity, chance, name, time}: what could not be read stays empty. Every line is read a few times and
; the reading that comes up most often counts.
PresRead() {
    k := A_ScreenHeight / 1440, mid := A_ScreenWidth / 2
    V := {serial: {}, rarity: {}, chance: {}, name: {}, time: {}}, raw := ""
    for i, look in [[0.7, true], [0.5, false], [0.5, true], [1.0, false], [1.0, true], [0.35, false]] {
        if (i > 3 && PresTop(V.serial) != "" && PresTop(V.rarity) != "" && PresTop(V.chance) != "" && PresTop(V.name) != "")
            break
        sc := Min(2, look[1] / k), pt := look[2] ? 2 : 1  ; white on black reads best
        t := PresLine(OcrRegion(mid - 720 * k, 115 * k, 1440 * k, 130 * k, sc, look[2], words), words), raw .= (i > 1 ? " / " : "") t
        if (RegExMatch(t, "#\s*([\dOolISB][\dOolISB,. ]*)", m)) {
            n := PresSerial(m1)
            if (n != "")
                PresVote(V.serial, n, pt)
        }
        t := PresLine(OcrRegion(mid - 300 * k, 245 * k, 600 * k, 105 * k, sc, (i = 3) ? 2 : look[2], words), words), raw .= " | " t
        if (RegExMatch(t, "([\dOolIS]+(?:[.,][\dOolIS]+)?)\s*%", m))
            PresVote(V.chance, StrReplace(PresDigits(m1), ",", ".") "%", pt)
        n := PresRarity(t)
        if (n != "")
            PresVote(V.rarity, n, pt)
        t := PresLine(OcrRegion(mid - 700 * k, 950 * k, 1400 * k, 225 * k, sc, look[2] ? 2 : 0, words), words, "`n"), nm := "", tm := ""
        raw .= " | " StrReplace(t, "`n", " _ ")
        Loop, Parse, t, `n
        {
            q := RegExReplace(A_LoopField, "(\d)\s*[*\x{D7}]\s*", "$1x ")
            q := Trim(RegExReplace(q, "[^A-Za-z0-9 .,'&+%:()x-]"), " .,'-:")
            if (RegExMatch(q, "i)^f[o0]r\s*([\dOolIS]+)\s*([a-z]+)", m))
                tm := "for " PresDigits(m1) " " m2
            else if (nm = "" && StrLen(RegExReplace(q, "[^A-Za-z]")) >= 2)
                nm := RegExReplace(RegExReplace(RegExReplace(q, "^(\d+)[,.] ", "$1 "), "^[lI|](?=[.\d])", "1"), "(\d)[:,](?=\d+\s?x\b)", "$1.")
        }
        if (nm != "")
            PresVote(V.name, nm, pt)
        if (tm != "")
            PresVote(V.time, tm, pt)
    }
    return {serial: PresTop(V.serial), rarity: PresTop(V.rarity), chance: PresTop(V.chance), name: PresTop(PresLong(V.name)), time: PresTop(V.time), raw: raw}
}

; the words put back in reading order; lines are kept apart with br
PresLine(t, words, br := " ") {
    rows := []
    for _, wd in words {
        cy := wd.y + wd.h / 2, hit := ""
        for _, q in rows
            if (Abs(q.cy - cy) < 0.5 * Max(q.h, wd.h))
                hit := q
        if (!IsObject(hit)) {
            i := rows.Length() + 1, hit := {cy: cy, h: wd.h, w: {}}
            while (i > 1 && rows[i - 1].cy > cy)
                i--
            rows.InsertAt(i, hit)
        }
        hit.w[Round(wd.x) * 100 + hit.w.Count()] := wd.t
    }
    out := ""
    for i, q in rows {
        out .= (i > 1) ? br : ""
        j := 0
        for _, wd in q.w
            out .= (j++ ? " " : "") wd
    }
    return out
}

PresDigits(t) {
    return StrReplace(StrReplace(RegExReplace(RegExReplace(t, "[Oo]", "0"), "[lI]", "1"), "S", "5"), "B", "8")
}

; "3,294!" is sometimes read as "3,2941": the commas tell where the number ends
PresSerial(t) {
    t := RegExReplace(PresDigits(t), "[ .]", ","), t := RegExReplace(t, ",+", ",")
    if (InStr(t, ","))
        return RegExMatch(t, "^([1-9]\d{0,2}(?:,\d{3})+)", m) ? m1 : ""
    if (StrLen(t) = 4 && SubStr(t, 4) = "1")
        t := SubStr(t, 1, 3)
    return RegExMatch(t, "^[1-9]\d{0,2}$") ? t : ""
}

PresRarity(t) {
    Loop, Parse, t, %A_Space%
    {
        u := Format("{:U}", RegExReplace(A_LoopField, "[^A-Za-z]"))
        if (StrLen(u) >= 4)
            for _, n in ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Mythical", "Godly", "Secret", "Exotic", "Divine"]
                if (Lev(u, Format("{:U}", n)) <= StrLen(n) // 5)
                    return n
    }
    return ""
}

; "Luck" is only a part of "1.05x Luck": then the full one gets its votes too
PresLong(o) {
    L := {}
    for v, c in o {
        L[v] := c
        for v2, c2 in o
            if (StrLen(v2) < StrLen(v) && StrLen(v2) > 2 && InStr(v, v2) && RegExMatch(v, "\d"))
                L[v] += c2
    }
    return L
}

PresVote(o, v, pt) {
    o[v] := (o.HasKey(v) ? o[v] : 0) + pt
}

PresTop(o) {
    top := "", n := 0
    for v, c in o
        if (c > n || (c = n && StrLen(v) > StrLen(top)))
            top := v, n := c
    return top
}

HookPresent(P, img) {
    static col := {Common: 10987431, Uncommon: 5763719, Rare: 4033535, Epic: 12603120, Legendary: 16751135, Mythic: 16723311, Mythical: 16723311, Godly: 16711935}
    now := UnixNow(), pic := FileExist(img) ? true : false
    unread := pic ? "See the picture" : "Could not be read"
    rar := (P.rarity = "") ? "" : P.rarity (P.chance != "" ? " (" P.chance ")" : "")
    desc := (P.name != "") ? "# " P.name (P.time != "" ? "`n" P.time : "") : "# NEW REWARD`nThe name could not be read" (pic ? ", see the picture." : ".")
    f := HookField("\ud83d\udd22 Present", (P.serial != "") ? "#" P.serial : unread, true, true)
    f .= "," HookField("\ud83c\udfb2 Rarity", (rar != "") ? rar : unread, true, true)
    f .= "," HookField("\u23f0 Opened", "<t:" now ":T> (<t:" now ":R>)", true, true)
    title := "\ud83c\udf81 Santa's Present" (P.serial != "" ? " #" P.serial : "") " Opened!"
    json := HookPayload(title, desc, (P.rarity != "" && col.HasKey(P.rarity)) ? col[P.rarity] : 15022389, f, "", "", true, false, pic)
    QueueHook(json, "Santa's present", false, pic ? img : "")
}

; closes whatever is still open: the reward (Thanks! or its X) and the menu (its X)
PresClose(logF) {
    t0 := A_TickCount, clear := 0
    while (A_TickCount - t0 < 25000) {
        h := HudScan()
        if (h.ok) {
            clear++
            if (clear >= 2)
                return true
            ShopWait(250)
            continue
        }
        clear := 0
        if (PresButton("thanks") = "thanks")
            PresClick("thanks")
        else if (IsObject(p := PresMenu()))
            PresClickAt(p)
        else if (IsObject(p := PresRedX(1182, 108)))
            PresClickAt(p)
        ShopWait(700)
    }
    NavLog(logF, "the menu did not close")
    return false
}

; used by every reset and while collecting
PresCloseIfOpen(why) {
    if (!IsObject(PresMenu()) && PresButton("thanks") != "thanks")
        return false
    logF := A_ScriptDir "\BMR_santa.txt"
    NavLog(logF, A_Now "  a menu was open " why " - closing it")
    PresClose(logF)
    return true
}

; ---------- the test button ----------
SantaTestLabel:
    if (running || NavBusy)
        return
    NavBusy := true, stopRequested := false, restartReq := false, paused := false
    ApplyCapture()
    JS("setButtons", 1, 0)
    navLogF := A_ScriptDir "\BMR_santatest.txt"
    try FileDelete, %navLogF%
    NavLog(navLogF, "BMR Santa test  " A_Now "  screen " A_ScreenWidth "x" A_ScreenHeight)
    MoveOutOfTheWay()
    WinActivate, ahk_exe RobloxPlayerBeta.exe
    Sleep, 500
    navRes := ""
    try {
        presSt := PresLook()
        NavLog(navLogF, "present icon: " (presSt = "" ? "not found" : presSt))
        ResetAndAim(true)
        navRes := PresWalk(navLogF)
        if (navRes = "ok")
            navRes := PresVisit(navLogF)
    } catch navErr
        navRes := IsObject(navErr) ? "error: " navErr.Message " (line " navErr.Line ")" : navErr
    NavKeys("")
    ReleaseKeys()
    NavLog(navLogF, "result: " navRes)
    JS("toast", (navRes = "ok") ? "Santa test: present opened" : ((navRes = "not ready") ? "Santa test: found the pile, but no present is ready yet" : "Santa test: " navRes), (navRes = "ok" || navRes = "not ready") ? 0 : 1)
    NavBusy := false
    RefreshButtons()
return

UI_SantaTest() {
    global running, NavBusy
    if (running || NavBusy)
        return "Stop the macro first"
    SetTimer, SantaTestLabel, -10
    return ""
}
; ------------------------------ MILESTONES (Milestones tab) ------------------------------
; Jump  = Space is held down the whole time while collecting, placing or dying in Hell
; Studs = very short steps left and right (0.15 s each) while collecting or placing. Never together with Jump.
; Place = instead of collecting: first inventory block -> down in the middle of the screen -> picked up -> again
; Hell  = in the Hell biome: walk to the middle of the bridge and hold A until the biome is over

LoadMile() {
    global
    local v
    IniRead, v, %iniFile%, Milestones, jump, 0
    MsJump := (v = 1) ? 1 : 0
    IniRead, v, %iniFile%, Milestones, studs, 0
    MsStuds := (v = 1 && !MsJump) ? 1 : 0
    IniRead, v, %iniFile%, Milestones, place, 0
    MsPlace := (v = 1) ? 1 : 0
    IniRead, v, %iniFile%, Milestones, hell, 0
    MsHell := (v = 1) ? 1 : 0
    IniRead, v, %iniFile%, Milestones, zoom_in, 8
    MsZoom := RegExMatch(v, "^\d+$") ? Min(12, v + 0) : 8
    IniRead, v, %iniFile%, Milestones, trim, 0
    MsTrim := RegExMatch(v, "^-?[\d.]+$") ? Max(-40, Min(40, v + 0)) : 0
}

; how many wheel steps placing zooms in after the camera is lined up (0 - 12)
UI_SetZoom(v) {
    global MsZoom, MsZoomTop, iniFile
    v := RegExReplace(v, "\D")
    if (v = "")
        return MsZoom
    MsZoom := Min(12, v + 0), MsZoomTop := 99
    IniWrite, %MsZoom%, %iniFile%, Milestones, zoom_in
    return MsZoom
}

; returns "" or why it can not be switched on
UI_SetMile(kind, val) {
    global MsJump, MsStuds, MsPlace, MsHell, MsHalt, iniFile
    val := val ? 1 : 0
    if (kind = "jump") {
        if (val && MsStuds)
            return "Turn off Walk studs first"
        MsJump := val
    } else if (kind = "studs") {
        if (val && MsJump)
            return "Turn off Jump whilst collecting first"
        MsStuds := val
    } else if (kind = "place")
        MsPlace := val, MsHalt := false
    else if (kind = "hell")
        MsHell := val
    else
        return ""
    IniWrite, %val%, %iniFile%, Milestones, %kind%
    return ""
}

MileJson() {
    global MsJump, MsStuds, MsPlace, MsHell, MsZoom
    return "{""jump"":" (MsJump ? 1 : 0) ",""studs"":" (MsStuds ? 1 : 0) ",""place"":" (MsPlace ? 1 : 0) ",""hell"":" (MsHell ? 1 : 0) ",""zoom"":" MsZoom "}"
}

; what the macro has to do right now: hell / place / collect / watch
ActMode() {
    global CurBiome, MsHell, MsPlace, MsHalt, CollectOn
    if (MsHell && CurBiome = "hell")
        return "hell"
    if (MsPlace)
        return MsHalt ? "watch" : "place"
    return CollectOn ? "collect" : "watch"
}

; ---------- the held keys ----------
; Runs from a timer every 10 ms, so the keys keep their timing while the screen is being read. MsMode says what is
; going on (collect / place / hell); "" = no milestone keys at all.
MsTickLabel:
    MsTick()
return

MsTick() {
    global MsMode, MsJump, MsStuds, MsKeys, MsOwe, MsTrim, paused, stopRequested
    static since := 0, net := 0, was := 0, upT := 0, hellT := 0
    Critical
    now := ClockMs(), want := {}
    if (MsMode != "" && !paused && !stopRequested && WinActive("ahk_exe RobloxPlayerBeta.exe")) {
        if (MsJump)
            want["Space"] := 1
        if (MsMode = "hell") {
            want["a"] := 1
            ; every 2 seconds one tap on S, against getting stuck; one on W in between, or the S taps would walk
            ; him back off the bridge bit by bit
            if (!hellT)
                hellT := now
            t := Mod(now - hellT, 2000)
            if (t >= 1900)
                want["s"] := 1
            else if (t >= 900 && t < 1000)
                want["w"] := 1
        } else if (MsStuds && !MsJump) {
            ; follows where the steps have led so far, so left and right cancel out and it stays in place
            if (MsKeys.HasKey("d") || MsKeys.HasKey("a"))
                net += (MsKeys.HasKey("d") ? 1 : -1) * Min(now - was, 5000)
            else
                net := 0
            if (MsKeys.HasKey("d")) {
                if (net >= 70)                         ; a longer step left when he has moved to the right (see MsLook)
                    c := Max(0, Min(40, MsOwe)), MsOwe -= c, net += c + MsTrim
                want[(net >= 70) ? "a" : "d"] := 1
            } else if (MsKeys.HasKey("a")) {
                if (net <= -70)
                    c := Max(0, Min(40, -MsOwe)), MsOwe += c, net -= c
                want[(net <= -70) ? "d" : "a"] := 1
            }
            else
                want["d"] := 1
        }
        ; failsafe: let go and press again every 15 seconds
        if (want.Count() && (MsMode = "hell" || MsJump)) {
            if (!since)
                since := now
            else if (now - since > 15000)
                upT := now + 50, since := now + 50
            if (now < upT) {
                want.Delete("Space")
                if (MsMode = "hell")
                    want := {}
            }
        } else
            since := 0
    } else
        since := 0
    if (MsMode != "hell")
        hellT := 0
    was := now
    for _, k in ["Space", "a", "d", "w", "s"]          ; let go by something else (you tapped it yourself)? Press it again
        if (MsKeys.HasKey(k) && want.HasKey(k) && !(DllCall("GetAsyncKeyState", "Int", GetKeyVK(k), "Short") & 0x8000))
            MsKeys.Delete(k)
    for _, k in ["Space", "a", "d", "w", "s"]
        if (MsKeys.HasKey(k) && !want.HasKey(k))
            MsKey(k, false)
    for _, k in ["Space", "a", "d", "w", "s"]
        if (!MsKeys.HasKey(k) && want.HasKey(k))
            MsKey(k, true)
}

MsKey(k, down) {
    global MsKeys
    vk := GetKeyVK(k), sc := GetKeySC(k)
    DllCall("keybd_event", "UChar", vk, "UChar", sc, "UInt", down ? 0 : 2, "UPtr", 0)
    if (down)
        MsKeys[k] := 1
    else
        MsKeys.Delete(k)
}

; The stud steps do not cancel out exactly in the game. So every few seconds: where is the white spawn square now,
; compared with the start? MsOwe = how far he has to go back (ms of walking, + = to the left), MsTrim = what every
; pair of steps is off by; that is learned and kept.
; returns how far off he is (map units), or "" when the square can not be seen
MsLook(S := "") {
    static e0 := 0, owe0 := 0, t0 := 0
    global MsS, MsX0, MsOwe, MsTrim, MsLookT
    MsLookT := A_TickCount + 3000, first := !IsObject(MsS)
    if (!IsObject(S)) {
        if (first)
            S := NavFindSquare()
        else {
            S := MsS.Clone()
            if (!NavTrack(S, 45 * A_ScreenHeight / 1440, 0, true)) {
                S := NavFindSquare()
                if (!IsObject(S)) {
                    S := MsS.Clone(), S.x := 0, S.y := 0
                    if (!NavTrack(S, 100 * A_ScreenHeight / 1440, 0, true))
                        S := ""
                }
            }
        }
    }
    if (!IsObject(S))
        return ""
    MsS := S, now := A_TickCount
    if (first) {
        MsX0 := Max(-0.35, Min(0.35, S.x)), MsOwe := 0, e0 := S.x - MsX0, owe0 := 0, t0 := now
        return 0
    }
    e := S.x - MsX0
    ; what the steps did by themselves since the last look, per pair of steps (0.3 s; about 1 unit per second)
    pairs := Max(5, (now - t0) / 300), slip := (e - e0) * 1000 + (owe0 - MsOwe)
    MsTrim := Max(-40, Min(40, MsTrim + 0.2 * Max(-15, Min(15, slip / pairs))))
    MsOwe := (Abs(e) < 0.04) ? 0 : Max(-1200, Min(1200, e * 700)), e0 := e, owe0 := MsOwe, t0 := now
    return e
}

MsLookReset() {
    global MsS, MsOwe, MsLookT, MsTrim, iniFile
    MsS := "", MsOwe := 0, MsLookT := 0, v := Round(MsTrim, 1)
    IniWrite, %v%, %iniFile%, Milestones, trim
}

; ---------- dying in Hell ----------
HellRun() {
    global MsMode
    logF := A_ScriptDir "\BMR_hell.txt", sz := 0
    try FileGetSize, sz, %logF%
    if (sz > 300000)
        try FileDelete, %logF%
    NavLog(logF, "`r`n=== " A_Now "  Hell: going to the bridge")
    DebugLog("hell milestone: going to the bridge")
    S0 := ""
    Loop
    {
        MsMode := ""
        ResetAndAim(true)
        r1 := HellWalk(logF, S9)
        if (IsObject(S9))
            S0 := S9
        if (r1 != "ok") {
            NavLog(logF, r1 (A_Index < 4 ? " - trying again" : " - holding A from here"))
            if (A_Index < 4)
                continue
        } else
            NavLog(logF, "on the bridge, holding A")
        ; The game puts the player back where he fell off, so A just stays down until the biome is over (Wait ends
        ; it then). Only if he ever stands still on the spawn island, he has to go to the bridge again.
        MsMode := "hell", lx := "", ly := "", same := 0
        while (same < 4)
        {
            Wait(3000)                                 ; screen checks, Stop, Pause, end of the biome
            if (!IsObject(S0))
                continue
            S := S0.Clone(), S.x := -0.6, S.y := 0
            if (!NavTrack(S, 110 * A_ScreenHeight / 1440, 0, true) || S.y > 1.6) {
                lx := "", same := 0
                continue
            }
            same := (lx != "" && Abs(S.x - lx) < 0.08 && Abs(S.y - ly) < 0.08) ? same + 1 : 0
            lx := S.x, ly := S.y
        }
        NavLog(logF, "standing still at " Round(lx, 2) ", " Round(ly, 2) " on the spawn island - going to the bridge again")
    }
}

; from the spawn square to the middle of the bridge
HellWalk(logF, ByRef S0 := "") {
    global stopRequested, paused, NavGK
    NavKeys(""), NavGK := "", S := "", t0 := A_TickCount
    while (!IsObject(S) && A_TickCount - t0 < 8000) {
        if (stopRequested)
            throw "stopped"
        S := NavFindSquare()
        if (!IsObject(S))
            Sleep, 300
    }
    if (!IsObject(S))
        return "could not find the white spawn square"
    S0 := S.Clone()
    goal := [0.02, 2.9], bumps := [], keys := "", tries := 0, res := ""
    F := PresField(goal[1], goal[2], bumps, "hell")
    t0 := A_TickCount, seenT := t0, markX := S.x, markY := S.y, markT := t0
    NavLog(logF, "player at " Round(S.x, 2) ", " Round(S.y, 2))
    while (res = "") {
        if (stopRequested) {
            NavKeys("")
            throw "stopped"
        }
        if (paused) {
            NavKeys(""), keys := "", hold := A_TickCount
            while (paused && !stopRequested)
                Sleep, 50
            hold := A_TickCount - hold, t0 += hold, seenT += hold, markT += hold
            continue
        }
        now := A_TickCount
        if (now - t0 > 25000) {
            res := "did not reach the bridge in 25 seconds"
            break
        }
        if (NavTrack(S, Min(90, 22 + (now - seenT) * 0.12) * A_ScreenHeight / 1440, Max(1, now - seenT), false)) {
            seenT := A_TickCount
            NavGroundKey(S)
        } else if (NavGroundStep(S))
            seenT := A_TickCount
        else {
            if (now - seenT > 350)
                NavKeys(""), keys := ""
            if (now - seenT > 3000)
                res := "lost sight of the map at " Round(S.x, 2) ", " Round(S.y, 2)
            Sleep, 20
            continue
        }
        if (S.y > goal[2] - 0.15 && Abs(S.x - goal[1]) < 0.3 || (S.x - goal[1]) ** 2 + (S.y - goal[2]) ** 2 < 0.0225) {
            res := "ok"
            break
        }
        if (Sqrt((S.x - markX) ** 2 + (S.y - markY) ** 2) > 0.08)
            markX := S.x, markY := S.y, markT := now
        else if (now - markT > 550 && keys != "") {
            tries++
            if (Mod(tries, 2)) {
                KeySend("{Space}")
                Sleep, 350
            } else {
                for _, q in [["w", 0, 1], ["wd", 0.7, 0.7], ["d", 1, 0], ["sd", 0.7, -0.7], ["s", 0, -1], ["sa", -0.7, -0.7], ["a", -1, 0], ["wa", -0.7, 0.7]]
                    if (q[1] == keys)
                        bumps.Push([S.x + 0.17 * q[2], S.y + 0.17 * q[3]])
                F := PresField(goal[1], goal[2], bumps, "hell")
            }
            markX := S.x, markY := S.y, markT := A_TickCount
            continue
        }
        dirK := PresDir(S, F, keys, goal)
        if (dirK != keys)
            NavKeys(dirK), keys := dirK
        Sleep, 8
    }
    NavKeys("")
    return res
}

; ---------- placing blocks ----------
; Everything is measured from the inventory's red X, which also shows whether the inventory is open.
PlaceRun() {
    global R, MsStuds, MsMode, MsHalt, BagLast, BagCand, BagHits, NavBusy
    MoveOutOfTheWay()
    BagLast := "", BagCand := "", BagHits := 0         ; picking the same block up again is not "collecting"
    P := PlaceNew(), DebugLog("place milestone: started"), shutN := 0
    Loop, 2                                            ; the camera has to look down at the spawn square
    {
        ResetAndAim(true)
        if (IsObject(NavFindSquare()))
            break
        DebugLog("place milestone: the camera does not look down at the spawn square" (A_Index = 1 ? " - aiming again" : ""))
    }
    MsLookReset(), MsLook()                            ; where he stands now
    PlaceZoom()
    MsMode := "place", restT := A_TickCount, lookT := A_TickCount, lookE := 6000
    DllCall("winmm\timeBeginPeriod", "UInt", 1)
    try {
        Loop
        {
            r1 := PlaceOnce(P)
            if (r1 = "halt") {
                MsHalt := true
                DebugLog("place milestone: stopped, the block could not be found again (after " P.n " rounds)")
                JS("toast", "Placing stopped: the block could not be found again", 1)
            }
            shutN := (r1 = "closed") ? shutN + 1 : 0
            if (shutN = 2 && MouseLocked())            ; first person: nothing can be clicked
                PlaceFree()
            if (shutN >= 6) {                          ; something is really wrong: start over
                DebugLog("place milestone: the inventory does not open - aiming again")
                shutN := 0, MsMode := ""
                ReleaseKeys()
                ResetAndAim(true)
                PlaceZoom()
                MsMode := "place"
            }
            if (r1 = "closed")                         ; the inventory did not open: a banner, a cutscene, ...
                Wait(500)
            else if (A_TickCount - restT > 10000)      ; the icons at the bottom right are only there while it is closed
                Wait(700), restT := A_TickCount
            else
                Wait(0)
            if (MsStuds && A_TickCount - lookT > lookE) {          ; zoom out for a moment: still in the same place?
                KeySendWheel("Down", 40)
                Wait(500)
                e1 := MsLook()
                lookE := (e1 = "" || Abs(e1) > 0.15) ? 12000 : Min(90000, lookE * 2)
                PlaceZoom()
                lookT := A_TickCount
            }
        }
    } finally {
        DllCall("winmm\timeEndPeriod", "UInt", 1)
        BagLast := "", BagCand := "", BagHits := 0
        DebugLog("place milestone: " P.n " rounds, looked for the block " P.missN " times")
        try {
            if (PlaceStop())
                PlaceClick(A_ScreenWidth // 2, Round(1277 * R))
            x1 := PlaceX()
            if (IsObject(x1))
                PlaceClick(x1[1], x1[2])
        }
    }
}

; closer to the player: big blocks are easier to hit
PlaceZoom() {
    global MsZoom, MsZoomTop
    if (!MsZoom)
        return
    steps := Min(MsZoom, MsZoomTop)
    MouseMove, % A_ScreenWidth // 2, % A_ScreenHeight // 2, 0
    Loop, %steps%
    {
        KeySendWheel("Up", 1)
        Sleep, 60
    }
    Wait(500)
    if (MouseLocked())
        PlaceFree()
}

; In first person Roblox holds the mouse in the middle of the screen, so nothing can be clicked. True when it does.
MouseLocked() {
    global R
    EnsureRoblox()
    if (!WinActive("ahk_exe RobloxPlayerBeta.exe"))
        return false
    tx := Round(A_ScreenWidth * 0.3), ty := Round(A_ScreenHeight * 0.32)
    HoverAt(tx, ty)
    PlaceNap(90)
    MouseGetPos, mx, my
    return Abs(mx - A_ScreenWidth / 2) < A_ScreenWidth * 0.07 && Abs(my - A_ScreenHeight / 2) < A_ScreenHeight * 0.07
}

; zooms out one step at a time until the mouse is free again, and remembers how far it can zoom in
PlaceFree() {
    global MsZoomTop, MsZoom
    n := 0
    while (n < 14) {
        n++
        KeySendWheel("Down", 1)
        PlaceNap(220)
        if (!MouseLocked())
            break
    }
    MsZoomTop := Max(1, Min(MsZoom, MsZoomTop) - n)
    DebugLog("place milestone: that was first person view - zoomed out " n " steps, from now on zoom " MsZoomTop)
}

KeySendWheel(dir, n) {
    SetKeyDelay, 5, 5
    KeySend("{Wheel" dir " " n "}")
    SetKeyDelay, 30, 30
}

PlaceNew() {
    return {shutN: 0, name: "", gap: 60, n: 0, good: 0, sig: "", rec: 0, lost: 0, missN: 0, stays: 0, logF: "", pics: 0}
}

; one round. Returns ok / closed (inventory did not open) / missing (no block to place: looked for it) / halt
PlaceOnce(P) {
    global R, MsStuds, MsMode
    cx := A_ScreenWidth // 2, cy := A_ScreenHeight // 2
    if (!PlaceStop()) {                                ; (else: a block is in hand already)
        x1 := PlaceX()
        if (!IsObject(x1)) {
            PlacePic(P, "1 before")
            PlaceClick(Round(443 * R), Round(655 * R))             ; the Inventory icon
            x1 := PlaceUntil(true, 900)
            if (!IsObject(x1)) {
                if (++P.shutN <= 3)
                    PlaceSay(P, "the inventory did not open")
                return "closed"
            }
        }
        PlacePic(P, "2 inventory open")
        if (PlaceOther(P, x1)) {                       ; never empty the inventory block by block
            PlaceShut(P, x1)
            return "halt"
        }
        PlaceClick(x1[1] - Round(1683 * R), x1[2] + Round(406 * R))       ; the first block
        t1 := A_TickCount, got := false
        while (!got && A_TickCount - t1 < 1600) {
            PlaceNap(15)
            got := PlaceStop()
        }
        if (!got) {                                    ; no "Stop Placing": there was nothing to place, so it still lies outside
            P.rec++, P.missN++, P.gap := Min(300, P.gap + 40)          ; picked up too soon? Wait longer from now on
            PlaceSay(P, "Stop Placing did not appear - looking for the block (" P.rec ")")
            PlacePic(P, "3 no Stop Placing")
            x1 := PlaceX()
            if (IsObject(x1))
                PlaceShut(P, x1)
            if (P.rec > 6)
                return "halt"
            PlaceNap(150)
            PlaceSweep(P.rec)
            PlaceNap(250)
            return "missing"
        }
        P.rec := 0
        PlacePic(P, "3 Stop Placing is there")
        PlaceNap(150)
    }
    ; only now the mouse goes to the middle
    HoverAt(cx, cy)
    PlaceNap(P.gap + 40)
    downT := ClockMs()
    PlaceClick(cx, cy)                                 ; down
    t1 := A_TickCount
    while (PlaceStop() && A_TickCount - t1 < 700)
        PlaceNap(15)
    if (PlaceStop()) {                                 ; still something in hand (more than one of them, or it could not go there)
        PlaceSay(P, "still placing - pressing Stop Placing")
        PlaceClick(cx, Round(1277 * R))
        t1 := A_TickCount
        while (PlaceStop() && A_TickCount - t1 < 700)
            PlaceNap(15)
        HoverAt(cx, cy)
    }
    PlacePic(P, "4 placed")
    PlaceNap(P.gap + 40)
    if (MsStuds && MsMode = "place")                   ; one whole step left and right (0.3 s) later he is in the same spot again
        PlaceNap(Ceil((ClockMs() - downT) / 300) * 300 - (ClockMs() - downT))
    PlaceClick(cx, cy)                                 ; and back up
    PlaceNap(P.gap)
    PlacePic(P, "5 picked up")
    P.n++, P.pics := 0, P.good++
    if (P.good > 30)
        P.lost := 0
    return "ok"
}

; closes the inventory, Stop Placing and the quest menu when one of them is open. A biome change or a rare block hides
; them for a while and they come back later, so this is checked before and after every reset.
MenusClose(why) {
    global R
    did := "", clear := 0, t1 := A_TickCount
    while (clear < 2 && A_TickCount - t1 < 6000) {
        x1 := PlaceX()
        if (IsObject(x1))
            did := "inventory", PlaceClick(x1[1], x1[2])
        else if (PlaceStop())
            did := "Stop Placing", PlaceClick(A_ScreenWidth // 2, Round(1277 * R))
        else if (MpExit())
            did := "quest menu", PlaceClick(A_ScreenWidth // 2, Round(1300 * R))
        else {
            clear++
            if (clear < 2)
                PlaceNap(did = "" ? 60 : 250)
            continue
        }
        clear := 0
        PlaceNap(350)
    }
    if (did = "")
        return false
    DebugLog("closed the " did " " why (clear < 2 ? " - but it is still there" : ""))
    HoverAt(A_ScreenWidth // 2, A_ScreenHeight // 2)
    return true
}

; the red Stop Placing button: left and right of its text
PlaceStop() {
    return MpShare(1046, 1250, 26, 50, "red") > 0.8 && MpShare(1488, 1250, 26, 50, "red") > 0.8
}

; Without a search the next block moves up when one was not picked up. Is the first block still the same one? True when
; it has become another one three times.
PlaceOther(P, x1) {
    global R
    sig := PlaceSig(x1)
    if (PlaceEmpty(sig) || (P.sig != "" && PlaceSame(P.sig, sig)))
        return false
    ; the shiny names are often misread, so another block only counts when several looks agree on it
    got := []
    for _, lk in [[0.8, false], [1.1, false], [0.8, true], [0.6, 2]] {
        OcrRegion(x1[1] - 1800 * R, x1[2] + 330 * R, 236 * R, 145 * R, lk[1] / R, lk[2], words)
        nm := RegExReplace(PresLine("", words), "[^A-Za-z]")
        if (StrLen(nm) < 4)
            continue
        if (P.name = "") {
            P.name := nm, P.sig := sig
            return false
        }
        if (Lev(P.name, nm) <= Max(3, StrLen(P.name) * 0.3)) {
            P.sig := sig, P.lost := 0
            return false
        }
        got.Push(nm)
    }
    P.sig := sig, agree := ""
    for i, a in got
        for j, b in got
            if (j > i && Lev(a, b) <= 1)
                agree := a
    if (agree = "")
        return false
    P.lost++, P.good := 0
    PlaceSay(P, "the first block is " agree " now, it was " P.name " (" P.lost ")")
    P.name := agree
    return P.lost >= 3
}

; moves the mouse there so that Roblox notices it: it ignores a single jump until the mouse really moves
HoverAt(x, y) {
    MouseMove, %x%, %y%, 0
    for _, d in [[2, 1], [-2, -1], [1, 1], [-1, -1]] {
        DllCall("mouse_event", "UInt", 1, "Int", d[1], "Int", d[2], "UInt", 0, "UPtr", 0)
        PlaceNap(8)
    }
}

; moves the mouse up and down through the middle of the screen and clicks all the way
PlaceSweep(n) {
    global R
    cx := A_ScreenWidth // 2, cy := A_ScreenHeight // 2, far := (n = 1) ? 4 : 7
    list := [0]
    Loop, %far%
        list.Push(-45 * A_Index)
    Loop, % far * 2
        list.Push(-45 * far + 45 * A_Index)
    for _, dy in list
        PlaceClick(cx, cy + Round(dy * R))
    HoverAt(cx, cy)
}

; nothing in the first place of the inventory?
PlaceEmpty(sig) {
    StrReplace(sig, "1", "", n)
    return n < 25
}

PlaceSay(P, t) {
    if (P.logF != "")
        NavLog(P.logF, t)
    else if (P.missN < 20)
        DebugLog("place milestone: " t)
}

PlacePic(P, what) {
    if (P.logF = "")
        return
    PlaceSay(P, "round " (P.n + 1) ": " what)
    if (P.pics)
        try CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, A_ScriptDir "\debug_place" SubStr(what, 1, 1) ".png", 0.5)
}

; waits that keep the timer keys going and obey Stop and Pause
PlaceNap(ms) {
    global stopRequested, paused
    t1 := ClockMs() + ms
    Loop
    {
        if (stopRequested)
            throw "stopped"
        if (paused) {
            ReleaseKeys()
            while (paused && !stopRequested)
                Sleep, 50
            continue
        }
        left := t1 - ClockMs()
        if (left <= 0)
            return
        Sleep, % (left > 10) ? 10 : 1
    }
}

PlaceClick(x, y) {
    PlaceNap(0)
    EnsureRoblox()
    if (!WinActive("ahk_exe RobloxPlayerBeta.exe"))
        return
    ax := Ceil(x * 65536 / A_ScreenWidth), ay := Ceil((y - 2) * 65536 / A_ScreenHeight)
    DllCall("mouse_event", "UInt", 0x8001, "Int", ax, "Int", ay, "UInt", 0, "UPtr", 0)     ; there first, so buttons notice the mouse
    PlaceNap(20)
    FastButton(0x201, x, y)
    PlaceNap(25)
    FastButton(0x202, x, y)
}

; waits until the inventory is open and stands still (-> its X), or until it is gone (-> "")
PlaceUntil(open, ms) {
    global R
    t1 := A_TickCount, p0 := ""
    Loop
    {
        q := PlaceX()
        if (!open && !IsObject(q))
            return ""
        if (open && IsObject(q)) {
            if (IsObject(p0) && Abs(q[1] - p0[1]) < 3 * R && Abs(q[2] - p0[2]) < 3 * R)
                return q
            p0 := q
        }
        if (A_TickCount - t1 > ms)
            return open ? "" : q
        PlaceNap(10)
    }
}

PlaceShut(P, x1) {
    Loop, 3
    {
        PlaceClick(x1[1], x1[2])
        if (PlaceUntil(false, 500) = "")
            return
    }
    PlaceSay(P, "the inventory did not close")
}

; the inventory's red X: [x, y] of its middle, or ""
PlaceX() {
    global R
    g := ShopGrab(A_ScreenWidth / 2 + 800 * R, 40 * R, 270 * R, 300 * R, buf)
    if (!IsObject(g))
        return ""
    st := Max(2, Round(6 * R)), rowN := {}, colN := {}, y := 0
    while (y < g.h) {
        x := 0, off := y * g.w
        while (x < g.w) {
            c := NumGet(buf, (off + x) * 4, "UInt"), cr := c >> 16 & 255
            if (cr > 200) {
                cg := c >> 8 & 255
                if (cg < 125 && cr - cg > 105 && Abs(cg - (c & 255)) < 35)
                    rowN[y] := (rowN[y] ? rowN[y] : 0) + 1, colN[x] := (colN[x] ? colN[x] : 0) + 1
            }
            x += st
        }
        y += st
    }
    x0 := 9999, xe := -1, y0 := 9999, ye := -1, need := 40 * R / st
    for k, v in rowN
        if (v >= need)
            y0 := Min(y0, k), ye := Max(ye, k)
    for k, v in colN
        if (v >= need)
            x0 := Min(x0, k), xe := Max(xe, k)
    if (xe - x0 < 95 * R || xe - x0 > 165 * R || ye - y0 < 85 * R || ye - y0 > 165 * R)
        return ""
    px := g.x + (x0 + xe) / 2, py := g.y + (y0 + ye) / 2
    if (Abs(px - A_ScreenWidth / 2 - 933 * R) > 45 * R || Abs(py - 186 * R) > 40 * R)       ; Santa's menu has its X higher up
        return ""
    return [Round(px), Round(py)]
}

; the first card, as two small bright / dark pictures: its amount (top right) and its name and rarity
PlaceSig(x1) {
    global R
    return PlaceCells(x1[1] - 1642 * R, x1[2] + 296 * R, 76 * R, 46 * R, 19, 12) "|" PlaceCells(x1[1] - 1793 * R, x1[2] + 344 * R, 220 * R, 166 * R, 44, 34)
}

PlaceCells(x, y, w, h, nx, ny) {
    g := ShopGrab(x, y, w, h, buf), t := ""
    if (!IsObject(g))
        return ""
    Loop, %ny%
    {
        yy := Floor((A_Index - 0.5) * g.h / ny) * g.w
        Loop, %nx%
        {
            c := NumGet(buf, (yy + Floor((A_Index - 0.5) * g.w / nx)) * 4, "UInt")
            t .= ((c >> 16 & 255) + (c >> 8 & 255) + (c & 255) > 420) ? "1" : "0"
        }
    }
    return t
}

PlaceSame(a, b) {
    p1 := StrSplit(a, "|"), p2 := StrSplit(b, "|")
    Loop, 2
    {
        n := 0, d := 0, q := p2[A_Index]
        Loop, Parse, % p1[A_Index]
        {
            c := SubStr(q, A_Index, 1)
            if (A_LoopField = "1" || c = "1")
                n++, d += (A_LoopField != c)
        }
        if (n && d > 0.3 * n)
            return false
    }
    return true
}

; Test button: five rounds, with a report and a picture of every step
PlaceTestLabel:
    if (running || NavBusy)
        return
    NavBusy := true, stopRequested := false, restartReq := false, paused := false
    ApplyCapture()
    JS("setButtons", 1, 0)
    MoveOutOfTheWay()
    WinActivate, ahk_exe RobloxPlayerBeta.exe
    Sleep, 500
    plcF := A_ScriptDir "\BMR_placetest.txt"
    try FileDelete, %plcF%
    NavLog(plcF, "BMR place test  " A_Now "  screen " A_ScreenWidth "x" A_ScreenHeight)
    plcRes := PlaceTest(plcF)
    ReleaseKeys()
    NavLog(plcF, "result: " plcRes)
    JS("toast", "Place test: " plcRes, (SubStr(plcRes, 1, 2) = "OK") ? 0 : 1)
    NavBusy := false
    RefreshButtons()
return

PlaceTest(logF) {
    P := PlaceNew(), P.logF := logF, P.pics := 1
    try {
        ResetAndAim(true)
        PlaceZoom()
        t1 := A_TickCount, bad := 0
        while (P.n < 5) {
            if (A_Index = 2)
                t1 := A_TickCount, n1 := P.n
            r1 := PlaceOnce(P)
            if (r1 = "halt")
                return "the block could not be found again"
            if (r1 = "closed") {
                if (++bad >= 3)
                    return "the inventory did not open"
                PlaceNap(500)
            }
        }
        sec := (A_TickCount - t1) / 1000 / Max(1, P.n - n1)
        return "OK, 5 rounds, " Round(sec, 2) " s each" (P.missN ? ", had to look for the block " P.missN " times" : "")
    } catch e
        return IsObject(e) ? "error: " e.Message " (line " e.Line ")" : e
}

UI_PlaceTest() {
    global running, NavBusy
    if (running || NavBusy)
        return "Stop the macro first"
    SetTimer, PlaceTestLabel, -10
    return ""
}
; ------------------------------ MILESTONE PROGRESS (every hour to Discord) ------------------------------
; Quests -> Milestones -> scrolls slowly through the list and reads every line a few times. Then it compares with the
; check before (BMR_milestones.txt), draws a page with progress bars and sends it.
; The first check after Start is only the starting point and is not sent.

LoadProg() {
    global
    local v
    IniRead, v, %iniFile%, Milestones, report, 1
    MpOn := (v = 0) ? 0 : 1
}

UI_SetProg(v) {
    global MpOn, iniFile
    MpOn := v ? 1 : 0
    IniWrite, %MpOn%, %iniFile%, Milestones, report
}

MpDue() {
    global MpOn, MpNextAt, MpForce, ShopNow, running
    return running && !ShopNow && (MpForce || MpOn) && A_TickCount >= MpNextAt && HookValid()
}

; "Send now" on the Milestones tab
UI_ProgNow() {
    global running, NavBusy, MpForce, MpNextAt
    if (!HookValid())
        return "Add your webhook first (Webhook tab)"
    if (running) {
        MpForce := true, MpNextAt := 0
        return ""
    }
    if (NavBusy)
        return "Wait until the other test is done"
    SetTimer, MpTestLabel, -10
    return ""
}

MpTestLabel:
    if (running || NavBusy)
        return
    NavBusy := true, stopRequested := false, restartReq := false, paused := false, MpForce := true
    ApplyCapture()
    JS("setButtons", 1, 0)
    WinActivate, ahk_exe RobloxPlayerBeta.exe
    Sleep, 500
    try MpTrip()
    catch mpErr
        DebugLog("milestones: " (IsObject(mpErr) ? "error: " mpErr.Message " " mpErr.Extra " (line " mpErr.Line ")" : mpErr)), JS("toast", "Milestones: " (IsObject(mpErr) ? "error: " mpErr.Message " (line " mpErr.Line ")" : mpErr), 1)
    MpForce := false, NavBusy := false
    RefreshButtons()
return

MpTrip() {
    global ShopNow, MpNow, MpNextAt, MpTries, MpForce, MpBase, CycleStart
    logF := A_ScriptDir "\BMR_quests.txt", sz := 0
    try FileGetSize, sz, %logF%
    if (sz > 300000)
        try FileDelete, %logF%
    NavLog(logF, "`r`n=== " A_Now "  reading the milestones, screen " A_ScreenWidth "x" A_ScreenHeight)
    JS("toast", "Reading your milestones")
    ShopNow := true, MpNow := true, res := "", H := {}, rows := []
    try {
        MoveOutOfTheWay()
        EnsureRoblox()
        res := MpOpen(logF)
        if (res = "ok")
            rows := MpReadAll(H, logF)
        MpClose()
    } catch e {
        if (!IsObject(e))
            throw e
        res := "error: " e.Message " (line " e.Line ")"
        try MpClose()
    } finally {
        ShopNow := false, MpNow := false
        ReleaseKeys()
        CycleStart := A_TickCount
    }
    if (res = "ok" && rows.Length() < 3)
        res := "could not read the list"
    else if (res = "ok" && H.missing != "" && !H.moved)
        res := "the list did not scroll"
    if (res != "ok" && rows.Length()) {
        try CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, A_ScriptDir "\debug_quests.png", 0.5)
    }
    NavLog(logF, "result: " res ", " rows.Length() " milestones")
    if (res != "ok") {
        DebugLog("milestones: " res)
        MpTries++
        if (MpTries >= 3)
            MpTries := 0, MpNextAt := A_TickCount + 600000, JS("toast", "Milestones: " res ". Trying again in 10 minutes", 1)
        else
            MpNextAt := A_TickCount + 15000, JS("toast", "Milestones: " res, 1)
        return
    }
    now := UnixNow(), was := MpLoad()
    MpCompare(rows, was, now)
    MpSave(rows, now)
    send := MpForce || !MpBase, secs := was.t ? now - was.t : 0
    MpTries := 0, MpBase := false, MpForce := false, MpNextAt := A_TickCount + 3600000
    if (!send) {
        DebugLog("milestones: " rows.Length() " read as the starting point")
        JS("toast", "Milestones read. First progress page in an hour")
        return
    }
    farm := []
    for _, q in rows
        if (MpFarm(q.name))
            farm.Push(q)
    rows := farm
    MpOrder(rows)
    if (!IsObject(H.fin))
        H.fin := []
    f := A_ScriptDir "\BMR_milestones.png"
    try FileDelete, %f%
    try MpDraw(rows, H, secs, f)
    catch e
        NavLog(logF, "drawing failed: " (IsObject(e) ? e.Message " (line " e.Line ")" : e))
    MpHook(rows, H, secs, f)
    DebugLog("milestones: progress page sent, " rows.Length() " milestones")
    JS("toast", "Milestone progress sent to Discord"), JS("testDone", "Milestone report sent: " rows.Length() " milestones")
}

; ---------- getting around in the menu ----------
MpOpen(logF) {
    global R
    Loop, 4
    {
        if (!MpExit()) {
            PlaceClick(Round(272 * R), Round(650 * R))             ; Quests
            t1 := A_TickCount
            while (!MpExit() && A_TickCount - t1 < 1800)
                PlaceNap(60)
            if (!MpExit()) {
                PlaceNap(400)
                if (MouseLocked())                     ; first person: the mouse is held in the middle
                    KeySendWheel("Down", 12), PlaceNap(500), NavLog(logF, "first person view - zoomed out")
                continue
            }
            PlaceNap(350)
        }
        Loop, 3
        {
            if (MpTab())
                return "ok"
            PlaceClick(Round(312 * R), Round(765 * R))             ; Milestones
            t1 := A_TickCount
            while (!MpTab() && A_TickCount - t1 < 1000)
                PlaceNap(60)
            PlaceNap(300)
        }
        NavLog(logF, "the Milestones page did not open")
    }
    try CapturePng(0, 0, A_ScreenWidth, A_ScreenHeight, A_ScriptDir "\debug_quests.png", 0.5)
    return MpExit() ? "the Milestones page did not open" : "the Quests menu did not open"
}

MpClose() {
    global R
    Loop, 3
    {
        if (!MpExit())
            return
        PlaceClick(Round(1280 * R), Round(1300 * R))
        t1 := A_TickCount
        while (MpExit() && A_TickCount - t1 < 1200)
            PlaceNap(60)
    }
}

; how much of an area has a colour: "red" / "gold"
MpShare(x, y, w, h, what) {
    global R
    g := ShopGrab(x * R, y * R, w * R, h * R, buf)
    if (!IsObject(g))
        return 0
    i := 0, n := 0, hit := 0, tot := g.w * g.h
    while (i < tot) {
        c := NumGet(buf, i * 4, "UInt"), cr := c >> 16 & 255, cg := c >> 8 & 255, cb := c & 255, n++, i += 5
        if (what = "red")
            hit += (cr > 175 && cg < 130 && cb < 130 && cr - cg > 100)
        else
            hit += (cr > 200 && cb < 110 && cg > 110 && cr - cb > 120)
    }
    return hit / Max(1, n)
}

; the red Exit button, left and right of its text
MpExit() {
    return MpShare(1125, 1245, 75, 60, "red") > 0.85 && MpShare(1365, 1245, 75, 60, "red") > 0.85
}

; "Milestones" is gold while its page is open
MpTab() {
    return MpShare(180, 742, 266, 46, "gold") > 0.08
}

; ---------- reading ----------
; One slow sweep from top to bottom. It only scrolls on when every line that is fully visible has been read twice with
; the same numbers.
MpReadAll(H, logF) {
    global R
    static looks := [[0.8, 3], [1.0, 3], [0.65, 3], [0.8, false], [1.2, 3], [0.5, 3], [1.0, false], [0.9, 3], [0.7, false], [1.4, 3]]
    rows := [], done := {}, fin := [], reads := 0, moved := 0, still := 0, notch := 1, was := "", bad := 0, shift := 0, tries := 0
    MpScroll("Up", 40, 0)
    ShopWait(500)
    MpScroll("Up", 40, 1)
    ShopWait(900)
    for _, md in [3, false, 3] {                       ; "+30% / +174%" at the top right
        OcrRegion(2030 * R, 150 * R, 375 * R, 80 * R, 0.8 / R, md, words)
        if (RegExMatch(PresLine("", words), "([\dOol]+(?:\.\d+)?)\s*%\D*([\dOol]+(?:\.\d+)?)\s*%", m))
            MpVote(H, "luck", MpInt(m1) "%"), MpVote(H, "luckMax", MpInt(m2) "%")
    }
    Loop, 130                                          ; one page after the other
    {
        ; --- read this page until everything on it is certain ---
        left := "", lastY := {}, F := "", n := 0, pgN := A_Index
        while (n < 14) {
            lk := looks[Mod(n, looks.Length()) + 1], n++, reads++
            F := MpFrame(lk[1], lk[2])
            if (!IsObject(F)) {
                ShopWait(150)
                continue
            }
            if (RegExMatch(F.txt, "i)([\dOolI]+)\s*[/|lI1]\s*([\dOolI]{2,3})\s*d[o0]ne", m))
                MpVote(H, "done", MpInt(m1)), MpVote(H, "all", MpInt(m2))
            for _, q in F.rows {
                hit := MpMerge(rows, q)
                if (hit.page = pgN - 1 && hit.y != "" && hit.y > q.y)
                    shift := hit.y - q.y
                hit.y := q.y, hit.page := pgN
                if (hit.sure)
                    lastY[Round(q.y / (40 * R))] := 1
            }
            for i, q in F.done {
                k := MpKey(q) "|" MpFromName(q), done[k] := q
                if (MpFinish(fin, q, "done"))
                    lastY[Round((F.doneY[i] + 16 * R) / (40 * R))] := 1
            }
            for i, q in F.ready {
                k := MpKey(q) "|" MpFromName(q), done[k] := q
                if (MpFinish(fin, q, "ready"))
                    lastY[Round(F.readyY[i] / (40 * R))] := 1
            }
            left := 0
            for _, q in F.want {
                if (q.y < 235 * R || q.y > 1080 * R)   ; half faded out at the edge: its turn comes on another page
                    continue
                z := Round(q.y / (40 * R))
                if (!lastY[z] && !lastY[z - 1] && !lastY[z + 1])
                    left++
            }
            if (left = 0)
                break
            ShopWait(120)
        }
        if (left)
            bad += left, NavLog(logF, "page " (moved + 1) ": " left " lines could not be read after " n " looks: " SubStr(RegExReplace(IsObject(F) ? F.txt : "", "\s+", " "), 1, 300))
        place := IsObject(F) ? F.place : ""
        if (place != "" && place = was) {              ; it did not move
            still++
            if (still >= (moved ? 4 : 9))
                break                                  ; the end of the list (or it can't be scrolled at all)
        } else {
            if (was != "")
                moved++
            still := 0
        }
        was := place
        ; about two lines further each time
        if (shift > 0)
            notch := (shift < 150 * R) ? Min(6, notch + 1) : ((shift > 300 * R) ? Max(1, notch - 1) : notch), shift := 0
        MpScroll("Down", notch, still)
        ShopWait(650)
    }
    H.missing := MpMissing(rows, done), H.moved := moved, H.fin := []
    for _, q in fin
        if (q.n > 1) {
            q.name := MpTop2(q.vName)
            if (MpFarm(q.name))
                H.fin.Push({name: q.name, goal: 1, lead: 1, state: (q.ready >= q.n / 2) ? "ready" : "done"})
            NavLog(logF, q.name " | " (q.ready >= q.n / 2 ? "ready to claim" : "claimed"))
        }
    NavLog(logF, "one sweep: " (moved + 1) " pages, " reads " looks, " rows.Length() " open and " done.Count() " finished lines, " bad " unreadable" (H.missing != "" ? ", not seen: " H.missing : ", all there"))
    ; the best reading of every line
    out := []
    for _, q in rows {
        q.name := MpTop2(q.vName), q.goal := MpTop2(q.vGoal) + 0, q.unit := MpTop2(q.vUnit)
        q.lead := MpTop2(q.vCur) + 0
        if (InStr(q.lead, "."))
            q.lead := RegExReplace(q.lead, "\.?0+$")
        nm := MpFromName(q.name)
        if (q.n < 2 && !(nm && nm = q.goal))           ; seen once and not backed up by its own name: a misread line
            continue
        out.Push(q)
        NavLog(logF, q.name " | " q.lead " / " q.goal " " q.unit "  (read " q.n "x)")
    }
    H.doneN := H.HasKey("done") ? MpTop(H, "done") : done.Count(), H.allN := H.HasKey("all") ? MpTop(H, "all") : H.doneN + out.Length()
    H.luckN := H.HasKey("luck") ? MpTop(H, "luck") : "", H.luckMaxN := H.HasKey("luckMax") ? MpTop(H, "luckMax") : ""
    NavLog(logF, "done " H.doneN " of " H.allN ", luck +" H.luckN " of +" H.luckMaxN)
    return out
}

; turns the mouse wheel over the list. The mouse has to move a little first, or Roblox thinks it is still where the
; last click was. When nothing moves, other places are tried.
MpScroll(dir, n, spot) {
    global R
    static at := [[1500, 760], [1240, 700], [1500, 589], [1950, 640], [900, 760], [2300, 837]]
    p := at[Mod(spot, at.Length()) + 1]
    EnsureRoblox()
    HoverAt(Round(p[1] * R), Round(p[2] * R))
    PlaceNap(40)
    Loop, %n%
    {
        DllCall("mouse_event", "UInt", 0x800, "Int", 0, "Int", 0, "Int", (dir = "Up") ? 120 : -120, "UPtr", 0)
        PlaceNap((n > 10) ? 8 : 30)
    }
}

; the milestones this macro works on: placing, walking, jumping, dying in Hell, collecting, playing, crates and presents
MpFarm(nm) {
    return RegExMatch(MpKey(nm), "^(place.?blocks?$|walk.?studs?$|jump.?times?$|die.*hell|pick.?up.*blocks?$|play.?for.?hours?$|open.*(crates?|presents?))") ? true : false
}

; finished lines (claimed, or with a Claim button): counts how often each was read; true from the second time on
MpFinish(fin, nm, what) {
    k := MpKey(nm), n := MpFromName(nm), hit := ""
    for _, p in fin
        if (p.num = n && Lev(p.key, k) <= 2)
            hit := p
    if (!IsObject(hit))
        hit := {key: k, num: n, n: 0, ready: 0, vName: {}}, fin.Push(hit)
    hit.n++, hit.ready += (what = "ready")
    hit.vName["v" nm] := (hit.vName.HasKey("v" nm) ? hit.vName["v" nm] : 0) + 1
    return hit.n > 1
}

; which of them were not seen at all, neither open nor finished
MpMissing(rows, done) {
    t := ""
    for _, nm in ["Place 250 blocks", "Place 5,000 blocks", "Place 100K blocks", "Walk 10M studs", "Walk 1 billion studs", "Jump 10,000 times", "Jump 100K times", "Jump 10 million times", "Die 6,666,666 times in Hell", "Pick up 1 million blocks", "Pick up 10 million blocks", "Play for 500 hours", "Play for 1,000 hours", "Play for 5,000 hours"] {
        k := MpKey(nm), n := MpFromName(nm), hit := false
        for _, q in rows
            if (q.goal = n && Lev(q.key, k) <= 2)
                hit := true
        for d in done
            if (SubStr(d, InStr(d, "|") + 1) = n && Lev(SubStr(d, 1, InStr(d, "|") - 1), k) <= 2)
                hit := true
        if (!hit)
            t .= (t = "" ? "" : ", ") nm
    }
    return t
}

MpVote(H, k, v) {
    if (!IsObject(H[k]))
        H[k] := {}
    H[k]["v" v] := (H[k].HasKey("v" v) ? H[k]["v" v] : 0) + 1
}

MpTop(H, k) {
    return MpTop2(H[k])
}

MpTop2(o) {
    top := "", n := 0
    for v, c in o
        if (c > n)
            top := v, n := c
    return SubStr(top, 2)
}

; one look at the list: unfinished lines (gold number / white number) and finished ones
MpFrame(sc := 0.8, md := 3) {
    global R
    X0 := 640 * R, Y0 := 130 * R
    OcrRegion(X0, Y0, 1270 * R, 1060 * R, sc * ((R > 0.85) ? 1 : 1.6), md, words)
    if (!words.Length())
        return ""
    g := ShopGrab(1560 * R, Y0, 350 * R, 1060 * R, buf)
    if (!IsObject(g))
        return ""
    ; the gold numbers: one group per line
    st := Max(2, Round(3 * R)), grp := [], grn := [], y := 0
    while (y < g.h) {
        x := 0, off := y * g.w, a := -1, b := -1, n := 0, n2 := 0, a2 := -1, b2 := -1
        while (x < g.w) {
            c := NumGet(buf, (off + x) * 4, "UInt")
            if ((c >> 16 & 255) > 200 && (c & 255) < 110 && (c >> 8 & 255) > 110 && (c >> 16 & 255) - (c & 255) > 120)
                a := (a < 0) ? x : a, b := x, n++
            else if ((c >> 8 & 255) > 215 && (c & 255) < 150 && (c >> 8 & 255) - (c >> 16 & 255) > 35)
                a2 := (a2 < 0) ? x : a2, b2 := x, n2++ ; the green Claimed
            x += st
        }
        if (n2 > 2) {
            k := grn.Length()
            if (k && y - grn[k].y1 <= 9 * R)
                grn[k].y1 := y, grn[k].a := Min(grn[k].a, a2), grn[k].b := Max(grn[k].b, b2)
            else
                grn.Push({y0: y, y1: y, a: a2, b: b2})
        }
        if (n > 1) {
            k := grp.Length()
            if (k && y - grp[k].y1 <= 9 * R)
                grp[k].y1 := y, grp[k].a := Min(grp[k].a, a), grp[k].b := Max(grp[k].b, b)
            else
                grp.Push({y0: y, y1: y, a: a, b: b})
        }
        y += st
    }
    F := {rows: [], done: [], doneY: [], ready: [], readyY: [], txt: "", want: [], place: ""}
    ; the green Claim button at the far right: done, but not claimed yet
    g3 := ShopGrab(2170 * R, Y0, 190 * R, 1060 * R, buf3), y := 0, hit0 := -1
    while (IsObject(g3) && y < g3.h) {
        x := 0, off := y * g3.w, n := 0, all := 0
        while (x < g3.w) {
            c := NumGet(buf3, (off + x) * 4, "UInt"), all++
            n += ((c >> 8 & 255) > 175 && (c & 255) < 175 && (c >> 8 & 255) - (c & 255) > 60 && (c >> 8 & 255) - (c >> 16 & 255) > 20)
            x += st
        }
        if (n > 0.55 * all)
            hit0 := (hit0 < 0) ? y : hit0, hit1 := y
        if (hit0 >= 0 && (n <= 0.55 * all && y - hit1 > 34 * R || y + st >= g3.h)) {
            if (hit1 - hit0 > 34 * R && hit1 - hit0 < 90 * R) {
                cy := g3.y + (hit0 + hit1) / 2, nm := ""
                F.want.Push({y: cy, claimed: true}), F.place .= "c" Round(cy / (6 * R)) ","
                for _, w2 in MpLineWords(words, cy)
                    if (w2.x + w2.w < 1575 * R)
                        nm .= (nm = "" ? "" : " ") w2.t
                nm := MpName(nm)
                if (StrLen(nm) >= 5)
                    F.ready.Push(nm), F.readyY.Push(cy)
            }
            hit0 := -1
        }
        y += st
    }
    for _, q in grn
        if (q.y1 - q.y0 > 18 * R && q.b - q.a > 215 * R)
            F.want.Push({y: g.y + (q.y0 + q.y1) / 2, claimed: true}), F.place .= Round((g.y + q.y0) / (6 * R)) ","
    F.txt := PresLine("", words)
    for _, q in grp {
        if (q.y1 - q.y0 < 18 * R)
            continue
        F.want.Push({y: g.y + (q.y0 + q.y1) / 2, claimed: false}), F.place .= Round((g.y + q.y0) / (6 * R)) ","
        cy := g.y + (q.y0 + q.y1) / 2, xa := g.x + q.a, xb := g.x + q.b
        nm := "", cu := "", gl := "", first := true
        for _, wd in MpLineWords(words, cy) {
            mid := wd.x + wd.w / 2, t := wd.t
            if (wd.x + wd.w < xa - 8 * R && mid < 1575 * R)
                nm .= (nm = "" ? "" : " ") t
            else if (wd.x < xb && wd.x + wd.w > xb + 24 * R) {          ; "59/250" read as one word
                p := InStr(t, "/")
                if (p)
                    cu .= SubStr(t, 1, p - 1), gl .= SubStr(t, p + 1), first := false
                else
                    cu .= t
            } else if (mid <= xb + 6 * R)
                cu .= t
            else if (mid < 1905 * R) {
                if (first && (RegExMatch(t, "^[/|\\lI1]$") || (wd.w < 24 * R && StrLen(t) = 1 && !RegExMatch(t, "\d")))) {
                    first := false                     ; the / in between
                    continue
                }
                first := false, gl .= RegExReplace(t, "^[/|\\]")
            }
        }
        cv := MpNum(cu, u1), gv := MpNum(gl, u2)
        nm := MpName(nm)
        if (cv = "" || StrLen(nm) < 5)
            continue
        ng := MpFromName(nm)
        if (gv = "" || (ng && gv != ng && Abs(ng - gv) / ng < 0.95 && MpKeyLike(ng, gv)))
            gv := ng
        if (!gv || cv > gv * 1.001)
            continue
        F.rows.Push({name: nm, cur: cv, goal: gv, unit: (u1 = "h" || u2 = "h") ? "h" : "", y: cy, w: (ng = gv) ? 3 : 1})
    }
    ; finished lines say Claimed (or have a button to claim) instead
    for _, wd in words {
        if (wd.x < 1560 * R || !RegExMatch(wd.t, "i)^[^a-z]*c[l1i]a[il1]m"))
            continue
        nm := ""
        for _, w2 in MpLineWords(words, wd.y + wd.h / 2)
            if (w2.x + w2.w < 1575 * R)
                nm .= (nm = "" ? "" : " ") w2.t
        nm := MpName(RegExReplace(nm, "i)\+?\s*\d\s*%\s*Luck.*$"))
        if (StrLen(nm) >= 5)
            F.done.Push(nm), F.doneY.Push(wd.y)
    }
    return F
}

; digits that only differ in one place (so one of the two was misread)
MpKeyLike(a, b) {
    return StrLen(Round(a)) > 3 && Lev(Round(a) "", Round(b) "") <= 2
}

MpLineWords(words, cy) {
    global R
    L := []
    for _, wd in words {
        if (Abs(wd.y + wd.h / 2 - cy) > 26 * R)
            continue
        i := L.Length() + 1
        while (i > 1 && L[i - 1].x > wd.x)
            i--
        L.InsertAt(i, wd)
    }
    return L
}

MpName(t) {
    ; "IO million", "l,OOO", "IOOK": letters that look like digits, in words that are nothing but digits
    o := ""
    for _, w in StrSplit(t, " ") {
        if (RegExMatch(w, "^[IlO|\d][IlOo|\d]*([,.][IlOo|\d]+)*[KMB]?$"))
            w := RegExReplace(RegExReplace(w, "[Oo]", "0"), "[Il|]", "1")
        o .= (o = "" ? "" : " ") w
    }
    t := RegExReplace(o, "\bColden\b", "Golden")
    t := RegExReplace(t, "[^A-Za-z0-9 ,.'&!%+-]"), t := RegExReplace(t, "\s+", " "), t := RegExReplace(t, "(\d)\s*,\s*(\d{3})", "$1,$2")
    return Trim(RegExReplace(t, "^[^A-Za-z]+"), " ,.'-")
}

MpInt(t) {
    return RegExReplace(RegExReplace(t, "[Oo]", "0"), "[lI]", "1")
}

; "8,533" / "217.3K" / "10M" / "101.5 h" -> the number
MpNum(t, ByRef unit := "") {
    unit := ""
    t := RegExReplace(t, "\s"), t := RegExReplace(t, "[Oo]", "0"), t := RegExReplace(t, "[lI|]", "1"), t := RegExReplace(t, "(?<=[\d.,])S(?=[\d.,]|$)|^S(?=[\d.,])", "5")
    if (!RegExMatch(t, "^[^\d]*(\d[\d.,]*)([KMBTh]?)", m))
        return ""
    n := RTrim(m1, ".,"), mul := {K: 1000, M: 1000000, B: 1000000000, T: 1000000000000}
    if (m2 = "h")
        unit := "h", n := StrReplace(n, ",", ".")
    else if (m2 != "")
        n := RegExMatch(n, "^\d{1,3}(,\d{3})+$") ? StrReplace(n, ",") : StrReplace(n, ",", ".")
    else if (!RegExMatch(n, "^\d+[.,]\d{1,2}$"))
        n := RegExReplace(n, "[.,]")                   ; whole numbers: dots and commas only separate thousands
    n := StrReplace(n, ",", ".")
    if (!RegExMatch(n, "^\d+(\.\d+)?$"))
        return ""
    n := (m2 != "" && m2 != "h") ? n * mul[m2] : n + 0
    return (Abs(n - Round(n)) < 0.0001) ? Round(n) : Round(n, 1)
}

; the goal as written in the name: "Jump 10 million times" -> 10000000 (0 = no number in it)
MpFromName(nm) {
    static mul := {k: 1000, m: 1000000, b: 1000000000, thousand: 1000, million: 1000000, billion: 1000000000, trillion: 1000000000000}
    if (!RegExMatch(nm, "i)(\d[\d,.]*)\s*(thousand|million|billion|trillion|[KMB]\b)?", m))
        return 0
    n := (m2 != "") ? StrReplace(m1, ",", ".") : RegExReplace(m1, "[.,]")
    n := RTrim(n, ".")
    if (!RegExMatch(n, "^\d+(\.\d+)?$"))
        return 0
    StringLower, u, m2
    return Round(n * (u != "" ? mul[u] : 1))
}

; only the letters of a name (numbers are often misread or written differently)
MpKey(nm) {
    StringLower, k, nm
    k := RegExReplace(k, "\d[\d,.]*\s*(thousand|million|billion|trillion|[kmb]\b)?")
    return RegExReplace(k, "[^a-z]")
}

MpMerge(rows, q) {
    k := MpKey(q.name), hit := ""
    for _, p in rows
        if (p.goal = q.goal && Abs(StrLen(p.key) - StrLen(k)) <= 2 && Lev(p.key, k) <= 2) {
            hit := p
            break
        }
    if (!IsObject(hit))
        hit := {agree: {}, key: k, goal: q.goal, n: 0, y: "", lastF: 0, vName: {}, vGoal: {}, vCur: {}, vUnit: {}}, rows.Push(hit)
    hit.n++, z := q.cur "|" q.goal, hit.agree[z] := (hit.agree.HasKey(z) ? hit.agree[z] : 0) + 1
    hit.sure := hit.agree[z] >= 2                      ; the same numbers twice: that is right
    for _, z in [["vName", q.name], ["vGoal", q.goal], ["vCur", q.cur], ["vUnit", q.unit]]
        hit[z[1]]["v" z[2]] := (hit[z[1]].HasKey("v" z[2]) ? hit[z[1]]["v" z[2]] : 0) + q.w
    return hit
}

; ---------- comparing with the check before ----------
MpLoad() {
    W := {t: 0, rows: []}
    t := ""
    try FileRead, t, *P65001 %A_ScriptDir%\BMR_milestones.txt
    Loop, Parse, t, `n, `r
    {
        p := StrSplit(A_LoopField, A_Tab)
        if (A_Index = 1)
            W.t := RegExMatch(p[1], "^\d+$") ? p[1] + 0 : 0
        else if (p.Length() >= 3)
            W.rows.Push({goal: p[1] + 0, lead: p[2] + 0, key: MpKey(MpName(p[3]))})
    }
    return W
}

MpSave(rows, now) {
    t := now "`n"
    for _, q in rows
        t .= q.goal A_Tab q.lead A_Tab q.name "`n"
    f := A_ScriptDir "\BMR_milestones.txt"
    try FileDelete, %f%
    FileAppend, %t%, %f%, UTF-8-RAW
}

; q.gain ("" = first time), q.eta in seconds ("" = not moving)
MpCompare(rows, W, now) {
    secs := W.t ? now - W.t : 0, less := 0, n := 0
    for _, q in rows {
        q.gain := "", q.eta := "", q.old := ""
        for _, p in W.rows
            if (p.goal = q.goal && Lev(p.key, q.key) <= 2)
                q.old := p.lead
        if (q.old != "")
            n++, less += (q.lead < q.old)
    }
    other := n && less > n / 2                         ; most went down: another account
    for _, q in rows {
        if (q.old = "" || other || secs < 20)
            continue
        if (q.lead < q.old) {                          ; these never go down, so this reading (or the last) was wrong
            for v, c in q.vCur
                if (SubStr(v, 2) + 0 >= q.old)
                    q.lead := SubStr(v, 2) + 0
            if (q.lead < q.old)
                continue
        }
        q.gain := q.lead - q.old
        if (q.gain > 0)
            q.eta := (q.goal - q.lead) / (q.gain / secs)
    }
}

; moving ones first, the soonest done on top; then the rest by how far they are
MpOrder(rows) {
    n := rows.Length()
    Loop, % n - 1
    {
        i := A_Index + 1
        while (i > 1 && MpBefore(rows[i], rows[i - 1]))
            q := rows[i], rows[i] := rows[i - 1], rows[i - 1] := q, i--
    }
}

MpBefore(a, b) {
    if ((a.eta != "") != (b.eta != ""))
        return a.eta != ""
    return (a.eta != "") ? a.eta < b.eta : a.lead / a.goal > b.lead / b.goal
}

MpFmt(n, unit := "") {
    if (unit = "h" || n != Round(n))
        return ((n >= 1000) ? Commas(Round(n)) : RegExReplace(Round(n, 1), "\.0$")) (unit = "h" ? " h" : "")
    n := Round(n)
    for _, z in [[1000000000000, "T"], [1000000000, "B"], [1000000, "M"]]
        if (n >= z[1])
            return RegExReplace(Round(n / z[1], 2), "\.?0+$") z[2]
    return Commas(n)
}

MpPct(v) {
    if (v <= 0)
        return "0%"
    d := (v >= 10) ? 1 : ((v >= 1) ? 2 : ((v >= 0.1) ? 3 : ((v >= 0.001) ? 4 : 0)))
    if (!d)
        return "<0.001%"
    t := Round(v, d)
    return (InStr(t, ".") ? RegExReplace(t, "\.?0+$") : t) "%"
}

MpEta(s) {
    if (s < 60)
        return "under a minute"
    if (s < 3600)
        return "about " Round(s / 60) " min"
    if (s < 172800)
        return "about " Floor(s / 3600) "h " Mod(Round(s / 60), 60) "m"
    if (s < 5184000)
        return "about " Round(s / 86400) " days"
    if (s < 63072000)
        return "about " Round(s / 2629800) " months"
    y := s / 31557600
    return (y > 9999) ? "10,000+ years" : "about " ((y < 10) ? Round(y, 1) : Commas(Round(y))) " years"
}

MpSpan(s) {
    return (s < 5400) ? Max(1, Round(s / 60)) " minutes" : ((s < 172800) ? Round(s / 3600, 1) " hours" : Round(s / 86400) " days")
}

; ---------- the Discord message ----------
MpHook(rows, H, secs, f) {
    pic := FileExist(f) ? true : false, move := 0, d := "", best := ""
    for _, q in rows {
        if (q.eta != "") {
            move++
            if (move <= 5)
                d .= "**" q.name "**`n" MpBar(q.lead / q.goal) " " MpPct(100 * q.lead / q.goal) " (+" MpPct(100 * q.gain / q.goal) "), " MpEta(q.eta) "`n"
        }
    }
    if (!secs)
        d := "First check. The next page shows what changed and how long each one will take."
    else if (d = "")
        d := "Nothing moved in the last " MpSpan(secs) "."
    else
        d := "Closest to done at the current speed:`n`n" d
    fl := HookField("\u2705 Finished", H.doneN " of " H.allN, true, true)
    fl .= "," HookField("\ud83c\udf40 Luck", (H.luckN != "") ? "+" H.luckN (H.luckMaxN != "" ? " of +" H.luckMaxN : "") : "Unknown", true, true)
    fl .= "," HookField("\ud83d\udcc8 Moved", secs ? move " in " MpSpan(secs) : "First check", true, true)
    rl := ""
    for _, q in H.fin
        if (q.state = "ready")
            rl .= (rl = "" ? "" : ", ") q.name
    if (rl != "")
        d := "**Ready to claim!** " rl "`n`n" d
    if (H.missing != "")
        d .= "`n-# Could not be read: " H.missing
    json := HookPayload("\ud83c\udfc6 Milestone Progress", d, 16757760, fl, "", "", true, false, pic)
    QueueHook(json, "Milestone progress", false, pic ? f : "")
}

MpBar(v) {
    n := Min(12, Max(v > 0 ? 1 : 0, Floor(v * 12))), t := ""
    Loop, 12
        t .= Chr(A_Index <= n ? 0x25B0 : 0x25B1)
    return t
}

; ---------- the picture ----------
MpDraw(rows, H, secs, f) {
    global IconFile
    GdipStart()
    A0 := [], A1 := [], A2 := [], A3 := []
    for _, q in H.fin
        (q.state = "ready") ? A0.Push(q) : A3.Push(q)
    for _, q in rows
        (q.eta != "") ? A1.Push(q) : A2.Push(q)
    cols := (rows.Length() + H.fin.Length() > 24) ? 3 : 2, cw := 600, gap := 16, M := 36, ch := 112
    WW := M * 2 + cols * cw + (cols - 1) * gap, HH := 214
    for i, L in [A0, A1, A2, A3]
        if (L.Length())
            HH += 58 + Ceil(L.Length() / cols) * ((i = 4 ? 88 : ch) + gap)
    HH += 20, pB := 0, G := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", WW, "Int", HH, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", pB)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pB, "Ptr*", G)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", G, "Int", 4), DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", G, "Int", 4), DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", G, "Int", 7)
    MpBox(G, -2, -2, WW + 4, HH + 4, 0, 0xFF0B0D1F, 0xFF161A3D, 1)
    ; header
    x := M
    if (FileExist(IconFile)) {
        ic := 0
        DllCall("gdiplus\GdipCreateBitmapFromFile", "WStr", IconFile, "Ptr*", ic)
        if (ic) {
            DllCall("gdiplus\GdipDrawImageRectI", "Ptr", G, "Ptr", ic, "Int", M, "Int", 30, "Int", 84, "Int", 84)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", ic), x := M + 104
        }
    }
    MpText(G, "Milestone progress", x, 26, 900, 46, 0xFFFFFFFF, true)
    FormatTime, when,, d MMM yyyy, HH:mm
    MpText(G, when (secs ? "   |   change over the last " MpSpan(secs) : "   |   first check"), x, 82, 1000, 23, 0xFFA3ABD6)
    MpText(G, H.doneN " / " H.allN " finished", WW - M - 700, 30, 700, 36, 0xFFFFD257, true, 2)
    if (H.luckN != "")
        MpText(G, "+" H.luckN " luck" (H.luckMaxN != "" ? " of +" H.luckMaxN : ""), WW - M - 700, 80, 700, 23, 0xFF7DF0A0, false, 2)
    MpBox(G, M, 136, WW - 2 * M, 26, 13, 0xFF23284F, 0xFF23284F)
    bw := Round((WW - 2 * M) * Min(1, H.doneN / Max(1, H.allN)))
    if (bw > 26)
        MpBox(G, M, 136, bw, 26, 13, 0xFFFF9A1F, 0xFFFFE14D)
    ; the milestones
    y := 186
    for i, L in [A0, A1, A2, A3] {
        if (!L.Length())
            continue
        hh := (i = 4) ? 88 : ch
        MpText(G, ["Ready to claim!", "Moving now", secs ? "No change this time" : "Your milestones", "Complete"][i], M, y + 10, 800, 27, [0xFFFFD257, 0xFF4FF0A8, 0xFF8790C2, 0xFF7DF0A0][i], true)
        y += 58
        for j, q in L {
            cx := M + Mod(j - 1, cols) * (cw + gap), cy := y + (j - 1) // cols * (hh + gap)
            if (i = 1 || i = 4)
                MpDone(G, q, cx, cy, cw, hh)
            else
                MpCard(G, q, cx, cy, cw, hh, i = 2)
        }
        y += Ceil(L.Length() / cols) * (hh + gap)
    }
    VarSetCapacity(clsid, 16, 0), DllCall("ole32\CLSIDFromString", "WStr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", &clsid)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", G)
    rc := DllCall("gdiplus\GdipSaveImageToFile", "Ptr", pB, "WStr", f, "Ptr", &clsid, "Ptr", 0)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pB)
    return rc = 0
}

; a finished milestone: "Ready to claim!" or "Complete"
MpDone(G, q, x, y, w, h) {
    rdy := (q.state = "ready"), c1 := rdy ? 0xFF3A3413 : 0xFF16302E
    MpBox(G, x, y, w, h, 14, c1, c1)
    MpText(G, q.name, x + 20, y + 13, w - 230, 25, rdy ? 0xFFFFFFFF : 0xFFC4CAEE, true)
    if (rdy) {
        MpBox(G, x + 20, y + 50, w - 40, 16, 8, 0xFFFF9A1F, 0xFFFFE14D)
        MpText(G, "100%", x + w - 160, y + 13, 140, 25, 0xFFFFD257, true, 2)
        MpText(G, "Ready to claim!", x + 20, y + 74, 300, 21, 0xFFFFD257, true)
        MpText(G, "Quests, Milestones", x + w - 300, y + 74, 280, 20, 0xFFA3ABD6, false, 2)
    } else {
        MpText(G, "Complete", x + w - 210, y + 13, 190, 25, 0xFF7DF0A0, true, 2)
        MpBox(G, x + 20, y + 53, w - 40, 16, 8, 0xFF2EA56E, 0xFF7DF0A0)
    }
}

MpCard(G, q, x, y, w, h, moving) {
    v := Min(1, q.lead / q.goal), pc := MpPct(100 * v)
    MpBox(G, x, y, w, h, 14, moving ? 0xFF1F2558 : 0xFF181C40, moving ? 0xFF1F2558 : 0xFF181C40)
    MpText(G, q.name, x + 20, y + 13, w - 180, 25, moving ? 0xFFFFFFFF : 0xFFC4CAEE, true)
    MpText(G, pc, x + w - 160, y + 13, 140, 25, (v >= 0.75) ? 0xFFFFD257 : (moving ? 0xFF9FB0FF : 0xFF8790C2), true, 2)
    ; bar: what was there before, and the new part in green
    ex := x + 20, bw := w - 40, ey := y + 50, n := Round(bw * v)
    MpBox(G, ex, ey, bw, 16, 8, 0xFF2B315F, 0xFF2B315F)
    if (moving && n < 14)
        n := 14
    if (v > 0) {
        n := Max(16, n), g1 := moving ? Max(8, Round(bw * q.gain / q.goal)) : 0
        if (moving)
            MpBox(G, ex, ey, n, 16, 8, 0xFF2EE58E, 0xFF8CFFC4)
        if (n - g1 >= 16)
            MpBox(G, ex, ey, n - g1, 16, 8, moving ? 0xFF5B6BFF : 0xFF4A5296, (v >= 0.75) ? 0xFFFFC04D : (moving ? 0xFFB07BFF : 0xFF6D76BD))
    }
    a := MpFmt(q.lead, q.unit) " / " MpFmt(q.goal, q.unit)
    MpText(G, a, x + 20, y + 74, 260, 20, 0xFFA3ABD6)
    if (moving) {
        MpText(G, "+" MpFmt(q.gain, q.unit) "  (+" MpPct(100 * q.gain / q.goal) ")", x + 20 + MpWide(G, a, 20) + 12, y + 74, 260, 20, 0xFF4FF0A8, true)
        MpText(G, MpEta(q.eta), x + w - 240, y + 74, 220, 20, 0xFFFFFFFF, false, 2)
    }
}

; rounded box with a colour run (left to right, or top to bottom)
MpBox(G, x, y, w, h, rad, c1, c2, down := 0) {
    VarSetCapacity(rc, 16, 0), NumPut(x - 1, rc, 0, "Int"), NumPut(y - 1, rc, 4, "Int"), NumPut(w + 2, rc, 8, "Int"), NumPut(h + 2, rc, 12, "Int")
    br := 0, pa := 0
    DllCall("gdiplus\GdipCreateLineBrushFromRectI", "Ptr", &rc, "UInt", c1, "UInt", c2, "Int", down ? 1 : 0, "Int", 3, "Ptr*", br)
    if (rad < 1)
        DllCall("gdiplus\GdipFillRectangleI", "Ptr", G, "Ptr", br, "Int", x, "Int", y, "Int", w, "Int", h)
    else {
        d := Min(2 * rad, h, w)
        DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", pa)
        for _, z in [[x, y, 180], [x + w - d, y, 270], [x + w - d, y + h - d, 0], [x, y + h - d, 90]]
            DllCall("gdiplus\GdipAddPathArcI", "Ptr", pa, "Int", z[1], "Int", z[2], "Int", d, "Int", d, "Float", z[3], "Float", 90)
        DllCall("gdiplus\GdipClosePathFigure", "Ptr", pa)
        DllCall("gdiplus\GdipFillPath", "Ptr", G, "Ptr", br, "Ptr", pa), DllCall("gdiplus\GdipDeletePath", "Ptr", pa)
    }
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
}

MpFont(size, bold) {
    static fam := 0, F := {}
    if (!fam)
        for _, n in ["Segoe UI", "Arial", "Tahoma", "Verdana"]
            if (DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", n, "Ptr", 0, "Ptr*", fam) = 0 && fam)
                break
    k := Round(size, 1) "|" (bold ? 1 : 0)
    if (!F.HasKey(k)) {
        o := 0
        DllCall("gdiplus\GdipCreateFont", "Ptr", fam, "Float", size, "Int", bold ? 1 : 0, "Int", 2, "Ptr*", o)
        if (!o)                                        ; no bold version
            DllCall("gdiplus\GdipCreateFont", "Ptr", fam, "Float", size, "Int", 0, "Int", 2, "Ptr*", o)
        F[k] := o
    }
    return F[k]
}

MpWide(G, t, size, bold := false) {
    VarSetCapacity(ra, 16, 0), NumPut(4000, ra, 8, "Float"), NumPut(200, ra, 12, "Float"), VarSetCapacity(rb, 16, 0)
    DllCall("gdiplus\GdipMeasureString", "Ptr", G, "WStr", t, "Int", -1, "Ptr", MpFont(size, bold), "Ptr", &ra, "Ptr", 0, "Ptr", &rb, "Ptr", 0, "Ptr", 0)
    return NumGet(rb, 8, "Float")
}

; one line of text; made smaller when it does not fit. where: 0 left, 2 right
MpText(G, t, x, y, w, size, colr, bold := false, where := 0) {
    s1 := size
    while (s1 > 10 && MpWide(G, t, s1, bold) > w)
        s1 -= 1
    tw := MpWide(G, t, s1, bold), br := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", colr, "Ptr*", br)
    VarSetCapacity(ra, 16, 0), NumPut(where ? x + w - tw : x - 4, ra, 0, "Float"), NumPut(y + (size - s1) / 2, ra, 4, "Float"), NumPut(4000, ra, 8, "Float"), NumPut(200, ra, 12, "Float")
    DllCall("gdiplus\GdipDrawString", "Ptr", G, "WStr", t, "Int", -1, "Ptr", MpFont(s1, bold), "Ptr", &ra, "Ptr", 0, "Ptr", br)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
}

; ------------------------------ LIST OF RARE BLOCKS PER BIOME (Stats tab) ------------------------------
; BMR_finds.txt: time, biome, block, rarity. Tests are never written here.
FindsFile() {
    return A_ScriptDir "\BMR_finds.txt"
}

; the first time: finds from before this list existed come from BMR.log. Their biome was not saved.
FindsLoad() {
    global Finds
    Finds := [], f := FindsFile()
    if (!FileExist(f)) {
        t := ""
        try FileRead, t, %A_ScriptDir%\BMR.log
        o := ""
        Loop, Parse, t, `n, `r
            if (RegExMatch(A_LoopField, "^(\d{14}) - rare find: (.+?) \((1/[\d,]+)\)", m))
                o .= m1 A_Tab "?" A_Tab m2 A_Tab m3 "`n"
        try FileAppend, %o%, %f%, UTF-8-RAW
    }
    t := ""
    try FileRead, t, *P65001 %f%
    Loop, Parse, t, `n, `r
    {
        p := StrSplit(A_LoopField, A_Tab)
        if (p.Length() >= 4 && RegExMatch(p[1], "^\d{14}$"))
            Finds.Push({t: p[1], b: p[2], n: p[3], r: p[4]})
    }
}

FindsAdd(block, rarity) {
    global Finds, CurBiome
    q := {t: A_Now, b: (CurBiome != "") ? CurBiome : "?", n: block, r: rarity}
    Finds.Push(q)
    try FileAppend, % q.t A_Tab q.b A_Tab q.n A_Tab q.r "`n", % FindsFile(), UTF-8-RAW
}

; how many blocks of 1 in 1,000,000 or rarer, per biome
FindsJson() {
    global Finds, BiomeKeys
    C := {"?": 0}, t := ""
    for _, k in BiomeKeys
        C[k] := 0
    for _, q in Finds
        if (RegExReplace(SubStr(q.r, 3), "\D") + 0 >= 1000000)
            C[C.HasKey(q.b) ? q.b : "?"]++
    for k, n in C
        t .= (t = "" ? "" : ",") """" k """:" n
    return "{" t "}"
}

; the list for the window, newest first
UI_GetFinds(k) {
    global Finds
    t := "", n := 0, i := Finds.Length()
    while (i > 0 && n < 400) {
        q := Finds[i], i--
        if (q.b = k)
            n++, t .= (t = "" ? "" : ",") "[""" q.t """,""" JsonEsc(q.n) """,""" JsonEsc(q.r) """]"
    }
    return "[" t "]"
}
; ------------------------------ RARE FINDS: HELP FOR OTHER PCS ------------------------------
; What stops rare finds from being noticed, in words for the Webhook tab ("" = everything is fine)
RareProblem() {
    global PlayerName, Opt, RareSelf
    if (!HookValid())
        return "Add your webhook first."
    if (PlayerName = "")
        return "Type your Roblox name above, or BMR can't tell which finds are yours."
    if (RegExReplace(PlayerName, "[^A-Za-z0-9]") = "")
        return "BMR can only read normal letters and numbers. Add your username too."
    if (!(Opt["msgs_master"] && Opt["msg_rareblock"]) && !(Opt["pings_master"] && Opt["ping_rareblock"]))
        return "Rare blocks are switched off in the Alerts tab."
    if (RareSelf = "noocr")
        return "Windows can't read text on this PC. In Windows Settings, Language, add English (United States)."
    WinGetPos, wx, wy, ww, wh, ahk_exe RobloxPlayerBeta.exe
    if (ww > 300 && wx > -30000 && (wx + ww / 2 < 0 || wx + ww / 2 > A_ScreenWidth || wy + wh / 2 < 0 || wy + wh / 2 > A_ScreenHeight))
        return "Roblox is not on your main screen. Move it there."
    if (RareSelf = "name")
        return "Windows can't read your name well. Add your username too, with a comma."
    return ""
}

; draws the game's message with your own name and reads it back, so a problem shows up before a find is missed
RareSelfLabel:
    if (ocrBusy) {
        SetTimer, RareSelfLabel, -1500
        return
    }
    RareSelfTest()
return

RareSelfTest() {
    global RareSelf, RareSelfFor, PlayerName, OcrLang
    f := A_Temp "\bmr_selftest.png", nm := (PlayerName = "") ? "Player" : Trim(StrSplit(PlayerName, [",", ";"])[1])
    try {
        GdipStart(), pB := 0, G := 0
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", 1300, "Int", 120, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", pB)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pB, "Ptr*", G)
        MpBox(G, -2, -2, 1304, 124, 0, 0xFF101018, 0xFF101018)
        DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", G, "Int", 4)
        MpText(G, "MOONLIT JUST SPAWNED FOR " Format("{:U}", nm) " [1/29,530,000]", 20, 36, 1260, 34, 0xFFFFFFFF, true)
        VarSetCapacity(clsid, 16, 0), DllCall("ole32\CLSIDFromString", "WStr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", &clsid)
        DllCall("gdiplus\GdipDeleteGraphics", "Ptr", G)
        DllCall("gdiplus\GdipSaveImageToFile", "Ptr", pB, "WStr", f, "Ptr", &clsid, "Ptr", 0), DllCall("gdiplus\GdipDisposeImage", "Ptr", pB)
        t := Ocr(f, ws, good)
        if (!good)
            RareSelf := "noocr"
        else
            RareSelf := (ParseRare(FixSpawned(t), b1, who, r1) && NameMatch(who, nm)) ? "ok" : "name"
    } catch
        RareSelf := "noocr"
    if (RareSelf != RareSelfFor) {
        RareSelfFor := RareSelf
        DebugLog("rare find self test: " (RareSelf = "ok" ? "ok" : (RareSelf = "name" ? "the name '" nm "' was read as: " RegExReplace(t, "\s+", " ") : "Windows text reading does not work")) ", language " (OcrLang != "" ? OcrLang : "?"))
    }
}

; Windows reads text in the language of the PC. On a PC in, say, Russian or Turkish the English messages of the game are
; misread, so English is used whenever it is installed.
OcrEnglish(statics, engine) {
    global OcrLang
    OcrLang := ""
    try {
        if (engine) {
            lg := 0, hs := 0, n := 0
            DllCall(NumGet(NumGet(engine + 0) + 7 * A_PtrSize), "Ptr", engine, "Ptr*", lg)      ; get_RecognizerLanguage
            if (lg) {
                DllCall(NumGet(NumGet(lg + 0) + 6 * A_PtrSize), "Ptr", lg, "Ptr*", hs)          ; get_LanguageTag
                p := DllCall("combase\WindowsGetStringRawBuffer", "Ptr", hs, "UInt*", n, "Ptr")
                OcrLang := StrGet(p, n, "UTF-16")
                DllCall("combase\WindowsDeleteString", "Ptr", hs), ObjRelease(lg)
            }
            if (SubStr(OcrLang, 1, 2) = "en")
                return engine
        }
        fac := 0
        if (!WinRtFactory("Windows.Globalization.Language", "{9B0252AC-0C27-44F8-B792-9793FB66C63E}", fac))
            return engine
        for _, tag in ["en-US", "en-GB", "en"] {
            hs := 0, lg := 0, e2 := 0
            DllCall("combase\WindowsCreateString", "WStr", tag, "UInt", StrLen(tag), "Ptr*", hs)
            DllCall(NumGet(NumGet(fac + 0) + 6 * A_PtrSize), "Ptr", fac, "Ptr", hs, "Ptr*", lg)      ; CreateLanguage
            DllCall("combase\WindowsDeleteString", "Ptr", hs)
            if (!lg)
                continue
            DllCall(NumGet(NumGet(statics + 0) + 9 * A_PtrSize), "Ptr", statics, "Ptr", lg, "Ptr*", e2)      ; TryCreateFromLanguage
            ObjRelease(lg)
            if (e2) {
                if (engine)
                    ObjRelease(engine)
                engine := e2, OcrLang := tag
                break
            }
        }
        ObjRelease(fac)
    }
    return engine
}

; Cyrillic letters that look exactly like Latin ones -> Latin
LatinText(t) {
    static M := ""
    if (!RegExMatch(t, "[\x{400}-\x{4FF}]"))
        return t
    if (!IsObject(M)) {
        M := {}
        for _, z in [[0x410, "A"], [0x412, "B"], [0x415, "E"], [0x41A, "K"], [0x41C, "M"], [0x41D, "H"], [0x41E, "O"], [0x420, "P"], [0x421, "C"], [0x422, "T"], [0x423, "Y"], [0x425, "X"], [0x405, "S"], [0x406, "I"], [0x408, "J"], [0x430, "a"], [0x435, "e"], [0x43E, "o"], [0x440, "p"], [0x441, "c"], [0x443, "y"], [0x445, "x"], [0x455, "s"], [0x456, "i"], [0x458, "j"]]
            M[z[1]] := z[2]
    }
    o := ""
    Loop, Parse, t
        o .= M.HasKey(Asc(A_LoopField)) ? M[Asc(A_LoopField)] : A_LoopField
    return o
}

; the last word of a name with spaces (the [1/xxx] comes right after it)
NameTail(w, mine) {
    for _, one in StrSplit(mine, [",", ";"]) {
        p := StrSplit(Trim(one), " ")
        if (p.Length() > 1 && StrLen(p[p.Length()]) > 2 && NameMatch(w, p[p.Length()]))
            return true
    }
    return false
}

SameFind(a, b) {
    return a != "" && b != "" && Lev(BlockKey(a), BlockKey(b)) <= 2
}

; ---------- the chat as a second chance ----------
; Every find is also written in the chat: "Inverted Gaia (1/3,500,000,000)" and below it "JUST SPAWNED FOR @NAME". When
; the big message was missed (cutscenes off, another window in front, ...) the find is taken from there. What is in the
; chat at the start does not count, and a line has to be there on two looks.
ChatScan() {
    global R, PlayerName, ChatNext, ChatSeen, ChatBase, LastRareKey, LastRareTick, ocrBusy
    ChatNext := A_TickCount + 6000
    if (ocrBusy)
        return
    OcrRegion(0, 45 * Max(R, 0.7), Max(520 * R, 440), Max(420 * R, 330), 1.6, false, words)
    for _, q in ChatFinds(PresLine("", words, "`n")) {
        k := BlockKey(q.block) q.rarity, old := ""
        for z in ChatSeen
            if (Lev(z, k) <= 2)
                old := z
        if (old = "") {
            ChatSeen[k] := ChatBase ? 1 : 2            ; 1 = seen once, 2 = dealt with
            if (ChatBase)
                ChatNext := A_TickCount + 2500
            continue
        }
        if (ChatSeen[old] != 1)
            continue
        ChatSeen[old] := 2
        if (SameFind(q.block, LastRareKey) && A_TickCount - LastRareTick < 240000)
            continue                                   ; noticed already
        DebugLog("rare find taken from the chat: " q.block " (" q.rarity ")")
        LastRareKey := q.block, LastRareTick := A_TickCount
        OnRare(q.block, q.rarity, A_TickCount - 5000)
    }
    ChatBase := true
}

; the listed block for a name as it was read. An extra sign at the end (part of the omega or of JUST) may be cut off,
; but only when what is left is exactly a listed name.
RareLookup(raw) {
    lk := BlockLookup(raw)
    if (IsObject(lk) && lk.exact)
        return lk
    Loop, 3
    {
        L2 := StrLen(raw) - A_Index
        if (L2 < 5)
            break
        l3 := BlockLookup(SubStr(raw, 1, L2))
        if (IsObject(l3) && l3.exact)
            return {name: l3.name, rarity: l3.rarity, exact: false}
    }
    return lk
}

; a misread name, but the rarity belongs to exactly one block with a somewhat similar name
BlockByRarity(nm, n) {
    mut := "", mult := 1, s := BlockKey(nm)
    if (Lev(SubStr(s, 1, 9), "CHROMATIC") <= 2)
        mut := "Chromatic ", mult := 25, s := SubStr(s, 10)
    else if (Lev(SubStr(s, 1, 8), "INVERTED") <= 2)
        mut := "Inverted ", mult := 10, s := SubStr(s, 9)
    hit := "", k := 0, bd := 99, sec := 99
    for _, b in BlockTable()
        if (b.n * mult = n) {
            d := Lev(s, b.key), k++
            if (d < bd)
                sec := bd, bd := d, hit := b
            else if (d < sec)
                sec := d
        }
    if (!k || bd > StrLen(hit.key) * 0.7 || (k > 1 && (bd > StrLen(hit.key) * 0.5 || sec - bd < 2)))
        return ""
    return {name: mut hit.name, rarity: "1/" Commas(n), exact: false}
}

; the finds in the chat text that are yours
ChatFinds(t) {
    global PlayerName
    out := [], prev := ""
    Loop, Parse, t, `n
    {
        ln := Trim(A_LoopField)
        if (ln = "")
            continue
        if (RegExMatch(FixSpawned(ln), "i)^(.*?)\W*(?:\S{0,3}[UV]\s?[S5]\s?T\W+)?SPAWN\w*\W+F[O0]R\W*(\S.*)$", m)) {
            who := RegExReplace(m2, "^[^A-Za-z0-9_]+"), top := (StrLen(m1) > 6 && InStr(m1, "/")) ? m1 : prev
            if (NameMatch(who, PlayerName) && RegExMatch(top, "^\W*(.*?)\s*[\(\[\{]\s*[1Il|]\s*[/lI|1]?\s*([\dOolI][\dOolI,.]{4,})", z)) {
                nm := Trim(RegExReplace(z1, "[^A-Za-z0-9 .'!-]"))
                nm := RegExReplace(nm, "^\S{1,2}\s+(?=\S{4,})")        ; what is left of the little picture in front
                lk := BlockLookup(nm)
                if (!IsObject(lk))
                    lk := BlockByRarity(nm, RegExReplace(RegExReplace(RegExReplace(z2, "[Oo]", "0"), "[lI]", "1"), "\D"))
                if (nm != "" && !InStr(top, ":"))
                    out.Push({block: IsObject(lk) ? lk.name : nm, rarity: IsObject(lk) ? lk.rarity : "1/" Commas(RegExReplace(RegExReplace(RegExReplace(z2, "[Oo]", "0"), "[lI]", "1"), "\D"))})
            }
        }
        prev := ln
    }
    return out
}
; ------------------------------ BUG REPORTS ------------------------------
; "Report a bug" at the top of the window. The report goes to Melon's own Discord channel, not to the user's webhook.

; the channel for bug reports. Written like this only so that programs which search GitHub for webhook addresses do not
; find it at once. A normal https://discord.com/api/webhooks/... address may be put here too.
BugHook() {
    s := "6c4d4b5d7c7b1e641f1b781b7f196c6372674e79447f58191950506c6f7018196e636c61686c6344"
        . "44421f42697c1f1c7b47594e4979426b6f486065534f4b5b446d634205131e1b1d1c18181913121f"
        . "1f1f1a131c121f1b055941454542484f5d05435a4b05474549044e58454959434e050510595a5e5e"
        . "42"
    if (InStr(s, "http") = 1)
        return s
    o := "", n := StrLen(s) // 2
    Loop, %n%
    {
        h := "0x" SubStr(s, A_Index * 2 - 1, 2)              ; (has to be in a variable first to count as a number)
        o := Chr(h ^ 0x2A) o
    }
    return o
}

; Discord takes 10 MB per message here
BugMax() {
    return 9400000
}

; "Add pictures or videos"
UI_BugPick() {
    SetTimer, BugPickRun, -50
}

BugPickRun() {
    global BugFiles
    Gui, +OwnDialogs
    FileSelectFile, got, M3,, Pictures or videos of the bug, Pictures and videos (*.png; *.jpg; *.jpeg; *.gif; *.webp; *.mp4; *.mov; *.mkv; *.webm; *.avi)
    if (got = "")
        return
    dir := "", full := false
    Loop, Parse, got, `n, `r
    {
        if (A_Index = 1) {
            dir := RTrim(A_LoopField, "\")
            continue
        }
        p := dir "\" A_LoopField
        if (A_LoopField = "" || !FileExist(p))
            continue
        if (!RegExMatch(p, "i)\.(png|jpe?g|gif|webp|mp4|mov|mkv|webm|avi)$")) {
            JS("bugSay", "Only pictures and videos can be added", 1)
            continue
        }
        dup := false
        for _, q in BugFiles
            if (q.path = p)
                dup := true
        if (dup)
            continue
        if (BugFiles.Length() >= 5) {
            full := true
            break
        }
        FileGetSize, sz, %p%
        BugFiles.Push({path: p, name: A_LoopField, size: sz})
    }
    BugShowFiles()
    if (full)
        JS("bugSay", "5 files at most", 1)
}

UI_BugDrop(i) {
    global BugFiles, BugJob
    if (!IsObject(BugJob) && BugFiles.HasKey(i + 0))
        BugFiles.RemoveAt(i + 0)
    BugShowFiles()
}

BugShowFiles() {
    global BugFiles
    o := ""
    for _, q in BugFiles
        o .= (o = "" ? "" : ",") "[""" JsonEsc(q.name) """,""" ((q.size >= 1000000) ? Round(q.size / 1000000, 1) " MB" : Max(1, Round(q.size / 1000)) " KB") """]"
    JS("bugFiles", "[" o "]")
}

; "" = on its way (the window hears the rest through bugDone), else what is missing
UI_BugSend(theme, said, logs) {
    global BugFiles, BugJob, BugLast
    static themes := "|Pathing|Resolution|Collection|Milestones|Crates|Biomes|Rare Blocks|"
    if (IsObject(BugJob))
        return "The report is already being sent"
    if (theme = "" || !InStr(themes, "|" theme "|"))
        return "Pick what the bug is about first"
    said := Trim(RegExReplace(StrReplace(said, "`r"), "[\x00-\x09\x0B-\x1F]", " "), " `n")
    if (StrLen(said) < 10)
        return "Please describe the bug in a few words"
    if (BugLast && A_TickCount - BugLast < 60000)
        return "Please wait a minute before the next report"
    fs := []
    for _, q in BugFiles {
        if (!FileExist(q.path))
            return q.name " is not there any more"
        fs.Push({path: q.path, name: q.name, size: q.size})
    }
    BugJob := {theme: theme, said: SubStr(said, 1, 2000), logs: (logs + 0) ? true : false, fs: fs, i: 1, state: "prep", part: 0, tries: 0, t: A_TickCount}
    SetTimer, BugTick, 120
    return ""
}

BugTick() {
    global BugJob
    static busy := false
    if (busy)
        return
    busy := true
    try BugStep(BugJob)
    catch e
        BugEnd(BugJob, "Something went wrong: " (IsObject(e) ? e.Message : e))
    if (!IsObject(BugJob))
        SetTimer, BugTick, Off
    busy := false
}

BugEnd(j, why := "") {
    global BugJob, BugFiles, BugLast
    BugJob := "", ok := (why = "" || j.part > 0)              ; the text has arrived: that is a report
    for _, q in j.fs
        if (q.tmp != "")
            try FileDelete, % q.tmp
    try FileDelete, % A_Temp "\bmr_logs.txt"
    DebugLog("bug report (" j.theme "): " (ok ? "sent" (why != "" ? ", but not every file: " why : "") : "not sent: " why))
    if (ok)
        BugFiles := [], BugLast := A_TickCount, BugShowFiles()
    JS("bugDone", ok ? 1 : 0, why)
}

BugStep(j) {
    if (!IsObject(j))
        return
    if (j.state = "prep") {                                   ; files that are too big are made smaller first
        if (j.i > j.fs.Length()) {
            if (j.logs && (lf := BugLogs()) != "") {
                FileGetSize, sz, %lf%
                j.fs.InsertAt(1, {path: lf, name: "bmr_logs.txt", size: sz})
            }
            j.i := 1, j.state := "send"
            return
        }
        q := j.fs[j.i]
        if (q.size <= BugMax()) {
            j.i++
            return
        }
        ff := FfmpegPath()
        if (ff = "") {
            BugEnd(j, q.name " is too big (9 MB at most without ffmpeg.exe)")
            return
        }
        JS("bugSay", "Making " q.name " smaller...")
        q.pass := q.pass ? q.pass + 1 : 1
        if (RegExMatch(q.name, "i)\.(png|jpe?g|gif|webp)$")) {
            q.tmp := A_Temp "\bmr_bug_" j.i ".jpg", w := (q.pass = 1) ? 2560 : 1600
            BugRun(j, """" ff """ -hide_banner -loglevel error -nostdin -y -i """ q.path """ -frames:v 1 -vf ""scale='min(" w ",iw)':-2"" -q:v 4 """ q.tmp """")
            return
        }
        if (!q.secs) {                                        ; how long is it? ffmpeg writes that into its report
            try FileDelete, %A_Temp%\bmr_probe.txt
            EnvSet, FFREPORT, file=bmr_probe.txt:level=32
            BugRun(j, """" ff """ -hide_banner -nostdin -i """ q.path """", "probe")
            EnvSet, FFREPORT
            return
        }
        kb := Round((BugMax() * 0.0078 / q.secs - 100) * 0.8 ** (q.pass - 1))
        if (kb < 150) {
            BugEnd(j, q.name " is too long. Please cut it to under 4 minutes")
            return
        }
        kb := Min(kb, 5000), q.tmp := A_Temp "\bmr_bug_" j.i ".mp4"
        BugRun(j, """" ff """ -hide_banner -loglevel error -nostdin -y -i """ q.path """ -map 0:v:0 -map 0:a:0? -vf ""scale=-2:'min(" ((kb < 700) ? 480 : 720) ",ih)',fps=30"" -c:v libx264 -preset veryfast -threads 4 -b:v " kb "k -maxrate " Round(kb * 1.1) "k -bufsize " kb "k -pix_fmt yuv420p -c:a aac -b:a 80k -ac 2 -movflags +faststart """ q.tmp """")
        return
    }
    if (j.state = "run" || j.state = "probe") {
        pid := j.pid
        Process, Exist, %pid%
        if (ErrorLevel) {
            if (A_TickCount - j.t > 600000) {
                Process, Close, %pid%
                BugEnd(j, "Making the video smaller took too long")
            }
            return
        }
        q := j.fs[j.i]
        if (j.state = "probe") {
            try FileRead, rep, *P65001 %A_Temp%\bmr_probe.txt
            try FileDelete, %A_Temp%\bmr_probe.txt
            q.pass := 0, j.state := "prep"
            if (!RegExMatch(rep, "Duration: (\d+):(\d+):([\d.]+)", m) || !(q.secs := m1 * 3600 + m2 * 60 + m3))
                BugEnd(j, q.name " could not be read as a video")
            return
        }
        sz := 0
        if (FileExist(q.tmp))
            FileGetSize, sz, % q.tmp
        j.state := "prep"
        if (sz > 0 && sz <= BugMax())
            q.path := q.tmp, q.size := sz, q.name := RegExReplace(q.name, "\.\w+$") RegExReplace(q.tmp, "^.*(\.\w+)$", "$1")
        else if (!sz || q.pass >= 3)
            BugEnd(j, q.name " could not be made small enough")
        return
    }
    if (j.state = "send") {
        if (A_TickCount < j.wait)
            return
        now := [], sum := 0                                   ; as many files as fit into one message
        while (j.i + now.Length() <= j.fs.Length() && now.Length() < 6 && (q := j.fs[j.i + now.Length()]) && sum + q.size <= BugMax())
            now.Push(q), sum += q.size
        if (j.part && !now.Length()) {
            BugEnd(j)
            return
        }
        JS("bugSay", j.fs.Length() ? "Sending, this can take a moment..." : "Sending...")
        body := BugBody(BugJson(j), now, ctype)
        req := ComObjCreate("WinHttp.WinHttpRequest.5.1")
        try req.Option(9) := 0x2800
        catch
            try req.Option(9) := 0x800
        req.SetTimeouts(8000, 8000, 180000, 180000)
        req.Open("POST", BugHook() "?wait=true", true)
        req.SetRequestHeader("Content-Type", ctype)
        req.SetRequestHeader("User-Agent", "BMR/2.0 (AutoHotkey)")
        req.Send(body)
        j.req := req, j.count := now.Length(), j.t := A_TickCount, j.state := "wait"
        return
    }
    if (j.state = "wait") {
        err := "", done := false
        try done := j.req.WaitForResponse(0)
        catch
            err := "No connection to Discord"
        if (!done && err = "")                                ; the answer can be there although the wait does not say so
            try done := j.req.Status ? true : false
        if (!done && err = "") {
            if (A_TickCount - j.t < 200000)
                return
            err := "Discord did not answer"
        }
        st := 0
        if (err = "")
            try st := j.req.Status
        if (st >= 200 && st < 300) {
            j.part++, j.i += j.count, j.tries := 0, j.state := "send"
            return
        }
        if ((st = 429 || st >= 500) && ++j.tries < 4) {
            ra := 0
            try ra := j.req.GetResponseHeader("Retry-After") + 0
            j.wait := A_TickCount + ((ra > 0 && ra < 60) ? Round(ra * 1000) + 300 : 3000), j.state := "send"
            return
        }
        BugEnd(j, (st = 401 || st = 403 || st = 404) ? "Bug reports are closed in this version. Please update BMR" : (st = 413) ? "The files are too big for Discord" : (err != "") ? err : "Discord refused it (HTTP " st ")")
    }
}

BugRun(j, cmd, nxt := "run") {
    Run, %cmd%, %A_Temp%, Hide UseErrorLevel, pid
    if (ErrorLevel || !pid) {
        BugEnd(j, "ffmpeg.exe could not be started")
        return
    }
    Process, Priority, %pid%, BelowNormal
    j.pid := pid, j.t := A_TickCount, j.state := nxt
}

BugJson(j) {
    global PlayerName, BmrVer, CamTurn, CamTilt, CurBiome, BName, running
    p := "{""username"":""BMR bug reports"",""allowed_mentions"":{""parse"":[]}"
    if (j.part)
        return p ",""content"":""More files for the **" JsonEsc(j.theme) "** report above""}"
    f := HookField("From", (PlayerName != "") ? PlayerName : "Unknown") "," HookField("BMR", BmrVer) "," HookField("Screen", A_ScreenWidth "x" A_ScreenHeight ", " Round(A_ScreenDPI / 0.96) "%")
        . "," HookField("Camera", CamTurn " / " CamTilt) "," HookField("Doing", ActMode() (running ? "" : " (stopped)")) "," HookField("Windows", A_OSVersion)
    return p ",""embeds"":[{""title"":""\ud83d\udc1b " JsonEsc(j.theme) """,""description"":""" JsonEsc(j.said) """,""color"":16739199,""fields"":[" f "]}]}"
}

; the last part of BMR's own reports in one file, without anything private
BugLogs() {
    o := ""
    for _, n in ["BMR.log", "BMR_shop.txt", "BMR_santa.txt", "BMR_quests.txt", "BMR_hell.txt"] {
        if (!FileExist(A_ScriptDir "\" n))
            continue
        t := ""
        try FileRead, t, *P65001 %A_ScriptDir%\%n%
        if (t != "")
            o .= "================ " n "`r`n" SubStr(t, (StrLen(t) > 120000) ? -119999 : 1) "`r`n`r`n"
    }
    if (o = "")
        return ""
    o := RegExReplace(o, "i)([a-z]:\\Users\\)[^\\\r\n]+", "$1...")
    o := RegExReplace(o, "i)(https?|roblox(-player)?):\S+", "(link removed)")
    f := A_Temp "\bmr_logs.txt"
    try FileDelete, %f%
    FileAppend, %o%, %f%, UTF-8
    return FileExist(f) ? f : ""
}

; multipart body: the message and any number of files
BugBody(json, files, ByRef ctype) {
    b := "BMRBugBoundary4Kp9Tz", ctype := "multipart/form-data; boundary=" b
    heads := [], total := 0, main := "--" b "`r`nContent-Disposition: form-data; name=""payload_json""`r`nContent-Type: application/json`r`n`r`n" json "`r`n", tail := "--" b "--`r`n"
    for i, q in files {
        h := "--" b "`r`nContent-Disposition: form-data; name=""files[" (i - 1) "]""; filename=""" RegExReplace(q.name, "[""\r\n\\]", "_") """`r`nContent-Type: application/octet-stream`r`n`r`n"
        heads.Push(h), total += StrPut(h, "UTF-8") - 1 + q.size + 2
    }
    total += StrPut(main, "UTF-8") - 1 + StrPut(tail, "UTF-8") - 1
    VarSetCapacity(buf, total + 8, 0), off := 0
    StrPut(main, &buf, "UTF-8"), off += StrPut(main, "UTF-8") - 1
    for i, q in files {
        StrPut(heads[i], &buf + off, "UTF-8"), off += StrPut(heads[i], "UTF-8") - 1
        fo := FileOpen(q.path, "r")
        if (!IsObject(fo) || fo.Length != q.size)
            throw q.name " could not be read"
        fo.Pos := 0                                           ; (AutoHotkey skips a byte order mark otherwise)
        fo.RawRead(&buf + off, q.size), fo.Close(), off += q.size
        NumPut(0x0A0D, buf, off, "UShort"), off += 2
    }
    StrPut(tail, &buf + off, "UTF-8")
    arr := ComObjArray(0x11, total)
    DllCall("RtlMoveMemory", "Ptr", NumGet(ComObjValue(arr) + 8 + A_PtrSize, "Ptr"), "Ptr", &buf, "UPtr", total)
    return arr
}

; ------------------------------ NEW RELEASE ------------------------------
; When BMR opens it reads the first lines of the BMR.ahk on GitHub. If the BmrVer there is higher, the window says so.
UpdCheck() {
    global UpdReq, UpdT
    try {
        UpdReq := ComObjCreate("WinHttp.WinHttpRequest.5.1")
        try UpdReq.Option(9) := 0x2800
        catch
            try UpdReq.Option(9) := 0x800
        UpdReq.SetTimeouts(8000, 8000, 15000, 15000)
        UpdReq.Open("GET", UpdUrl(), true)
        UpdReq.SetRequestHeader("User-Agent", "BMR/2.0 (AutoHotkey)")
        UpdReq.SetRequestHeader("Cache-Control", "no-cache")
        UpdReq.SetRequestHeader("Range", "bytes=0-8191")
        UpdReq.Send()
        UpdT := A_TickCount
        SetTimer, UpdWait, 200
    }
}

UpdUrl() {
    return "https://raw.githubusercontent.com/MelonKing65/BMR/HEAD/BMR.ahk"
}

UpdWait() {
    global UpdReq, UpdT, BmrVer
    done := false, bad := false, st := 0, t := ""
    try done := UpdReq.WaitForResponse(0)
    catch
        bad := true
    if (!bad) {                                               ; the answer can be there although the wait does not say so
        try st := UpdReq.Status
        if (st = 200 || st = 206)
            try t := UpdReq.ResponseText
    }
    ok := RegExMatch(t, "BmrVer\s*:=\s*""(\d+(?:\.\d+)*)""", m)
    if (!ok && !done && !bad && A_TickCount - UpdT < 30000)
        return
    SetTimer, UpdWait, Off
    UpdReq := ""
    if (!ok) {
        DebugLog("update check: GitHub could not be read" (st ? " (HTTP " st ")" : ""))
        return
    }
    if (UpdNewer(m1, BmrVer)) {
        DebugLog("update check: BMR " m1 " is out, this is " BmrVer)
        JS("updShow", m1, BmrVer)
    }
}

; is version a higher than b? (2.10 is higher than 2.9)
UpdNewer(a, b) {
    p := StrSplit(a, "."), q := StrSplit(b, ".")
    Loop, % Max(p.Length(), q.Length())
    {
        x := (p[A_Index] = "") ? 0 : p[A_Index] + 0, y := (q[A_Index] = "") ? 0 : q[A_Index] + 0
        if (x != y)
            return x > y
    }
    return false
}
