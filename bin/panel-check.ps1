# panel-check.ps1 : in Windows, save the ACPI table DSDT and show the panel timings in it. Changes nothing.
# Start: powershell -ExecutionPolicy Bypass -File panel-check.ps1
$k = Get-ChildItem 'HKLM:\HARDWARE\ACPI\DSDT' -Recurse | Where-Object { $_.Property -contains '00000000' } | Select-Object -First 1
if (-not $k) { 'DSDT not found in the registry'; exit 1 }
$b = $k.GetValue('00000000'); [IO.File]::WriteAllBytes("$PWD\dsdt.bin", $b); "saved $PWD\dsdt.bin, $($b.Length) bytes"
$t = [Text.Encoding]::GetEncoding(28591).GetString($b); $i = $t.IndexOf('<?xml')
if ($i -lt 0) { 'NO PANEL DESCRIPTION in this table'; exit 1 }
$x = $t.Substring($i, $t.IndexOf([char]0, $i) - $i); $want = [ordered]@{ HorizontalActive=2880; HorizontalFrontPorch=48; HorizontalSyncPulse=32; HorizontalBackPorch=80; VerticalActive=1920; VerticalFrontPorch=3; VerticalSyncPulse=10; VerticalBackPorch=31 }
$same = $true
foreach ($n in $want.Keys) { $v = if ($x -match "<$n>\s*(\d+)\s*</$n>") { [int]$Matches[1] } else { -1 }; if ($v -ne $want[$n]) { $same = $false }; '{0,-22} yours {1,6}  here {2,6}' -f $n, $v, $want[$n] }
if ($same) { 'SAME TIMINGS as the known panel.' } else { 'DIFFERENT TIMINGS: another panel, see docs/panel.md' }
