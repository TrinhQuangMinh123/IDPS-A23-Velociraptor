# Chạy một lần ở lần đăng nhập đầu (FirstLogonCommands của autounattend), quyền admin.
# Tham số từng máy nằm trong velolab-params.ps1 cùng ISO (win_build.sh iso sinh ra).
New-Item -ItemType Directory C:\Velolab -Force | Out-Null
Start-Transcript C:\Velolab\firstlogon.log
. "$PSScriptRoot\velolab-params.ps1"

# vmrun dùng Administrator (không bị UAC lọc quyền) để chạy lệnh trong máy
net user Administrator /active:yes

# IP tĩnh: các vùng trong không có DHCP
$nic = Get-NetAdapter -Physical | Select-Object -First 1
Set-NetIPInterface -InterfaceIndex $nic.ifIndex -Dhcp Disabled
Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress $IP -PrefixLength $Prefix -DefaultGateway $Gw
Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses $Dns

# Windows Update không tự tải bản vá giữa lúc đo (cập nhật Defender vẫn chạy được bằng Update-MpSignature)
reg add HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU /v NoAutoUpdate /t REG_DWORD /d 1 /f

# VMware Tools: ổ CD có VMwareToolsUpgrader.exe (ISO Windows cũng có setup.exe nên không dò theo tên đó)
$cd = Get-Volume | Where-Object { $_.DriveType -eq 'CD-ROM' -and $_.DriveLetter -and
        (Test-Path "$($_.DriveLetter):\VMwareToolsUpgrader.exe") } | Select-Object -First 1
if ($cd) {
    Start-Process "$($cd.DriveLetter):\setup.exe" -ArgumentList '/S /v "/qn REBOOT=R"' -Wait
} else { Write-Output 'Khong thay o CD VMware Tools' }
Stop-Transcript
Restart-Computer -Force
