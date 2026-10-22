# KB2: chạy Atomic T1547.001 trên WIN-01. Qua vmrun nên HKCU là HKU\.DEFAULT.
#   atomic_kb2.ps1 list            -ShowDetailsBrief, để chọn số thứ tự test "Reg Key Run"
#   atomic_kb2.ps1 run <số>        in T0 (giây Unix có mili giây) rồi chạy test
#   atomic_kb2.ps1 cleanup <số>    -Cleanup
param([string]$Action = 'list', [string]$Num = '')
Import-Module 'C:\AtomicRedTeam\invoke-atomicredteam\Invoke-AtomicRedTeam.psd1' -Force
switch ($Action) {
    'list'    { Invoke-AtomicTest T1547.001 -ShowDetailsBrief }
    'run'     { "T0=$([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() / 1000)"
                Invoke-AtomicTest T1547.001 -TestNumbers ([int]$Num) }
    'cleanup' { Invoke-AtomicTest T1547.001 -TestNumbers ([int]$Num) -Cleanup }
}
'--- giá trị trong khoá Run'
Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' |
    Select-Object * -ExcludeProperty PS* | Format-List
