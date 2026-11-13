# KB3: độ lệch giờ của máy này so với FW01 (nguồn NTP chung của cả lab) và nguồn w32time.
# Dùng sau khi máy resume hoặc trước khi đo. clock_check.ps1 <IP FW01 của vùng>
param([string]$Ntp)
w32tm /query /status | Select-String 'Source|Last Successful'
w32tm /stripchart /computer:$Ntp /samples:3 /dataonly
