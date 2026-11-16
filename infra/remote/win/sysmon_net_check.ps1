# KB10 chuẩn bị: Sysmon có ghi EID 3 (kết nối mạng) hay không, và luật lọc đang dùng.
#   sysmon_net_check.ps1 [IP cần xem trong log]
param([string]$Ip = '')
$ErrorActionPreference = 'Continue'
'--- NetworkConnect trong C:\Velolab\sysmonconfig.xml'
$x = [xml](Get-Content 'C:\Velolab\sysmonconfig.xml')
foreach ($g in $x.Sysmon.EventFiltering.RuleGroup) {
    foreach ($n in $g.ChildNodes) {
        if ($n.LocalName -like 'NetworkConnect*') {
            "RuleGroup groupRelation=$($g.groupRelation) node=$($n.LocalName) onmatch=$($n.onmatch) so_luat=$($n.ChildNodes.Count)"
            $n.ChildNodes | Select-Object -First 8 | ForEach-Object { "   $($_.LocalName) $($_.condition) = $($_.'#text')" }
        }
    }
}
'--- dem EID 3 trong 2000 su kien Sysmon gan nhat'
$ev = Get-WinEvent -LogName Microsoft-Windows-Sysmon/Operational -MaxEvents 2000
($ev | Where-Object Id -eq 3 | Measure-Object).Count
'--- 3 su kien EID 3 gan nhat'
$ev | Where-Object Id -eq 3 | Select-Object -First 3 TimeCreated,
    @{n='Img';e={($_.Message -split "`n" | Select-String 'Image:').ToString().Trim()}},
    @{n='Dst';e={($_.Message -split "`n" | Select-String 'DestinationIp|DestinationPort') -join ' '}} | Format-List
if ($Ip) {
    "--- EID 3 toi $Ip"
    $ev | Where-Object { $_.Id -eq 3 -and $_.Message -match [regex]::Escape($Ip) } |
        Select-Object -First 5 TimeCreated, @{n='Msg';e={($_.Message -split "`n" | Select-String 'Image:|DestinationIp|DestinationPort') -join ' '}} | Format-List
}
