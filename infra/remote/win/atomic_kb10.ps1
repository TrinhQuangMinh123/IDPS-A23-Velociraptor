# KB10: từ WIN-01 mở kết nối ra C2 giả (Kali). Sysmon-modular ghi EID 3 cho powershell.exe (nằm
# trong include list "Shells and Terminals") nên mọi kết nối bằng powershell đều vào Sysmon EID 3,
# bất kể cổng. Dùng powershell mở TCP thẳng (không phải tool bị Defender chặn) để thử đúng luật
# egress của FW01 và đường phát hiện EID 3.
#   atomic_kb10.ps1 knock <IP> <cong>    gui SYN co timeout 6s; in connected True/False (luot 4444)
#   atomic_kb10.ps1 hold  <IP> <cong>    mo & GIU ket noi nen bang powershell.exe; in PID (luot 443)
#   atomic_kb10.ps1 conn  <IP>           liet ke ket noi TCP hien co toi IP (tu kiem)
#   atomic_kb10.ps1 kill  [IP]           dung tien trinh hold con lai, in ket noi con lai
#   atomic_kb10.ps1 beacon <IP> <cong>   (tuy chon) bai Atomic T1071.001-1; Defender hay chan -> ghi nhan
param([string]$Action = 'conn', [string]$Ip = '', [string]$Port = '')
$ErrorActionPreference = 'Continue'
$holdPs1 = 'C:\Velolab\run\kb10_hold.ps1'

function Show-T0 { "T0=$([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() / 1000)" }
function Show-Conn([string]$a) {
    if (-not $a) { return }
    $c = Get-NetTCPConnection -RemoteAddress $a -ErrorAction SilentlyContinue
    if ($c) {
        $c | Select-Object LocalAddress, LocalPort, RemoteAddress, RemotePort, State, OwningProcess,
            @{n='Proc';e={(Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName}} |
            Format-Table -AutoSize
    } else { "khong co ket noi TCP nao toi $a" }
}

switch ($Action) {
    'knock' {
        if (-not $Ip -or -not $Port) { throw 'Thieu IP hoac cong' }
        Show-T0
        "dich=${Ip}:${Port}"
        $c = New-Object System.Net.Sockets.TcpClient
        $iar = $c.BeginConnect($Ip, [int]$Port, $null, $null)
        $ok = $iar.AsyncWaitHandle.WaitOne([TimeSpan]::FromSeconds(6))
        if ($ok -and $c.Connected) {
            "connected=True (FW01 cho qua, Kali nhan ket noi)"
            try { $c.EndConnect($iar) } catch {}
        } else {
            "connected=False (het 6s khong bat tay duoc -> FW01 chan hoac khong ai nghe)"
        }
        $c.Close()
        '--- ket noi TCP toi dich ngay sau knock'
        Show-Conn $Ip
    }
    'hold' {
        if (-not $Ip -or -not $Port) { throw 'Thieu IP hoac cong' }
        # Mo ket noi va giu 600s o mot tien trinh powershell.exe rieng, de hunt netstat thay ket noi
        # dang ACTIVE va de taskkill dung tien trinh do o buoc phan ung.
        @"
`$c = New-Object System.Net.Sockets.TcpClient
try { `$c.Connect('$Ip', $Port); "connected=`$(`$c.Connected)" | Out-File -Encoding utf8 'C:\Velolab\run\kb10_hold.out' }
catch { "connect_loi=`$(`$_.Exception.Message)" | Out-File -Encoding utf8 'C:\Velolab\run\kb10_hold.out'; exit 1 }
Start-Sleep 600
`$c.Close()
"@ | Set-Content -Encoding UTF8 $holdPs1
        Show-T0
        "dich=${Ip}:${Port}"
        $p = Start-Process powershell -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',$holdPs1 `
                -PassThru -WindowStyle Hidden
        "PID=$($p.Id)"
        Start-Sleep 8
        "tien trinh hold con song: $(if (Get-Process -Id $p.Id -ErrorAction SilentlyContinue) {'co'} else {'KHONG (ket noi that bai hoac bi dong)'})"
        Get-Content 'C:\Velolab\run\kb10_hold.out' -ErrorAction SilentlyContinue
        '--- ket noi TCP toi dich sau 8s'
        Show-Conn $Ip
    }
    'conn' { Show-Conn $Ip }
    'kill' {
        Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
            Where-Object { $_.CommandLine -match 'kb10_hold' } | ForEach-Object {
                "stop PID $($_.ProcessId)"; Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
        Remove-Item $holdPs1, 'C:\Velolab\run\kb10_hold.out' -ErrorAction SilentlyContinue
        Start-Sleep 2
        Show-Conn $Ip
    }
    'beacon' {
        if (-not $Ip -or -not $Port) { throw 'Thieu IP hoac cong' }
        Import-Module 'C:\AtomicRedTeam\invoke-atomicredteam\Invoke-AtomicRedTeam.psd1' -Force
        Show-T0
        "URL=http://${Ip}:${Port}/"
        Invoke-AtomicTest T1071.001 -TestNumbers 1 -InputArgs @{ domain = "http://${Ip}:${Port}/" }
        '--- Defender phat hien 5 phut qua'
        Get-MpThreatDetection -ErrorAction SilentlyContinue |
            Where-Object { $_.InitialDetectionTime -gt (Get-Date).AddMinutes(-5) } |
            Select-Object -First 3 InitialDetectionTime, ThreatID | Format-List
    }
    default { "Action '$Action' khong co" }
}
