#Requires AutoHotkey v2.0
#SingleInstance Force
#Include MiniJSON.ahk
#Include gui.ahk

; ==============================================================================
; GLOBALS & STATE
; ==============================================================================
global BotGui := ""
global TargetExe := ""
global Running := false
global Spamming := false
global Paused := false
global ImageCache := Map()
global Rules := []
global Actions := Map()
global LastFire := Map()
global Cfg := {}
global ClassProfile := {}
global ChatMessages := []
global ChatMsgIndex := 0
global ThreatHistory := []
global LastDrinkCheck := 0
global LastTrashCheck := 0
global LastInventorySort := 0

; Stats tracking
global Stats := {
    startTime: 0,
    enemiesKilled: 0,
    dodgesPerformed: 0,
    potionsUsed: 0,
    nexusCount: 0,
    deaths: 0,
    reconnects: 0,
    lootCollected: 0,
    messagesSpammed: 0
}

; System state flags
global LastAntiAfk := 0
global LastAbilityUse := 0
global LastHealCheck := 0
global LastNexusCheck := 0
global LastReconnectCheck := 0
global LastOverlayUpdate := 0
global ReconnectRetries := 0
global IsDead := false
global IsDisconnected := false

SetKeyDelay(-1, -1)
SetMouseDelay(-1)
CoordMode("Pixel", "Screen")
CoordMode("Mouse", "Screen")

; Load all configs on startup
try {
    LoadAllConfigs()
} catch as err {
    MsgBox("Config Error: " err.Message)
}

; Build and show the GUI
try {
    BuildGUI()
    SyncGuiFromConfig()
} catch as err {
    ; GUI is optional - bot works without it
}

; ==============================================================================
; HOTKEYS
; ==============================================================================
F1::LockToActiveExe()       ; Lock to game window
F2::ToggleBot()             ; Start/Stop bot
F3::ToggleChatSpam()        ; Chat spammer on/off
F4::ReloadAllConfigs()      ; Hot-reload all configs
F5::TogglePause()           ; Pause/Resume (keeps timers alive)
F6::CycleClassProfile()     ; Cycle through class profiles
F7::ForceNexus()            ; Manual panic nexus
F8::ToggleOverlay()         ; Show/hide status overlay
F9::DumpStats()             ; Print stats to tooltip
Esc::SafeExit()             ; Clean shutdown

; ==============================================================================
; WINDOW LOCKING
; ==============================================================================

LockToActiveExe() {
    global TargetExe
    hwnd := WinExist("A")
    if !hwnd {
        ShowStatus("No active window found!", 2000)
    } else {
        TargetExe := WinGetProcessName("ahk_id " hwnd)
        ShowStatus("Locked to: " TargetExe, 2000)
    }
}

; ==============================================================================
; BOT TOGGLE & MAIN LOOP
; ==============================================================================

ToggleBot() {
    global Running, Stats
    if (TargetExe = "") {
        MsgBox("Press F1 on your game window first!")
        return
    }
    Running := !Running
    if Running {
        Stats.startTime := A_TickCount
        ShowStatus("BOT ON - all systems active", 1500)
        MainLoop()
    } else {
        ShowStatus("BOT OFF", 1500)
    }
}

TogglePause() {
    global Paused
    Paused := !Paused
    ShowStatus(Paused ? "PAUSED" : "RESUMED", 1000)
}

MainLoop() {
    global Running, TargetExe, Paused, Cfg

    while Running {
        if Paused {
            Sleep(100)
            continue
        }

        ; Always run safety systems even if window not focused
        RunSafetySystems()

        ; Only run active systems if game window is focused
        if WinActive("ahk_exe " TargetExe) {
            hwnd := WinExist("ahk_exe " TargetExe)
            if hwnd {
                ; Priority order: Nexus > Heal > Dodge > Attack > Loot
                if !CheckAutoNexus(hwnd)
                    && !IsDead
                    && !IsDisconnected
                {
                    CheckAutoHeal(hwnd)
                    ProcessWindow(hwnd)
                    CheckAutoAbility(hwnd)
                    CheckAutoLoot(hwnd)
                    CheckAutoDrinkStatPots(hwnd)
                    CheckAutoTrashItems(hwnd)
                }
            }
        }

        ; Anti-AFK runs regardless
        CheckAntiAfk()

        ; Update overlay and GUI
        UpdateOverlay()
        UpdateGuiStats()
        UpdateGuiStatus()

        delay := GetCfg("general.loopDelayMs", 40)
        Sleep(delay)
    }
}

; ==============================================================================
; SAFETY SYSTEMS (highest priority)
; ==============================================================================

RunSafetySystems() {
    CheckDeathDetection()
    CheckAutoReconnect()
}

; --- AUTO NEXUS ---
CheckAutoNexus(hwnd) {
    global LastNexusCheck, Cfg, Stats, ClassProfile

    if !GetCfg("autoNexus.enabled", true)
        return false

    interval := GetCfg("autoNexus.checkIntervalMs", 80)
    if (A_TickCount - LastNexusCheck) < interval
        return false
    LastNexusCheck := A_TickCount

    WinGetClientPos(&x, &y, &w, &h, "ahk_id " hwnd)
    if (w <= 0 || h <= 0)
        return false

    ; Check HP bar region for danger color
    region := GetCfgArray("autoNexus.hpBarRegion", [0.42, 0.92, 0.58, 0.95])
    rx1 := x + Round(w * region[1])
    ry1 := y + Round(h * region[2])
    rx2 := x + Round(w * region[3])
    ry2 := y + Round(h * region[4])

    ; Try image-based HP detection first
    folder := GetCfg("autoNexus.imageFolder", "hp_states")
    folderPath := A_ScriptDir "\imgs\" folder
    if FileExist(folderPath) {
        ; Look for "low_hp" images
        lowHpPath := folderPath "\low_hp*.png"
        Loop Files, lowHpPath
        {
            if ImageSearch(&fx, &fy, rx1, ry1, rx2, ry2, "*30 " A_LoopFileFullPath) {
                ; HP is critically low - NEXUS NOW
                PerformNexus(hwnd)
                return true
            }
        }
    }

    ; Fallback: pixel color check for HP bar depletion
    hpColor := GetCfg("autoNexus.hpBarColor", "0xE03030")
    variation := GetCfg("autoNexus.hpBarVariation", 30)

    ; Sample multiple points across the HP bar
    ; If most are NOT red, HP is low
    barWidth := rx2 - rx1
    emptyCount := 0
    totalSamples := 5
    Loop totalSamples {
        sampleX := rx1 + Round(barWidth * (A_Index / (totalSamples + 1)))
        sampleY := ry1 + Round((ry2 - ry1) / 2)
        pixelColor := PixelGetColor(sampleX, sampleY)
        if !ColorMatch(pixelColor, hpColor, variation)
            emptyCount++
    }

    ; If 75%+ of bar is empty, nexus
    threshold := GetCfg("autoNexus.hpThresholdPercent", 25)
    hpPercent := Round((1 - (emptyCount / totalSamples)) * 100)
    if (hpPercent <= threshold) {
        PerformNexus(hwnd)
        return true
    }

    return false
}

PerformNexus(hwnd) {
    global Stats, ClassProfile
    nexusKey := GetProfileKey("nexusKey", "r")
    ; Spam nexus key multiple times for safety
    Loop 3 {
        Send("{" nexusKey "}")
        Sleep(50)
    }
    Stats.nexusCount++
    PlayNotification("soundOnDisconnect")
    ShowStatus("NEXUS! HP critical", 3000)
}

ForceNexus() {
    global TargetExe
    if (TargetExe = "") {
        return
    }
    hwnd := WinExist("ahk_exe " TargetExe)
    if hwnd {
        PerformNexus(hwnd)
        ShowStatus("MANUAL NEXUS", 2000)
    }
}

; --- AUTO HEAL ---
CheckAutoHeal(hwnd) {
    global LastHealCheck, Stats

    if !GetCfg("autoHeal.enabled", true)
        return

    cd := GetCfg("autoHeal.cooldownMs", 500)
    if (A_TickCount - LastHealCheck) < cd
        return
    LastHealCheck := A_TickCount

    WinGetClientPos(&x, &y, &w, &h, "ahk_id " hwnd)
    if (w <= 0 || h <= 0)
        return

    ; Check HP bar for heal threshold
    region := GetCfgArray("autoNexus.hpBarRegion", [0.42, 0.92, 0.58, 0.95])
    rx1 := x + Round(w * region[1])
    ry1 := y + Round(h * region[2])
    rx2 := x + Round(w * region[3])
    ry2 := y + Round(h * region[4])

    hpColor := GetCfg("autoNexus.hpBarColor", "0xE03030")
    variation := GetCfg("autoNexus.hpBarVariation", 30)

    barWidth := rx2 - rx1
    emptyCount := 0
    totalSamples := 5
    Loop totalSamples {
        sampleX := rx1 + Round(barWidth * (A_Index / (totalSamples + 1)))
        sampleY := ry1 + Round((ry2 - ry1) / 2)
        pixelColor := PixelGetColor(sampleX, sampleY)
        if !ColorMatch(pixelColor, hpColor, variation)
            emptyCount++
    }

    hpPercent := Round((1 - (emptyCount / totalSamples)) * 100)
    hpThreshold := GetCfg("autoHeal.hpPotThresholdPercent", 55)

    if (hpPercent <= hpThreshold && GetCfg("autoHeal.useHpPots", true)) {
        hpKey := GetProfileKey("hpPotKey", "f")
        Send("{" hpKey "}")
        Stats.potionsUsed++
    }
}

; --- DEATH DETECTION ---
CheckDeathDetection() {
    global IsDead, Running, Stats, TargetExe

    if !GetCfg("deathDetection.enabled", true) || IsDead
        return

    if !WinExist("ahk_exe " TargetExe)
        return

    hwnd := WinExist("ahk_exe " TargetExe)
    WinGetClientPos(&x, &y, &w, &h, "ahk_id " hwnd)
    if (w <= 0 || h <= 0)
        return

    region := GetCfgArray("deathDetection.checkRegion", [0.20, 0.20, 0.80, 0.80])
    rx1 := x + Round(w * region[1])
    ry1 := y + Round(h * region[2])
    rx2 := x + Round(w * region[3])
    ry2 := y + Round(h * region[4])

    folder := GetCfg("deathDetection.imageFolder", "ui_states")
    folderPath := A_ScriptDir "\imgs\" folder

    if !FileExist(folderPath)
        return

    ; Check for death screen images
    deathPath := folderPath "\death*.png"
    Loop Files, deathPath
    {
        if ImageSearch(&fx, &fy, rx1, ry1, rx2, ry2, "*35 " A_LoopFileFullPath) {
            IsDead := true
            Stats.deaths++
            PlayNotification("soundOnDeath")
            ShowStatus("DEATH DETECTED!", 5000)

            action := GetCfg("deathDetection.onDeath", "stopAndNotify")
            if (action = "stopAndNotify") {
                Running := false
            } else if (action = "autoRespawn") {
                respawnDelay := GetCfg("deathDetection.respawnDelayMs", 3000)
                Sleep(respawnDelay)
                ; Click center of screen to dismiss death screen
                cx := x + (w // 2)
                cy := y + (h // 2)
                Click(cx, cy)
                Sleep(1000)
                IsDead := false
            }
            return
        }
    }

    ; Also check fame screen
    famePath := folderPath "\fame*.png"
    Loop Files, famePath
    {
        if ImageSearch(&fx, &fy, rx1, ry1, rx2, ry2, "*35 " A_LoopFileFullPath) {
            IsDead := true
            Stats.deaths++
            ShowStatus("FAME SCREEN - Character died", 5000)
            Running := false
            return
        }
    }
}

; --- AUTO RECONNECT ---
CheckAutoReconnect() {
    global IsDisconnected, ReconnectRetries, Stats, TargetExe, LastReconnectCheck

    if !GetCfg("autoReconnect.enabled", true)
        return

    interval := GetCfg("autoReconnect.checkIntervalMs", 3000)
    if (A_TickCount - LastReconnectCheck) < interval
        return
    LastReconnectCheck := A_TickCount

    if !WinExist("ahk_exe " TargetExe)
        return

    hwnd := WinExist("ahk_exe " TargetExe)
    WinGetClientPos(&x, &y, &w, &h, "ahk_id " hwnd)
    if (w <= 0 || h <= 0)
        return

    folder := GetCfg("autoReconnect.imageFolder", "ui_states")
    folderPath := A_ScriptDir "\imgs\" folder

    if !FileExist(folderPath)
        return

    ; Check for disconnect popup
    dcPath := folderPath "\disconnect*.png"
    Loop Files, dcPath
    {
        if ImageSearch(&fx, &fy, x, y, x + w, y + h, "*35 " A_LoopFileFullPath) {
            IsDisconnected := true
            maxRetries := GetCfg("autoReconnect.maxRetries", 5)

            if (ReconnectRetries >= maxRetries) {
                ShowStatus("MAX RECONNECT RETRIES - stopping", 5000)
                Running := false
                return
            }

            ReconnectRetries++
            Stats.reconnects++
            PlayNotification("soundOnDisconnect")
            ShowStatus("DISCONNECTED - reconnecting (" ReconnectRetries "/" maxRetries ")", 3000)

            delay := GetCfg("autoReconnect.reconnectDelayMs", 5000)
            Sleep(delay)

            ; Click the disconnect popup to dismiss
            Click(fx + 20, fy + 20)
            Sleep(1000)

            ; Try to click play button
            AttemptReconnectClick(hwnd, x, y, w, h)
            IsDisconnected := false
            return
        }
    }

    ; Check for main menu (means we got kicked back)
    menuPath := folderPath "\main_menu*.png"
    Loop Files, menuPath
    {
        if ImageSearch(&fx, &fy, x, y, x + w, y + h, "*35 " A_LoopFileFullPath) {
            IsDisconnected := true
            ShowStatus("MAIN MENU detected - reconnecting", 3000)
            Sleep(2000)
            AttemptReconnectClick(hwnd, x, y, w, h)
            IsDisconnected := false
            return
        }
    }

    ; If we get here and were disconnected, we reconnected successfully
    if IsDisconnected {
        IsDisconnected := false
        ReconnectRetries := 0
        ShowStatus("Reconnected!", 2000)
    }
}

AttemptReconnectClick(hwnd, x, y, w, h) {
    ; Click play button region
    region := GetCfgArray("autoReconnect.playButtonRegion", [0.35, 0.55, 0.65, 0.70])
    cx := x + Round(w * ((region[1] + region[3]) / 2))
    cy := y + Round(h * ((region[2] + region[4]) / 2))
    Click(cx, cy)
    Sleep(2000)

    ; Click character select region
    region := GetCfgArray("autoReconnect.charSelectRegion", [0.10, 0.20, 0.90, 0.80])
    cx := x + Round(w * ((region[1] + region[3]) / 2))
    cy := y + Round(h * ((region[2] + region[4]) / 2))
    Click(cx, cy)
    Sleep(3000)
}

; ==============================================================================
; CORE IMAGE DETECTION SYSTEM
; ==============================================================================

ProcessWindow(hwnd) {
    global Rules, Actions, Stats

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

        match := FindMatch(rule, rect, options)

        if match.found {
            if Actions.Has(rule.action) {
                ExecuteAction(Actions[rule.action], rule, hwnd, match.fx, match.fy, x, y, w, h, match.path)
                MarkCooldown(hwnd, ruleId)
                return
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

    if !ImageCache.Has(folderPath) {
        files := []
        if FileExist(folderPath) {
            Loop Files, folderPath "\*.png"
                files.Push(A_LoopFileFullPath)
        }
        ImageCache[folderPath] := files
    }

    maxFiles := GetCfg("general.maxImageFiles", 50)
    count := 0
    for imgPath in ImageCache[folderPath] {
        if ImageSearch(&fx, &fy, rect[1], rect[2], rect[3], rect[4], options " " imgPath) {
            return {found: true, fx: fx, fy: fy, path: imgPath}
        }
        count++
        if (count > maxFiles)
            break
    }
    return {found: false}
}

; ==============================================================================
; ACTION EXECUTION ENGINE
; ==============================================================================

ExecuteAction(action, rule, hwnd, fx, fy, x, y, w, h, imgPath) {
    global Stats

    for step in action.steps {
        if !Running || !WinActive("ahk_id " hwnd)
            break

        switch step.type {
            case "targetAndAttackUntilGone":
                DoTargetAttack(step, hwnd, fx, fy, imgPath)
                Stats.enemiesKilled++

            case "dodgePerpendicularAdvanced":
                DoDodge(step, hwnd, fx, fy, x, y, w, h)
                Stats.dodgesPerformed++

            case "chatSpam":
                chatMsg := step.HasOwnProp("message") ? step.message : "gg"
                SendChatMessage(chatMsg)
                Stats.messagesSpammed++
                if (step.HasOwnProp("randomizeDelay") && step.randomizeDelay) {
                    minD := step.HasOwnProp("minDelayMs") ? step.minDelayMs : 1200
                    maxD := step.HasOwnProp("maxDelayMs") ? step.maxDelayMs : 3000
                    Sleep(Random(minD, maxD))
                }

            case "clickLocation":
                DoClickLocation(step, hwnd, x, y, w, h)

            case "sendKeys":
                DoSendKeys(step, hwnd)

            case "moveDirection":
                DoMoveDirection(step, hwnd)

            case "wait":
                waitMs := step.HasOwnProp("ms") ? step.ms : 500
                Sleep(waitMs)

            case "useAbility":
                DoUseAbility(step, hwnd)

            case "pickupLoot":
                DoPickupLoot(step, hwnd, fx, fy, x, y, w, h)
                Stats.lootCollected++
        }
    }
}

; --- TARGET AND ATTACK ---
DoTargetAttack(step, hwnd, fx, fy, imgPath) {
    timeout := step.HasOwnProp("maxAttackMs") ? step.maxAttackMs : 1500
    deadline := A_TickCount + timeout

    while (A_TickCount < deadline && Running && WinActive("ahk_id " hwnd)) {
        ; Jitter click for human-like behavior
        jitterX := step.HasOwnProp("clickOffsetX") ? step.clickOffsetX : 8
        jitterY := step.HasOwnProp("clickOffsetY") ? step.clickOffsetY : 8
        jx := fx + Random(2, jitterX)
        jy := fy + Random(2, jitterY)

        MouseMove(jx, jy, 0)
        Click()

        ; Key sequence during attack
        if step.HasOwnProp("sequence") {
            keyDelay := step.HasOwnProp("betweenKeysMs") ? step.betweenKeysMs : 18
            for k in step.sequence {
                Send(k)
                Sleep(Random(keyDelay, keyDelay + 20))
            }
        }

        ; Re-acquire target
        variation := step.HasOwnProp("matchVariation") ? step.matchVariation : "*40"
        if step.HasOwnProp("reacquireEachLoop") && step.reacquireEachLoop {
            if ImageSearch(&nx, &ny, fx - 50, fy - 50, fx + 50, fy + 50, variation " " imgPath) {
                fx := nx
                fy := ny
            } else {
                break ; Target gone
            }
        } else {
            if !ImageSearch(&nx, &ny, fx - 50, fy - 50, fx + 50, fy + 50, variation " " imgPath)
                break
        }

        loopDelay := step.HasOwnProp("loopDelayMs") ? step.loopDelayMs : 60
        Sleep(loopDelay)
    }
}

; --- DODGE ---
DoDodge(step, hwnd, fx, fy, x, y, w, h) {
    global Cfg

    cx := x + (w // 2)
    cy := y + (h // 2)

    dx := fx - cx
    dy := fy - cy

    deadX := step.HasOwnProp("xdead") ? step.xdead : GetCfg("autoDodge.deadZoneX", 16)
    deadY := step.HasOwnProp("ydead") ? step.ydead : GetCfg("autoDodge.deadZoneY", 16)

    ; Skip if in dead zone
    if (Abs(dx) < deadX && Abs(dy) < deadY)
        return

    ; Record threat for heatmap tracking
    RecordThreatDirection(fx, fy, cx, cy)

    ; Try threat-aware dodge first (uses accumulated data)
    smartKey := GetSafestDodgeDirection(cx, cy)
    if (smartKey != "" && GetCfg("autoDodge.useThreatMap", false)) {
        key := smartKey
    } else {
        ; Fallback: perpendicular dodge
        if (Abs(dy) > Abs(dx)) {
            key := (fx < cx) ? "d" : "a"
        } else {
            key := (fy < cy) ? "s" : "w"
        }
    }

    ; Burst dodge for faster reaction
    burstCount := step.HasOwnProp("burstCount") ? step.burstCount : GetCfg("autoDodge.burstCount", 2)
    burstGap := step.HasOwnProp("burstGap") ? step.burstGap : GetCfg("autoDodge.burstGapMs", 8)
    minTap := step.HasOwnProp("minTap") ? step.minTap : GetCfg("autoDodge.minTapMs", 22)
    maxTap := step.HasOwnProp("maxTap") ? step.maxTap : GetCfg("autoDodge.maxTapMs", 58)

    Loop burstCount {
        tapTime := Random(minTap, maxTap)
        Send("{" key " down}")
        Sleep(tapTime)
        Send("{" key " up}")
        if (A_Index < burstCount)
            Sleep(burstGap)
    }
}

; --- CLICK LOCATION ---
DoClickLocation(step, hwnd, x, y, w, h) {
    ; Click a relative position on screen
    relX := step.HasOwnProp("relX") ? step.relX : 0.5
    relY := step.HasOwnProp("relY") ? step.relY : 0.5
    clickX := x + Round(w * relX)
    clickY := y + Round(h * relY)

    if step.HasOwnProp("jitter") {
        clickX += Random(-step.jitter, step.jitter)
        clickY += Random(-step.jitter, step.jitter)
    }

    MouseMove(clickX, clickY, 0)
    Sleep(Random(30, 80))
    Click()
}

; --- SEND KEYS ---
DoSendKeys(step, hwnd) {
    if !step.HasOwnProp("keys")
        return
    delay := step.HasOwnProp("delayMs") ? step.delayMs : 30
    for k in step.keys {
        Send(k)
        Sleep(Random(delay, delay + 20))
    }
}

; --- MOVE DIRECTION ---
DoMoveDirection(step, hwnd) {
    dir := step.HasOwnProp("direction") ? step.direction : "w"
    duration := step.HasOwnProp("durationMs") ? step.durationMs : 200
    Send("{" dir " down}")
    Sleep(duration)
    Send("{" dir " up}")
}

; --- USE ABILITY ---
DoUseAbility(step, hwnd) {
    abilityKey := GetProfileKey("abilityKey", "Space")
    burstCount := step.HasOwnProp("burstCount") ? step.burstCount : 1
    gap := step.HasOwnProp("gapMs") ? step.gapMs : 100
    Loop burstCount {
        Send("{" abilityKey "}")
        if (A_Index < burstCount)
            Sleep(gap)
    }
}

; --- PICKUP LOOT ---
DoPickupLoot(step, hwnd, fx, fy, x, y, w, h) {
    ; Walk toward the loot bag
    cx := x + (w // 2)
    cy := y + (h // 2)
    dx := fx - cx
    dy := fy - cy

    ; Determine walk direction
    if (Abs(dx) > Abs(dy)) {
        walkKey := (dx > 0) ? "d" : "a"
    } else {
        walkKey := (dy > 0) ? "s" : "w"
    }

    walkMs := step.HasOwnProp("walkMs") ? step.walkMs : 300
    Send("{" walkKey " down}")
    Sleep(walkMs)
    Send("{" walkKey " up}")
    Sleep(100)

    ; Pick up items by pressing inventory keys
    pickupKeys := step.HasOwnProp("pickupKeys") ? step.pickupKeys : ["1", "2", "3", "4"]
    for pk in pickupKeys {
        Send(pk)
        Sleep(Random(80, 150))
    }
}

; ==============================================================================
; AUTO ABILITY SYSTEM
; ==============================================================================

CheckAutoAbility(hwnd) {
    global LastAbilityUse

    if !GetCfg("autoAbility.enabled", true)
        return

    cd := GetCfg("autoAbility.cooldownMs", 1200)
    if (A_TickCount - LastAbilityUse) < cd
        return

    ; Only use ability when enemy is visible (if configured)
    if GetCfg("autoAbility.onlyWhenEnemyVisible", true) {
        ; We rely on the rule system detecting enemies for this
        ; Just use ability on cooldown as a fallback
    }

    abilityKey := GetProfileKey("abilityKey", "Space")
    burstCount := GetCfg("autoAbility.burstCount", 1)
    gap := GetCfg("autoAbility.burstGapMs", 100)

    Loop burstCount {
        Send("{" abilityKey "}")
        if (A_Index < burstCount)
            Sleep(gap)
    }

    LastAbilityUse := A_TickCount
}

; ==============================================================================
; AUTO LOOT SYSTEM
; ==============================================================================

CheckAutoLoot(hwnd) {
    global Stats

    if !GetCfg("autoLoot.enabled", true)
        return

    WinGetClientPos(&x, &y, &w, &h, "ahk_id " hwnd)
    if (w <= 0 || h <= 0)
        return

    region := GetCfgArray("autoLoot.lootBagRegion", [0.15, 0.15, 0.85, 0.85])
    rx1 := x + Round(w * region[1])
    ry1 := y + Round(h * region[2])
    rx2 := x + Round(w * region[3])
    ry2 := y + Round(h * region[4])

    folder := GetCfg("autoLoot.imageFolder", "loot_bags")
    folderPath := A_ScriptDir "\imgs\" folder

    if !FileExist(folderPath)
        return

    if !ImageCache.Has(folderPath) {
        files := []
        Loop Files, folderPath "\*.png"
            files.Push(A_LoopFileFullPath)
        ImageCache[folderPath] := files
    }

    maxBags := GetCfg("autoLoot.maxBagsPerCycle", 3)
    bagsCollected := 0

    for imgPath in ImageCache[folderPath] {
        if (bagsCollected >= maxBags)
            break
        if !Running || !WinActive("ahk_id " hwnd)
            break

        if ImageSearch(&fx, &fy, rx1, ry1, rx2, ry2, "*30 " imgPath) {
            ; Walk to loot
            cx := x + (w // 2)
            cy := y + (h // 2)
            dx := fx - cx
            dy := fy - cy

            if (Abs(dx) > Abs(dy)) {
                walkKey := (dx > 0) ? "d" : "a"
            } else {
                walkKey := (dy > 0) ? "s" : "w"
            }

            walkMs := GetCfg("autoLoot.walkToLootMs", 300)
            Send("{" walkKey " down}")
            Sleep(walkMs)
            Send("{" walkKey " up}")
            Sleep(GetCfg("autoLoot.pickupDelayMs", 150))

            ; Shift-click or press pickup keys
            pickupKeys := GetCfgArray("autoLoot.pickupKeys", ["1", "2", "3", "4", "5", "6", "7", "8"])
            for pk in pickupKeys {
                Send(pk)
                Sleep(Random(60, 120))
            }

            ; Close loot window
            closeKey := GetCfg("autoLoot.closeWindowKey", "Escape")
            Send("{" closeKey "}")
            Sleep(100)

            bagsCollected++
            Stats.lootCollected++
        }
    }
}

; ==============================================================================
; ANTI-AFK SYSTEM
; ==============================================================================

CheckAntiAfk() {
    global LastAntiAfk, TargetExe

    if !GetCfg("antiAFK.enabled", true)
        return

    interval := GetCfg("antiAFK.intervalMs", 45000)
    if (A_TickCount - LastAntiAfk) < interval
        return

    if !WinActive("ahk_exe " TargetExe)
        return

    LastAntiAfk := A_TickCount

    ; Random anti-AFK action
    actions := ["moveRandom", "rotate"]
    action := actions[Random(1, actions.Length)]

    if (action = "moveRandom") {
        dirs := ["w", "a", "s", "d"]
        dir := dirs[Random(1, 4)]
        moveMs := GetCfg("antiAFK.moveDistanceMs", 80)
        Send("{" dir " down}")
        Sleep(moveMs)
        Send("{" dir " up}")
    } else if (action = "rotate") {
        rotateKey := GetCfg("antiAFK.rotateKey", "e")
        Send("{" rotateKey "}")
        Sleep(50)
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
    ShowStatus(Spamming ? "SPAM ON" : "SPAM OFF", 1000)
    if Spamming
        ChatSpamLoop()
}

ChatSpamLoop() {
    global Spamming, TargetExe, Cfg, ChatMessages, ChatMsgIndex, Stats

    if (ChatMessages.Length = 0)
        LoadChatMessages()

    if (ChatMessages.Length = 0) {
        MsgBox("No messages in config!")
        Spamming := false
        return
    }

    if GetCfg("chatSpammer.randomOrder", true)
        ShuffleMessages()

    while Spamming {
        if !WinActive("ahk_exe " TargetExe) {
            Sleep(200)
            continue
        }

        ChatMsgIndex++
        if (ChatMsgIndex > ChatMessages.Length) {
            ChatMsgIndex := 1
            if GetCfg("chatSpammer.randomOrder", true)
                ShuffleMessages()
            if !GetCfg("chatSpammer.loopMessages", true) {
                Spamming := false
                ShowStatus("SPAM DONE", 1500)
                break
            }
        }

        msg := ChatMessages[ChatMsgIndex]

        ; Apply random prefix/suffix
        prefixes := GetCfgArray("chatSpammer.prefixes", [""])
        suffixes := GetCfgArray("chatSpammer.suffixes", [""])
        msg := prefixes[Random(1, prefixes.Length)] . msg . suffixes[Random(1, suffixes.Length)]

        SendChatMessage(msg)
        Stats.messagesSpammed++

        minD := GetCfg("chatSpammer.minDelayMs", 2800)
        maxD := GetCfg("chatSpammer.maxDelayMs", 6500)
        Sleep(Random(minD, maxD))
    }
}

SendChatMessage(msg) {
    Send("{Enter}")
    Sleep(Random(80, 180))

    if GetCfg("chatSpammer.humanizeTyping", true) {
        minType := GetCfg("chatSpammer.minTypeDelayMs", 18)
        maxType := GetCfg("chatSpammer.maxTypeDelayMs", 65)
        Loop Parse, msg {
            SendText(A_LoopField)
            Sleep(Random(minType, maxType))
        }
    } else {
        SendText(msg)
    }

    Sleep(Random(40, 120))
    Send("{Enter}")
    Sleep(Random(60, 150))
}

; ==============================================================================
; STATUS OVERLAY / HUD
; ==============================================================================

global OverlayEnabled := true

ToggleOverlay() {
    global OverlayEnabled
    OverlayEnabled := !OverlayEnabled
    if !OverlayEnabled
        ToolTip("", , , 2)
    ShowStatus(OverlayEnabled ? "OVERLAY ON" : "OVERLAY OFF", 1000)
}

UpdateOverlay() {
    global OverlayEnabled, LastOverlayUpdate, Stats, Running, Spamming, Paused, IsDead, IsDisconnected

    if !OverlayEnabled || !GetCfg("general.showOverlay", true)
        return

    interval := GetCfg("general.overlayUpdateMs", 500)
    if (A_TickCount - LastOverlayUpdate) < interval
        return
    LastOverlayUpdate := A_TickCount

    uptime := Stats.startTime > 0 ? Round((A_TickCount - Stats.startTime) / 1000) : 0
    mins := uptime // 60
    secs := Mod(uptime, 60)

    status := ""
    if IsDead
        status := "DEAD"
    else if IsDisconnected
        status := "DC"
    else if Paused
        status := "PAUSED"
    else if Running
        status := "RUNNING"
    else
        status := "IDLE"

    overlay := "--- ROTMG BOT ---"
    overlay .= "`n[" status "]"
    overlay .= " | Spam: " (Spamming ? "ON" : "OFF")
    overlay .= "`nUptime: " mins "m " secs "s"
    overlay .= "`nKills: " Stats.enemiesKilled
    overlay .= " | Dodges: " Stats.dodgesPerformed
    overlay .= "`nPots: " Stats.potionsUsed
    overlay .= " | Loot: " Stats.lootCollected
    overlay .= "`nNexus: " Stats.nexusCount
    overlay .= " | Deaths: " Stats.deaths
    overlay .= " | DC: " Stats.reconnects
    overlay .= "`nMsgs: " Stats.messagesSpammed

    ToolTip(overlay, 5, 5, 2)
}

DumpStats() {
    global Stats
    uptime := Stats.startTime > 0 ? Round((A_TickCount - Stats.startTime) / 1000) : 0

    msg := "=== BOT STATS ===`n"
    msg .= "Uptime: " Round(uptime / 60, 1) " minutes`n"
    msg .= "Enemies killed: " Stats.enemiesKilled "`n"
    msg .= "Dodges: " Stats.dodgesPerformed "`n"
    msg .= "Potions used: " Stats.potionsUsed "`n"
    msg .= "Nexus count: " Stats.nexusCount "`n"
    msg .= "Deaths: " Stats.deaths "`n"
    msg .= "Reconnects: " Stats.reconnects "`n"
    msg .= "Loot collected: " Stats.lootCollected "`n"
    msg .= "Messages spammed: " Stats.messagesSpammed

    ShowStatus(msg, 5000)
}

; ==============================================================================
; AUTO DRINK STAT POTIONS
; ==============================================================================

CheckAutoDrinkStatPots(hwnd) {
    global LastDrinkCheck, Stats

    ; Check if feature is enabled (from GUI checkbox - default off)
    if !GetCfg("autoDrinkPots.enabled", false)
        return

    drinkDelay := GetCfg("autoDrinkPots.drinkDelayMs", 500)
    if (A_TickCount - LastDrinkCheck) < drinkDelay
        return
    LastDrinkCheck := A_TickCount

    WinGetClientPos(&x, &y, &w, &h, "ahk_id " hwnd)
    if (w <= 0 || h <= 0)
        return

    ; Look for stat potion images in inventory area
    folder := "stat_potions"
    folderPath := A_ScriptDir "\imgs\" folder

    if !FileExist(folderPath)
        return

    ; Inventory is typically in the right side of the screen
    invRegion := GetCfgArray("autoDrinkPots.inventoryRegion", [0.65, 0.30, 0.95, 0.85])
    rx1 := x + Round(w * invRegion[1])
    ry1 := y + Round(h * invRegion[2])
    rx2 := x + Round(w * invRegion[3])
    ry2 := y + Round(h * invRegion[4])

    ; Check for each stat pot type
    Loop Files, folderPath "\*.png"
    {
        if !Running || !WinActive("ahk_id " hwnd)
            break

        if ImageSearch(&fx, &fy, rx1, ry1, rx2, ry2, "*30 " A_LoopFileFullPath) {
            ; Double-click the potion to drink it
            MouseMove(fx, fy, 0)
            Sleep(Random(30, 60))
            Click(fx, fy, 2)
            Sleep(Random(150, 300))
            Stats.potionsUsed++
            return ; One pot per cycle
        }
    }
}

; ==============================================================================
; INVENTORY MANAGER (AUTO TRASH)
; ==============================================================================

CheckAutoTrashItems(hwnd) {
    global LastTrashCheck

    if !GetCfg("inventoryManager.autoTrash", false)
        return

    trashInterval := GetCfg("inventoryManager.trashIntervalMs", 5000)
    if (A_TickCount - LastTrashCheck) < trashInterval
        return
    LastTrashCheck := A_TickCount

    WinGetClientPos(&x, &y, &w, &h, "ahk_id " hwnd)
    if (w <= 0 || h <= 0)
        return

    folder := "trash_items"
    folderPath := A_ScriptDir "\imgs\" folder

    if !FileExist(folderPath)
        return

    ; Inventory region
    invRegion := GetCfgArray("inventoryManager.inventoryRegion", [0.65, 0.30, 0.95, 0.85])
    rx1 := x + Round(w * invRegion[1])
    ry1 := y + Round(h * invRegion[2])
    rx2 := x + Round(w * invRegion[3])
    ry2 := y + Round(h * invRegion[4])

    ; Find trash items and drag them out of inventory
    Loop Files, folderPath "\*.png"
    {
        if !Running || !WinActive("ahk_id " hwnd)
            break

        if ImageSearch(&fx, &fy, rx1, ry1, rx2, ry2, "*30 " A_LoopFileFullPath) {
            ; Shift-click to drop, or drag outside inventory
            MouseMove(fx, fy, 0)
            Sleep(50)
            ; Drag item to center of screen (ground) to drop it
            dropX := x + (w // 2)
            dropY := y + (h // 2)
            Click(fx, fy, , "D") ; Mouse down
            Sleep(100)
            MouseMove(dropX, dropY, 5)
            Sleep(50)
            Click(, , , "U") ; Mouse up
            Sleep(200)
            return ; One item per cycle
        }
    }
}

; ==============================================================================
; THREAT DIRECTION TRACKING
; ==============================================================================

RecordThreatDirection(fx, fy, cx, cy) {
    global ThreatHistory

    ; Track which direction threats come from
    angle := ATan2(fy - cy, fx - cx)
    ThreatHistory.Push({angle: angle, time: A_TickCount})

    ; Prune old entries (keep last 3 seconds)
    pruneTime := A_TickCount - 3000
    newHistory := []
    for entry in ThreatHistory {
        if (entry.time > pruneTime)
            newHistory.Push(entry)
    }
    ThreatHistory := newHistory
}

GetSafestDodgeDirection(cx, cy) {
    global ThreatHistory

    if (ThreatHistory.Length = 0)
        return "" ; No data, use default dodge

    ; Calculate average threat direction
    sumX := 0, sumY := 0
    for entry in ThreatHistory {
        sumX += Cos(entry.angle)
        sumY += Sin(entry.angle)
    }

    ; Safest direction is opposite to average threat
    avgAngle := ATan2(sumY, sumX)
    safeAngle := avgAngle + 3.14159 ; Opposite direction

    ; Convert to WASD key
    if (safeAngle >= -0.785 && safeAngle < 0.785)
        return "d"
    else if (safeAngle >= 0.785 && safeAngle < 2.356)
        return "s"
    else if (safeAngle >= -2.356 && safeAngle < -0.785)
        return "w"
    else
        return "a"
}

ATan2(y, x) {
    if (x > 0)
        return ATan(y / x)
    else if (x < 0 && y >= 0)
        return ATan(y / x) + 3.14159
    else if (x < 0 && y < 0)
        return ATan(y / x) - 3.14159
    else if (x = 0 && y > 0)
        return 1.5708
    else if (x = 0 && y < 0)
        return -1.5708
    return 0
}

; ==============================================================================
; CONFIG SYSTEM
; ==============================================================================

LoadAllConfigs() {
    global Rules, Actions, Cfg, ChatMessages, ChatMsgIndex, ClassProfile, A_ScriptDir

    ; Load rules
    Rules := MiniJSON.Load(FileRead(A_ScriptDir "\rules.json")).rules

    ; Load actions
    rawActions := MiniJSON.Load(FileRead(A_ScriptDir "\actions.json")).actions
    for a in rawActions
        Actions[a.id] := a

    ; Load master config
    try {
        Cfg := MiniJSON.Load(FileRead(A_ScriptDir "\bot_config.json"))
    } catch {
        Cfg := {}
    }

    ; Load class profile
    LoadClassProfile("default")

    ; Load chat messages
    LoadChatMessages()
}

LoadChatMessages() {
    global Cfg, ChatMessages, ChatMsgIndex

    try {
        if HasNestedProp(Cfg, "chatSpammer", "messages") {
            ChatMessages := Cfg.chatSpammer.messages
            ChatMsgIndex := 0
        }
    } catch {
        ChatMessages := []
        ChatMsgIndex := 0
    }

    ; Fallback: try legacy chat_messages.json
    if (ChatMessages.Length = 0) {
        try {
            raw := MiniJSON.Load(FileRead(A_ScriptDir "\chat_messages.json"))
            ChatMessages := raw.chatSpammer.messages
            ChatMsgIndex := 0
        } catch {
        }
    }
}

LoadClassProfile(name) {
    global Cfg, ClassProfile
    try {
        if (Cfg.HasOwnProp("classProfiles") && Cfg.classProfiles.HasOwnProp(name)) {
            ClassProfile := Cfg.classProfiles.%name%
        } else if (Cfg.HasOwnProp("classProfiles") && Cfg.classProfiles.HasOwnProp("default")) {
            ClassProfile := Cfg.classProfiles.default
        } else {
            ClassProfile := {}
        }
    } catch {
        ClassProfile := {}
    }
}

global CurrentProfileIndex := 0
global ProfileNames := ["default", "wizard", "knight", "priest", "rogue", "archer"]

CycleClassProfile() {
    global CurrentProfileIndex, ProfileNames
    CurrentProfileIndex := Mod(CurrentProfileIndex, ProfileNames.Length) + 1
    name := ProfileNames[CurrentProfileIndex]
    LoadClassProfile(name)
    ShowStatus("Class: " name, 2000)
}

ReloadAllConfigs() {
    global ImageCache, ChatMessages, ChatMsgIndex
    ImageCache := Map()
    ChatMessages := []
    ChatMsgIndex := 0
    LoadAllConfigs()
    ShowStatus("All configs reloaded", 1500)
}

; ==============================================================================
; UTILITY FUNCTIONS
; ==============================================================================

; Safe nested config access with default
GetCfg(path, default := "") {
    global Cfg
    try {
        parts := StrSplit(path, ".")
        obj := Cfg
        for part in parts {
            if !obj.HasOwnProp(part)
                return default
            obj := obj.%part%
        }
        return obj
    } catch {
        return default
    }
}

; Get array config value
GetCfgArray(path, default := []) {
    val := GetCfg(path, "")
    if (val = "")
        return default
    if (Type(val) = "Array")
        return val
    return default
}

; Get key from class profile with fallback
GetProfileKey(key, default := "") {
    global ClassProfile
    try {
        if ClassProfile.HasOwnProp(key)
            return ClassProfile.%key%
    } catch {
    }
    return default
}

; Check if nested property exists
HasNestedProp(obj, props*) {
    current := obj
    for prop in props {
        if !current.HasOwnProp(prop)
            return false
        current := current.%prop%
    }
    return true
}

; Color matching with tolerance
ColorMatch(color1, color2, tolerance := 30) {
    ; Strip 0x prefix
    c1 := Integer(color1)
    c2 := Integer(color2)

    r1 := (c1 >> 16) & 0xFF
    g1 := (c1 >> 8) & 0xFF
    b1 := c1 & 0xFF

    r2 := (c2 >> 16) & 0xFF
    g2 := (c2 >> 8) & 0xFF
    b2 := c2 & 0xFF

    return (Abs(r1 - r2) <= tolerance && Abs(g1 - g2) <= tolerance && Abs(b1 - b2) <= tolerance)
}

ResolveRegion(rule, x, y, w, h) {
    if rule.HasOwnProp("region")
        return [x + Round(w * rule.region[1]), y + Round(h * rule.region[2]),
                x + Round(w * rule.region[3]), y + Round(h * rule.region[4])]
    return [x, y, x + w, y + h]
}

IsReady(hwnd, id, ms) => !LastFire.Has(hwnd "|" id) || (A_TickCount - LastFire[hwnd "|" id]) > ms
MarkCooldown(hwnd, id) => LastFire[hwnd "|" id] := A_TickCount

ShuffleMessages() {
    global ChatMessages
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

ShowStatus(msg, duration := 2000) {
    ToolTip(msg)
    SetTimer(() => ToolTip(), -duration)
}

PlayNotification(configKey) {
    global Cfg
    try {
        if GetCfg("notifications." configKey, false) {
            soundFile := GetCfg("notifications.soundFile", "*48")
            SoundBeep(750, 300)
        }
    } catch {
    }
}

SafeExit() {
    global Running, Spamming
    Running := false
    Spamming := false
    ToolTip("", , , 2) ; Clear overlay
    ToolTip("Shutting down...")
    Sleep(500)
    ExitApp()
}
