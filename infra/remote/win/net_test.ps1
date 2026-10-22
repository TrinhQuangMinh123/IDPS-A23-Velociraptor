# T4.6: kiểm một cổng TCP từ máy này (trước, trong và sau cách ly). net_test.ps1 <IP> <cổng>
param([string]$Ip, [string]$Port = '445')
Test-NetConnection $Ip -Port ([int]$Port) -WarningAction SilentlyContinue |
    Format-List ComputerName, RemotePort, TcpTestSucceeded
