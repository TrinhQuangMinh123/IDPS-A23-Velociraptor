# T0.4, T0.6 "Xong khi": tên máy, domain, nguồn giờ (máy thành viên lấy giờ theo domain từ DC01).
w32tm /resync | Out-Null
Start-Sleep 3
(Get-CimInstance Win32_ComputerSystem) | Format-List Name, Domain, PartOfDomain
w32tm /query /status
