# ArtexLab: LM-Studio-Server und LLM-Filter bei jeder Anmeldung starten. Ohne Admin, nur für den eigenen Benutzer.
# Die Windows-Weiterleitung 10.66.0.1:1234 zeigt auf 127.0.0.1:<ProxyZiel>. Dort lauscht der Filter;
# LM Studio läuft auf einem anderen Loopback-Port und ist für die VM nie direkt erreichbar.
#   Übergang (ohne Admin):  Weiterleitung -> 1234; Filter 1234, LM Studio 1237
#   Ziel (portproxy -> 1236 per 02-host-netz.ps1): Filter 1236, LM Studio 1234
param([string]$Lab = 'D:\Dev\ARTEX\data\ArtexLab', [int]$FilterPort = 1236, [int]$LmStudioPort = 1234)
$ErrorActionPreference = 'Stop'
if ($FilterPort -eq $LmStudioPort) { throw 'Filter und LM Studio brauchen verschiedene Ports' }
$py  = (Get-Command pythonw.exe).Source
$lms = Join-Path $env:USERPROFILE '.lmstudio\bin\lms.exe'
$flt = Join-Path $PSScriptRoot 'llm-filter.py'
$log = Join-Path $Lab 'llm-filter.log'
# Laufende Instanzen ersetzen: alten Filter (nur unsere pythonw-Prozesse mit llm-filter.py) beenden, LM-Studio-Server neu binden
Get-CimInstance Win32_Process -Filter "Name='pythonw.exe'" | Where-Object { $_.CommandLine -like '*llm-filter.py*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
& cmd.exe /c "`"$lms`" server stop >nul 2>&1"   # lms schreibt nach stderr; in PS 5.1 wäre das ein Abbruch
$aktionen = @(
    (New-ScheduledTaskAction -Execute 'conhost.exe' -Argument "--headless `"$lms`" server start --port $LmStudioPort"),
    (New-ScheduledTaskAction -Execute $py -Argument "-I `"$flt`" --port $FilterPort --lmstudio-port $LmStudioPort --log `"$log`"")
)
$trig = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$set  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
Register-ScheduledTask -TaskName 'ArtexLab-LLM-Filter' -Action $aktionen -Trigger $trig -Settings $set -Force | Out-Null
Start-ScheduledTask -TaskName 'ArtexLab-LLM-Filter'
"Aufgabe ArtexLab-LLM-Filter: Filter 127.0.0.1:$FilterPort -> LM Studio 127.0.0.1:$LmStudioPort (Protokoll: $log)"
