# Probe für die Lab-Skripte (ohne Hyper-V lauffähig): Syntax, BOM, VHD-Footer, shellcheck. Exit = Anzahl Fehler.
$ErrorActionPreference = 'Stop'
$lab = Split-Path $PSScriptRoot -Parent
$fehler = 0
function Melde($ok, $text) { if ($ok) { "ok     $text" } else { "FEHLER $text"; $script:fehler++ } }

foreach ($f in Get-ChildItem $lab -Filter *.ps1) {
    $e = $null; [void][Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$e)
    Melde ($e.Count -eq 0) "$($f.Name): Syntax ($($e.Count) Fehler)"
    $bytes = [IO.File]::ReadAllBytes($f.FullName)
    $nonAscii = [bool]($bytes | Where-Object { $_ -gt 127 } | Select-Object -First 1)
    $bom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    Melde (-not $nonAscii -or $bom) "$($f.Name): UTF-8 mit BOM"
}

# VHD-Footer an einer leeren Datei von 3 GiB (wie das Debian-Abbild)
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $lab '03-vm-bauen.ps1'), [ref]$null, [ref]$null)
$fn = $ast.Find({ $args[0] -is [Management.Automation.Language.FunctionDefinitionAst] -and $args[0].Name -eq 'Add-VhdFooter' }, $true)
. ([scriptblock]::Create($fn.Extent.Text))
$d = Join-Path $env:TEMP ('artexlab-probe-' + [guid]::NewGuid())
New-Item -ItemType Directory $d | Out-Null
try {
    $src = Join-Path $d 'x.raw'; $fs = [IO.File]::Create($src); $fs.SetLength(3221225472); $fs.Close()
    Add-VhdFooter $src (Join-Path $d 'x.vhd')
    $fs = [IO.File]::OpenRead((Join-Path $d 'x.vhd')); [void]$fs.Seek(-512, 'End'); $b = New-Object byte[] 512; [void]$fs.Read($b, 0, 512); $len = $fs.Length; $fs.Close()
    Melde ($len -eq 3221225472 + 512) 'VHD: Länge = Abbild + 512'
    Melde ([Text.Encoding]::ASCII.GetString($b, 0, 8) -eq 'conectix') 'VHD: Cookie'
    $sz = $b[48..55]; [Array]::Reverse($sz); Melde ([BitConverter]::ToInt64($sz, 0) -eq 3221225472) 'VHD: Grösse'
    $c = $b[64..67]; [Array]::Reverse($c); $stored = [BitConverter]::ToUInt32($c, 0)
    $sum = 0L; for ($i = 0; $i -lt 512; $i++) { if ($i -lt 64 -or $i -gt 67) { $sum += $b[$i] } }
    Melde ($stored -eq ((-bnot $sum) -band 0xFFFFFFFFL)) 'VHD: Prüfsumme'
    $cyl = $b[56..57]; [Array]::Reverse($cyl)
    Melde ("$([BitConverter]::ToUInt16($cyl, 0))/$($b[58])/$($b[59])" -eq '6241/16/63') 'VHD: CHS 6241/16/63'
    Melde ($b[63] -eq 2) 'VHD: Typ fest'
} finally { Remove-Item -Recurse -Force $d }

if (Get-Command shellcheck -ErrorAction SilentlyContinue) {
    foreach ($f in Get-ChildItem $lab -Filter *.sh -Recurse) { & shellcheck $f.FullName; Melde ($LASTEXITCODE -eq 0) "$($f.Name): shellcheck" }
} else { 'hinweis shellcheck fehlt' }
"ERGEBNIS: $fehler Fehler"
exit $fehler
