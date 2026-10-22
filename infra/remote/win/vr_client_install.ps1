# T1.2: cài client Velociraptor từ MSI do server repack (cấu hình đã nhúng sẵn trong MSI).
param([string]$Msi = 'C:\Velolab\velolab-client-v0.77.3.msi')
$p = Start-Process msiexec.exe -ArgumentList "/i `"$Msi`" /qn /l*v C:\Velolab\vr_client_msi.log" -Wait -PassThru
"msiexec exit code: $($p.ExitCode)"
Start-Sleep 10
Get-Service | Where-Object { $_.Name -match 'velo' -or $_.DisplayName -match 'velo' } |
    Format-Table Name, DisplayName, Status, StartType -AutoSize
Get-NetTCPConnection -RemotePort 8000 -ErrorAction SilentlyContinue |
    Format-Table LocalAddress, RemoteAddress, RemotePort, State, OwningProcess -AutoSize
