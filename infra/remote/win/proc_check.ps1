# Kiem mot PID con song khong, va cac ket noi TCP toi mot IP (dung o T5.4 sau khi taskkill).
#   proc_check.ps1 <PID> [IP]
# Khong dat ten tham so la $Pid: do la bien tu dong chi doc cua PowerShell.
param([string]$ProcId = '', [string]$Ip = '')
$ErrorActionPreference = 'Continue'
if ($ProcId) {
    $p = Get-Process -Id ([int]$ProcId) -ErrorAction SilentlyContinue
    if ($p) { "PID $ProcId con song: $($p.ProcessName), start $($p.StartTime.ToString('o'))" }
    else    { "PID ${ProcId}: khong tim thay (tien trinh da dung)" }
}
if ($Ip) {
    "--- ket noi TCP toi $Ip"
    $c = Get-NetTCPConnection -RemoteAddress $Ip -ErrorAction SilentlyContinue
    if ($c) {
        $c | Select-Object LocalPort, RemoteAddress, RemotePort, State, OwningProcess,
            @{n='Proc';e={(Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName}} |
            Format-Table -AutoSize
    } else { "khong con ket noi nao toi $Ip" }
}
