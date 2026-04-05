#Requires AutoHotkey v2.0
#SingleInstance Force
#Include MiniJSON.ahk

; ==============================================================================
; RotMG Bot - Full Working AutoHotkey v2 Bot
; ==============================================================================
; Hotkeys:
;   F1  = Lock to active game window
;   F2  = Start / Stop bot
;   F3  = Toggle GUI overlay
;   F4  = Reload configs + image cache
;   Esc = Emergency stop (exits script)
; ==============================================================================

; ── Global State ──────────────────────────────────────────────────────────────

global TargetExe      := ""
global TargetHwnd     := 0
global Running        := false
global ImageCache     := Map()
global Rules          := []
global Actions        := Map()
global LastFire       := Map()
global BotGui         := ""
global GuiVisible     := false
global LogLines       := []
global LastDodgeDir   := Map()
global LastDodgeTime  := Map()
global Stats          := Map("matches", 0, "actions", 0, "dodges", 0, "loots", 0, "nexuses", 0)

; ── Performance Settings ─────────────────────────────────────────────────────

SetKeyDelay(-1, -1)
SetMouseDelay(-1)
CoordMode("Pixel", "Screen")
CoordMode("Mouse", "Screen")

; ── Load Config ──────────────────────────────────────────────────────────────

try {
    LoadConfigs()
    BotLog("Configs loaded: " Rules.Length " rules, " Actions.Count " actions")
} catch as err {
    MsgBox("Config Error: " err.Message "`n`nMake sure rules.json, actions.json, and MiniJSON.ahk exist.")
    ExitApp()
}

; ── Create GUI ───────────────────────────────────────────────────────────────

CreateOverlay()

; ==============================================================================
; HOTKEYS
; ==============================================================================

F1::LockToActiveExe()
F2::ToggleBot()
F3::ToggleOverlay()
F4::ReloadConfig()
Esc::SafeExit()

; ==============================================================================
; WINDOW LOCK
; ==============================================================================

LockToActiveExe() {
    global TargetExe, TargetHwnd
    hwnd := WinExist("A")
    if !hwnd {
        ShowStatus("No active window found!", 2000)
        BotLog("ERROR: No active window")
        return
    }
    TargetExe := WinGetProcessName("ahk_id " hwnd)
    TargetHwnd := hwnd
    ShowStatus("Locked to: " TargetExe, 2000)
    BotLog("Locked to: " TargetExe " (hwnd=" hwnd ")")
    UpdateOverlay()
}

; ==============================================================================
; BOT TOGGLE
; ==============================================================================

ToggleBot() {
    global Running
    if (TargetExe = "") {
        MsgBox("Press F1 on your game window first!")
        return
    }
    Running := !Running
    ShowStatus(Running ? "BOT ON" : "BOT OFF", 1500)
    BotLog(Running ? "Bot started" : "Bot stopped")
    UpdateOverlay()
    if Running
        MainLoop()
}

; ==============================================================================
; MAIN LOOP
; ==============================================================================

MainLoop() {
    global Running, TargetExe
    loopCount := 0
    while Running {
        if WinActive("ahk_exe " TargetExe) {
            hwnd := WinExist("ahk_exe " TargetExe)
            if hwnd
                ProcessWindow(hwnd)
        }
        loopCount++

        ; Update overlay every ~50 loops (~2 sec)
        if (Mod(loopCount, 50) = 0)
            UpdateOverlay()

        Sleep(33)  ; ~30 FPS scan rate
    }
}

; ==============================================================================
; PROCESS WINDOW - Rule evaluation engine
; ==============================================================================

ProcessWindow(hwnd) {
    global Rules, Actions, Running

    WinGetClientPos(&wx, &wy, &ww, &wh, "ahk_id " hwnd)
    if (ww <= 0 || wh <= 0)
        return

    ; Sort rules by priority (lower = higher priority)
    sortedRules := SortRulesByPriority(Rules)

    for _, rule in sortedRules {
        if !Running || !WinActive("ahk_id " hwnd)
            break

        ; Skip disabled rules
        if (rule.Has("enabled") && !rule["enabled"])
            continue

        ruleId := rule.Has("id") ? rule["id"] : "rule_" A_Index
        cd := rule.Has("cooldown") ? rule["cooldown"] : 50

        if !IsReady(hwnd, ruleId, cd)
            continue

        rect := ResolveRegion(rule, wx, wy, ww, wh)
        options := rule.Has("options") ? rule["options"] : "*25"

        match := FindMatch(rule, rect, options)

        if match.found {
            Stats["matches"] := Stats["matches"] + 1
            actionId := rule.Has("action") ? rule["action"] : ""
            if (actionId != "" && Actions.Has(actionId)) {
                ExecuteAction(Actions[actionId], rule, hwnd, match.fx, match.fy, wx, wy, ww, wh, match.path)
                MarkCooldown(hwnd, ruleId)
                return  ; One action per tick for stability
            }
        }
    }
}

; ==============================================================================
; IMAGE MATCHING
; ==============================================================================

FindMatch(rule, rect, options) {
    global ImageCache

    folder := rule.Has("imageFolder") ? rule["imageFolder"] : ""
    if (folder = "")
        return {found: false, fx: 0, fy: 0, path: ""}

    folderPath := A_ScriptDir "\imgs\" folder

    ; Cache file list per folder
    if !ImageCache.Has(folderPath) {
        files := []
        if DirExist(folderPath) {
            Loop Files, folderPath "\*.png"
                files.Push(A_LoopFileFullPath)
            Loop Files, folderPath "\*.bmp"
                files.Push(A_LoopFileFullPath)
        }
        ImageCache[folderPath] := files
        if (files.Length = 0)
            BotLog("WARNING: No images in imgs/" folder "/")
    }

    ; Scan cached images
    count := 0
    for imgPath in ImageCache[folderPath] {
        try {
            if ImageSearch(&fx, &fy, rect[1], rect[2], rect[3], rect[4], options " " imgPath) {
                return {found: true, fx: fx, fy: fy, path: imgPath}
            }
        } catch as err {
            ; Image search can fail if the region is off-screen, just skip
        }
        count++
        if (count > 80)  ; Performance cap per folder
            break
    }
    return {found: false, fx: 0, fy: 0, path: ""}
}

; ==============================================================================
; ACTION EXECUTOR - Reads all parameters from the action step JSON
; ==============================================================================

ExecuteAction(action, rule, hwnd, fx, fy, wx, wy, ww, wh, imgPath) {
    global Running, Stats

    steps := action.Has("steps") ? action["steps"] : []

    for step in steps {
        if !Running || !WinActive("ahk_id " hwnd)
            break

        stepType := step.Has("type") ? step["type"] : ""

        switch stepType {
            case "targetAndAttackUntilGone":
                DoTargetAttack(step, hwnd, fx, fy, imgPath)
                Stats["actions"] := Stats["actions"] + 1

            case "dodgePerpendicularAdvanced":
                DoDodgeAdvanced(step, hwnd, fx, fy, wx, wy, ww, wh)
                Stats["dodges"] := Stats["dodges"] + 1

            case "click":
                DoClick(step, hwnd, fx, fy, wx, wy, ww, wh)
                Stats["actions"] := Stats["actions"] + 1

            case "keypress":
                DoKeypress(step, hwnd)
                Stats["actions"] := Stats["actions"] + 1

            case "moveTo":
                DoMoveTo(step, hwnd, fx, fy, wx, wy, ww, wh)
                Stats["actions"] := Stats["actions"] + 1

            case "loot":
                DoLoot(step, hwnd, fx, fy)
                Stats["loots"] := Stats["loots"] + 1

            case "nexus":
                DoNexus(step, hwnd)
                Stats["nexuses"] := Stats["nexuses"] + 1

            case "wait":
                ms := step.Has("ms") ? step["ms"] : 100
                Sleep(ms)

            default:
                BotLog("Unknown action type: " stepType)
        }
    }
}

; ==============================================================================
; ACTION: Target and Attack Until Gone
; ==============================================================================

DoTargetAttack(step, hwnd, fx, fy, imgPath) {
    global Running

    mouseSpeed  := step.Has("mouseSpeed")      ? step["mouseSpeed"]      : 0
    offsetX     := step.Has("clickOffsetX")     ? step["clickOffsetX"]    : 8
    offsetY     := step.Has("clickOffsetY")     ? step["clickOffsetY"]    : 8
    maxMs       := step.Has("maxAttackMs")      ? step["maxAttackMs"]     : 2500
    loopDelay   := step.Has("loopDelayMs")      ? step["loopDelayMs"]     : 30
    keyPressMs  := step.Has("keyPressMs")       ? step["keyPressMs"]      : 35
    betweenKeys := step.Has("betweenKeysMs")    ? step["betweenKeysMs"]   : 18
    reacquire   := step.Has("reacquireEachLoop") ? step["reacquireEachLoop"] : true
    variation   := step.Has("matchVariation")   ? step["matchVariation"]  : "*40"
    doClick     := step.Has("clickEveryLoop")   ? step["clickEveryLoop"]  : true

    timeout := A_TickCount + maxMs
    cx := fx
    cy := fy

    while (A_TickCount < timeout && Running && WinActive("ahk_id " hwnd)) {
        ; Humanized jitter on click position
        jx := cx + Random(-2, offsetX)
        jy := cy + Random(-2, offsetY)

        MouseMove(jx, jy, mouseSpeed)

        if doClick
            Click()

        ; Press ability sequence keys
        if step.Has("sequence") {
            for k in step["sequence"] {
                Send("{" k " down}")
                Sleep(keyPressMs)
                Send("{" k " up}")
                Sleep(betweenKeys)
            }
        }

        ; Re-acquire target position each loop if enabled
        if reacquire {
            searchR := 60
            try {
                if ImageSearch(&nx, &ny, cx - searchR, cy - searchR, cx + searchR, cy + searchR, variation " " imgPath) {
                    cx := nx
                    cy := ny
                } else {
                    ; Target is gone
                    break
                }
            } catch {
                break
            }
        }

        Sleep(loopDelay)
    }
}

; ==============================================================================
; ACTION: Advanced Perpendicular Dodge
; ==============================================================================

DoDodgeAdvanced(step, hwnd, fx, fy, wx, wy, ww, wh) {
    global LastDodgeDir, LastDodgeTime

    ; Read all parameters from step config
    xdead       := step.Has("xdead")       ? step["xdead"]       : 16
    ydead       := step.Has("ydead")       ? step["ydead"]       : 16
    biasDead    := step.Has("biasDead")    ? step["biasDead"]    : 10
    minTap      := step.Has("minTap")      ? step["minTap"]      : 22
    maxTap      := step.Has("maxTap")      ? step["maxTap"]      : 58
    divisor     := step.Has("divisor")     ? step["divisor"]     : 7
    burstCount  := step.Has("burstCount")  ? step["burstCount"]  : 2
    burstGap    := step.Has("burstGap")    ? step["burstGap"]    : 8
    tapJitter   := step.Has("tapJitter")   ? step["tapJitter"]   : 3
    rememberMs  := step.Has("rememberMs")  ? step["rememberMs"]  : 180
    decision    := step.Has("decision")    ? step["decision"]    : "smart"

    ; Center of client window = player position
    cx := wx + (ww // 2)
    cy := wy + (wh // 2)

    ; Vector from player center to threat
    dx := fx - cx
    dy := fy - cy

    ; Skip if threat is in dead zone (too close to center / noise)
    if (Abs(dx) < xdead && Abs(dy) < ydead)
        return

    ; Determine perpendicular dodge direction
    ; If threat is more horizontal, dodge vertically and vice versa
    if (decision = "smart") {
        ; Choose the perpendicular axis
        if (Abs(dy) + biasDead > Abs(dx)) {
            ; Threat is more vertical -> dodge horizontally
            key := (fx < cx) ? "d" : "a"
        } else {
            ; Threat is more horizontal -> dodge vertically
            key := (fy < cy) ? "s" : "w"
        }

        ; Anti-pattern: don't dodge the same direction twice rapidly
        dirKey := hwnd "|dodge"
        now := A_TickCount
        if (LastDodgeDir.Has(dirKey) && LastDodgeTime.Has(dirKey)) {
            if (LastDodgeDir[dirKey] = key && (now - LastDodgeTime[dirKey]) < rememberMs) {
                ; Flip direction to avoid predictable pattern
                switch key {
                    case "w": key := "s"
                    case "s": key := "w"
                    case "a": key := "d"
                    case "d": key := "a"
                }
            }
        }
        LastDodgeDir[dirKey] := key
        LastDodgeTime[dirKey] := now
    } else {
        ; Simple: always dodge perpendicular
        key := (Abs(fy - cy) > Abs(fx - cx)) ? ((fx < cx) ? "d" : "a") : ((fy < cy) ? "s" : "w")
    }

    ; Calculate tap duration based on distance
    dist := Sqrt(dx * dx + dy * dy)
    tapMs := Clamp(Round(dist / divisor), minTap, maxTap) + Random(-tapJitter, tapJitter)

    ; Execute burst dodge
    loop burstCount {
        Send("{" key " down}")
        Sleep(tapMs)
        Send("{" key " up}")
        if (A_Index < burstCount)
            Sleep(burstGap)
    }
}

; ==============================================================================
; ACTION: Simple Click
; ==============================================================================

DoClick(step, hwnd, fx, fy, wx, wy, ww, wh) {
    button := step.Has("button") ? step["button"] : "left"
    offsetX := step.Has("offsetX") ? step["offsetX"] : 0
    offsetY := step.Has("offsetY") ? step["offsetY"] : 0
    speed := step.Has("mouseSpeed") ? step["mouseSpeed"] : 0

    tx := fx + offsetX + Random(-3, 3)
    ty := fy + offsetY + Random(-3, 3)

    MouseMove(tx, ty, speed)
    Sleep(Random(10, 30))
    Click(button)
}

; ==============================================================================
; ACTION: Key Press
; ==============================================================================

DoKeypress(step, hwnd) {
    key := step.Has("key") ? step["key"] : ""
    if (key = "")
        return

    holdMs := step.Has("holdMs") ? step["holdMs"] : 50

    Send("{" key " down}")
    Sleep(holdMs)
    Send("{" key " up}")
}

; ==============================================================================
; ACTION: Move Towards Target
; ==============================================================================

DoMoveTo(step, hwnd, fx, fy, wx, wy, ww, wh) {
    cx := wx + (ww // 2)
    cy := wy + (wh // 2)
    moveMs := step.Has("moveMs") ? step["moveMs"] : 200

    ; Determine direction keys to press
    keys := []
    if (fy < cy - 20)
        keys.Push("w")
    else if (fy > cy + 20)
        keys.Push("s")

    if (fx < cx - 20)
        keys.Push("a")
    else if (fx > cx + 20)
        keys.Push("d")

    ; Press all direction keys simultaneously
    for k in keys
        Send("{" k " down}")
    Sleep(moveMs)
    for k in keys
        Send("{" k " up}")
}

; ==============================================================================
; ACTION: Loot (click on bag/item)
; ==============================================================================

DoLoot(step, hwnd, fx, fy) {
    speed := step.Has("mouseSpeed") ? step["mouseSpeed"] : 2
    MouseMove(fx + Random(0, 6), fy + Random(0, 6), speed)
    Sleep(Random(30, 60))
    Click()
    Sleep(Random(80, 150))

    ; If there's a pickup key (e.g. for auto-loot)
    if step.Has("pickupKey") {
        Send("{" step["pickupKey"] "}")
        Sleep(50)
    }
}

; ==============================================================================
; ACTION: Nexus (emergency teleport home)
; ==============================================================================

DoNexus(step, hwnd) {
    key := step.Has("key") ? step["key"] : "r"
    BotLog("NEXUS triggered!")
    Send("{" key "}")
    Sleep(100)

    ; Double-tap for safety
    if (step.Has("doubleTap") && step["doubleTap"]) {
        Sleep(50)
        Send("{" key "}")
    }
}

; ==============================================================================
; UTILITY FUNCTIONS
; ==============================================================================

LoadConfigs() {
    global Rules, Actions

    rulesRaw := MiniJSON.Load(FileRead(A_ScriptDir "\rules.json"))
    actionsRaw := MiniJSON.Load(FileRead(A_ScriptDir "\actions.json"))

    Rules := rulesRaw.Has("rules") ? rulesRaw["rules"] : []
    rawActions := actionsRaw.Has("actions") ? actionsRaw["actions"] : []

    Actions := Map()
    for a in rawActions {
        if a.Has("id")
            Actions[a["id"]] := a
    }
}

ResolveRegion(rule, x, y, w, h) {
    if rule.Has("region") {
        r := rule["region"]
        return [x + Round(w * r[1]), y + Round(h * r[2]), x + Round(w * r[3]), y + Round(h * r[4])]
    }
    return [x, y, x + w, y + h]
}

IsReady(hwnd, id, ms) {
    global LastFire
    key := hwnd "|" id
    return !LastFire.Has(key) || (A_TickCount - LastFire[key]) > ms
}

MarkCooldown(hwnd, id) {
    global LastFire
    LastFire[hwnd "|" id] := A_TickCount
}

SortRulesByPriority(rules) {
    ; Simple insertion sort by priority (lower number = higher priority)
    sorted := []
    for r in rules
        sorted.Push(r)

    n := sorted.Length
    loop n - 1 {
        i := A_Index
        j := i + 1
        while (j <= n) {
            pi := sorted[i].Has("priority") ? sorted[i]["priority"] : 999
            pj := sorted[j].Has("priority") ? sorted[j]["priority"] : 999
            if (pj < pi) {
                temp := sorted[i]
                sorted[i] := sorted[j]
                sorted[j] := temp
            }
            j++
        }
    }
    return sorted
}

Clamp(val, lo, hi) {
    if (val < lo)
        return lo
    if (val > hi)
        return hi
    return val
}

ReloadConfig() {
    global ImageCache
    ImageCache := Map()
    try {
        LoadConfigs()
        ShowStatus("Reloaded configs!", 1500)
        BotLog("Configs reloaded: " Rules.Length " rules, " Actions.Count " actions")
    } catch as err {
        ShowStatus("Reload FAILED: " err.Message, 3000)
        BotLog("ERROR reloading: " err.Message)
    }
    UpdateOverlay()
}

SafeExit() {
    global Running, BotGui
    Running := false
    try {
        if (BotGui != "")
            BotGui.Destroy()
    }
    ExitApp()
}

; ==============================================================================
; LOGGING
; ==============================================================================

BotLog(msg) {
    global LogLines
    timestamp := FormatTime(, "HH:mm:ss")
    line := "[" timestamp "] " msg
    LogLines.Push(line)
    ; Keep last 100 lines
    while (LogLines.Length > 100)
        LogLines.RemoveAt(1)

    ; Also write to log file
    try {
        FileAppend(line "`n", A_ScriptDir "\bot.log")
    }
}

ShowStatus(msg, durationMs := 2000) {
    ToolTip(msg)
    SetTimer(() => ToolTip(), -durationMs)
}

; ==============================================================================
; GUI OVERLAY
; ==============================================================================

CreateOverlay() {
    global BotGui, GuiVisible
    BotGui := Gui("+AlwaysOnTop +ToolWindow -Caption +E0x20", "RotMG Bot")
    BotGui.BackColor := "0x1a1a2e"
    BotGui.SetFont("s10 c0x00ff88", "Consolas")

    BotGui.Add("Text", "vTitle x10 y5 w280 h20 c0x00ff88", "RotMG Bot v2.0")
    BotGui.Add("Text", "vStatus x10 y28 w280 h18 c0xffcc00", "Status: IDLE")
    BotGui.Add("Text", "vTarget x10 y48 w280 h18 c0xaaaaaa", "Target: (none)")
    BotGui.Add("Text", "vStats x10 y68 w280 h18 c0x88aaff", "Matches: 0 | Actions: 0")
    BotGui.Add("Text", "vRules x10 y88 w280 h18 c0x88aaff", "Rules: 0 | Dodges: 0")
    BotGui.Add("Text", "vLog x10 y108 w280 h35 c0x666666", "Log: ready")

    WinSetTransparent(200, BotGui)
}

ToggleOverlay() {
    global BotGui, GuiVisible
    if GuiVisible {
        BotGui.Hide()
        GuiVisible := false
    } else {
        BotGui.Show("x10 y10 w300 h150 NoActivate")
        GuiVisible := true
        UpdateOverlay()
    }
}

UpdateOverlay() {
    global BotGui, GuiVisible, Running, TargetExe, Stats, LogLines, Rules

    if !GuiVisible
        return

    try {
        statusText := Running ? "RUNNING" : "IDLE"
        targetText := (TargetExe != "") ? TargetExe : "(none)"
        statsText := "Matches: " Stats["matches"] " | Actions: " Stats["actions"]
        rulesText := "Rules: " Rules.Length " | Dodges: " Stats["dodges"]

        lastLog := "ready"
        if (LogLines.Length > 0)
            lastLog := LogLines[LogLines.Length]
        if (StrLen(lastLog) > 45)
            lastLog := SubStr(lastLog, 1, 45) "..."

        BotGui["Status"].Value := "Status: " statusText
        BotGui["Target"].Value := "Target: " targetText
        BotGui["Stats"].Value := statsText
        BotGui["Rules"].Value := rulesText
        BotGui["Log"].Value := lastLog
    }
}
