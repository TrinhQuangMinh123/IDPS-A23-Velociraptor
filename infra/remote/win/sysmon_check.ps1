# T0.5 "Xong khi": ghi thử một giá trị vào khoá Run và mở một handle tới lsass, rồi đọc Sysmon
# EID 13 (khoá Run) và EID 10 (truy cập lsass). Xoá giá trị thử sau khi kiểm.
# sysmon-modular chỉ ghi EID 10 vào lsass với GrantedAccess 0x1010, 0x143A, 0x1FFFFF, 0x1F1FFF
# (mặt nạ của công cụ dump); Task Manager không dùng các mặt nạ đó nên không sinh sự kiện. Phép thử
# mở handle 0x1010 (QUERY_LIMITED_INFORMATION + VM_READ, như mimikatz) rồi đóng ngay, không đọc bộ nhớ.
reg add HKCU\Software\Microsoft\Windows\CurrentVersion\Run /v VelolabT05 /t REG_SZ /d C:\Windows\notepad.exe /f
Add-Type -Namespace Velolab -Name K32 -MemberDefinition @'
[DllImport("kernel32.dll", SetLastError=true)] public static extern IntPtr OpenProcess(uint a, bool i, int pid);
[DllImport("kernel32.dll")] public static extern bool CloseHandle(IntPtr h);
'@
$lsass = (Get-Process lsass).Id
$h = [Velolab.K32]::OpenProcess(0x1010, $false, $lsass)
"OpenProcess(lsass pid $lsass, 0x1010) -> handle $h"
if ($h -ne [IntPtr]::Zero) { [void][Velolab.K32]::CloseHandle($h) }
Start-Sleep 3
"--- EID 13 (KB2 chuan bi 3)"
Get-WinEvent -LogName Microsoft-Windows-Sysmon/Operational -MaxEvents 200 | Where-Object Id -eq 13 |
    Select-Object -First 3 TimeCreated, @{n='Msg';e={($_.Message -split "`n" | Select-String 'TargetObject').ToString().Trim()}} | Format-List
"--- EID 10 lsass (KB11 chuan bi 1)"
Get-WinEvent -LogName Microsoft-Windows-Sysmon/Operational -MaxEvents 500 | Where-Object Id -eq 10 |
    Where-Object { $_.Message -match 'lsass' } | Select-Object -First 3 TimeCreated,
    @{n='Src';e={($_.Message -split "`n" | Select-String 'SourceImage').ToString().Trim()}} | Format-List
"--- dem theo EID"
Get-WinEvent -LogName Microsoft-Windows-Sysmon/Operational -MaxEvents 2000 | Group-Object Id |
    Sort-Object {[int]$_.Name} | Format-Table Name, Count -AutoSize
reg delete HKCU\Software\Microsoft\Windows\CurrentVersion\Run /v VelolabT05 /f
