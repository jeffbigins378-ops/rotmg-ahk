# Image Assets

This folder contains the reference screenshots used by the bot for image matching.

## How to Capture Images

1. Open RotMG and set it to windowed mode
2. Use a screenshot tool (Snipping Tool, ShareX, Greenshot) to capture **small** sections of the screen
3. Save as `.png` (preferred) or `.bmp`
4. Place in the correct subfolder below

## Folder Structure

### `projectiles/`
Small cropped screenshots of enemy projectiles (bullets, stars, etc).
- Crop tightly around the projectile sprite (roughly 15x15 to 30x30 px)
- Capture different projectile types you want the bot to dodge
- Example filenames: `white_bullet.png`, `red_star.png`, `god_shot.png`

### `enemies/`
Cropped screenshots of enemy sprites.
- Capture the distinctive part of the enemy (usually the center body)
- Roughly 20x20 to 50x50 px works best
- Example filenames: `medusa.png`, `ghost_god.png`, `cube_god.png`

### `loot/`
Screenshots of loot bags you want the bot to pick up.
- Capture the bag sprite (the colored bag on the ground)
- Example filenames: `white_bag.png`, `cyan_bag.png`, `blue_bag.png`

### `hp_danger/`
Screenshots of the HP bar at critically low levels.
- Capture a section of your HP bar when it is dangerously low
- The bot will nexus (press R) when this image is detected
- Example filenames: `hp_10pct.png`, `hp_critical.png`

## Tips

- **Smaller images match faster** - don't capture huge regions
- **Use consistent game settings** - resolution, zoom, UI scale all affect matching
- The `*25` option in rules.json controls color variation tolerance (higher = more lenient)
- Test with F4 (reload) after adding new images - check `bot.log` for warnings
- Add multiple variations of the same thing for better detection reliability
