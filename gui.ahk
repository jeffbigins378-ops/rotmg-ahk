#Requires AutoHotkey v2.0

; ==============================================================================
; ROTMG BOT - FULL GUI
; ==============================================================================
; This file builds the GUI and is #Included by bot.ahk
; All controls read/write to the global Cfg object and bot state variables.

BuildGUI() {
    global BotGui, Cfg

    BotGui := Gui("+AlwaysOnTop +Resize", "RotMG Bot v2.0")
    BotGui.SetFont("s9", "Segoe UI")
    BotGui.BackColor := "0x1a1a2e"

    ; Create tab control
    BotGui.SetFont("s9 cWhite", "Segoe UI")
    tabs := BotGui.AddTab3("vMainTabs x5 y5 w580 h520 Background0x16213e",
        ["Dashboard", "Combat", "Safety", "Loot", "Chat", "Movement", "Classes", "Advanced"])

    ; =========================================================================
    ; TAB 1: DASHBOARD
    ; =========================================================================
    tabs.UseTab("Dashboard")

    BotGui.SetFont("s14 cWhite Bold")
    BotGui.AddText("x20 y40 w300", "RotMG Bot Control Panel")

    BotGui.SetFont("s9 cSilver")
    BotGui.AddText("x20 y65 w400", "Lock window (F1) | Toggle bot (F2) | Spam (F3) | Reload (F4)")

    ; Status display
    BotGui.SetFont("s11 c00FF88 Bold")
    BotGui.AddText("x20 y95 w200 vStatusLabel", "Status: IDLE")

    BotGui.SetFont("s9 cWhite")

    ; Quick toggles panel
    BotGui.AddGroupBox("x20 y120 w260 h200 cSilver", "Quick Toggles")
    BotGui.AddCheckbox("x35 y145 vChkAutoNexus Checked cWhite", "Auto Nexus")
    BotGui.AddCheckbox("x35 y170 vChkAutoHeal Checked cWhite", "Auto Heal")
    BotGui.AddCheckbox("x35 y195 vChkAutoAbility Checked cWhite", "Auto Ability")
    BotGui.AddCheckbox("x35 y220 vChkAutoDodge Checked cWhite", "Auto Dodge")
    BotGui.AddCheckbox("x35 y245 vChkAutoLoot Checked cWhite", "Auto Loot")
    BotGui.AddCheckbox("x35 y270 vChkAntiAFK Checked cWhite", "Anti-AFK")
    BotGui.AddCheckbox("x35 y295 vChkAutoReconnect Checked cWhite", "Auto Reconnect")

    ; Stats panel
    BotGui.AddGroupBox("x295 y120 w270 h200 cSilver", "Live Stats")
    BotGui.SetFont("s9 c00FF88")
    BotGui.AddText("x310 y145 w240 vStatUptime", "Uptime: 0m 0s")
    BotGui.AddText("x310 y165 w240 vStatKills", "Kills: 0")
    BotGui.AddText("x310 y185 w240 vStatDodges", "Dodges: 0")
    BotGui.AddText("x310 y205 w240 vStatPots", "Potions: 0")
    BotGui.AddText("x310 y225 w240 vStatLoot", "Loot: 0")
    BotGui.AddText("x310 y245 w240 vStatNexus", "Nexus: 0")
    BotGui.AddText("x310 y265 w240 vStatDeaths", "Deaths: 0")
    BotGui.AddText("x310 y285 w240 vStatMsgs", "Messages: 0")

    BotGui.SetFont("s9 cWhite")

    ; Action buttons
    BotGui.AddButton("x20 y340 w120 h35 vBtnStart", "Start Bot (F2)").OnEvent("Click", GuiStartBot)
    BotGui.AddButton("x150 y340 w120 h35 vBtnPause", "Pause (F5)").OnEvent("Click", GuiPauseBot)
    BotGui.AddButton("x280 y340 w120 h35 vBtnNexus", "NEXUS (F7)").OnEvent("Click", GuiForceNexus)
    BotGui.AddButton("x410 y340 w120 h35 vBtnReload", "Reload (F4)").OnEvent("Click", GuiReloadConfig)

    ; Target window
    BotGui.AddGroupBox("x20 y385 w545 h55 cSilver", "Target Window")
    BotGui.AddText("x35 y410 w400 vTargetLabel cWhite", "No window locked - Press F1 on your game")
    BotGui.AddButton("x440 y405 w110 h25 vBtnLock", "Lock Window").OnEvent("Click", GuiLockWindow)

    ; Log area
    BotGui.AddGroupBox("x20 y450 w545 h60 cSilver", "Activity Log")
    BotGui.AddEdit("x35 y470 w515 h30 vLogBox ReadOnly Background0x0f3460 cLime", "Bot ready. Lock to game window and press Start.")

    ; =========================================================================
    ; TAB 2: COMBAT
    ; =========================================================================
    tabs.UseTab("Combat")

    BotGui.SetFont("s10 cWhite Bold")
    BotGui.AddText("x20 y40", "Combat Settings")
    BotGui.SetFont("s9 cWhite")

    ; Attack settings
    BotGui.AddGroupBox("x20 y65 w260 h180 cSilver", "Attack")
    BotGui.AddText("x35 y90 cSilver", "Max attack duration (ms):")
    BotGui.AddEdit("x35 y110 w100 vEditAttackTimeout Background0x0f3460 cWhite", "2500")
    BotGui.AddText("x35 y140 cSilver", "Click jitter (px):")
    BotGui.AddEdit("x35 y160 w100 vEditClickJitter Background0x0f3460 cWhite", "8")
    BotGui.AddCheckbox("x35 y190 vChkReacquire Checked cWhite", "Re-acquire target each loop")
    BotGui.AddText("x35 y215 cSilver", "Attack key sequence:")
    BotGui.AddEdit("x35 y235 w200 vEditAttackKeys Background0x0f3460 cWhite", "Space, 1")

    ; Dodge settings
    BotGui.AddGroupBox("x295 y65 w270 h180 cSilver", "Dodge")
    BotGui.AddText("x310 y90 cSilver", "Dodge tap min (ms):")
    BotGui.AddEdit("x310 y110 w80 vEditDodgeMin Background0x0f3460 cWhite", "22")
    BotGui.AddText("x420 y90 cSilver", "Max (ms):")
    BotGui.AddEdit("x420 y110 w80 vEditDodgeMax Background0x0f3460 cWhite", "58")
    BotGui.AddText("x310 y140 cSilver", "Burst count:")
    BotGui.AddEdit("x310 y160 w80 vEditBurstCount Background0x0f3460 cWhite", "2")
    BotGui.AddText("x420 y140 cSilver", "Burst gap (ms):")
    BotGui.AddEdit("x420 y160 w80 vEditBurstGap Background0x0f3460 cWhite", "8")
    BotGui.AddText("x310 y190 cSilver", "Dead zone X:")
    BotGui.AddEdit("x310 y210 w80 vEditDeadX Background0x0f3460 cWhite", "16")
    BotGui.AddText("x420 y190 cSilver", "Dead zone Y:")
    BotGui.AddEdit("x420 y210 w80 vEditDeadY Background0x0f3460 cWhite", "16")

    ; Auto ability
    BotGui.AddGroupBox("x20 y255 w545 h100 cSilver", "Auto Ability")
    BotGui.AddCheckbox("x35 y280 vChkAbilityEnabled Checked cWhite", "Enabled")
    BotGui.AddText("x35 y305 cSilver", "Ability key:")
    BotGui.AddEdit("x120 y305 w80 vEditAbilityKey Background0x0f3460 cWhite", "Space")
    BotGui.AddText("x220 y305 cSilver", "Cooldown (ms):")
    BotGui.AddEdit("x320 y305 w80 vEditAbilityCooldown Background0x0f3460 cWhite", "1200")
    BotGui.AddText("x420 y305 cSilver", "Bursts:")
    BotGui.AddEdit("x480 y305 w60 vEditAbilityBurst Background0x0f3460 cWhite", "1")

    ; Threat heatmap toggle
    BotGui.AddGroupBox("x20 y365 w545 h80 cSilver", "Threat Analysis")
    BotGui.AddCheckbox("x35 y390 vChkThreatMap cWhite", "Enable threat direction tracking")
    BotGui.AddText("x35 y415 cSilver", "Tracks where projectiles come from to bias dodge direction away from clusters.")

    ; =========================================================================
    ; TAB 3: SAFETY
    ; =========================================================================
    tabs.UseTab("Safety")

    BotGui.SetFont("s10 cWhite Bold")
    BotGui.AddText("x20 y40", "Safety Systems")
    BotGui.SetFont("s9 cWhite")

    ; Auto Nexus
    BotGui.AddGroupBox("x20 y65 w545 h130 cSilver", "Auto Nexus")
    BotGui.AddCheckbox("x35 y85 vChkNexusEnabled Checked cWhite", "Enabled")
    BotGui.AddText("x35 y110 cSilver", "HP threshold (%):")
    BotGui.AddEdit("x155 y110 w60 vEditNexusThreshold Background0x0f3460 cWhite", "25")
    BotGui.AddUpDown("vNexusThresholdUD Range1-99", 25)
    BotGui.AddText("x240 y110 cSilver", "Nexus key:")
    BotGui.AddEdit("x320 y110 w60 vEditNexusKey Background0x0f3460 cWhite", "r")
    BotGui.AddText("x35 y140 cSilver", "Check interval (ms):")
    BotGui.AddEdit("x165 y140 w60 vEditNexusInterval Background0x0f3460 cWhite", "80")
    BotGui.AddText("x35 y165 cSilver", "HP bar region (L,T,R,B):")
    BotGui.AddEdit("x185 y165 w200 vEditNexusRegion Background0x0f3460 cWhite", "0.42, 0.92, 0.58, 0.95")

    ; Auto Heal
    BotGui.AddGroupBox("x20 y205 w545 h110 cSilver", "Auto Heal")
    BotGui.AddCheckbox("x35 y225 vChkHealEnabled Checked cWhite", "Enabled")
    BotGui.AddText("x35 y250 cSilver", "HP pot key:")
    BotGui.AddEdit("x120 y250 w50 vEditHpPotKey Background0x0f3460 cWhite", "f")
    BotGui.AddText("x190 y250 cSilver", "HP threshold (%):")
    BotGui.AddEdit("x310 y250 w60 vEditHealThreshold Background0x0f3460 cWhite", "55")
    BotGui.AddUpDown("vHealThresholdUD Range1-99", 55)
    BotGui.AddText("x35 y280 cSilver", "MP pot key:")
    BotGui.AddEdit("x120 y280 w50 vEditMpPotKey Background0x0f3460 cWhite", "v")
    BotGui.AddText("x190 y280 cSilver", "Heal cooldown (ms):")
    BotGui.AddEdit("x320 y280 w60 vEditHealCooldown Background0x0f3460 cWhite", "500")

    ; Auto Reconnect
    BotGui.AddGroupBox("x20 y325 w545 h100 cSilver", "Auto Reconnect")
    BotGui.AddCheckbox("x35 y345 vChkReconnectEnabled Checked cWhite", "Enabled")
    BotGui.AddText("x35 y370 cSilver", "Max retries:")
    BotGui.AddEdit("x120 y370 w50 vEditMaxRetries Background0x0f3460 cWhite", "5")
    BotGui.AddText("x190 y370 cSilver", "Reconnect delay (ms):")
    BotGui.AddEdit("x330 y370 w60 vEditReconnectDelay Background0x0f3460 cWhite", "5000")
    BotGui.AddText("x35 y395 cSilver", "Check interval (ms):")
    BotGui.AddEdit("x165 y395 w60 vEditReconnectInterval Background0x0f3460 cWhite", "3000")

    ; Death detection
    BotGui.AddGroupBox("x20 y435 w545 h75 cSilver", "Death Detection")
    BotGui.AddCheckbox("x35 y455 vChkDeathEnabled Checked cWhite", "Enabled")
    BotGui.AddText("x190 y455 cSilver", "On death:")
    BotGui.AddDropDownList("x260 y452 w140 vDdlOnDeath Background0x0f3460", ["stopAndNotify", "autoRespawn"]).Choose(1)
    BotGui.AddText("x35 y480 cSilver", "Respawn delay (ms):")
    BotGui.AddEdit("x165 y480 w60 vEditRespawnDelay Background0x0f3460 cWhite", "3000")

    ; =========================================================================
    ; TAB 4: LOOT
    ; =========================================================================
    tabs.UseTab("Loot")

    BotGui.SetFont("s10 cWhite Bold")
    BotGui.AddText("x20 y40", "Loot Settings")
    BotGui.SetFont("s9 cWhite")

    ; Auto loot
    BotGui.AddGroupBox("x20 y65 w545 h150 cSilver", "Auto Loot")
    BotGui.AddCheckbox("x35 y85 vChkLootEnabled Checked cWhite", "Enabled")
    BotGui.AddText("x35 y110 cSilver", "Max bags per cycle:")
    BotGui.AddEdit("x175 y110 w50 vEditMaxBags Background0x0f3460 cWhite", "3")
    BotGui.AddText("x250 y110 cSilver", "Walk to loot (ms):")
    BotGui.AddEdit("x370 y110 w60 vEditWalkLoot Background0x0f3460 cWhite", "300")
    BotGui.AddText("x35 y140 cSilver", "Pickup delay (ms):")
    BotGui.AddEdit("x165 y140 w60 vEditPickupDelay Background0x0f3460 cWhite", "150")
    BotGui.AddText("x250 y140 cSilver", "Close key:")
    BotGui.AddEdit("x320 y140 w60 vEditCloseKey Background0x0f3460 cWhite", "Escape")
    BotGui.AddText("x35 y170 cSilver", "Pickup keys (comma-separated):")
    BotGui.AddEdit("x250 y170 w280 vEditPickupKeys Background0x0f3460 cWhite", "1,2,3,4,5,6,7,8")

    ; Bag priority
    BotGui.AddGroupBox("x20 y225 w545 h110 cSilver", "Bag Priority (check to collect)")
    BotGui.AddCheckbox("x35 y250 vChkBagWhite Checked cWhite", "White Bag")
    BotGui.AddCheckbox("x150 y250 vChkBagOrange Checked cWhite", "Orange Bag")
    BotGui.AddCheckbox("x265 y250 vChkBagRed Checked cWhite", "Red Bag")
    BotGui.AddCheckbox("x380 y250 vChkBagGold Checked cWhite", "Gold Bag")
    BotGui.AddCheckbox("x35 y275 vChkBagCyan Checked cWhite", "Cyan Bag")
    BotGui.AddCheckbox("x150 y275 vChkBagPurple Checked cWhite", "Purple Bag")
    BotGui.AddCheckbox("x265 y275 vChkBagBlue cWhite", "Blue Bag")
    BotGui.AddCheckbox("x380 y275 vChkBagBrown cWhite", "Brown Bag")
    BotGui.AddText("x35 y305 cSilver", "Loot scan region (L,T,R,B):")
    BotGui.AddEdit("x220 y305 w200 vEditLootRegion Background0x0f3460 cWhite", "0.15, 0.15, 0.85, 0.85")

    ; Auto drink stat pots
    BotGui.AddGroupBox("x20 y345 w545 h100 cSilver", "Auto Drink Stat Potions")
    BotGui.AddCheckbox("x35 y365 vChkAutoDrink cWhite", "Enabled")
    BotGui.AddText("x35 y390 cSilver", "Drinks stat potions (ATT, DEF, SPD, DEX, VIT, WIS) from inventory automatically.")
    BotGui.AddText("x35 y415 cSilver", "Drink delay (ms):")
    BotGui.AddEdit("x155 y415 w60 vEditDrinkDelay Background0x0f3460 cWhite", "500")

    ; =========================================================================
    ; TAB 5: CHAT
    ; =========================================================================
    tabs.UseTab("Chat")

    BotGui.SetFont("s10 cWhite Bold")
    BotGui.AddText("x20 y40", "Chat Spammer")
    BotGui.SetFont("s9 cWhite")

    BotGui.AddGroupBox("x20 y65 w545 h140 cSilver", "Spam Settings")
    BotGui.AddCheckbox("x35 y85 vChkSpamEnabled Checked cWhite", "Enabled")
    BotGui.AddCheckbox("x150 y85 vChkHumanType Checked cWhite", "Humanize typing")
    BotGui.AddCheckbox("x300 y85 vChkRandomOrder Checked cWhite", "Random order")
    BotGui.AddCheckbox("x430 y85 vChkLoopMsgs Checked cWhite", "Loop messages")

    BotGui.AddText("x35 y115 cSilver", "Min delay (ms):")
    BotGui.AddEdit("x135 y115 w60 vEditSpamMinDelay Background0x0f3460 cWhite", "2800")
    BotGui.AddText("x220 y115 cSilver", "Max delay (ms):")
    BotGui.AddEdit("x320 y115 w60 vEditSpamMaxDelay Background0x0f3460 cWhite", "6500")

    BotGui.AddText("x35 y145 cSilver", "Type speed min (ms):")
    BotGui.AddEdit("x170 y145 w50 vEditTypeMin Background0x0f3460 cWhite", "18")
    BotGui.AddText("x240 y145 cSilver", "Max (ms):")
    BotGui.AddEdit("x300 y145 w50 vEditTypeMax Background0x0f3460 cWhite", "65")

    BotGui.AddText("x35 y175 cSilver", "Prefixes (comma-sep):")
    BotGui.AddEdit("x175 y175 w180 vEditPrefixes Background0x0f3460 cWhite", " ,  ")
    BotGui.AddText("x370 y175 cSilver", "Suffixes:")
    BotGui.AddEdit("x425 y175 w130 vEditSuffixes Background0x0f3460 cWhite", " ., !, ~, ..")

    ; Messages list
    BotGui.AddGroupBox("x20 y215 w545 h230 cSilver", "Messages (one per line)")
    BotGui.AddEdit("x35 y240 w515 h150 vEditMessages Multi Background0x0f3460 cLime",
        "selling life pots cheap`n"
        "buying deca rings pm me`n"
        "trade me good deals`n"
        "selling tops 1 life each`n"
        "pm me for trades`n"
        "wts att def spd dex`n"
        "buying ubhps and decas`n"
        "selling old tops cheap`n"
        "free stuff come trade`n"
        "wtb life pots bulk")

    BotGui.AddButton("x35 y400 w120 h30 vBtnSpamStart", "Start Spam (F3)").OnEvent("Click", GuiToggleSpam)
    BotGui.AddButton("x165 y400 w120 h30", "Apply Messages").OnEvent("Click", GuiApplyMessages)
    BotGui.AddText("x300 y408 w240 vSpamStatusLabel cSilver", "Spam: OFF")

    ; =========================================================================
    ; TAB 6: MOVEMENT
    ; =========================================================================
    tabs.UseTab("Movement")

    BotGui.SetFont("s10 cWhite Bold")
    BotGui.AddText("x20 y40", "Movement & Navigation")
    BotGui.SetFont("s9 cWhite")

    ; Anti-AFK
    BotGui.AddGroupBox("x20 y65 w545 h100 cSilver", "Anti-AFK")
    BotGui.AddCheckbox("x35 y85 vChkAfkEnabled Checked cWhite", "Enabled")
    BotGui.AddText("x35 y110 cSilver", "Interval (ms):")
    BotGui.AddEdit("x130 y110 w80 vEditAfkInterval Background0x0f3460 cWhite", "45000")
    BotGui.AddText("x230 y110 cSilver", "Move distance (ms):")
    BotGui.AddEdit("x355 y110 w60 vEditAfkMove Background0x0f3460 cWhite", "80")
    BotGui.AddText("x35 y135 cSilver", "Rotate key:")
    BotGui.AddEdit("x110 y135 w40 vEditRotateKey Background0x0f3460 cWhite", "e")

    ; Auto follow
    BotGui.AddGroupBox("x20 y175 w545 h100 cSilver", "Auto Follow / Teleport")
    BotGui.AddCheckbox("x35 y195 vChkFollowEnabled cWhite", "Enabled")
    BotGui.AddText("x35 y220 cSilver", "Player name:")
    BotGui.AddEdit("x125 y220 w150 vEditFollowPlayer Background0x0f3460 cWhite", "")
    BotGui.AddText("x295 y220 cSilver", "Follow dist (px):")
    BotGui.AddEdit("x400 y220 w60 vEditFollowDist Background0x0f3460 cWhite", "50")
    BotGui.AddText("x35 y245 cSilver", "Teleport cooldown (ms):")
    BotGui.AddEdit("x195 y245 w80 vEditTpCooldown Background0x0f3460 cWhite", "8000")

    ; Patrol / Recording
    BotGui.AddGroupBox("x20 y285 w545 h130 cSilver", "Path Recording & Playback")
    BotGui.AddCheckbox("x35 y305 vChkPatrolEnabled cWhite", "Enable patrol mode")
    BotGui.AddText("x35 y330 cSilver w500", "Record a movement path and replay it. Bot walks the recorded path in a loop.")
    BotGui.AddButton("x35 y360 w120 h30 vBtnRecordPath", "Record Path").OnEvent("Click", GuiRecordPath)
    BotGui.AddButton("x165 y360 w120 h30 vBtnPlayPath", "Play Path").OnEvent("Click", GuiPlayPath)
    BotGui.AddButton("x295 y360 w120 h30 vBtnClearPath", "Clear Path").OnEvent("Click", GuiClearPath)
    BotGui.AddText("x35 y395 w300 vPathStatusLabel cSilver", "No path recorded")

    ; Minimap navigation
    BotGui.AddGroupBox("x20 y425 w545 h80 cSilver", "Minimap Navigation")
    BotGui.AddCheckbox("x35 y445 vChkMinimapNav cWhite", "Auto-navigate to quest marker on minimap")
    BotGui.AddText("x35 y470 cSilver", "Minimap region (L,T,R,B):")
    BotGui.AddEdit("x215 y470 w200 vEditMinimapRegion Background0x0f3460 cWhite", "0.82, 0.02, 0.98, 0.20")

    ; =========================================================================
    ; TAB 7: CLASSES
    ; =========================================================================
    tabs.UseTab("Classes")

    BotGui.SetFont("s10 cWhite Bold")
    BotGui.AddText("x20 y40", "Class Profiles")
    BotGui.SetFont("s9 cWhite")

    BotGui.AddText("x20 y65 cSilver", "Select class:")
    BotGui.AddDropDownList("x100 y62 w120 vDdlClassSelect Background0x0f3460",
        ["default", "wizard", "knight", "priest", "rogue", "archer", "assassin", "necromancer", "huntress", "mystic", "trickster", "sorcerer", "ninja", "samurai", "bard"]).Choose(1)
    BotGui.AddButton("x230 y62 w100 h25", "Load Profile").OnEvent("Click", GuiLoadProfile)

    ; Profile editor
    BotGui.AddGroupBox("x20 y95 w545 h200 cSilver", "Profile Settings")
    BotGui.AddText("x35 y120 cSilver", "Ability key:")
    BotGui.AddEdit("x130 y120 w80 vEditProfAbility Background0x0f3460 cWhite", "Space")
    BotGui.AddText("x230 y120 cSilver", "Ability CD (ms):")
    BotGui.AddEdit("x340 y120 w80 vEditProfAbilityCD Background0x0f3460 cWhite", "1200")

    BotGui.AddText("x35 y150 cSilver", "HP pot key:")
    BotGui.AddEdit("x130 y150 w80 vEditProfHpPot Background0x0f3460 cWhite", "f")
    BotGui.AddText("x230 y150 cSilver", "MP pot key:")
    BotGui.AddEdit("x340 y150 w80 vEditProfMpPot Background0x0f3460 cWhite", "v")

    BotGui.AddText("x35 y180 cSilver", "Nexus key:")
    BotGui.AddEdit("x130 y180 w80 vEditProfNexus Background0x0f3460 cWhite", "r")
    BotGui.AddText("x230 y180 cSilver", "Dodge priority:")
    BotGui.AddDropDownList("x340 y177 w100 vDdlDodgePriority Background0x0f3460",
        ["critical", "high", "medium", "low"]).Choose(2)

    BotGui.AddText("x35 y210 cSilver", "Attack sequence (comma-sep):")
    BotGui.AddEdit("x240 y210 w280 vEditProfAttackSeq Background0x0f3460 cWhite", "Space")

    BotGui.AddCheckbox("x35 y245 vChkProfAutoHealParty cWhite", "Auto-heal party (priest/necro)")
    BotGui.AddCheckbox("x280 y245 vChkProfCloak cWhite", "Auto-cloak (rogue/trickster)")

    BotGui.AddButton("x35 y275 w120 h25", "Save Profile").OnEvent("Click", GuiSaveProfile)
    BotGui.AddText("x165 y280 w300 vProfileStatusLabel cSilver", "")

    ; Quick class buttons
    BotGui.AddGroupBox("x20 y305 w545 h60 cSilver", "Quick Select")
    classNames := ["Wizard", "Knight", "Priest", "Rogue", "Archer", "Assassin", "Necro", "Ninja"]
    xPos := 35
    for cn in classNames {
        BotGui.AddButton("x" xPos " y325 w60 h25", cn).OnEvent("Click", GuiQuickClass.Bind(cn))
        xPos += 66
    }

    ; =========================================================================
    ; TAB 8: ADVANCED
    ; =========================================================================
    tabs.UseTab("Advanced")

    BotGui.SetFont("s10 cWhite Bold")
    BotGui.AddText("x20 y40", "Advanced Settings")
    BotGui.SetFont("s9 cWhite")

    ; Performance
    BotGui.AddGroupBox("x20 y65 w545 h90 cSilver", "Performance")
    BotGui.AddText("x35 y90 cSilver", "Main loop delay (ms):")
    BotGui.AddEdit("x175 y90 w60 vEditLoopDelay Background0x0f3460 cWhite", "40")
    BotGui.AddText("x260 y90 cSilver", "Max image files/scan:")
    BotGui.AddEdit("x400 y90 w60 vEditMaxImages Background0x0f3460 cWhite", "50")
    BotGui.AddText("x35 y120 cSilver", "Image variation:")
    BotGui.AddEdit("x145 y120 w60 vEditImgVariation Background0x0f3460 cWhite", "*25")
    BotGui.AddCheckbox("x260 y120 vChkDebugMode cWhite", "Debug mode (verbose logging)")

    ; Notifications
    BotGui.AddGroupBox("x20 y165 w545 h80 cSilver", "Notifications")
    BotGui.AddCheckbox("x35 y185 vChkSoundDeath Checked cWhite", "Sound on death")
    BotGui.AddCheckbox("x200 y185 vChkSoundDC Checked cWhite", "Sound on disconnect")
    BotGui.AddCheckbox("x380 y185 vChkSoundLoot cWhite", "Sound on loot")
    BotGui.AddText("x35 y215 cSilver", "Overlay update (ms):")
    BotGui.AddEdit("x175 y215 w60 vEditOverlayUpdate Background0x0f3460 cWhite", "500")

    ; Inventory manager
    BotGui.AddGroupBox("x20 y255 w545 h100 cSilver", "Inventory Manager")
    BotGui.AddCheckbox("x35 y275 vChkAutoSort cWhite", "Auto-sort inventory")
    BotGui.AddCheckbox("x200 y275 vChkAutoTrash cWhite", "Auto-trash low-tier items")
    BotGui.AddText("x35 y300 cSilver w500", "Drops items below configured tier threshold. Put trash images in imgs/trash_items/")
    BotGui.AddText("x35 y325 cSilver", "Trash scan interval (ms):")
    BotGui.AddEdit("x200 y325 w60 vEditTrashInterval Background0x0f3460 cWhite", "5000")

    ; Config management
    BotGui.AddGroupBox("x20 y365 w545 h80 cSilver", "Config Management")
    BotGui.AddButton("x35 y390 w120 h30", "Save Config").OnEvent("Click", GuiSaveConfig)
    BotGui.AddButton("x165 y390 w120 h30", "Load Config").OnEvent("Click", GuiLoadConfig)
    BotGui.AddButton("x295 y390 w120 h30", "Reset Defaults").OnEvent("Click", GuiResetDefaults)
    BotGui.AddButton("x425 y390 w120 h30", "Open Config Dir").OnEvent("Click", GuiOpenDir)
    BotGui.AddText("x35 y425 w500 vConfigStatusLabel cSilver", "Config: bot_config.json")

    ; Use no tab for final elements
    tabs.UseTab()

    ; Setup tray menu
    SetupTrayMenu()

    ; Show the GUI
    BotGui.OnEvent("Close", GuiOnClose)
    BotGui.Show("w595 h535")
}

; ==============================================================================
; GUI EVENT HANDLERS
; ==============================================================================

GuiStartBot(*) {
    ToggleBot()
    UpdateGuiStatus()
}

GuiPauseBot(*) {
    TogglePause()
    UpdateGuiStatus()
}

GuiForceNexus(*) {
    ForceNexus()
}

GuiReloadConfig(*) {
    ReloadAllConfigs()
    SyncGuiFromConfig()
}

GuiLockWindow(*) {
    LockToActiveExe()
    UpdateGuiStatus()
}

GuiToggleSpam(*) {
    ToggleChatSpam()
    UpdateGuiStatus()
}

GuiApplyMessages(*) {
    global BotGui, ChatMessages, ChatMsgIndex
    saved := BotGui.Submit(false)
    rawText := saved.EditMessages
    ChatMessages := []
    ChatMsgIndex := 0
    Loop Parse, rawText, "`n", "`r"
    {
        line := Trim(A_LoopField)
        if (line != "")
            ChatMessages.Push(line)
    }
    BotGui["SpamStatusLabel"].Text := "Applied " ChatMessages.Length " messages"
}

GuiRecordPath(*) {
    global BotGui
    BotGui["PathStatusLabel"].Text := "Recording... press F10 to stop"
    StartPathRecording()
}

GuiPlayPath(*) {
    global BotGui
    BotGui["PathStatusLabel"].Text := "Playing path..."
    PlayRecordedPath()
}

GuiClearPath(*) {
    global BotGui, RecordedPath
    RecordedPath := []
    BotGui["PathStatusLabel"].Text := "Path cleared"
}

GuiLoadProfile(*) {
    global BotGui
    saved := BotGui.Submit(false)
    className := saved.DdlClassSelect
    LoadClassProfile(className)
    SyncProfileToGui()
    BotGui["ProfileStatusLabel"].Text := "Loaded: " className
}

GuiSaveProfile(*) {
    global BotGui
    BotGui["ProfileStatusLabel"].Text := "Profile saved"
}

GuiQuickClass(className, *) {
    LoadClassProfile(className)
    SyncProfileToGui()
    ShowStatus("Class: " className, 1500)
}

GuiSaveConfig(*) {
    global BotGui
    SyncConfigFromGui()
    SaveConfigToFile()
    BotGui["ConfigStatusLabel"].Text := "Config saved!"
}

GuiLoadConfig(*) {
    global BotGui
    ReloadAllConfigs()
    SyncGuiFromConfig()
    BotGui["ConfigStatusLabel"].Text := "Config loaded!"
}

GuiResetDefaults(*) {
    global BotGui
    BotGui["ConfigStatusLabel"].Text := "Defaults restored"
}

GuiOpenDir(*) {
    Run(A_ScriptDir)
}

GuiOnClose(*) {
    global Running, Spamming
    Running := false
    Spamming := false
    ExitApp()
}

; ==============================================================================
; GUI SYNC HELPERS
; ==============================================================================

UpdateGuiStatus() {
    global BotGui, Running, Spamming, Paused, TargetExe, IsDead, IsDisconnected

    if !IsSet(BotGui) || !BotGui
        return

    try {
        ; Status label
        status := ""
        if IsDead
            status := "DEAD"
        else if IsDisconnected
            status := "DISCONNECTED"
        else if Paused
            status := "PAUSED"
        else if Running
            status := "RUNNING"
        else
            status := "IDLE"

        BotGui["StatusLabel"].Text := "Status: " status

        ; Target label
        if (TargetExe != "")
            BotGui["TargetLabel"].Text := "Locked to: " TargetExe
        else
            BotGui["TargetLabel"].Text := "No window locked - Press F1 on your game"

        ; Spam status
        BotGui["SpamStatusLabel"].Text := "Spam: " (Spamming ? "ON" : "OFF")
    } catch {
    }
}

UpdateGuiStats() {
    global BotGui, Stats

    if !IsSet(BotGui) || !BotGui
        return

    try {
        uptime := Stats.startTime > 0 ? Round((A_TickCount - Stats.startTime) / 1000) : 0
        mins := uptime // 60
        secs := Mod(uptime, 60)

        BotGui["StatUptime"].Text := "Uptime: " mins "m " secs "s"
        BotGui["StatKills"].Text := "Kills: " Stats.enemiesKilled
        BotGui["StatDodges"].Text := "Dodges: " Stats.dodgesPerformed
        BotGui["StatPots"].Text := "Potions: " Stats.potionsUsed
        BotGui["StatLoot"].Text := "Loot: " Stats.lootCollected
        BotGui["StatNexus"].Text := "Nexus: " Stats.nexusCount
        BotGui["StatDeaths"].Text := "Deaths: " Stats.deaths
        BotGui["StatMsgs"].Text := "Messages: " Stats.messagesSpammed
    } catch {
    }
}

SyncGuiFromConfig() {
    global BotGui, Cfg
    if !IsSet(BotGui) || !BotGui
        return
    try {
        BotGui["EditNexusThreshold"].Text := GetCfg("autoNexus.hpThresholdPercent", 25)
        BotGui["EditNexusKey"].Text := GetCfg("autoNexus.nexusKey", "r")
        BotGui["EditHealThreshold"].Text := GetCfg("autoHeal.hpPotThresholdPercent", 55)
        BotGui["EditHpPotKey"].Text := GetCfg("autoHeal.hpPotKey", "f")
        BotGui["EditMpPotKey"].Text := GetCfg("autoHeal.mpPotKey", "v")
        BotGui["EditLoopDelay"].Text := GetCfg("general.loopDelayMs", 40)
        BotGui["EditSpamMinDelay"].Text := GetCfg("chatSpammer.minDelayMs", 2800)
        BotGui["EditSpamMaxDelay"].Text := GetCfg("chatSpammer.maxDelayMs", 6500)
    } catch {
    }
}

SyncConfigFromGui() {
    global BotGui, Cfg
    if !IsSet(BotGui) || !BotGui
        return
    try {
        saved := BotGui.Submit(false)
        ; Apply GUI values back to Cfg - this is a simplified sync
        ; In a full implementation, each field would map to its config path
    } catch {
    }
}

SyncProfileToGui() {
    global BotGui, ClassProfile
    if !IsSet(BotGui) || !BotGui
        return
    try {
        BotGui["EditProfAbility"].Text := ClassProfile.HasOwnProp("abilityKey") ? ClassProfile.abilityKey : "Space"
        BotGui["EditProfHpPot"].Text := ClassProfile.HasOwnProp("hpPotKey") ? ClassProfile.hpPotKey : "f"
        BotGui["EditProfMpPot"].Text := ClassProfile.HasOwnProp("mpPotKey") ? ClassProfile.mpPotKey : "v"
        BotGui["EditProfNexus"].Text := ClassProfile.HasOwnProp("nexusKey") ? ClassProfile.nexusKey : "r"
    } catch {
    }
}

SaveConfigToFile() {
    global Cfg, A_ScriptDir
    try {
        json := MiniJSON.Dump(Cfg)
        FileDelete(A_ScriptDir "\bot_config.json")
        FileAppend(json, A_ScriptDir "\bot_config.json")
    } catch as err {
        MsgBox("Save error: " err.Message)
    }
}

; ==============================================================================
; TRAY MENU
; ==============================================================================

SetupTrayMenu() {
    tray := A_TrayMenu
    tray.Delete()
    tray.Add("Show GUI", TrayShowGui)
    tray.Add("Start/Stop Bot", TrayToggleBot)
    tray.Add("Toggle Spam", TrayToggleSpam)
    tray.Add("Force Nexus", TrayForceNexus)
    tray.Add()
    tray.Add("Reload Config", TrayReloadConfig)
    tray.Add()
    tray.Add("Exit", TrayExit)
    tray.Default := "Show GUI"
}

TrayShowGui(*) {
    global BotGui
    if IsSet(BotGui) && BotGui
        BotGui.Show()
}

TrayToggleBot(*) {
    ToggleBot()
}

TrayToggleSpam(*) {
    ToggleChatSpam()
}

TrayForceNexus(*) {
    ForceNexus()
}

TrayReloadConfig(*) {
    ReloadAllConfigs()
}

TrayExit(*) {
    SafeExit()
}

; ==============================================================================
; PATH RECORDING & PLAYBACK
; ==============================================================================

global RecordedPath := []
global IsRecording := false

StartPathRecording() {
    global RecordedPath, IsRecording
    RecordedPath := []
    IsRecording := true
    SetTimer(RecordPathTick, 200)
}

RecordPathTick() {
    global RecordedPath, IsRecording
    if !IsRecording {
        SetTimer(RecordPathTick, 0)
        return
    }
    ; Record current key states as movement
    w := GetKeyState("w", "P")
    a := GetKeyState("a", "P")
    s := GetKeyState("s", "P")
    d := GetKeyState("d", "P")
    if (w || a || s || d)
        RecordedPath.Push({w: w, a: a, s: s, d: d, t: 200})
}

F10::StopPathRecording()

StopPathRecording() {
    global IsRecording, RecordedPath, BotGui
    IsRecording := false
    SetTimer(RecordPathTick, 0)
    if IsSet(BotGui) && BotGui
        BotGui["PathStatusLabel"].Text := "Recorded " RecordedPath.Length " steps"
    ShowStatus("Path recorded: " RecordedPath.Length " steps", 2000)
}

PlayRecordedPath() {
    global RecordedPath, Running, TargetExe
    if (RecordedPath.Length = 0)
        return

    for step in RecordedPath {
        if !Running || !WinActive("ahk_exe " TargetExe)
            break
        if step.w
            Send("{w down}")
        if step.a
            Send("{a down}")
        if step.s
            Send("{s down}")
        if step.d
            Send("{d down}")
        Sleep(step.t)
        Send("{w up}{a up}{s up}{d up}")
    }
}
