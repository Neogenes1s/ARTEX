# ArtexLab: Internet-Karte der VM entfernen, Seed-Laufwerk auswerfen, sauberen Prüfpunkt anlegen.
# Danach erreicht die VM nur noch den internen Switch (und dort nur TCP 1234 auf dem Host).
param([string]$VmName = 'artex-lab')
$ErrorActionPreference = 'Stop'
Get-VMNetworkAdapter -VMName $VmName | Where-Object Name -eq 'setup' | Remove-VMNetworkAdapter
Get-VMDvdDrive -VMName $VmName | Remove-VMDvdDrive
$rest = Get-VMNetworkAdapter -VMName $VmName
if ($rest.Count -ne 1 -or $rest[0].SwitchName -ne 'ArtexLab') { throw "Unerwartete Netzkarten: $($rest | ForEach-Object { "$($_.Name)@$($_.SwitchName)" })" }
Checkpoint-VM -Name $VmName -SnapshotName ("sauber " + (Get-Date -Format 'yyyy-MM-dd HH:mm'))
"VM $VmName abgeschottet: nur Karte lab@ArtexLab, Prüfpunkt angelegt"
