#Requires AutoHotkey v2.0
#SingleInstance Force
#Include MiniJSON.ahk

; ==============================================================================
; SETTINGS & PERFORMANCE
; ==============================================================================
global TargetExe := ""
global Running := false
global ImageCache := Map() 
global Rules := []
global Actions := Map()
global LastFire := Map()

SetKeyDelay(-1, -1)
SetMouseDelay(-1)
CoordMode("Pixel", "Screen")
CoordMode("Mouse", "Screen")

; Load config on startup
try {
    LoadConfigs()
} catch as err {
    MsgBox("Config Error: " err.Message)
}

; ==============================================================================
; HOTKEYS
; ==============================================================================
F1::LockToActiveExe()    ; 1. Click game, press F1
F2::ToggleBot()          ; 2. Start/Stop
F4::ReloadConfig()       ; 3. Refresh images/JSON
Esc::ExitApp()           ; EMERGENCY STOP

; ==============================================================================
; THE CORE SYSTEM
; ==============================================================================

LockToActiveExe() {
    global TargetExe
    hwnd := WinExist("A")
    if !hwnd {
        ToolTip("❌ No active window found!")
    } else {
        TargetExe := WinGetProcessName("ahk_id " hwnd)
        ToolTip("✅ Locked to: " TargetExe)
    }
    SetTimer(() => ToolTip(), -2000)
}

ToggleBot() {
    global Running
    if (TargetExe = "") {
        MsgBox("Press F1 on your game window first!")
        return
    }
    Running := !Running
    ToolTip(Running ? "▶️ BOT ON" : "⏹️ BOT OFF")
    SetTimer(() => ToolTip(), -1000)
    if Running
        MainLoop()
}

MainLoop() {
    global Running, TargetExe
    while Running {
        ; SAFETY: Only act if the game window is currently active
        if WinActive("ahk_exe " TargetExe) {
            hwnd := WinExist("ahk_exe " TargetExe)
            ProcessWindow(hwnd)
        }
        Sleep(40) ; Gives you room to move the mouse yourself
    }
}

ProcessWindow(hwnd) {
    global Rules, Actions
    
    WinGetClientPos(&x, &y, &w, &h, "ahk_id " hwnd)
    if (w <= 0 || h <= 0)
        return

    for _, rule in Rules {
        if !Running || !WinActive("ahk_id " hwnd)
            break

        if (rule.HasOwnProp("enabled") && !rule.enabled)
            continue

        ruleId := rule.HasOwnProp("id") ? rule.id : "rule" A_Index
        cd := rule.HasOwnProp("cooldown") ? rule.cooldown : 50
        if !IsReady(hwnd, ruleId, cd)
            continue

        rect := ResolveRegion(rule, x, y, w, h)
        options := rule.HasOwnProp("options") ? rule.options : "*25"

        ; Search using the cached file list
        match := FindMatch(rule, rect, options)
        
        if match.found {
            if Actions.Has(rule.action) {
                ExecuteAction(Actions[rule.action], rule, hwnd, match.fx, match.fy, x, y, w, h, match.path)
                MarkCooldown(hwnd, ruleId)
                return ; Stop after first successful match for stability
            }
        }
    }
}

FindMatch(rule, rect, options) {
    global ImageCache, A_ScriptDir
    
    folder := rule.HasOwnProp("imageFolder") ? rule.imageFolder : ""
    if (folder = "")
        return {found: false}
    
    folderPath := A_ScriptDir "\imgs\" folder
    
    ; Cache file list so we don't hit the disk 100 times a second
    if !ImageCache.Has(folderPath) {
        files := []
        Loop Files, folderPath "\*.png"
            files.Push(A_LoopFileFullPath)
        ImageCache[folderPath] := files
    }

    ; Scan files
    count := 0
    for imgPath in ImageCache[folderPath] {
        if ImageSearch(&fx, &fy, rect[1], rect[2], rect[3], rect[4], options " " imgPath) {
            return {found: true, fx: fx, fy: fy, path: imgPath}
        }
        count++
        if (count > 50) {
            break ; Performance cap
        }
    }
    return {found: false}
}

; ==============================================================================
; ACTIONS
; ==============================================================================

ExecuteAction(action, rule, hwnd, fx, fy, x, y, w, h, imgPath) {
    for step in action.steps {
        if !Running || !WinActive("ahk_id " hwnd)
            break

        if (step.type == "targetAndAttackUntilGone") {
            timeout := A_TickCount + 1500 
            while (A_TickCount < timeout && Running && WinActive("ahk_id " hwnd)) {
                ; Jitter the click so it's human-like
                jx := fx + Random(4, 12)
                jy := fy + Random(4, 12)
                
                MouseMove(jx, jy, 0)
                Click()
                
                if step.HasOwnProp("sequence") {
                    for k in step.sequence {
                        Send(k)
                        Sleep(Random(20, 40))
                    }
                }
                
                ; Only keep attacking if the enemy is still visible
                if !ImageSearch(&nx, &ny, fx-50, fy-50, fx+50, fy+50, "*40 " imgPath)
                    break
                Sleep(60) 
            }
        }
        else if (step.type == "dodgePerpendicularAdvanced") {
            cx := x + (w//2), cy := y + (h//2)
            key := (Abs(fy-cy) > Abs(fx-cx)) ? (fx < cx ? "d" : "a") : (fy < cy ? "s" : "w")
            Send("{" key " down}"), Sleep(50), Send("{" key " up}")
        }
    }
}

; ==============================================================================
; UTILS
; ==============================================================================

LoadConfigs() {
    global Rules, Actions, A_ScriptDir
    Rules := MiniJSON.Load(FileRead(A_ScriptDir "\rules.json")).rules
    rawActions := MiniJSON.Load(FileRead(A_ScriptDir "\actions.json")).actions
    for a in rawActions
        Actions[a.id] := a
}

ResolveRegion(rule, x, y, w, h) {
    if rule.HasOwnProp("region")
        return [x+Round(w*rule.region[1]), y+Round(h*rule.region[2]), x+Round(w*rule.region[3]), y+Round(h*rule.region[4])]
    return [x, y, x+w, y+h]
}

IsReady(hwnd, id, ms) => !LastFire.Has(hwnd "|" id) || (A_TickCount - LastFire[hwnd "|" id]) > ms
MarkCooldown(hwnd, id) => LastFire[hwnd "|" id] := A_TickCount

ReloadConfig() {
    global ImageCache
    ImageCache := Map()
    LoadConfigs()
    ToolTip("♻️ Reloaded")
    SetTimer(() => ToolTip(), -1000)
}