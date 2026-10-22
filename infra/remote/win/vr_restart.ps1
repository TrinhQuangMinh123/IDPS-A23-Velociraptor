# KB3: khởi động lại client Velociraptor để nhận event table mới, in trạng thái service và kết nối 8000.
Restart-Service Velociraptor
Start-Sleep 10
Get-Service Velociraptor | Format-Table Name, Status -AutoSize
Get-NetTCPConnection -RemotePort 8000 -State Established -ErrorAction SilentlyContinue |
    Format-Table LocalAddress, RemoteAddress, RemotePort, State -AutoSize
