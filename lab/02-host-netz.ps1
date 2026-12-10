# ArtexLab Phase 2: Host-Netz für die Pentest-VM (läuft als SYSTEM nach dem Neustart, einmalig).
# - Interner Hyper-V-Switch "ArtexLab", Host-Adresse 10.66.0.1/24, kein IPv6, kein SMB auf dieser Karte
# - Firewall: aus der VM nur TCP 1234 (portproxy zum LLM-Filter), alles andere gesperrt
# - portproxy 10.66.0.1:1234 -> 127.0.0.1:1236 (llm-filter.py lässt nur /v1/models und /v1/chat/completions zu LM Studio)
# Idempotent, mit Wiederholung. Prüft das Ergebnis; nur wenn alles stimmt, entfernt sich die Aufgabe selbst.
$ErrorActionPreference = 'Stop'
$Root    = 'C:\ProgramData\ArtexLab'
$Log     = Join-Path $Root 'phase2.log'
$Sw      = 'ArtexLab'
$HostIp  = '10.66.0.1'
$LlmPort = 1234
$FilterPort = 1236
function Log($m) { "$(Get-Date -Format s) $m" | Add-Content -Path $Log -Encoding utf8 }

function Get-LabNic {
    $vnic = Get-VMNetworkAdapter -ManagementOS -SwitchName $Sw -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $vnic) { return $null }
    Get-NetAdapter | Where-Object { ($_.MacAddress -replace '-', '') -eq $vnic.MacAddress } | Select-Object -First 1 -ExpandProperty Name
}

function Invoke-Phase2 {
    $svc = Get-Service vmms -ErrorAction SilentlyContinue
    if (-not $svc) { throw 'Hyper-V-Dienst vmms fehlt (Feature nicht aktiv?)' }
    if ($svc.Status -ne 'Running') { Start-Service vmms }
    for ($i = 0; $i -lt 60 -and (Get-Service vmms).Status -ne 'Running'; $i++) { Start-Sleep 5 }
    if ((Get-Service vmms).Status -ne 'Running') { throw 'vmms läuft nicht' }
    foreach ($s in 'BFE', 'mpssvc', 'iphlpsvc') { if ((Get-Service $s).Status -ne 'Running') { Start-Service $s } }

    if (-not (Get-VMSwitch -Name $Sw -ErrorAction SilentlyContinue)) {
        New-VMSwitch -Name $Sw -SwitchType Internal | Out-Null
        Log "Switch $Sw angelegt"
    }
    $Nic = $null
    for ($i = 0; $i -lt 30 -and -not ($Nic = Get-LabNic); $i++) { Start-Sleep 2 }
    if (-not $Nic) { throw "Host-Karte des Switch $Sw nicht gefunden" }
    Log "Host-Karte: $Nic"

    # Nur IPv4 auf dieser Karte; kein Datei-/Druckerdienst, kein SMB-Client, keine Topologie-Erkennung
    foreach ($c in 'ms_tcpip6', 'ms_server', 'ms_msclient', 'ms_lltdio', 'ms_rspndr') {
        if (Get-NetAdapterBinding -Name $Nic -ComponentID $c -ErrorAction SilentlyContinue) {
            Disable-NetAdapterBinding -Name $Nic -ComponentID $c
        }
    }
    if (-not (Get-NetIPAddress -InterfaceAlias $Nic -IPAddress $HostIp -ErrorAction SilentlyContinue)) {
        New-NetIPAddress -InterfaceAlias $Nic -IPAddress $HostIp -PrefixLength 24 | Out-Null
        Log "Host-Adresse $HostIp gesetzt"
    }
    Set-NetIPInterface -InterfaceAlias $Nic -AddressFamily IPv4 -Forwarding Disabled -WeakHostSend Disabled -WeakHostReceive Disabled
    Set-DnsClient -InterfaceAlias $Nic -RegisterThisConnectionsAddress $false

    # Firewall: alte ArtexLab-Regeln ersetzen
    Get-NetFirewallRule -Group 'ArtexLab' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    $common = @{ Group = 'ArtexLab'; Direction = 'Inbound'; InterfaceAlias = $Nic; Profile = 'Any' }
    New-NetFirewallRule @common -DisplayName 'ArtexLab: TCP sperren (ausser LLM)' -Protocol TCP -LocalPort @("1-$($LlmPort-1)", "$($LlmPort+1)-65535") -Action Block | Out-Null
    New-NetFirewallRule @common -DisplayName 'ArtexLab: UDP sperren' -Protocol UDP -Action Block | Out-Null
    New-NetFirewallRule @common -DisplayName 'ArtexLab: ICMPv4 sperren' -Protocol ICMPv4 -Action Block | Out-Null
    New-NetFirewallRule @common -DisplayName 'ArtexLab: ICMPv6 sperren' -Protocol ICMPv6 -Action Block | Out-Null
    foreach ($p in 2, 41, 47, 50, 51) {   # IGMP, IPv6-in-IPv4, GRE, ESP, AH
        New-NetFirewallRule @common -DisplayName "ArtexLab: Protokoll $p sperren" -Protocol $p -Action Block | Out-Null
    }
    New-NetFirewallRule @common -DisplayName 'ArtexLab: LLM erlauben' -Protocol TCP -LocalAddress $HostIp -LocalPort $LlmPort -RemoteAddress '10.66.0.0/24' -Action Allow | Out-Null
    Log 'Firewall-Regeln gesetzt'

    # Die VM erreicht nur den LLM-Filter auf 127.0.0.1, nie LM Studio direkt
    & netsh interface portproxy delete v4tov4 listenaddress=$HostIp listenport=$LlmPort 2>$null | Out-Null
    & netsh interface portproxy add v4tov4 listenaddress=$HostIp listenport=$LlmPort connectaddress=127.0.0.1 connectport=$FilterPort | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "netsh portproxy add: Exit $LASTEXITCODE" }

    # --- Ergebnis prüfen: nur wenn alles stimmt, gilt Phase 2 als fertig ---
    $fehler = @()
    foreach ($c in 'ms_tcpip6', 'ms_server', 'ms_msclient') {
        $b = Get-NetAdapterBinding -Name $Nic -ComponentID $c -ErrorAction SilentlyContinue
        if ($b -and $b.Enabled) { $fehler += "Bindung $c noch aktiv" }
    }
    if ((Get-NetIPInterface -InterfaceAlias $Nic -AddressFamily IPv4).Forwarding -ne 'Disabled') { $fehler += 'Weiterleitung auf der Lab-Karte aktiv' }
    # Weiterleitung gilt je Empfangskarte; auf Default Switch/WSL ist sie normal, darum dort nur protokollieren
    $fwd = Get-NetIPInterface | Where-Object Forwarding -eq 'Enabled' | ForEach-Object InterfaceAlias
    Log ("Weiterleitung aktiv auf (Info): " + ($fwd -join ', '))
    $pp = (& netsh interface portproxy show v4tov4) -join "`n"
    if ($pp -notmatch "10\.66\.0\.1\s+$LlmPort\s+127\.0\.0\.1\s+$FilterPort") { $fehler += 'portproxy fehlt' }
    $prof = Get-NetFirewallProfile
    $aus = $prof | Where-Object { -not $_.Enabled } | ForEach-Object Name
    if ($aus) { $fehler += "Firewall-Profil aus: $($aus -join ', ')" }
    $regeln = @(Get-NetFirewallRule -Group 'ArtexLab')
    if ($regeln.Count -ne 10) { $fehler += "Erwartet 10 Firewall-Regeln, gefunden $($regeln.Count)" }
    $ohneAlias = $regeln | Where-Object { ($_ | Get-NetFirewallInterfaceFilter).InterfaceAlias -ne $Nic }
    if ($ohneAlias) { $fehler += 'Regel ohne Bindung an die Lab-Karte' }

    Log ("Firewall-Profile: " + (($prof | ForEach-Object { "$($_.Name)=$($_.Enabled)/AllowInbound=$($_.AllowInboundRules)" }) -join ' '))
    Log ("Regeln: " + (($regeln | ForEach-Object { "$($_.DisplayName)[$($_.Action)]" }) -join '; '))
    Log ("portproxy: " + ($pp -replace '\s+', ' '))
    if ($fehler) { throw ("Prüfung fehlgeschlagen: " + ($fehler -join ' | ')) }
}

$ok = $false
for ($versuch = 1; $versuch -le 5 -and -not $ok; $versuch++) {
    try {
        Log "Start Phase 2, Versuch $versuch"
        Invoke-Phase2
        $ok = $true
    } catch {
        Log "FEHLER (Versuch $versuch): $($_.Exception.Message)"
        Start-Sleep -Seconds 20
    }
}
if (-not $ok) { Log 'Phase 2 NICHT fertig, Aufgabe bleibt für den nächsten Start'; exit 1 }
Unregister-ScheduledTask -TaskName 'ArtexLab-Phase2' -Confirm:$false -ErrorAction SilentlyContinue
'OK' | Set-Content -Path (Join-Path $Root 'phase2.ok') -Encoding utf8
Log 'Phase 2 fertig und geprüft, Aufgabe entfernt'
