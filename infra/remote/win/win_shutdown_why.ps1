# Vi sao may Windows tu tat: trang thai ban quyen va cac lan tat gan nhat trong log System.
$ErrorActionPreference = 'Continue'
'--- ban quyen (LicenseStatus: 1=da kich hoat, 2=an han OOB, 5=thong bao/het han)'
Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL" |
    Select-Object Name, Description, LicenseStatus, LicenseStatusReason,
        @{n='GracePeriodPhut';e={$_.GracePeriodRemaining}},
        @{n='EvalConLai_ngay';e={[math]::Round($_.GracePeriodRemaining/1440,1)}} | Format-List
'--- slmgr /dli (xem dong Notification/Timebased)'
cscript //nologo C:\Windows\System32\slmgr.vbs /dli 2>&1 | Select-Object -First 20
'--- 10 lan tat may gan nhat (1074 = ai ra lenh, 6008 = tat dot ngot, 41 = mat dien)'
Get-WinEvent -FilterHashtable @{LogName='System'; Id=1074,1073,6006,6008,41,109} -MaxEvents 10 -ErrorAction SilentlyContinue |
    Select-Object TimeCreated, Id, ProviderName, @{n='Msg';e={($_.Message -split "`n")[0..2] -join ' | '}} | Format-List
'--- su kien ve giay phep/kich hoat'
Get-WinEvent -FilterHashtable @{LogName='Application'; ProviderName='Microsoft-Windows-Security-SPP'} -MaxEvents 5 -ErrorAction SilentlyContinue |
    Select-Object TimeCreated, Id, @{n='Msg';e={($_.Message -split "`n")[0]}} | Format-List
'--- gio hien tai va uptime'
"now=$((Get-Date).ToString('o'))"
"boot=$((Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToString('o'))"
