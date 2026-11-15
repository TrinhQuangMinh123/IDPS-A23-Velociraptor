# Buộc w32time lấy giờ từ một nguồn NTP cụ thể và tắt đồng bộ giờ của VMware Tools (Tools ghi giờ
# của host vào máy khách nên w32time bị kéo về "Local CMOS Clock", lệch vài trăm ms so với FW01).
#   time_fix.ps1 10.10.20.1      trên DC01 (IP FW01 của vùng SERVER)
#   time_fix.ps1 10.10.10.1      trên WIN-01/WIN-02 (IP FW01 của vùng USER)
param([string]$Ntp)
$ErrorActionPreference = 'Continue'
$tb = 'C:\Program Files\VMware\VMware Tools\VMwareToolboxCmd.exe'
'--- VMware Tools timesync'
if (Test-Path $tb) { "truoc: $(& $tb timesync status)"; & $tb timesync disable | Out-Null; "sau:  $(& $tb timesync status)" }
else { "khong thay $tb" }
'--- w32tm config'
w32tm /config /manualpeerlist:"$Ntp,0x8" /syncfromflags:manual /reliable:yes /update
Restart-Service w32time
Start-Sleep 3
w32tm /resync /rediscover
Start-Sleep 3
'--- w32tm /query /status'
w32tm /query /status | Select-String 'Source|Stratum|Last Successful'
'--- lech so voi nguon (am/duong giay)'
w32tm /stripchart /computer:$Ntp /samples:3 /dataonly
