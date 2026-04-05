# RotMG AHK Bot v2.0

A full-featured Realm of the Mad God bot built with AutoHotkey v2. Image-based detection with a configurable rule/action system and a complete GUI control panel.

## Features

| System | Description |
|--------|-------------|
| **Full GUI** | 8-tab control panel with dark theme. Dashboard, Combat, Safety, Loot, Chat, Movement, Classes, Advanced tabs. All settings editable live. |
| **Auto Nexus** | Emergency teleport when HP drops below threshold. Pixel-sampled HP bar detection with image fallback. Spams nexus key 3x for safety. |
| **Auto Heal** | Automatically uses HP/MP potions when health drops below configurable thresholds. |
| **Auto Ability** | Uses class ability on cooldown. Supports burst firing and enemy-visibility gating. |
| **Auto Dodge** | Perpendicular burst-dodge away from detected projectiles. Dead zone filtering, jitter, and multi-tap bursts. Threat-aware smart dodging. |
| **Threat Heatmap** | Tracks projectile directions over time. Biases dodge direction away from threat clusters using angular averaging. |
| **Auto Loot** | Detects loot bags on screen, walks toward them, and picks up items. Priority bag filtering (white > orange > red). |
| **Auto Drink Stat Pots** | Detects stat potions (ATT, DEF, SPD, DEX, VIT, WIS) in inventory and auto-drinks them. |
| **Inventory Manager** | Auto-trash low-tier items by detecting them in inventory and dragging to ground. |
| **Anti-AFK** | Random movement and camera rotation on a timer to prevent idle kicks. |
| **Auto Reconnect** | Detects disconnect popups and main menu screens, then automatically clicks through to rejoin. Configurable retry limit. |
| **Death Detection** | Recognizes death/fame screens. Can auto-stop or auto-respawn. Sound notification on death. |
| **Chat Spammer** | Humanized typing with per-character delays, random message rotation, prefix/suffix injection to dodge duplicate filters. |
| **Class Profiles** | Pre-configured key bindings for 15 classes. Cycle with F6 or select from GUI dropdown. |
| **Path Recording** | Record movement paths and replay them in a loop for patrol routes. |
| **Minimap Navigation** | Auto-navigate toward quest markers detected on minimap. |
| **Live HUD Overlay** | Real-time stats overlay showing kills, dodges, potions used, loot collected, uptime, and system status. |
| **Stats Tracking** | Tracks enemies killed, dodges, potions, nexus count, deaths, reconnects, loot, and messages sent. |
| **System Tray** | Full tray menu with quick access to all bot controls. |
| **Config Save/Load** | Save and load configurations from the GUI. Hot-reload with F4. |

## GUI

The bot includes a full 8-tab GUI control panel:

- **Dashboard** - Quick toggles, live stats, action buttons, target window display, activity log
- **Combat** - Attack settings, dodge tuning, auto ability config, threat analysis toggle
- **Safety** - Auto nexus thresholds, auto heal, reconnect settings, death detection
- **Loot** - Auto loot config, bag priority checkboxes, auto drink stat pots, pickup keys
- **Chat** - Spam settings, typing speed, message editor, prefix/suffix config
- **Movement** - Anti-AFK, auto follow, path recording/playback, minimap navigation
- **Classes** - Class profile editor with dropdown for 15 classes, quick-select buttons
- **Advanced** - Performance tuning, notifications, inventory manager, config management

## Hotkeys

| Key | Action |
|-----|--------|
| `F1` | Lock bot to active game window |
| `F2` | Start / Stop bot |
| `F3` | Toggle chat spammer |
| `F4` | Hot-reload all configs |
| `F5` | Pause / Resume (keeps timers alive) |
| `F6` | Cycle class profile |
| `F7` | Manual panic nexus |
| `F8` | Toggle HUD overlay |
| `F9` | Dump stats to tooltip |
| `F10` | Stop path recording |
| `Esc` | Clean shutdown |

## File Structure

```
rotmg-ahk/
  bot.ahk              Main bot script (1400+ lines)
  gui.ahk              Full GUI with 8 tabs (500+ lines)
  bot_config.json       Master config (all systems)
  rules.json            Image detection rules (7 rules)
  actions.json          Action sequences (8 action types)
  chat_messages.json    Legacy chat config (fallback)
  MiniJSON.ahk          JSON parser (dependency)
  imgs/
    projectiles/        Projectile screenshots (.png)
    boss_projectiles/   Boss projectile screenshots
    enemies/            Enemy screenshots
    loot_bags/          Loot bag screenshots (white, orange, red, gold, cyan, etc.)
    portals/            Portal screenshots
    quest_markers/      Quest marker screenshots
    hp_states/          HP bar state screenshots (low_hp*.png)
    ui_states/          UI screenshots (death, disconnect, menu, fame)
    stat_potions/       Stat potion screenshots (att, def, spd, dex, vit, wis)
    trash_items/        Low-tier item screenshots for auto-trash
```

## Setup

1. Install [AutoHotkey v2](https://www.autohotkey.com/)
2. Place `MiniJSON.ahk` in the same directory as `bot.ahk`
3. Create the `imgs/` subdirectories and add screenshot PNGs for detection
4. Edit `bot_config.json` to match your screen layout and preferences
5. Run `bot.ahk` - the GUI will open automatically
6. Click your game window, press `F1` to lock, then `F2` to start (or use GUI buttons)

## Configuration

All settings live in `bot_config.json`. Key sections:

- **general** - Loop speed, overlay toggle, debug mode
- **autoNexus** - HP threshold, bar region, nexus key
- **autoHeal** - Pot keys, HP/MP thresholds, cooldown
- **autoAbility** - Ability key, cooldown, burst settings
- **autoDodge** - Tap timing, burst count, dead zones, threat map toggle
- **autoLoot** - Bag priority, pickup keys, walk timing
- **autoDrinkPots** - Stat potion drinking settings, inventory region
- **inventoryManager** - Auto-trash settings, trash interval
- **antiAFK** - Interval, movement actions
- **autoReconnect** - Retry limit, reconnect delay, UI regions
- **deathDetection** - Death action (stop vs respawn), image folders
- **autoFollow** - Player name, teleport cooldown
- **classProfiles** - Per-class key bindings (15 classes)
- **chatSpammer** - Messages, typing speed, delays, prefixes/suffixes
- **pathRecorder** - Path recording tick rate
- **minimapNav** - Minimap region for quest navigation
- **notifications** - Sound alerts for death/disconnect/loot

## Rules System

Rules in `rules.json` define what to look for and what action to trigger:

```json
{
  "id": "enemy_target_rule",
  "enabled": true,
  "priority": 2,
  "imageFolder": "enemies",
  "action": "target_enemy_until_gone",
  "cooldown": 80,
  "region": [0.08, 0.05, 0.92, 0.95],
  "options": "*25"
}
```

## Actions System

Actions in `actions.json` define step sequences. Available step types:

| Step Type | Description |
|-----------|-------------|
| `targetAndAttackUntilGone` | Click-attack with re-acquisition loop |
| `dodgePerpendicularAdvanced` | Burst perpendicular dodge with threat tracking |
| `chatSpam` | Send a chat message |
| `clickLocation` | Click a relative screen position |
| `sendKeys` | Send a key sequence |
| `moveDirection` | Hold a movement key |
| `useAbility` | Fire class ability |
| `pickupLoot` | Walk to and loot items |
| `wait` | Delay between steps |

## Adding Detection Images

1. Take a screenshot of the game element you want to detect
2. Crop to just the element (tight crop works best)
3. Save as PNG in the appropriate `imgs/` subfolder
4. The bot will automatically pick it up on next reload (F4)

Tip: Multiple images per folder increases detection accuracy across different enemy/item variants.
