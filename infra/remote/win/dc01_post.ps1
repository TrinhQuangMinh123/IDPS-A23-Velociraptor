# T0.4 (DC01, lần 2, sau khi khởi động lại): chuyển tiếp DNS ra ngoài, lấy giờ từ FW01.
param([string]$FwIp, [string]$Forwarder)
$ErrorActionPreference = 'Stop'
Set-DnsServerForwarder -IPAddress $Forwarder
w32tm /config /manualpeerlist:"$FwIp,0x8" /syncfromflags:manual /reliable:yes /update
Restart-Service w32time
Start-Sleep 3
w32tm /resync /force
Start-Sleep 5
"--- w32tm /query /status"
w32tm /query /status
"--- domain"
Get-ADDomain | Format-List DNSRoot, NetBIOSName, PDCEmulator
"--- DNS ra ngoai qua forwarder"
Resolve-DnsName raw.githubusercontent.com -Type A -DnsOnly | Select-Object -First 1 Name, IPAddress | Format-Table -AutoSize
