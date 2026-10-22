# T1.7: ghi một giá trị VelolabProbe_<tên> vào khoá Run, dữ liệu mang T0 (giây Unix lúc ghi).
# Tham số theo vị trí (win_build.sh ps truyền mọi tham số dạng chuỗi):
#   probe_smoke.ps1 <tên> add | probe_smoke.ps1 <tên> remove
param([string]$Name = 'smoke', [string]$Action = 'add')
$key = 'HKCU\Software\Microsoft\Windows\CurrentVersion\Run'
if ($Action -eq 'remove') { reg delete $key /v "VelolabProbe_$Name" /f; exit 0 }
$t0 = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
reg add $key /v "VelolabProbe_$Name" /t REG_SZ /d "C:\Windows\notepad.exe T0=$t0" /f
"T0=$t0"
