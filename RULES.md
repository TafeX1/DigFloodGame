# Dig & Flood Simulator — Permanent Project Rules

## 1. Mandatory Auto-Push to GitHub (EVERY Prompt / Edit / Update)
After **EVERY** prompt, code edit, or update:
1. Run `luau-compile` on all `.luau` files under `src/` and verify **zero** syntax/compile errors.
2. Run `.\rojo.exe build -o build_check.rbxlx` (and delete `build_check.rbxlx`) to verify **zero** Rojo build errors.
3. Immediately stage, commit with a clear descriptive message, and push to GitHub automatically without waiting to be asked:
   - `git add -A`
   - `git commit -m "<clear descriptive summary>"`
   - `git push origin main` (remote: `https://github.com/TafeX1/DigFloodGame.git`)

## 2. Core Gameplay & Technical Rules
- **NO background music or songs.** Crisp, punchy SFX only.
- **Physical-only shopping** for gear booths & eggs (server-side proximity check enforced; no remote buying from inside pits).
- **100% server-authoritative economy** for Cash, Diamonds, Backpack capacity/weight, Shop purchases, Pet upgrades, Race rewards, and atomic anti-duping Pet Trades.
- **No teleports during active Races** (`InRace == true` blocks all teleport/world-travel actions on both client and server).
- **Performance first:** Keep on-demand block spawning for all mine pits and active-world flood simulation so FPS stays smooth across all islands.
