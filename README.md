# RotMG AHK Bot

A full-featured Realm of the Mad God bot built with AutoHotkey v2. Image-based detection with a configurable rule/action system.

## Features

| System | Description |
|--------|-------------|
| **Auto Nexus** | Emergency teleport when HP drops below threshold. Pixel-sampled HP bar detection with image fallback. Spams nexus key 3x for safety. |
| **Auto Heal** | Automatically uses HP/MP potions when health drops below configurable thresholds. |
| **Auto Ability** | Uses class ability on cooldown. Supports burst firing and enemy-visibility gating. |
| **Auto Dodge** | Perpendicular burst-dodge away from detected projectiles. Dead zone filtering, jitter, and multi-tap bursts. |
| **Auto Loot** | Detects loot bags on screen, walks toward them, and picks up items. Priority bag filtering (white > orange > red). |
| **Anti-AFK** | Random movement and camera rotation on a timer to prevent idle kicks. |
| **Auto Reconnect** | Detects disconnect popups and main menu screens, then automatically clicks through to rejoin. Configurable retry limit. |
| **Death Detection** | Recognizes death/fame screens. Can auto-stop or auto-respawn. Sound notification on death. |
| **Chat Spammer** | Humanized typing with per-character delays, random message rotation, prefix/suffix injection to dodge duplicate filters. |
| **Class Profiles** | Pre-configured key bindings per class (wizard, knight, priest, rogue, archer). Cycle with F6. |
| **Live HUD Overlay** | Real-time stats overlay showing kills, dodges, potions used, loot collected, uptime, and system status. |
| **Stats Tracking** | Tracks enemies killed, dodges, potions, nexus count, deaths, reconnects, loot, and messages sent. |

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
| `Esc` | Clean shutdown |

## File Structure

```
rotmg-ahk/
  bot.ahk              Main bot script
  bot_config.json       Master config (all systems)
  rules.json            Image detection rules
  actions.json          Action sequences
  chat_messages.json    Legacy chat config (fallback)
  MiniJSON.ahk          JSON parser (dependency)
  imgs/
    projectiles/        Projectile screenshots (.png)
    boss_projectiles/   Boss projectile screenshots
    enemies/            Enemy screenshots
    loot_bags/          Loot bag screenshots
    portals/            Portal screenshots
    quest_markers/      Quest marker screenshots
    hp_states/          HP bar state screenshots
    ui_states/          UI state screenshots (death, disconnect, menu)
```

## Setup

1. Install [AutoHotkey v2](https://www.autohotkey.com/)
2. Place `MiniJSON.ahk` in the same directory as `bot.ahk`
3. Create the `imgs/` subdirectories and add screenshot PNGs for detection
4. Edit `bot_config.json` to match your screen layout and preferences
5. Run `bot.ahk`, click your game window, press `F1` to lock, then `F2` to start

## Configuration

All settings live in `bot_config.json`. Key sections:

- **general** - Loop speed, overlay toggle, debug mode
- **autoNexus** - HP threshold, bar region, nexus key
- **autoHeal** - Pot keys, HP/MP thresholds, cooldown
- **autoAbility** - Ability key, cooldown, burst settings
- **autoDodge** - Tap timing, burst count, dead zones
- **autoLoot** - Bag priority, pickup keys, walk timing
- **antiAFK** - Interval, movement actions
- **autoReconnect** - Retry limit, reconnect delay, UI regions
- **deathDetection** - Death action (stop vs respawn), image folders
- **classProfiles** - Per-class key bindings
- **chatSpammer** - Messages, typing speed, delays, prefixes/suffixes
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
| `dodgePerpendicularAdvanced` | Burst perpendicular dodge |
| `chatSpam` | Send a chat message |
| `clickLocation` | Click a relative screen position |
| `sendKeys` | Send a key sequence |
| `moveDirection` | Hold a movement key |
| `useAbility` | Fire class ability |
| `pickupLoot` | Walk to and loot items |
| `wait` | Delay between steps |
