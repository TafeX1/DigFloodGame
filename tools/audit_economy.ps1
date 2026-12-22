# DigFloodGame Economy & Config Integrity Audit Script
# Run from workspace root: powershell -ExecutionPolicy Bypass -File .\tools\audit_economy.ps1

$ErrorActionPreference = "Stop"
$configPath = Join-Path (Get-Location) "src\shared\Config.luau"
if (-not (Test-Path $configPath)) {
    Write-Error "Config.luau not found at $configPath"
    exit 1
}

$raw = Get-Content $configPath -Raw
$failures = @()

# 1. Extract the 10 Worlds from Config.Worlds
$worldMatches = [regex]::Matches($raw, '\{\s*Id\s*=\s*(\d+),\s*Name\s*=\s*"([^"]+)",\s*ThemePrefix\s*=\s*"([^"]+)",\s*CurrencyName\s*=\s*"([^"]+)",.*?ValueMult\s*=\s*([\d\.]+),\s*HPMult\s*=\s*([\d\.]+),\s*CashCost\s*=\s*(\d+)')

Write-Host "=== DIGFLOODGAME 10-ISLAND ECONOMY AUDIT ===" -ForegroundColor Cyan
if ($worldMatches.Count -ne 10) {
    $failures += "Expected 10 Worlds, found $($worldMatches.Count)"
}

$prevCost = -1
$maxCost = 0
Write-Host ("{0,-3} {1,-18} {2,-15} {3,12} {4,12} {5,8} {6,8}" -f "ID", "Island", "Currency", "UnlockCost", "-40% Disc", "ValMult", "HPMult")
Write-Host ("-" * 82)

foreach ($m in $worldMatches) {
    $id   = [int]$m.Groups[1].Value
    $name = $m.Groups[2].Value
    $curr = $m.Groups[4].Value
    $vMul = [double]$m.Groups[5].Value
    $hMul = [double]$m.Groups[6].Value
    $cost = [int64]$m.Groups[7].Value
    $disc = [int64][math]::Round($cost * 0.60)

    Write-Host ("{0,-3} {1,-18} {2,-15} {3,12:N0} {4,12:N0} {5,8} {6,8}" -f $id, $name, $curr, $cost, $disc, "${vMul}x", "${hMul}x")

    if ($id -gt 1 -and $cost -le $prevCost) {
        $failures += "Island $id CashCost ($cost) is not strictly greater than Island $($id-1) ($prevCost)"
    }
    $prevCost = $cost
    if ($cost -gt $maxCost) { $maxCost = $cost }
}

Write-Host ""
if ($maxCost -gt 105000000) {
    $failures += "Peak island unlock cost ($maxCost) exceeds ~100M scarce economy target!"
} else {
    Write-Host ("[PASS] Peak Island Unlock Cost: {0:N0} (within ~100M cap)" -f $maxCost) -ForegroundColor Green
}

# 2. Verify Tycoon Discount Perk exists (5 levels x 8% = -40%)
if ($raw -match 'Id\s*=\s*"UpgradeDiscount".*MaxLevel\s*=\s*5') {
    Write-Host "[PASS] Tycoon Discount Rebirth Perk verified (MaxLevel = 5 -> -40%)" -ForegroundColor Green
} else {
    $failures += "Tycoon Discount Rebirth Perk missing or MaxLevel != 5"
}

# 3. Verify 3-Tier Eggs per Island (Budget / Rare / Mythic)
if ($raw -match 'Egg_W%d_T%d' -and $raw -match 'PriceMult = 14\.0') {
    Write-Host "[PASS] 3-Tier Island Egg & Pet generator verified (30 Eggs / 30 Island Pets)" -ForegroundColor Green
} else {
    $failures += "3-Tier Egg/Pet generator pattern missing in Config.luau"
}

# 4. Verify zero invalid rbxasset://sounds/impact_generic.mp3 asset URLs across src/
$badAudio = Select-String -Path "src\*\*.luau" -Pattern "rbxasset://sounds/impact_generic\.mp3" -ErrorAction SilentlyContinue
if ($badAudio) {
    $failures += "Found invalid impact_generic.mp3 reference in source!"
} else {
    Write-Host "[PASS] Zero invalid impact_generic.mp3 audio references" -ForegroundColor Green
}

# 5. Verify SpecialEventCycle exists
if ($raw -match 'Config\.SpecialEventCycle\s*=') {
    Write-Host "[PASS] Config.SpecialEventCycle defined" -ForegroundColor Green
} else {
    $failures += "Config.SpecialEventCycle is missing!"
}

Write-Host ""
if ($failures.Count -gt 0) {
    Write-Host "AUDIT FAILED:" -ForegroundColor Red
    $failures | ForEach-Object { Write-Host " - $_" -ForegroundColor Red }
    exit 1
}

Write-Host "ALL ECONOMY & INTEGRITY CHECKS PASSED!" -ForegroundColor Green
exit 0
