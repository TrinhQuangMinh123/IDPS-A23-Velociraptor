# T0.6: đổi IP tĩnh và tên máy của bản nhân bản (chưa join domain), khởi động lại sau 15 giây.
param([string]$IP, [int]$Prefix, [string]$Gw, [string]$Dns, [string]$NewName)
$ErrorActionPreference = 'Stop'
$nic = Get-NetAdapter -Physical | Select-Object -First 1
Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 | Remove-NetIPAddress -Confirm:$false
Remove-NetRoute -InterfaceIndex $nic.ifIndex -DestinationPrefix 0.0.0.0/0 -Confirm:$false -ErrorAction SilentlyContinue
New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress $IP -PrefixLength $Prefix -DefaultGateway $Gw | Out-Null
Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses $Dns
Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 | Format-Table IPAddress, PrefixLength -AutoSize
if ($NewName -ne $env:COMPUTERNAME) { Rename-Computer -NewName $NewName -Force }
shutdown /r /t 15 /c "velolab: doi IP, ten may"
