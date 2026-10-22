# T0.5: cài Sysmon64 với cấu hình đã chép vào C:\Velolab (cài rồi thì nạp lại cấu hình).
$ErrorActionPreference = 'Continue'   # Sysmon in banner ra stderr
$exe = 'C:\Velolab\Sysmon64.exe'; $cfg = 'C:\Velolab\sysmonconfig.xml'
if (Get-Service Sysmon64 -ErrorAction SilentlyContinue) { & $exe -c $cfg } else { & $exe -accepteula -i $cfg }
Get-Service Sysmon64 | Format-Table Name, Status -AutoSize
& $exe -c | Select-String -Pattern 'Config file|Schema version|Hashing'
