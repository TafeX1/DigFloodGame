# Dig & Flood Simulator — Playtest & Release Runbook

## 1. Local Rojo Sync & Studio Setup
1. Open a terminal in the project root (`DigFloodGame`) and start Rojo:
   ```powershell
   .\rojo.exe serve default.project.json
   ```
2. Open an empty **Baseplate** in **Roblox Studio**, open the **Rojo** plugin, and click **Connect** (`localhost:34872`).
3. Verify the Explorer tree contains:
   - `ReplicatedStorage/Shared/Config`
   - `ServerScriptService/Server/*` (12 server scripts + `MineManager`)
   - `StarterPlayer/StarterPlayerScripts/Client/*` (7 client scripts)
4. Save the synced place locally as `DigFloodGame.rbxl` (ignored by `.gitignore` so binaries never pollute Git).

## 2. Studio Settings & Monetization (Manual Studio Steps)
- **Enable Studio API Services** (`Game Settings → Security → Enable Studio Access to API Services = ON`) so `DataManager` saves/loads to DataStore and OrderedDataStore during Play tests. (If OFF, DataManager falls back cleanly to session-only mode with a single warning.)
- **Swap Placeholder Monetization IDs** in `src/shared/Config.luau` (`Config.Monetization.Gamepasses` and `Config.Monetization.DevProducts`) from `0` to your real published Gamepass & Developer Product IDs before public release.
- *(Optional)* Drop custom Meshy/Tripo `.fbx`/`.glb` models into `ReplicatedStorage/CustomModels/Shovels` or `ReplicatedStorage/CustomModels/Pets` named after the Shovel/Pet to override procedural 3D models with zero code changes.

## 3. F9 / Output Triage Checklist
Press **Play** and open **Output** (or press **F9** in-game):
- Confirm **zero** red runtime errors on Client and Server.
- Confirm **zero** `Temp read failed` / `impact_generic.mp3` audio errors.
- Confirm startup banner messages appear cleanly (`DataManager`, `DiggingServer`, `FloodServer`, `LandServer`, `PetServer`, `ProgressionServer`, `RebirthServer`, `RewardsServer`, `ShopServer`, `MonetizationServer`).

## 4. End-to-End Playtest Verification (Phases 1–5)
- **Core Digging & Audio:** Hold Left-Click in Island 1 pit → smooth gentle SFX, block squash/flash, debris cubes, `CRIT! 2x`, and Dig Combo Meter above Jetpack bar.
- **Per-Island Currencies & Overflow Safety:** Step on `SellZone` → converts `Backpack` into current island's currency (`🪙 Coins` on Island 1, `🌿 Moss Shards` on Island 2, etc.) using 64-bit `NumberValue` (never wraps/resets to 0).
- **10 Sequential Islands & Surface-Layer Starter Access:**
  - Verify Island 3 is locked until Island 2 is unlocked at the `WORLDS` gate.
  - Enter Island 2 with Island 1's shovel → verify Layer 1 (top surface) is diggable to earn initial `Moss Shards`, while Layer 2+ prompts for Island 2's shovel.
  - Confirm lighting/atmosphere smoothly shifts on each island.
- **3-Tier Hatchery & Pets:**
  - Visit all 3 Egg Pedestals (`Basic`, `Rare`, `Mythic`) on the island's Hatchery Deck; verify prices use that island's currency and stats show `+/s`, `+Sell%`, `+Dig%`.
  - Open `PETS` → test `PLACE` ↔ `REMOVE`, Diamond Upgrades (`Sell/Spd/Dig`), and Sort pills (`Income`, `Rarity`, `Upgrade Lvl`). Verify Tier 2 pets show a glowing ring and Tier 3 pets show a golden Crown + PointLight.
- **Flood Tension & Risk/Reward:**
  - During `Warning` (10s) and `Flood` (15s), verify digging awards `⚡2x RISK!` ore value and escaping to the Safe Zone with loot grants the **Clutch Escape Bonus (`+3 💎`)**.
  - Verify jumping into active FloodWater washes away Backpack (keeps Currency) and repeats cleanly after 1.5s cooldown.
- **Jetpack Bounded Flight:** Fly up to `78` studs to peek over the 56-stud cliff rim toward the next island; confirm horizontal radius clamp & invisible barrier prevent crossing over.
- **Rebirth & Tycoon Discount:** Rebirth on the pedestal → verify `+100% Currency`, `+35% DMG`, `+15% Luck`, `+3 Race 💎`, `+1 Token`, Crown/Title, and test buying **Tycoon Discount** (`-8%` to `-40%` shop prices).
- **Gifts, Quests, Daily/Codes & Settings:**
  - Check `GIFTS` (8-card grid with Boosts/Diamonds/Free Eggs + `CLAIM ALL`), `QUESTS` (Diamond + Boost rewards), `📅 DAILY / CODES` (test code `RELEASE`), `★ STORE`, `TRADE` (3s lock countdown), and `⚙ SETTINGS` (`Mute All SFX`, `Hide Other Pets`, `Hide Popups`, `Allow Trades`, `Auto-Sell`).

## 5. Pre-Commit Automated Verification
Run before every push (per `RULES.md`):
```powershell
powershell -ExecutionPolicy Bypass -File .\tools\audit_economy.ps1
.\rojo.exe build -o build_check.rbxlx; Remove-Item build_check.rbxlx -Force
```
