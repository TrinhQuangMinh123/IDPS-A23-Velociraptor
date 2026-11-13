# Điều tra V3.1: sau khi ghi một giá trị Run, bản ghi Sysmon EID 13 hiện ở đâu trước: API Event Log
# (Get-WinEvent) hay nội dung file .evtx trên đĩa. Mỗi 0,5 s trong $Secs giây in: giây kể từ lúc ghi,
# API thấy chưa, file có chuỗi tên giá trị (UTF-16) chưa, kích thước và LastWriteTime của file.
#   evtx_flush_probe.ps1 <tên> <giây>
param([string]$Name = 'VelolabFlushX', [string]$Secs = '60')
$f = 'C:\Windows\System32\winevt\Logs\Microsoft-Windows-Sysmon%4Operational.evtx'
$pat = [Text.Encoding]::Unicode.GetBytes($Name)
function InFile {
    $fs = [IO.File]::Open($f, 'Open', 'Read', 'ReadWrite,Delete')
    try { $b = New-Object byte[] $fs.Length; [void]$fs.Read($b, 0, $b.Length) } finally { $fs.Close() }
    $s = [BitConverter]::ToString($b) ; $p = [BitConverter]::ToString($pat)
    return $s.Contains($p)
}
"size_MB=$([math]::Round((Get-Item $f).Length / 1MB, 1)) in_file_before=$(InFile)"
$t0 = Get-Date
reg add 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run' /v $Name /t REG_SZ /d 'x' /f | Out-Null
$api = $null; $file = $null
while (((Get-Date) - $t0).TotalSeconds -lt [int]$Secs) {
    $el = [math]::Round(((Get-Date) - $t0).TotalSeconds, 1)
    if ($null -eq $api) {
        $e = Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Sysmon/Operational'; Id=13} -MaxEvents 20 |
             Where-Object { $_.Message -match $Name }
        if ($e) { $api = $el; "API thấy sau ${el}s (RecordId $($e[0].RecordId))" }
    }
    if ($null -eq $file -and (InFile)) {
        $it = Get-Item $f
        $file = $el; "FILE có chuỗi sau ${el}s; size $($it.Length) LastWriteTimeUtc $($it.LastWriteTimeUtc.ToString('HH:mm:ss.fff'))"
    }
    if ($null -ne $api -and $null -ne $file) { break }
    Start-Sleep -Milliseconds 500
}
"ghi lúc $($t0.ToUniversalTime().ToString('HH:mm:ss.fff')) UTC; api=$api file=$file"
reg delete 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run' /v $Name /f | Out-Null
