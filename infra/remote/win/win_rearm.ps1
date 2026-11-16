# Gia han ky dung thu (Windows Server Evaluation): slmgr /rearm dat lai dong ho an han cua ban
# TIMEBASED_EVAL. Phai khoi dong lai may thi trang thai moi doi. Doc truoc/sau de thay khac biet.
#   win_rearm.ps1          chi doc trang thai
#   win_rearm.ps1 rearm    chay slmgr /rearm (khong khoi dong lai, goi ben ngoai tu lo)
param([string]$Action = 'status')
$ErrorActionPreference = 'Continue'
function Show-Lic {
    Get-CimInstance SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL" |
        Select-Object Name, LicenseStatus, @{n='GracePeriodPhut';e={$_.GracePeriodRemaining}},
            @{n='ConLai_ngay';e={[math]::Round($_.GracePeriodRemaining/1440,1)}} | Format-List
    cscript //nologo C:\Windows\System32\slmgr.vbs /dli 2>&1 | Select-String 'License Status|Notification Reason|Remaining'
}
'--- truoc'
Show-Lic
if ($Action -eq 'rearm') {
    '--- slmgr /rearm'
    cscript //nologo C:\Windows\System32\slmgr.vbs /rearm 2>&1
    '--- so lan rearm con lai (RemainingWindowsRearmCount)'
    (Get-CimInstance SoftwareLicensingService).RemainingWindowsRearmCount
    '--- sau (chi doi han sau khi khoi dong lai)'
    Show-Lic
}
