# Xem bài Atomic của một kỹ thuật (chỉ đọc, không chạy bài nào).
#   atomic_show.ps1 T1071.001        danh sách ngắn
#   atomic_show.ps1 T1071.001 3      chi tiết bài số 3 (lệnh thật, input_arguments)
param([string]$Technique, [string]$Num = '')
Import-Module 'C:\AtomicRedTeam\invoke-atomicredteam\Invoke-AtomicRedTeam.psd1' -Force
if ($Num) { Invoke-AtomicTest $Technique -TestNumbers ([int]$Num) -ShowDetails }
else { Invoke-AtomicTest $Technique -ShowDetailsBrief }
