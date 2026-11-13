# Không cho Windows tự ngủ: WIN-01 từng tự xin S1 lúc đang đo KB3 và VMware suspend cả máy ảo
# (vmware.log: "PIIX4: PM Suspending... (to S1)"). In cả ba thiết lập trước và sau khi đổi, vì
# bản cũ chỉ in STANDBYIDLE nên T3.9 không chứng minh được gì (evidence/KB3/T3.9-nosleep-FIX.txt).
function Show-Sleep {
    $s = (powercfg /query SCHEME_CURRENT SUB_SLEEP STANDBYIDLE  | Select-String 'Current AC').ToString().Trim()
    $h = (powercfg /query SCHEME_CURRENT SUB_SLEEP HIBERNATEIDLE | Select-String 'Current AC').ToString().Trim()
    $v = (powercfg /query SCHEME_CURRENT SUB_VIDEO VIDEOIDLE     | Select-String 'Current AC').ToString().Trim()
    "STANDBYIDLE   $s"
    "HIBERNATEIDLE $h"
    "VIDEOIDLE     $v"
    "S1-S3 khả dụng: " + (@(powercfg /a | Select-String 'Standby \(S[123]\)').Count -gt 0)
}
'--- trước'
Show-Sleep
powercfg /change standby-timeout-ac 0
powercfg /change hibernate-timeout-ac 0
powercfg /change monitor-timeout-ac 0
'--- sau (0x00000000 là không bao giờ; cả ba dòng phải là 0x00000000)'
Show-Sleep
