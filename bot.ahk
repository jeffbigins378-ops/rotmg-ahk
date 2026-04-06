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

; --- AI Brain State ---
global AIConfig := {}
global BotState := "IDLE"
global PrevState := "IDLE"
global StateTimer := 0
global HpPercent := 1.0
global ThreatList := []
global Memory := []
global DeathCount := 0
global LastHealTick := 0
global LastAbilityTick := 0
global TargetLock := {active: false, x: 0, y: 0, img: "", since: 0}
global FrameMatches := []
global AIStats := {ticks: 0, fights: 0, dodges: 0, heals: 0, retreats: 0, loots: 0, stateChanges: 0}

; --- Chat Spammer State ---
global ChatConfig := {}
global ChatMessages := []
global ChatMsgIndex := 0
global ChatHistory := []
global ChatStats := {sent: 0, burst: 0, errors: 0, started: 0}
global ChatPoolIndex := Map()
global LeetMap := Map()
global HomoglyphMap := Map()

SetKeyDelay(-1, -1)
SetMouseDelay(-1)
CoordMode("Pixel", "Screen")
CoordMode("Mouse", "Screen")

; Load config on startup
try {
    LoadConfigs()
    LoadAIConfig()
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
F5::ShowSpamStats()      ; 5. Show spam statistics
F6::ShowAIStats()        ; 6. Show AI brain stats
Esc::ExitApp()           ; EMERGENCY STOP

; ==============================================================================
; CORE SYSTEM
; ==============================================================================

LockToActiveExe() {
    global TargetExe
    hwnd := WinExist("A")
    if !hwnd {
        ToolTip("No active window found!")
    } else {
        TargetExe := WinGetProcessName("ahk_id " hwnd)
        ToolTip("Locked to: " TargetExe)
    }
    SetTimer(() => ToolTip(), -2000)
}

ToggleBot() {
    global Running, BotState, AIStats
    if (TargetExe = "") {
        MsgBox("Press F1 on your game window first!")
        return
    }
    Running := !Running
    if Running {
        BotState := "IDLE"
        AIStats.ticks := 0
        ToolTip("BOT ON [AI Brain Active]")
    } else {
        ToolTip("BOT OFF | Ticks: " AIStats.ticks " | Fights: " AIStats.fights " | Dodges: " AIStats.dodges)
    }
    SetTimer(() => ToolTip(), -1500)
    if Running
        MainLoop()
}

ShowAIStats() {
    global AIStats, BotState, HpPercent, ThreatList, Memory, DeathCount
    threatCount := ThreatList.Length
    memCount := Memory.Length
    ToolTip(
        "=== AI BRAIN STATS ===`n"
        "State: " BotState "`n"
        "HP: " Round(HpPercent * 100) "%`n"
        "Threats tracked: " threatCount "`n"
        "Memory events: " memCount "`n"
        "Deaths: " DeathCount "`n"
        "---`n"
        "Ticks: " AIStats.ticks "`n"
        "Fights: " AIStats.fights "`n"
        "Dodges: " AIStats.dodges "`n"
        "Heals: " AIStats.heals "`n"
        "Retreats: " AIStats.retreats "`n"
        "Loots: " AIStats.loots "`n"
        "State changes: " AIStats.stateChanges
    )
    SetTimer(() => ToolTip(), -5000)
}

; ==============================================================================
; AI MAIN LOOP - The Brain
; ==============================================================================

MainLoop() {
    global Running, TargetExe, AIConfig, AIStats
    tickRate := (AIConfig.HasOwnProp("tickRateMs")) ? AIConfig.tickRateMs : 35

    while Running {
        if !WinActive("ahk_exe " TargetExe) {
            Sleep(100)
            continue
        }

        hwnd := WinExist("ahk_exe " TargetExe)
        if !hwnd {
            Sleep(100)
            continue
        }

        AIStats.ticks++

        ; === PERCEPTION: Gather all information ===
        perception := GatherPerception(hwnd)
        if !perception.valid {
            Sleep(tickRate)
            continue
        }

        ; === HEALTH CHECK: Read HP bar ===
        UpdateHealthState(perception)

        ; === THREAT ASSESSMENT: Score all detections ===
        ScanAllRules(hwnd, perception)

        ; === DECISION: Pick best state and action ===
        DecideNextState(perception)

        ; === EXECUTION: Act on the decision ===
        ExecuteCurrentState(hwnd, perception)

        ; === MEMORY: Record what happened ===
        UpdateMemory()

        ; === CLEANUP: Decay old threats ===
        DecayThreats()

        Sleep(tickRate)
    }
}

; ==============================================================================
; PERCEPTION - See the world
; ==============================================================================

GatherPerception(hwnd) {
    WinGetClientPos(&x, &y, &w, &h, "ahk_id " hwnd)
    if (w <= 0 || h <= 0)
        return {valid: false}

    cx := x + (w // 2)
    cy := y + (h // 2)

    return {
        valid: true,
        x: x, y: y, w: w, h: h,
        cx: cx, cy: cy,
        hwnd: hwnd
    }
}

UpdateHealthState(perception) {
    global AIConfig, HpPercent

    if !AIConfig.HasOwnProp("health") || !AIConfig.health.enabled {
        HpPercent := 1.0
        return
    }

    hCfg := AIConfig.health
    region := hCfg.barRegion
    bx1 := perception.x + Round(perception.w * region[1])
    by1 := perception.y + Round(perception.h * region[2])
    bx2 := perception.x + Round(perception.w * region[3])
    by2 := perception.y + Round(perception.h * region[4])

    barWidth := bx2 - bx1
    samples := hCfg.HasOwnProp("samplePoints") ? hCfg.samplePoints : 10
    filledCount := 0

    ; Sample pixels across the HP bar to estimate fill level
    Loop samples {
        sampleX := bx1 + Round(barWidth * (A_Index / samples))
        sampleY := by1 + Round((by2 - by1) / 2)
        try {
            clr := PixelGetColor(sampleX, sampleY)
            ; If pixel is NOT the empty/background color, HP is present there
            if (clr != hCfg.emptyColor)
                filledCount++
        }
    }

    HpPercent := filledCount / samples
}

; ==============================================================================
; SCANNING - Find everything on screen
; ==============================================================================

ScanAllRules(hwnd, perception) {
    global Rules, FrameMatches, Running

    FrameMatches := []

    for idx, rule in Rules {
        if !Running || !WinActive("ahk_id " hwnd)
            break

        if (rule.HasOwnProp("enabled") && !rule.enabled)
            continue

        ruleId := rule.HasOwnProp("id") ? rule.id : "rule" idx
        cd := rule.HasOwnProp("cooldown") ? rule.cooldown : 50
        if !IsReady(hwnd, ruleId, cd)
            continue

        rect := ResolveRegion(rule, perception.x, perception.y, perception.w, perception.h)
        options := rule.HasOwnProp("options") ? rule.options : "*25"

        match := FindMatch(rule, rect, options)

        if match.found {
            ; Calculate distance from center (player position)
            dist := Sqrt((match.fx - perception.cx) ** 2 + (match.fy - perception.cy) ** 2)
            maxDist := Sqrt(perception.w ** 2 + perception.h ** 2) / 2
            proximity := 1.0 - (dist / maxDist)  ; 1.0 = on top of player, 0.0 = edge of screen

            ; Determine rule category
            category := rule.HasOwnProp("category") ? rule.category : "unknown"

            FrameMatches.Push({
                rule: rule,
                ruleId: ruleId,
                fx: match.fx,
                fy: match.fy,
                imgPath: match.path,
                distance: dist,
                proximity: proximity,
                category: category,
                score: 0
            })
        }
    }

    ; Score all matches using AI
    ScoreMatches(perception)
}

ScoreMatches(perception) {
    global FrameMatches, AIConfig, HpPercent, ThreatList, Memory

    if !AIConfig.HasOwnProp("scoring")
        return

    scoring := AIConfig.scoring
    personality := AIConfig.HasOwnProp("personality") ? AIConfig.personality : {aggressionWeight: 0.5, survivalWeight: 0.5, greedWeight: 0.5}

    for m in FrameMatches {
        score := scoring.HasOwnProp("basePriority") ? scoring.basePriority : 1.0

        ; Rule's own priority
        if m.rule.HasOwnProp("priority")
            score += m.rule.priority

        ; Proximity bonus: closer things are more urgent
        proxBonus := scoring.HasOwnProp("proximityBonus") ? scoring.proximityBonus : 1.0
        score += m.proximity * proxBonus

        ; HP-based modifiers
        if (m.category = "projectile" || m.category = "threat") {
            ; Low HP = projectiles way more dangerous
            if (HpPercent < 0.4)
                score *= scoring.HasOwnProp("hpMultiplierLow") ? scoring.hpMultiplierLow : 2.0
            if (HpPercent < 0.2)
                score *= scoring.HasOwnProp("hpMultiplierCritical") ? scoring.hpMultiplierCritical : 4.0
            ; Survival personality amplifies threat scores
            score *= personality.survivalWeight
        }
        else if (m.category = "enemy") {
            ; Aggression personality amplifies enemy targeting
            score *= personality.aggressionWeight
            ; But reduce if HP is low
            if (HpPercent < 0.3)
                score *= 0.3
        }
        else if (m.category = "loot") {
            score *= personality.greedWeight
            ; Don't loot if threats nearby
            if (HasNearbyThreats(m.fx, m.fy, 120))
                score *= 0.1
        }

        ; Recent threat bonus: things we've seen before are likely real threats
        if (IsRecentThreat(m.fx, m.fy))
            score *= scoring.HasOwnProp("recentThreatBonus") ? scoring.recentThreatBonus : 1.5

        ; Death memory: if we've died a lot, boost survival scores
        global DeathCount
        if (DeathCount > 0 && (m.category = "projectile" || m.category = "threat")) {
            retreatBias := AIConfig.HasOwnProp("memory") ? AIConfig.memory.retreatBiasPerDeath : 0.15
            score *= (1.0 + DeathCount * retreatBias)
        }

        m.score := score
    }

    ; Sort by score descending (bubble sort - small array so fine)
    n := FrameMatches.Length
    Loop n - 1 {
        i := A_Index
        Loop n - i {
            j := A_Index
            if (FrameMatches[j].score < FrameMatches[j + 1].score) {
                tmp := FrameMatches[j]
                FrameMatches[j] := FrameMatches[j + 1]
                FrameMatches[j + 1] := tmp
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

    ; Cache file list so we don't hit disk constantly
    if !ImageCache.Has(folderPath) {
        files := []
        try {
            Loop Files, folderPath "\*.png"
                files.Push(A_LoopFileFullPath)
        }
        ImageCache[folderPath] := files
    }

    count := 0
    for imgPath in ImageCache[folderPath] {
        try {
            if ImageSearch(&fx, &fy, rect[1], rect[2], rect[3], rect[4], options " " imgPath)
                return {found: true, fx: fx, fy: fy, path: imgPath}
        }
        count++
        if (count > 50)
            break
    }
    return {found: false}
}

; ==============================================================================
; DECISION ENGINE - Pick what to do
; ==============================================================================

DecideNextState(perception) {
    global BotState, PrevState, StateTimer, HpPercent, AIConfig
    global FrameMatches, AIStats, ThreatList

    newState := "IDLE"

    ; === CRITICAL: Retreat/Nexus check (highest priority) ===
    retreat := AIConfig.HasOwnProp("retreat") ? AIConfig.retreat : {}
    nexusThreshold := retreat.HasOwnProp("nexusAtHpPercent") ? retreat.nexusAtHpPercent : 0.12
    if (HpPercent <= nexusThreshold && HpPercent > 0) {
        newState := "RETREATING"
    }
    ; === HIGH: Heal check ===
    else if (HpPercent <= GetHealthThreshold("lowThreshold", 0.4)) {
        newState := "HEALING"
    }
    ; === MEDIUM-HIGH: Check frame matches for threats/enemies/loot ===
    else if (FrameMatches.Length > 0) {
        topMatch := FrameMatches[1]  ; Highest scored match
        cat := topMatch.category

        if (cat = "projectile" || cat = "threat") {
            newState := "DODGING"
            ; Track as threat
            TrackThreat(topMatch.fx, topMatch.fy, topMatch.ruleId)
        }
        else if (cat = "enemy") {
            ; Only fight if HP is OK
            if (HpPercent > GetHealthThreshold("lowThreshold", 0.4) * 0.8)
                newState := "FIGHTING"
            else
                newState := "HEALING"
        }
        else if (cat = "loot") {
            if (!HasNearbyThreats(topMatch.fx, topMatch.fy, 120))
                newState := "LOOTING"
        }
    }

    ; State change tracking
    if (newState != BotState) {
        PrevState := BotState
        BotState := newState
        StateTimer := A_TickCount
        AIStats.stateChanges++
    }
}

GetHealthThreshold(name, default) {
    global AIConfig
    if AIConfig.HasOwnProp("health") && AIConfig.health.HasOwnProp(name)
        return AIConfig.health.%name%
    return default
}

; ==============================================================================
; EXECUTION ENGINE - Do the thing
; ==============================================================================

ExecuteCurrentState(hwnd, perception) {
    global BotState, FrameMatches, Running, AIStats, Actions

    if !Running || !WinActive("ahk_id " hwnd)
        return

    if (BotState = "IDLE") {
        ; Nothing to do, chill
        return
    }
    else if (BotState = "RETREATING") {
        ExecuteRetreat(hwnd, perception)
        AIStats.retreats++
    }
    else if (BotState = "HEALING") {
        ExecuteHeal(hwnd, perception)
        AIStats.heals++
    }
    else if (BotState = "DODGING") {
        if (FrameMatches.Length > 0) {
            top := FrameMatches[1]
            ExecuteDodge(hwnd, perception, top.fx, top.fy)
            MarkCooldown(hwnd, top.ruleId)
            AIStats.dodges++
        }
    }
    else if (BotState = "FIGHTING") {
        if (FrameMatches.Length > 0) {
            ; Find highest-scored enemy match
            for m in FrameMatches {
                if (m.category = "enemy") {
                    ExecuteFight(hwnd, perception, m)
                    MarkCooldown(hwnd, m.ruleId)
                    AIStats.fights++
                    break
                }
            }
        }
    }
    else if (BotState = "LOOTING") {
        if (FrameMatches.Length > 0) {
            for m in FrameMatches {
                if (m.category = "loot") {
                    ExecuteLoot(hwnd, perception, m)
                    MarkCooldown(hwnd, m.ruleId)
                    AIStats.loots++
                    break
                }
            }
        }
    }

    ; Also execute any rule-specific actions from the matched rules
    if (FrameMatches.Length > 0 && BotState != "RETREATING") {
        top := FrameMatches[1]
        if (top.rule.HasOwnProp("action") && Actions.Has(top.rule.action)) {
            action := Actions[top.rule.action]
            ExecuteAction(action, top.rule, hwnd, top.fx, top.fy, perception.x, perception.y, perception.w, perception.h, top.imgPath)
        }
    }
}

; ==============================================================================
; STATE EXECUTORS
; ==============================================================================

ExecuteRetreat(hwnd, perception) {
    global AIConfig, Running, DeathCount

    retreat := AIConfig.HasOwnProp("retreat") ? AIConfig.retreat : {}
    nexusKey := retreat.HasOwnProp("nexusKey") ? retreat.nexusKey : "r"
    panicMs := retreat.HasOwnProp("panicNexusMs") ? retreat.panicNexusMs : 200

    ; PANIC NEXUS - smash that key
    Send("{" nexusKey "}")
    Sleep(panicMs)
    Send("{" nexusKey "}")  ; Double tap for safety

    ; Record death event
    RecordMemoryEvent("retreat_nexus", perception.cx, perception.cy)
    DeathCount++
}

ExecuteHeal(hwnd, perception) {
    global AIConfig, LastHealTick, Running

    health := AIConfig.HasOwnProp("health") ? AIConfig.health : {}
    healKey := health.HasOwnProp("healKey") ? health.healKey : "v"
    healCd := health.HasOwnProp("healCooldownMs") ? health.healCooldownMs : 1500

    ; Don't spam heal - respect cooldown
    if (A_TickCount - LastHealTick < healCd)
        return

    Send("{" healKey "}")
    LastHealTick := A_TickCount

    ; Also dodge if there are threats while healing
    if (FrameMatches.Length > 0) {
        top := FrameMatches[1]
        if (top.category = "projectile" || top.category = "threat")
            ExecuteDodge(hwnd, perception, top.fx, top.fy)
    }
}

ExecuteDodge(hwnd, perception, threatX, threatY) {
    global AIConfig, Running

    dodge := AIConfig.HasOwnProp("dodge") ? AIConfig.dodge : {}
    strategy := dodge.HasOwnProp("strategy") ? dodge.strategy : "perpendicular"
    minTap := dodge.HasOwnProp("minTapMs") ? dodge.minTapMs : 25
    maxTap := dodge.HasOwnProp("maxTapMs") ? dodge.maxTapMs : 65

    cx := perception.cx
    cy := perception.cy

    if (strategy = "perpendicular") {
        ; Move perpendicular to threat direction
        dx := threatX - cx
        dy := threatY - cy

        if (Abs(dy) > Abs(dx)) {
            ; Threat is above/below - dodge left/right
            key := (dx < 0) ? "d" : "a"
        } else {
            ; Threat is left/right - dodge up/down
            key := (dy < 0) ? "s" : "w"
        }
    }
    else if (strategy = "away") {
        ; Run directly away from threat
        dx := cx - threatX
        dy := cy - threatY
        if (Abs(dx) > Abs(dy))
            key := (dx > 0) ? "d" : "a"
        else
            key := (dy > 0) ? "s" : "w"
    }
    else {
        ; Random dodge as fallback
        keys := ["w", "a", "s", "d"]
        key := keys[Random(1, 4)]
    }

    ; Safe zone bias: prefer dodging toward center of screen
    safeZoneBias := dodge.HasOwnProp("safeZoneBias") ? dodge.safeZoneBias : 0.6
    if (Random(1, 100) <= Round(safeZoneBias * 100)) {
        ; Override with center-biased direction
        if (cx < perception.x + perception.w * 0.35)
            key := "d"
        else if (cx > perception.x + perception.w * 0.65)
            key := "a"
    }

    tapMs := Random(minTap, maxTap)
    Send("{" key " down}")
    Sleep(tapMs)
    Send("{" key " up}")

    ; Double tap for extra distance
    doubleTapChance := dodge.HasOwnProp("doubleTapChance") ? dodge.doubleTapChance : 0.3
    if (Random(1, 100) <= Round(doubleTapChance * 100)) {
        gapMs := dodge.HasOwnProp("doubleTapGapMs") ? dodge.doubleTapGapMs : 40
        Sleep(gapMs)
        Send("{" key " down}")
        Sleep(Random(minTap, maxTap))
        Send("{" key " up}")
    }
}

ExecuteFight(hwnd, perception, matchData) {
    global AIConfig, Running, LastAbilityTick, TargetLock, HpPercent

    combat := AIConfig.HasOwnProp("combat") ? AIConfig.combat : {}
    maxMs := combat.HasOwnProp("maxEngageMs") ? combat.maxEngageMs : 3000
    jitter := combat.HasOwnProp("clickJitterPx") ? combat.clickJitterPx : 10
    disengageHp := combat.HasOwnProp("disengageAtHpPercent") ? combat.disengageAtHpPercent : 0.25
    abilityInterval := combat.HasOwnProp("abilityIntervalMs") ? combat.abilityIntervalMs : 800

    fx := matchData.fx
    fy := matchData.fy
    imgPath := matchData.imgPath

    ; Lock onto target
    TargetLock := {active: true, x: fx, y: fy, img: imgPath, since: A_TickCount}

    timeout := A_TickCount + maxMs

    while (A_TickCount < timeout && Running && WinActive("ahk_id " hwnd)) {
        ; Disengage if HP drops too low
        if (HpPercent <= disengageHp) {
            TargetLock.active := false
            return
        }

        ; Jittered click on target
        jx := fx + Random(-jitter, jitter)
        jy := fy + Random(-jitter, jitter)
        MouseMove(jx, jy, 0)
        Click()

        ; Ability rotation on cooldown
        if (A_TickCount - LastAbilityTick > abilityInterval) {
            if combat.HasOwnProp("abilityRotation") {
                for k in combat.abilityRotation {
                    Send(k)
                    Sleep(Random(20, 40))
                }
            }
            LastAbilityTick := A_TickCount
        }

        ; Reacquire target: check if enemy is still there
        reacquire := combat.HasOwnProp("reacquireTarget") ? combat.reacquireTarget : true
        if reacquire {
            try {
                if ImageSearch(&nx, &ny, fx - 50, fy - 50, fx + 50, fy + 50, "*40 " imgPath) {
                    fx := nx
                    fy := ny
                } else {
                    ; Target gone
                    break
                }
            }
        }

        Sleep(60)
    }

    TargetLock.active := false
}

ExecuteLoot(hwnd, perception, matchData) {
    global AIConfig, Running

    loot := AIConfig.HasOwnProp("loot") ? AIConfig.loot : {}
    pickupDelay := loot.HasOwnProp("pickupDelayMs") ? loot.pickupDelayMs : 200

    ; Move to bag and click
    MouseMove(matchData.fx, matchData.fy, 2)
    Sleep(Random(80, 150))
    Click()
    Sleep(pickupDelay)
}

; ==============================================================================
; ACTIONS (rule-triggered, works alongside AI)
; ==============================================================================

ExecuteAction(action, rule, hwnd, fx, fy, x, y, w, h, imgPath) {
    global Running, HpPercent

    for step in action.steps {
        if !Running || !WinActive("ahk_id " hwnd)
            break

        ; Skip combat actions if HP is too low (AI override)
        if (step.type = "targetAndAttackUntilGone" && HpPercent < 0.25)
            continue

        if (step.type == "targetAndAttackUntilGone") {
            timeout := A_TickCount + 1500
            while (A_TickCount < timeout && Running && WinActive("ahk_id " hwnd)) {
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

                try {
                    if !ImageSearch(&nx, &ny, fx - 50, fy - 50, fx + 50, fy + 50, "*40 " imgPath)
                        break
                }
                Sleep(60)
            }
        }
        else if (step.type == "dodgePerpendicularAdvanced") {
            cx := x + (w // 2), cy := y + (h // 2)
            key := (Abs(fy - cy) > Abs(fx - cx)) ? (fx < cx ? "d" : "a") : (fy < cy ? "s" : "w")
            Send("{" key " down}"), Sleep(50), Send("{" key " up}")
        }
        else if (step.type == "chatSpam") {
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
; THREAT TRACKING
; ==============================================================================

TrackThreat(tx, ty, id) {
    global ThreatList, AIConfig
    maxTracked := 8
    if AIConfig.HasOwnProp("threat")
        maxTracked := AIConfig.threat.HasOwnProp("maxTracked") ? AIConfig.threat.maxTracked : 8

    ; Add new threat
    ThreatList.Push({x: tx, y: ty, id: id, tick: A_TickCount})

    ; Cap list size
    while (ThreatList.Length > maxTracked)
        ThreatList.RemoveAt(1)
}

HasNearbyThreats(px, py, radius) {
    global ThreatList
    for t in ThreatList {
        dist := Sqrt((t.x - px) ** 2 + (t.y - py) ** 2)
        if (dist < radius && (A_TickCount - t.tick) < 3000)
            return true
    }
    return false
}

IsRecentThreat(px, py) {
    global ThreatList
    for t in ThreatList {
        dist := Sqrt((t.x - px) ** 2 + (t.y - py) ** 2)
        if (dist < 80 && (A_TickCount - t.tick) < 2000)
            return true
    }
    return false
}

DecayThreats() {
    global ThreatList, AIConfig
    decayMs := 2000
    if AIConfig.HasOwnProp("threat")
        decayMs := AIConfig.threat.HasOwnProp("decayMs") ? AIConfig.threat.decayMs : 2000

    i := ThreatList.Length
    while (i >= 1) {
        if (A_TickCount - ThreatList[i].tick > decayMs)
            ThreatList.RemoveAt(i)
        i--
    }
}

; ==============================================================================
; MEMORY SYSTEM
; ==============================================================================

RecordMemoryEvent(eventType, px, py) {
    global Memory, AIConfig
    maxEvents := 100
    if AIConfig.HasOwnProp("memory")
        maxEvents := AIConfig.memory.HasOwnProp("maxEvents") ? AIConfig.memory.maxEvents : 100

    Memory.Push({type: eventType, x: px, y: py, tick: A_TickCount})

    while (Memory.Length > maxEvents)
        Memory.RemoveAt(1)
}

UpdateMemory() {
    global BotState
    ; Record state transitions for pattern analysis
    static lastRecordedState := ""
    if (BotState != lastRecordedState) {
        RecordMemoryEvent("state_" BotState, 0, 0)
        lastRecordedState := BotState
    }
}

; ==============================================================================
; AI CONFIG LOADING
; ==============================================================================

LoadAIConfig() {
    global AIConfig, A_ScriptDir
    try {
        raw := MiniJSON.Load(FileRead(A_ScriptDir "\ai_config.json"))
        AIConfig := raw.ai
    } catch as err {
        ; Defaults will be used if config missing
        AIConfig := {}
    }
}

; ==============================================================================
; CHAT SPAMMER ENGINE (MAXED OUT)
; ==============================================================================

ToggleChatSpam() {
    global Spamming, TargetExe, ChatStats
    if (TargetExe = "") {
        MsgBox("Press F1 on your game window first!")
        return
    }
    Spamming := !Spamming
    if Spamming {
        ChatStats.started := A_TickCount
        ChatStats.sent := 0
        ChatStats.burst := 0
        ToolTip("SPAM ON - F5 stats / F3 stop")
    } else {
        elapsed := Round((A_TickCount - ChatStats.started) / 1000)
        ToolTip("SPAM OFF | Sent: " ChatStats.sent " msgs in " elapsed "s")
    }
    SetTimer(() => ToolTip(), -2500)
    if Spamming
        ChatSpamLoop()
}

ChatSpamLoop() {
    global Spamming, TargetExe, ChatConfig, ChatMessages, ChatMsgIndex
    global ChatHistory, ChatStats

    ; Load chat config if not loaded yet
    if (ChatMessages.Length = 0)
        LoadChatConfig()

    if (ChatMessages.Length = 0) {
        MsgBox("No messages in chat_messages.json - check messagePools!")
        Spamming := false
        return
    }

    ; Init leet and homoglyph maps
    InitAntiDetectMaps()

    ; Get timing config
    timing := GetTimingConfig()
    rotation := GetRotationConfig()

    while Spamming {
        ; Safety: only act when game window is focused
        if !WinActive("ahk_exe " TargetExe) {
            Sleep(200)
            continue
        }

        ; === BURST MODE ===
        if (timing.burstMode) {
            burstCount := timing.burstCount
            Loop burstCount {
                if !Spamming || !WinActive("ahk_exe " TargetExe)
                    break
                msg := PickNextMessage(rotation)
                msg := ProcessMessage(msg)
                SendChatMessage(msg)
                ChatStats.sent++
                ChatStats.burst++
                if (A_Index < burstCount)
                    Sleep(ApplyJitter(timing.burstDelayMs, timing.jitterPercent))
            }
            ; Burst cooldown
            Sleep(ApplyJitter(timing.burstCooldownMs, timing.jitterPercent))
        }
        ; === NORMAL MODE ===
        else {
            msg := PickNextMessage(rotation)
            msg := ProcessMessage(msg)
            SendChatMessage(msg)
            ChatStats.sent++

            ; Humanized delay between messages
            delay := Random(timing.minDelayMs, timing.maxDelayMs)
            Sleep(ApplyJitter(delay, timing.jitterPercent))
        }
    }
}

; ==============================================================================
; MESSAGE PICKING (weighted pools, templates, round-robin)
; ==============================================================================

PickNextMessage(rotation) {
    global ChatConfig, ChatMessages, ChatMsgIndex, ChatPoolIndex

    ; If using pool mode with weighted scheduling
    if (ChatConfig.HasOwnProp("schedules") && ChatConfig.schedules.Length > 0) {
        pool := PickWeightedPool()
        if (pool != "")
            return PickFromPool(pool)
    }

    ; Template mode - randomly use a template sometimes
    if (ChatConfig.HasOwnProp("templates") && ChatConfig.templates.Length > 0) {
        if (Random(1, 100) <= 30)  ; 30% chance to use a template
            return ExpandTemplate()
    }

    ; Standard rotation through merged message list
    ChatMsgIndex++
    if (ChatMsgIndex > ChatMessages.Length) {
        ChatMsgIndex := 1
        if (rotation.randomOrder)
            ShuffleArray(ChatMessages)
        if (!rotation.loopMessages) {
            global Spamming
            Spamming := false
            ToolTip("SPAM DONE - all messages sent")
            SetTimer(() => ToolTip(), -2000)
            return ""
        }
    }
    return ChatMessages[ChatMsgIndex]
}

PickWeightedPool() {
    global ChatConfig
    ; Build weighted selection
    totalWeight := 0
    for sched in ChatConfig.schedules
        totalWeight += sched.weight

    roll := Random(1, totalWeight)
    cumulative := 0
    for sched in ChatConfig.schedules {
        cumulative += sched.weight
        if (roll <= cumulative)
            return sched.pool
    }
    return ""
}

PickFromPool(poolName) {
    global ChatConfig, ChatPoolIndex
    if !ChatConfig.HasOwnProp("messagePools")
        return ""

    pools := ChatConfig.messagePools
    ; Use OwnProps to check dynamic pool name
    found := false
    poolArr := []
    for name, arr in ObjOwnProps2(pools) {
        if (name = poolName) {
            poolArr := arr
            found := true
            break
        }
    }
    if (!found || poolArr.Length = 0)
        return ""

    ; Track index per pool for round-robin
    if !ChatPoolIndex.Has(poolName)
        ChatPoolIndex[poolName] := 0

    ChatPoolIndex[poolName] := ChatPoolIndex[poolName] + 1
    if (ChatPoolIndex[poolName] > poolArr.Length)
        ChatPoolIndex[poolName] := 1

    return poolArr[ChatPoolIndex[poolName]]
}

; Helper to iterate object properties (pool names)
ObjOwnProps2(obj) {
    props := Map()
    for name in obj.OwnProps()
        props[name] := obj.%name%
    return props
}

ExpandTemplate() {
    global ChatConfig
    templates := ChatConfig.templates
    tpl := templates[Random(1, templates.Length)]

    if !ChatConfig.HasOwnProp("templateVars")
        return tpl

    vars := ChatConfig.templateVars
    ; Replace all {varName} placeholders
    for name in vars.OwnProps() {
        arr := vars.%name%
        if (arr.Length > 0) {
            replacement := arr[Random(1, arr.Length)]
            tpl := StrReplace(tpl, "{" name "}", replacement)
        }
    }
    return tpl
}

; ==============================================================================
; MESSAGE PROCESSING (anti-detect mutations)
; ==============================================================================

ProcessMessage(msg) {
    global ChatConfig, ChatHistory

    if (msg = "")
        return msg

    ad := GetAntiDetectConfig()

    ; --- Synonym swap ---
    if (ad.synonymSwap && ChatConfig.HasOwnProp("synonyms"))
        msg := ApplySynonymSwap(msg)

    ; --- Random capitalization ---
    if (ad.randomCapitalize)
        msg := ApplyRandomCaps(msg, ad.capChance)

    ; --- Leet speak ---
    if (ad.leetSpeak)
        msg := ApplyLeetSpeak(msg, ad.leetChance)

    ; --- Homoglyph swap ---
    if (ad.homoglyphSwap)
        msg := ApplyHomoglyphs(msg, ad.homoglyphChance)

    ; --- Invisible characters ---
    if (ad.invisibleChars)
        msg := InjectInvisibleChars(msg, ad.invisCharChance)

    ; --- Prefix / Suffix ---
    msg := ApplyPrefixSuffix(msg)

    ; --- Channel prefix ---
    msg := ApplyChannelPrefix(msg)

    ; --- Deduplicate check ---
    if (ad.neverRepeatLast > 0)
        msg := DeduplicateMessage(msg, ad.neverRepeatLast)

    ; Track in history
    ChatHistory.Push(msg)
    if (ChatHistory.Length > 50)
        ChatHistory.RemoveAt(1)

    return msg
}

ApplySynonymSwap(msg) {
    global ChatConfig
    synonyms := ChatConfig.synonyms
    for word in synonyms.OwnProps() {
        arr := synonyms.%word%
        if (arr.Length > 0 && InStr(msg, word)) {
            replacement := arr[Random(1, arr.Length)]
            msg := StrReplace(msg, word, replacement,, &count, 1)
        }
    }
    return msg
}

ApplyRandomCaps(msg, chance) {
    result := ""
    Loop Parse, msg {
        if (Random(1, 100) <= Round(chance * 100))
            result .= StrUpper(A_LoopField)
        else
            result .= A_LoopField
    }
    return result
}

ApplyLeetSpeak(msg, chance) {
    global LeetMap
    result := ""
    Loop Parse, msg {
        ch := StrLower(A_LoopField)
        if (LeetMap.Has(ch) && Random(1, 100) <= Round(chance * 100))
            result .= LeetMap[ch]
        else
            result .= A_LoopField
    }
    return result
}

ApplyHomoglyphs(msg, chance) {
    global HomoglyphMap
    result := ""
    Loop Parse, msg {
        ch := StrLower(A_LoopField)
        if (HomoglyphMap.Has(ch) && Random(1, 100) <= Round(chance * 100))
            result .= HomoglyphMap[ch]
        else
            result .= A_LoopField
    }
    return result
}

InjectInvisibleChars(msg, chance) {
    ; Zero-width space injection between words
    result := ""
    Loop Parse, msg {
        result .= A_LoopField
        if (A_LoopField = " " && Random(1, 100) <= Round(chance * 100))
            result .= Chr(0x200B)  ; zero-width space
    }
    return result
}

ApplyPrefixSuffix(msg) {
    global ChatConfig
    if (ChatConfig.HasOwnProp("prefixes") && ChatConfig.prefixes.Length > 0) {
        pi := Random(1, ChatConfig.prefixes.Length)
        msg := ChatConfig.prefixes[pi] . msg
    }
    if (ChatConfig.HasOwnProp("suffixes") && ChatConfig.suffixes.Length > 0) {
        si := Random(1, ChatConfig.suffixes.Length)
        msg := msg . ChatConfig.suffixes[si]
    }
    return msg
}

ApplyChannelPrefix(msg) {
    global ChatConfig
    if !ChatConfig.HasOwnProp("activeChannel")
        return msg

    ch := ChatConfig.activeChannel
    if (ch = "default" || ch = "")
        return msg

    if !ChatConfig.HasOwnProp("channels")
        return msg

    channels := ChatConfig.channels
    prefix := ""
    if channels.HasOwnProp(ch)
        prefix := channels.%ch%

    ; Handle whisper target rotation
    if (ch = "whisper" && ChatConfig.HasOwnProp("whisperTargets")) {
        targets := ChatConfig.whisperTargets
        if (targets.Length > 0) {
            target := targets[Random(1, targets.Length)]
            prefix := StrReplace(prefix, "{target}", target)
        } else {
            return msg  ; No targets, send as default
        }
    }

    return prefix . msg
}

DeduplicateMessage(msg, lookback) {
    global ChatHistory
    ; Check if message was sent recently
    startIdx := Max(1, ChatHistory.Length - lookback + 1)
    Loop ChatHistory.Length - startIdx + 1 {
        idx := startIdx + A_Index - 1
        if (idx <= ChatHistory.Length && ChatHistory[idx] = msg) {
            ; Mutate by adding random padding
            msg := msg . " " . Chr(Random(65, 90))
            break
        }
    }
    return msg
}

; ==============================================================================
; ADVANCED TYPING ENGINE
; ==============================================================================

SendChatMessage(msg) {
    global ChatConfig, Spamming

    if (msg = "" || !Spamming)
        return

    typing := GetTypingConfig()

    ; Open chat with Enter
    Send("{Enter}")
    Sleep(Random(80, 200))

    if (typing.humanize) {
        charCount := 0
        Loop Parse, msg {
            if !Spamming
                break

            ch := A_LoopField

            ; --- Typo simulation ---
            if (typing.typoChance > 0 && Random(1, 1000) <= Round(typing.typoChance * 1000)) {
                ; Type a wrong character
                wrongChar := Chr(Random(97, 122))
                SendText(wrongChar)
                Sleep(Random(typing.minCharDelayMs, typing.maxCharDelayMs))

                if (typing.typoCorrect) {
                    ; Pause like "oh wait"
                    Sleep(Random(150, 350))
                    Send("{Backspace}")
                    Sleep(Random(60, 140))
                }
            }

            ; Type the correct character
            SendText(ch)
            charCount++

            ; Base delay
            baseDelay := Random(typing.minCharDelayMs, typing.maxCharDelayMs)

            ; Erratic mode: occasionally type super fast or super slow
            if (typing.erraticMode && Random(1, 100) <= 15) {
                if (Random(0, 1))
                    baseDelay := Round(baseDelay / typing.erraticSpeedMultiplier)
                else
                    baseDelay := Round(baseDelay * typing.erraticSpeedMultiplier)
            }

            ; Word pause: longer delay after spaces
            if (ch = " " && typing.wordPauseMs > 0)
                baseDelay += Random(typing.wordPauseMs // 2, typing.wordPauseMs)

            ; Thinking pause: random long pause mid-message
            if (typing.thinkingPauseChance > 0 && Random(1, 1000) <= Round(typing.thinkingPauseChance * 1000))
                baseDelay += Random(typing.thinkingPauseMs // 2, typing.thinkingPauseMs)

            Sleep(baseDelay)
        }
    } else {
        ; Fast mode: just paste the whole thing
        SendText(msg)
    }

    Sleep(Random(40, 130))
    ; Send with Enter
    Send("{Enter}")
    Sleep(Random(60, 160))
}

; ==============================================================================
; CHAT CONFIG LOADING
; ==============================================================================

LoadChatConfig() {
    global ChatConfig, ChatMessages, ChatMsgIndex, ChatPoolIndex, A_ScriptDir
    try {
        raw := MiniJSON.Load(FileRead(A_ScriptDir "\chat_messages.json"))
        ChatConfig := raw.chatSpammer

        ; Build merged message list from all active pools
        ChatMessages := []
        ChatMsgIndex := 0
        ChatPoolIndex := Map()

        if (ChatConfig.HasOwnProp("messagePools") && ChatConfig.HasOwnProp("rotation")) {
            activePools := ChatConfig.rotation.HasOwnProp("activePools") ? ChatConfig.rotation.activePools : []
            pools := ChatConfig.messagePools

            for poolName in activePools {
                if pools.HasOwnProp(poolName) {
                    poolArr := pools.%poolName%
                    for m in poolArr
                        ChatMessages.Push(m)
                }
            }
        }

        ; Fallback: if no pools configured, try flat messages array
        if (ChatMessages.Length = 0 && ChatConfig.HasOwnProp("messages")) {
            for m in ChatConfig.messages
                ChatMessages.Push(m)
        }

        ; Initial shuffle if random order
        rotation := GetRotationConfig()
        if (rotation.randomOrder)
            ShuffleArray(ChatMessages)

    } catch as err {
        MsgBox("Chat config error: " err.Message)
    }
}

InitAntiDetectMaps() {
    global LeetMap, HomoglyphMap

    ; Leet speak substitutions
    LeetMap := Map()
    LeetMap["a"] := "4", LeetMap["e"] := "3", LeetMap["i"] := "1"
    LeetMap["o"] := "0", LeetMap["s"] := "5", LeetMap["t"] := "7"
    LeetMap["l"] := "1", LeetMap["b"] := "8", LeetMap["g"] := "9"

    ; Unicode homoglyphs (look-alike characters)
    HomoglyphMap := Map()
    HomoglyphMap["a"] := Chr(0x0430)   ; Cyrillic a
    HomoglyphMap["e"] := Chr(0x0435)   ; Cyrillic e
    HomoglyphMap["o"] := Chr(0x043E)   ; Cyrillic o
    HomoglyphMap["p"] := Chr(0x0440)   ; Cyrillic p
    HomoglyphMap["c"] := Chr(0x0441)   ; Cyrillic c
    HomoglyphMap["x"] := Chr(0x0445)   ; Cyrillic x
    HomoglyphMap["i"] := Chr(0x0456)   ; Cyrillic i
}

; ==============================================================================
; CONFIG ACCESSORS (safe defaults)
; ==============================================================================

GetTimingConfig() {
    global ChatConfig
    t := {}
    if ChatConfig.HasOwnProp("timing") {
        cfg := ChatConfig.timing
        t.minDelayMs := cfg.HasOwnProp("minDelayMs") ? cfg.minDelayMs : 2200
        t.maxDelayMs := cfg.HasOwnProp("maxDelayMs") ? cfg.maxDelayMs : 5800
        t.burstMode := cfg.HasOwnProp("burstMode") ? cfg.burstMode : false
        t.burstCount := cfg.HasOwnProp("burstCount") ? cfg.burstCount : 3
        t.burstDelayMs := cfg.HasOwnProp("burstDelayMs") ? cfg.burstDelayMs : 800
        t.burstCooldownMs := cfg.HasOwnProp("burstCooldownMs") ? cfg.burstCooldownMs : 12000
        t.jitterPercent := cfg.HasOwnProp("jitterPercent") ? cfg.jitterPercent : 25
    } else {
        t.minDelayMs := 2200, t.maxDelayMs := 5800, t.burstMode := false
        t.burstCount := 3, t.burstDelayMs := 800, t.burstCooldownMs := 12000
        t.jitterPercent := 25
    }
    return t
}

GetTypingConfig() {
    global ChatConfig
    t := {}
    if ChatConfig.HasOwnProp("typing") {
        cfg := ChatConfig.typing
        t.humanize := cfg.HasOwnProp("humanize") ? cfg.humanize : true
        t.minCharDelayMs := cfg.HasOwnProp("minCharDelayMs") ? cfg.minCharDelayMs : 14
        t.maxCharDelayMs := cfg.HasOwnProp("maxCharDelayMs") ? cfg.maxCharDelayMs : 72
        t.wordPauseMs := cfg.HasOwnProp("wordPauseMs") ? cfg.wordPauseMs : 120
        t.thinkingPauseChance := cfg.HasOwnProp("thinkingPauseChance") ? cfg.thinkingPauseChance : 0.08
        t.thinkingPauseMs := cfg.HasOwnProp("thinkingPauseMs") ? cfg.thinkingPauseMs : 400
        t.typoChance := cfg.HasOwnProp("typoChance") ? cfg.typoChance : 0.04
        t.typoCorrect := cfg.HasOwnProp("typoCorrect") ? cfg.typoCorrect : true
        t.erraticMode := cfg.HasOwnProp("erraticMode") ? cfg.erraticMode : false
        t.erraticSpeedMultiplier := cfg.HasOwnProp("erraticSpeedMultiplier") ? cfg.erraticSpeedMultiplier : 3.0
    } else {
        t.humanize := true, t.minCharDelayMs := 14, t.maxCharDelayMs := 72
        t.wordPauseMs := 120, t.thinkingPauseChance := 0.08, t.thinkingPauseMs := 400
        t.typoChance := 0.04, t.typoCorrect := true
        t.erraticMode := false, t.erraticSpeedMultiplier := 3.0
    }
    return t
}

GetAntiDetectConfig() {
    global ChatConfig
    a := {}
    if ChatConfig.HasOwnProp("antiDetect") {
        cfg := ChatConfig.antiDetect
        a.enabled := cfg.HasOwnProp("enabled") ? cfg.enabled : true
        a.leetSpeak := cfg.HasOwnProp("leetSpeak") ? cfg.leetSpeak : false
        a.leetChance := cfg.HasOwnProp("leetChance") ? cfg.leetChance : 0.3
        a.randomCapitalize := cfg.HasOwnProp("randomCapitalize") ? cfg.randomCapitalize : true
        a.capChance := cfg.HasOwnProp("capChance") ? cfg.capChance : 0.06
        a.invisibleChars := cfg.HasOwnProp("invisibleChars") ? cfg.invisibleChars : true
        a.invisCharChance := cfg.HasOwnProp("invisCharChance") ? cfg.invisCharChance : 0.15
        a.synonymSwap := cfg.HasOwnProp("synonymSwap") ? cfg.synonymSwap : true
        a.homoglyphSwap := cfg.HasOwnProp("homoglyphSwap") ? cfg.homoglyphSwap : false
        a.homoglyphChance := cfg.HasOwnProp("homoglyphChance") ? cfg.homoglyphChance : 0.1
        a.neverRepeatLast := cfg.HasOwnProp("neverRepeatLast") ? cfg.neverRepeatLast : 5
        a.mutateEveryNth := cfg.HasOwnProp("mutateEveryNth") ? cfg.mutateEveryNth : 1
    } else {
        a.enabled := false, a.leetSpeak := false, a.leetChance := 0.3
        a.randomCapitalize := false, a.capChance := 0.06
        a.invisibleChars := false, a.invisCharChance := 0.15
        a.synonymSwap := false, a.homoglyphSwap := false, a.homoglyphChance := 0.1
        a.neverRepeatLast := 0, a.mutateEveryNth := 1
    }
    if !a.enabled {
        a.leetSpeak := false, a.randomCapitalize := false
        a.invisibleChars := false, a.synonymSwap := false
        a.homoglyphSwap := false
    }
    return a
}

GetRotationConfig() {
    global ChatConfig
    r := {}
    if ChatConfig.HasOwnProp("rotation") {
        cfg := ChatConfig.rotation
        r.randomOrder := cfg.HasOwnProp("randomOrder") ? cfg.randomOrder : true
        r.loopMessages := cfg.HasOwnProp("loopMessages") ? cfg.loopMessages : true
        r.poolMode := cfg.HasOwnProp("poolMode") ? cfg.poolMode : "roundRobin"
    } else {
        r.randomOrder := true, r.loopMessages := true, r.poolMode := "roundRobin"
    }
    return r
}

; ==============================================================================
; UTILITY FUNCTIONS (chat)
; ==============================================================================

ShuffleArray(arr) {
    n := arr.Length
    i := n
    while (i > 1) {
        j := Random(1, i)
        tmp := arr[i]
        arr[i] := arr[j]
        arr[j] := tmp
        i--
    }
}

ApplyJitter(baseMs, jitterPercent) {
    if (jitterPercent <= 0)
        return baseMs
    range := Round(baseMs * jitterPercent / 100)
    return baseMs + Random(-range, range)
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

ShowSpamStats() {
    global ChatStats, Spamming, ChatMessages, ChatHistory
    elapsed := ChatStats.started > 0 ? Round((A_TickCount - ChatStats.started) / 1000) : 0
    rate := elapsed > 0 ? Round(ChatStats.sent / elapsed * 60, 1) : 0
    status := Spamming ? "ACTIVE" : "STOPPED"
    ToolTip(
        "=== SPAM STATS ===`n"
        "Status: " status "`n"
        "Messages sent: " ChatStats.sent "`n"
        "Burst cycles: " ChatStats.burst "`n"
        "Runtime: " elapsed "s`n"
        "Rate: " rate " msg/min`n"
        "Pool size: " ChatMessages.Length "`n"
        "History depth: " ChatHistory.Length
    )
    SetTimer(() => ToolTip(), -4000)
}

ReloadConfig() {
    global ImageCache, ChatMessages, ChatMsgIndex, ChatHistory, ChatPoolIndex
    global ThreatList, Memory
    ImageCache := Map()
    ChatMessages := []
    ChatMsgIndex := 0
    ChatHistory := []
    ChatPoolIndex := Map()
    ThreatList := []
    Memory := []
    LoadConfigs()
    LoadAIConfig()
    LoadChatConfig()
    ToolTip("Reloaded: rules + AI brain + " ChatMessages.Length " chat msgs")
    SetTimer(() => ToolTip(), -1500)
}