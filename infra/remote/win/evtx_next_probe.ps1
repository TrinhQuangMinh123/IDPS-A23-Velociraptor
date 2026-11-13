# Điều tra V3.1 (lần 2): bản ghi X hiện trong file .evtx theo đồng hồ riêng của Windows (~30 s)
# hay hiện khi có bản ghi kế tiếp được ghi. Ghi X; nếu $NextAt > 0 thì ghi thêm Y sau $NextAt giây.
# Mỗi 0,5 s kiểm nội dung file có tên X (UTF-16) chưa, tối đa $Secs giây.
#   evtx_next_probe.ps1 <tên> <NextAt giây, 0 = không ghi Y> <Secs>
param([string]$Name = 'VelolabNextX', [string]$NextAt = '0', [string]$Secs = '45')
$f = 'C:\Windows\System32\winevt\Logs\Microsoft-Windows-Sysmon%4Operational.evtx'
$pat = [BitConverter]::ToString([Text.Encoding]::Unicode.GetBytes($Name))
$run = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run'
function InFile {
    $fs = [IO.File]::Open($f, 'Open', 'Read', 'ReadWrite,Delete')
    try { $b = New-Object byte[] $fs.Length; [void]$fs.Read($b, 0, $b.Length) } finally { $fs.Close() }
    return [BitConverter]::ToString($b).Contains($pat)
}
$t0 = Get-Date
reg add $run /v $Name /t REG_SZ /d 'x' /f | Out-Null
$y = $false; $file = $null
while (((Get-Date) - $t0).TotalSeconds -lt [int]$Secs) {
    $el = [math]::Round(((Get-Date) - $t0).TotalSeconds, 1)
    if (-not $y -and [int]$NextAt -gt 0 -and $el -ge [int]$NextAt) {
        reg add $run /v "${Name}_Y" /t REG_SZ /d 'y' /f | Out-Null; $y = $true; "ghi Y lúc ${el}s"
    }
    if (InFile) { $file = $el; break }
    Start-Sleep -Milliseconds 500
}
"X ghi lúc $($t0.ToUniversalTime().ToString('HH:mm:ss.fff')) UTC; NextAt=$NextAt; X có trong file sau ${file}s; LastWriteTimeUtc $((Get-Item $f).LastWriteTimeUtc.ToString('HH:mm:ss.fff'))"
reg delete $run /v $Name /f 2>$null | Out-Null
if ($y) { reg delete $run /v "${Name}_Y" /f | Out-Null }
