# KB3: ghi giá trị Velolab<Prefix>_<i> vào khoá Run, dữ liệu mang T0ms (mili giây Unix lúc ghi).
# Chạy qua vmrun nên HKCU là HKU\.DEFAULT. Tham số theo vị trí (win_build.sh ps truyền dạng chuỗi):
#   probe_kb3.ps1 Probe 10 30    VelolabProbe_1..10, cách nhau 30 giây (phần 3a)
#   probe_kb3.ps1 Burst 500 0    VelolabBurst_1..500 liền nhau (phần 3b)
#   probe_kb3.ps1 clean          xoá mọi giá trị Velolab* (dọn dẹp)
param([string]$Prefix = 'Probe', [string]$Count = '10', [string]$Interval = '30')
$key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
if ($Prefix -eq 'clean') {
    Get-Item $key | Select-Object -ExpandProperty Property | Where-Object { $_ -like 'Velolab*' } |
        ForEach-Object { Remove-ItemProperty -Path $key -Name $_ }
    $left = @(Get-Item $key | Select-Object -ExpandProperty Property | Where-Object { $_ -like 'Velolab*' })
    "Velolab* left: $($left.Count)"
    exit 0
}
"start_ms=$([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())"
1..[int]$Count | ForEach-Object {
    $t0 = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    reg add 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run' /v "Velolab$($Prefix)_$_" /t REG_SZ /d "C:\Velolab\probe.exe T0ms=$t0" /f | Out-Null
    if ([int]$Interval -gt 0) {
        "Velolab$($Prefix)_$_ T0ms=$t0"
        if ($_ -lt [int]$Count) { Start-Sleep -Seconds ([int]$Interval) }
    }
}
"end_ms=$([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds())"
