# ArtexLab Phase 1 (einmal, mit Admin-Rechten): Hyper-V einschalten, Benutzer in "Hyper-V-Administratoren",
# Phase 2 (Host-Netz) als geschützte geplante Aufgabe für den nächsten Start hinterlegen. Kein Neustart hier.
param([Parameter(Mandatory)][string]$UserSid, [Parameter(Mandatory)][string]$Phase2Source)
$ErrorActionPreference = 'Stop'
$Root = 'C:\ProgramData\ArtexLab'
New-Item -ItemType Directory -Force -Path $Root | Out-Null
$Log = Join-Path $Root 'phase1.log'
function Log($m) { "$(Get-Date -Format s) $m" | Add-Content -Path $Log -Encoding utf8 }

try {
    # Ordner nur für SYSTEM/Administratoren schreibbar, Benutzer lesen (sonst wäre die SYSTEM-Aufgabe ein Hebel)
    & icacls $Root /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' | Out-Null
    Copy-Item -Path $Phase2Source -Destination (Join-Path $Root '02-host-netz.ps1') -Force
    Log 'Phase-2-Skript hinterlegt'

    $f = Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-All -All -NoRestart
    Log "Hyper-V aktiviert, Neustart nötig: $($f.RestartNeeded)"

    $grp = Get-LocalGroup -SID 'S-1-5-32-578'
    if (-not (Get-LocalGroupMember -Group $grp -ErrorAction SilentlyContinue | Where-Object { $_.SID.Value -eq $UserSid })) {
        # Kontoname aus der SID auflösen (Microsoft-Konten haben keinen einfachen lokalen Namen)
        $name = ([Security.Principal.SecurityIdentifier]$UserSid).Translate([Security.Principal.NTAccount]).Value
        Add-LocalGroupMember -Group $grp -Member $name
    }
    Log "Benutzer $UserSid in Hyper-V-Administratoren"

    $act  = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$Root\02-host-netz.ps1`""
    $trig = New-ScheduledTaskTrigger -AtStartup
    $trig.Delay = 'PT1M'
    $prin = New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -RunLevel Highest
    $set  = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Minutes 30) -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 2) `
            -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
    Register-ScheduledTask -TaskName 'ArtexLab-Phase2' -Action $act -Trigger $trig -Principal $prin -Settings $set -Force | Out-Null
    Log 'Aufgabe ArtexLab-Phase2 registriert'
    'OK' | Set-Content -Path (Join-Path $Root 'phase1.ok') -Encoding utf8
} catch {
    Log "FEHLER: $($_.Exception.Message)"
    exit 1
}
