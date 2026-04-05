#Requires AutoHotkey v2.0
#SingleInstance Force
#Include MiniJSON.ahk

; ==============================================================================
; SETTINGS & PERFORMANCE
; ==============================================================================
global TargetExe := ""
global Running := false
global Spamming := false
global ImageCache := Map() 
global Rules := []
global Actions := Map()
global LastFire := Map()
global ChatConfig := {}
global ChatMessages := []
global ChatMsgIndex := 0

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
F3::ToggleChatSpam()     ; 3. Chat spammer on/off
F4::ReloadConfig()       ; 4. Refresh images/JSON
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
        else if (step.type == "chatSpam") {
            ; One-shot chat message from action config
            chatMsg := step.HasOwnProp("message") ? step.message : "gg"
            SendChatMessage(chatMsg)
            if (step.HasOwnProp("randomizeDelay") && step.randomizeDelay) {
                minD := step.HasOwnProp("minDelayMs") ? step.minDelayMs : 1200
                maxD := step.HasOwnProp("maxDelayMs") ? step.maxDelayMs : 3000
                Sleep(Random(minD, maxD))
            }
        }
    }
}

; ==============================================================================
; CHAT SPAMMER
; ==============================================================================

ToggleChatSpam() {
    global Spamming, TargetExe
    if (TargetExe = "") {
        MsgBox("Press F1 on your game window first!")
        return
    }
    Spamming := !Spamming
    ToolTip(Spamming ? "SPAM ON" : "SPAM OFF")
    SetTimer(() => ToolTip(), -1000)
    if Spamming
        ChatSpamLoop()
}

ChatSpamLoop() {
    global Spamming, TargetExe, ChatConfig, ChatMessages, ChatMsgIndex

    ; Load chat config if not loaded yet
    if (ChatMessages.Length = 0)
        LoadChatConfig()

    if (ChatMessages.Length = 0) {
        MsgBox("No messages in chat_messages.json!")
        Spamming := false
        return
    }

    ; Shuffle on first run if random order enabled
    if (ChatConfig.HasOwnProp("randomOrder") && ChatConfig.randomOrder)
        ShuffleMessages()

    while Spamming {
        if !WinActive("ahk_exe " TargetExe) {
            Sleep(200)
            continue
        }

        ; Pick next message
        ChatMsgIndex++
        if (ChatMsgIndex > ChatMessages.Length) {
            ChatMsgIndex := 1
            ; Reshuffle each cycle for variety
            if (ChatConfig.HasOwnProp("randomOrder") && ChatConfig.randomOrder)
                ShuffleMessages()
            ; Stop if not looping
            if (ChatConfig.HasOwnProp("loopMessages") && !ChatConfig.loopMessages) {
                Spamming := false
                ToolTip("SPAM DONE")
                SetTimer(() => ToolTip(), -1500)
                break
            }
        }

        msg := ChatMessages[ChatMsgIndex]

        ; Apply random prefix
        if (ChatConfig.HasOwnProp("prefixes") && ChatConfig.prefixes.Length > 0) {
            pi := Random(1, ChatConfig.prefixes.Length)
            msg := ChatConfig.prefixes[pi] . msg
        }

        ; Apply random suffix
        if (ChatConfig.HasOwnProp("suffixes") && ChatConfig.suffixes.Length > 0) {
            si := Random(1, ChatConfig.suffixes.Length)
            msg := msg . ChatConfig.suffixes[si]
        }

        ; Send message: Enter to open chat, type, Enter to send
        SendChatMessage(msg)

        ; Humanized delay between messages
        minD := ChatConfig.HasOwnProp("minDelayMs") ? ChatConfig.minDelayMs : 2800
        maxD := ChatConfig.HasOwnProp("maxDelayMs") ? ChatConfig.maxDelayMs : 6500
        Sleep(Random(minD, maxD))
    }
}

SendChatMessage(msg) {
    global ChatConfig

    ; Open chat with Enter
    Send("{Enter}")
    Sleep(Random(80, 180))

    ; Type message character by character for human-like feel
    if (ChatConfig.HasOwnProp("humanizeTyping") && ChatConfig.humanizeTyping) {
        minType := ChatConfig.HasOwnProp("minTypeDelayMs") ? ChatConfig.minTypeDelayMs : 18
        maxType := ChatConfig.HasOwnProp("maxTypeDelayMs") ? ChatConfig.maxTypeDelayMs : 65
        Loop Parse, msg {
            SendText(A_LoopField)
            Sleep(Random(minType, maxType))
        }
    } else {
        SendText(msg)
    }

    Sleep(Random(40, 120))
    ; Send with Enter
    Send("{Enter}")
    Sleep(Random(60, 150))
}

LoadChatConfig() {
    global ChatConfig, ChatMessages, ChatMsgIndex, A_ScriptDir
    try {
        raw := MiniJSON.Load(FileRead(A_ScriptDir "\chat_messages.json"))
        ChatConfig := raw.chatSpammer
        ChatMessages := ChatConfig.messages
        ChatMsgIndex := 0
    } catch as err {
        MsgBox("Chat config error: " err.Message)
    }
}

ShuffleMessages() {
    global ChatMessages
    ; Fisher-Yates shuffle
    n := ChatMessages.Length
    i := n
    while (i > 1) {
        j := Random(1, i)
        tmp := ChatMessages[i]
        ChatMessages[i] := ChatMessages[j]
        ChatMessages[j] := tmp
        i--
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
    global ImageCache, ChatMessages, ChatMsgIndex
    ImageCache := Map()
    ChatMessages := []
    ChatMsgIndex := 0
    LoadConfigs()
    LoadChatConfig()
    ToolTip("Reloaded configs + chat messages")
    SetTimer(() => ToolTip(), -1000)
}