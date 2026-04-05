# RotMG AutoHotkey Bot

A configurable image-matching bot for Realm of the Mad God, built with AutoHotkey v2.

## Features

- **Image-based detection** -- scans the game window for projectiles, enemies, loot bags, and HP states
- **Smart dodging** -- perpendicular dodge with anti-pattern memory, burst movement, and distance-based tap duration
- **Auto-targeting** -- clicks on enemies, presses ability keys, re-acquires targets each loop
- **Auto-loot** -- detects and clicks loot bags
- **Auto-nexus** -- emergency teleport when HP drops to critical levels
- **Multi-step actions** -- chain dodge + wait + attack in a single action sequence
- **GUI overlay** -- real-time status display with match/action counters
- **JSON-driven config** -- all rules and actions are defined in editable JSON files
- **Hot-reload** -- press F4 to reload configs and image cache without restarting
- **File-based logging** -- writes timestamped events to `bot.log`

## Requirements

- Windows 10/11
- [AutoHotkey v2.0+](https://www.autohotkey.com/) installed
- RotMG running in **windowed mode** (not fullscreen)

## Quick Start

1. **Install AutoHotkey v2** from https://www.autohotkey.com/
2. **Clone this repo** (or download the ZIP)
3. **Add reference images** to the `imgs/` subfolders (see [`imgs/README.md`](imgs/README.md) for instructions)
4. **Double-click `bot.ahk`** to launch the bot
5. **Click the RotMG window**, then press **F1** to lock the bot to it
6. Press **F2** to start the bot
7. Press **F3** to toggle the status overlay

## Hotkeys

| Key   | Action                                |
|-------|---------------------------------------|
| `F1`  | Lock bot to the currently active game window |
| `F2`  | Start / Stop the bot                  |
| `F3`  | Toggle the GUI status overlay         |
| `F4`  | Reload configs and clear image cache  |
| `Esc` | Emergency stop (kills the script)     |

## Configuration

### rules.json

Defines **what to look for** and **what action to trigger** when found.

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

| Field         | Description                                                |
|---------------|------------------------------------------------------------|
| `id`          | Unique rule identifier                                     |
| `enabled`     | Set `false` to skip this rule                              |
| `priority`    | Lower number = checked first                               |
| `imageFolder` | Subfolder inside `imgs/` to scan                           |
| `action`      | Which action ID from `actions.json` to execute on match    |
| `cooldown`    | Milliseconds before this rule can trigger again            |
| `region`      | `[x1%, y1%, x2%, y2%]` -- fraction of the game window to scan |
| `options`     | ImageSearch options (e.g. `*25` for color variation tolerance) |

### actions.json

Defines **what to do** when a rule triggers. Each action contains an array of steps executed in order.

#### Step Types

| Type                          | Description                                     |
|-------------------------------|-------------------------------------------------|
| `targetAndAttackUntilGone`    | Click + press keys at the target until it disappears |
| `dodgePerpendicularAdvanced`  | Smart perpendicular dodge away from threat       |
| `click`                       | Simple click at the matched position             |
| `keypress`                    | Press and release a single key                   |
| `moveTo`                      | Walk towards the matched position using WASD     |
| `loot`                        | Click a loot bag and optionally press a pickup key |
| `nexus`                       | Press the nexus key (default: R)                 |
| `wait`                        | Pause for a specified number of milliseconds     |

See `actions.json` for full parameter examples.

## File Structure

```
rotmg-ahk/
  bot.ahk          -- Main bot script
  MiniJSON.ahk     -- JSON parser library (AHKv2)
  rules.json       -- Rule definitions
  actions.json     -- Action step definitions
  bot.log          -- Runtime log (created automatically)
  imgs/
    projectiles/   -- Projectile reference screenshots
    enemies/       -- Enemy reference screenshots
    loot/          -- Loot bag reference screenshots
    hp_danger/     -- Critical HP bar screenshots
    README.md      -- Instructions for capturing images
```

## How It Works

1. The bot scans the game window at ~30 FPS
2. For each enabled rule (sorted by priority), it searches the specified screen region for any `.png` or `.bmp` image in the rule's `imageFolder`
3. On the first match, it executes the linked action's steps sequentially
4. After an action fires, the rule goes on cooldown
5. Only one action fires per scan tick for stability
6. The bot only acts when the game window is in the foreground

## Troubleshooting

- **Bot doesn't detect anything** -- check `bot.log` for "WARNING: No images in..." messages, make sure your `imgs/` folders have `.png` files
- **Too many false matches** -- lower the `options` number (e.g. `*15` is stricter than `*25`)
- **Too few matches** -- raise the `options` number (e.g. `*40` is more lenient)
- **Bot acts in wrong window** -- press F1 while the game window is focused to re-lock
- **Dodge is too aggressive** -- increase `cooldown` in the projectile rule, or reduce `burstCount`
- **Loot not working** -- make sure loot bag screenshots are tightly cropped and the loot rule is enabled

## Disclaimer

This is an educational project. Use at your own risk. Botting may violate the game's Terms of Service.
