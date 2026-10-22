# T4.2: cài Atomic Red Team vào C:\AtomicRedTeam (WIN-01 ra 443 qua FW01), in kết quả kiểm.
#   atomic_install.ps1           cài, không đụng Defender
#   atomic_install.ps1 exclude   chỉ khi Defender đã chặn: loại trừ đúng C:\AtomicRedTeam rồi cài lại
param([string]$Mode = '')
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
if ($Mode -eq 'exclude') { Add-MpPreference -ExclusionPath 'C:\AtomicRedTeam' }
if (-not (Test-Path 'C:\AtomicRedTeam\invoke-atomicredteam\Invoke-AtomicRedTeam.psd1')) {
    IEX (IWR 'https://raw.githubusercontent.com/redcanaryco/invoke-atomicredteam/master/install-atomicredteam.ps1' -UseBasicParsing)
    Install-AtomicRedTeam -getAtomics -Force
}
Import-Module 'C:\AtomicRedTeam\invoke-atomicredteam\Invoke-AtomicRedTeam.psd1' -Force
Get-Command Invoke-AtomicTest | Format-Table CommandType, Name -AutoSize
"T1547.001.yaml: $(Test-Path 'C:\AtomicRedTeam\atomics\T1547.001\T1547.001.yaml')"
'--- ExclusionPath'
Get-MpPreference | Select-Object -ExpandProperty ExclusionPath
'--- Defender phát hiện trong 1 giờ qua'
Get-MpThreatDetection | Where-Object { $_.InitialDetectionTime -gt (Get-Date).AddHours(-1) } |
    Format-Table InitialDetectionTime, ThreatID, Resources -AutoSize
