# ArtexLab Phase 3 (ohne Admin, als Mitglied von Hyper-V-Administratoren): VM "artex-lab" bauen.
# Voraussetzung: Phase 2 ist gelaufen (Switch ArtexLab), disk.raw liegt in D:\Dev\ARTEX\data\ArtexLab\vm, SSH-Schlüssel in D:\Dev\ARTEX\data\ArtexLab\ssh.
# Die VM bekommt zwei Karten: "setup" am Default Switch (Internet, nur zum Einrichten) und "lab" am internen Switch.
param(
    [string]$Lab = 'D:\Dev\ARTEX\data\ArtexLab',
    [string]$VmName = 'artex-lab',
    [int]$Cpu = 8,
    [long]$RamBytes = 16GB,
    [long]$DiskBytes = 150GB
)
$ErrorActionPreference = 'Stop'
$VmDir   = Join-Path $Lab 'vm'
$Raw     = Join-Path $VmDir 'disk.raw'
$Vhd     = Join-Path $VmDir 'disk.vhd'
$Vhdx    = Join-Path $VmDir "$VmName.vhdx"
$SeedDir = Join-Path $VmDir 'seed'
$SeedIso = Join-Path $VmDir 'seed.iso'
$PubKey  = (Get-Content (Join-Path $Lab 'ssh\id_ed25519.pub') -Raw).Trim()
$MacSetup = '00155D660001'
$MacLab   = '00155D660010'

if (Get-VM -Name $VmName -ErrorAction SilentlyContinue) { throw "VM $VmName existiert schon" }
if (-not (Get-VMSwitch -Name 'ArtexLab' -ErrorAction SilentlyContinue)) { throw 'Switch ArtexLab fehlt (Phase 2 nicht gelaufen)' }
$defSw = Get-VMSwitch | Where-Object { $_.Id -eq 'c08cb7b8-9b3c-408e-8e30-5e16a3aeb444' }
if (-not $defSw) { $defSw = Get-VMSwitch | Where-Object Name -match 'Default' | Select-Object -First 1 }
if (-not $defSw) { throw 'Default Switch nicht gefunden' }

# 1) Rohabbild -> feste VHD: 512-Byte-Footer anhängen (VHD-Spezifikation), dann -> dynamische VHDX
function Add-VhdFooter([string]$Src, [string]$Dst) {
    Copy-Item $Src $Dst -Force
    $size = (Get-Item $Dst).Length
    if ($size % 512) { throw 'Rohabbild ist kein Vielfaches von 512' }
    # CHS-Geometrie nach Spezifikation
    $sectors = [math]::Min([long]($size / 512), 65535L * 16 * 255)
    if ($sectors -ge 65535L * 16 * 63) { $spt = 255; $heads = 16; $cth = [long][math]::Floor($sectors / $spt) }
    else {
        $spt = 17; $cth = [long][math]::Floor($sectors / $spt); $heads = [math]::Max([long][math]::Floor(($cth + 1023) / 1024), 4)
        if ($cth -ge $heads * 1024 -or $heads -gt 16) { $spt = 31; $heads = 16; $cth = [long][math]::Floor($sectors / $spt) }
        if ($cth -ge $heads * 1024) { $spt = 63; $heads = 16; $cth = [long][math]::Floor($sectors / $spt) }
    }
    $cyl = [long][math]::Floor($cth / $heads)
    $f = New-Object byte[] 512
    function Put([int]$off, [byte[]]$b) { [Array]::Copy($b, 0, $f, $off, $b.Length) }
    function BE([long]$v, [int]$n) { $b = [BitConverter]::GetBytes($v); [Array]::Reverse($b); [byte[]]$b[(8 - $n)..7] }
    Put 0  ([Text.Encoding]::ASCII.GetBytes('conectix'))
    Put 8  (BE 2 4)                     # Features
    Put 12 (BE 0x00010000 4)            # Version
    Put 16 ([byte[]](0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF,0xFF))  # Data offset (fest)
    Put 24 (BE ([long]((Get-Date).ToUniversalTime() - [datetime]'2000-01-01').TotalSeconds) 4)
    Put 28 ([Text.Encoding]::ASCII.GetBytes('alab'))
    Put 32 (BE 0x00010000 4)
    Put 36 ([Text.Encoding]::ASCII.GetBytes('Wi2k'))
    Put 40 (BE $size 8)                 # Original size
    Put 48 (BE $size 8)                 # Current size
    Put 56 (BE $cyl 2); $f[58] = [byte]$heads; $f[59] = [byte]$spt
    Put 60 (BE 2 4)                     # Disk type: fixed
    Put 68 ([guid]::NewGuid().ToByteArray())
    $sum = 0L; foreach ($x in $f) { $sum += $x }
    Put 64 (BE ((-bnot $sum) -band 0xFFFFFFFFL) 4)
    $fs = [IO.File]::Open($Dst, 'Append'); try { $fs.Write($f, 0, 512) } finally { $fs.Close() }
}
if (-not (Test-Path $Vhdx)) {
    Add-VhdFooter $Raw $Vhd
    Convert-VHD -Path $Vhd -DestinationPath $Vhdx -VHDType Dynamic
    Remove-Item $Vhd
    Resize-VHD -Path $Vhdx -SizeBytes $DiskBytes
}

# 2) cloud-init-Seed (NoCloud, Datenträgername cidata)
New-Item -ItemType Directory -Force -Path $SeedDir | Out-Null
$utf8 = New-Object Text.UTF8Encoding($false)
[IO.File]::WriteAllText((Join-Path $SeedDir 'meta-data'), "instance-id: $VmName-1`nlocal-hostname: $VmName`n", $utf8)
[IO.File]::WriteAllText((Join-Path $SeedDir 'network-config'), @"
version: 2
ethernets:
  setup:
    match: { macaddress: "00:15:5d:66:00:01" }
    set-name: setup0
    dhcp4: true
  lab:
    match: { macaddress: "00:15:5d:66:00:10" }
    set-name: lab0
    dhcp4: false
    addresses: [10.66.0.10/24]
"@.Replace("`r`n", "`n"), $utf8)
[IO.File]::WriteAllText((Join-Path $SeedDir 'user-data'), @"
#cloud-config
hostname: $VmName
disable_root: true
ssh_pwauth: false
users:
  - name: lab
    shell: /bin/bash
    lock_passwd: true
    sudo: "ALL=(ALL) NOPASSWD:ALL"
    groups: [sudo]
    ssh_authorized_keys: ["$PubKey"]
package_update: true
packages: [docker.io, docker-compose, docker-buildx, git, curl, jq, ca-certificates, nmap]
runcmd:
  - [sh, -c, "apt-get -y purge hyperv-daemons || true"]
  - [usermod, -aG, docker, lab]
  - [systemctl, enable, --now, docker]
"@.Replace("`r`n", "`n"), $utf8)

Add-Type -TypeDefinition @'
using System; using System.IO; using System.Runtime.InteropServices; using System.Runtime.InteropServices.ComTypes;
public static class IsoWriter {
  public static void Save(object stream, string path) {
    IStream s = (IStream)stream; byte[] buf = new byte[65536]; IntPtr pRead = Marshal.AllocHGlobal(4);
    try { using (FileStream fs = File.Create(path)) { while (true) { s.Read(buf, buf.Length, pRead);
      int n = Marshal.ReadInt32(pRead); if (n <= 0) break; fs.Write(buf, 0, n); } } }
    finally { Marshal.FreeHGlobal(pRead); } } }
'@
$img = New-Object -ComObject IMAPI2FS.MsftFileSystemImage
$img.FileSystemsToCreate = 3   # ISO9660 + Joliet
$img.VolumeName = 'cidata'
$img.Root.AddTree($SeedDir, $false)
[IsoWriter]::Save($img.CreateResultImage().ImageStream, $SeedIso)

# 3) VM anlegen
New-VM -Name $VmName -Generation 2 -MemoryStartupBytes $RamBytes -VHDPath $Vhdx -SwitchName $defSw.Name -Path $VmDir | Out-Null
Set-VM -Name $VmName -ProcessorCount $Cpu -StaticMemory -AutomaticCheckpointsEnabled $false -CheckpointType Standard `
       -AutomaticStartAction Nothing -AutomaticStopAction ShutDown
Set-VMFirmware -VMName $VmName -SecureBootTemplate MicrosoftUEFICertificateAuthority
Get-VMNetworkAdapter -VMName $VmName | Rename-VMNetworkAdapter -NewName 'setup'
Set-VMNetworkAdapter -VMName $VmName -Name 'setup' -StaticMacAddress $MacSetup
Add-VMNetworkAdapter -VMName $VmName -Name 'lab' -SwitchName 'ArtexLab' -StaticMacAddress $MacLab
Set-VMNetworkAdapter -VMName $VmName -Name 'lab' -MacAddressSpoofing Off -RouterGuard On -DhcpGuard On
# Zweite, vom Host-Firewall unabhängige Schicht am Switch-Port (Richtung aus Sicht der VM):
# alles sperren; erlaubt nur VM -> Host TCP 1234 (LLM) und Host -> VM SSH (22) und Panel (8787), jeweils zustandsbehaftet
$acl = @{ VMName = $VmName; VMNetworkAdapterName = 'lab' }
Add-VMNetworkAdapterExtendedAcl @acl -Action Deny  -Direction Outbound -Weight 1
Add-VMNetworkAdapterExtendedAcl @acl -Action Deny  -Direction Inbound  -Weight 1
Add-VMNetworkAdapterExtendedAcl @acl -Action Allow -Direction Outbound -RemoteIPAddress 10.66.0.1 -Protocol TCP -RemotePort 1234 -Stateful $true -Weight 10
Add-VMNetworkAdapterExtendedAcl @acl -Action Allow -Direction Inbound  -RemoteIPAddress 10.66.0.1 -Protocol TCP -LocalPort 22   -Stateful $true -Weight 11
Add-VMNetworkAdapterExtendedAcl @acl -Action Allow -Direction Inbound  -RemoteIPAddress 10.66.0.1 -Protocol TCP -LocalPort 8787 -Stateful $true -Weight 12
# Keine Tunnel zum Host: Gastdienst (Dateikopie), Schlüssel-Wert-Austausch und VSS aus (IDs sprachunabhängig)
$off = '6C09BB55-D683-4DA0-8931-C9BF705F6480', '2A34B1C2-FD73-4043-8A5B-DD2159BC743F', '5CED1297-4598-4915-A5FC-AD21BB4D02A4'
Get-VMIntegrationService -VMName $VmName | Where-Object { $id = $_.Id; [bool]($off | Where-Object { $id -match $_ }) } | Disable-VMIntegrationService
Add-VMDvdDrive -VMName $VmName -Path $SeedIso
Set-VMFirmware -VMName $VmName -FirstBootDevice (Get-VMHardDiskDrive -VMName $VmName)
Start-VM -Name $VmName
"VM $VmName gestartet"
