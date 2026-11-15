# T4.2: cài Atomic Red Team vào C:\AtomicRedTeam (WIN-01 ra 443 qua FW01), in kết quả kiểm.
#   atomic_install.ps1           cài, không đụng Defender
#   atomic_install.ps1 exclude   chỉ khi Defender đã chặn: loại trừ đúng C:\AtomicRedTeam rồi cài lại
# Lần cài 2026-10-22 dừng giữa đường: có thư mục module nhưng thiếu module phụ thuộc
# powershell-yaml và thiếu cả bộ atomics, mà điều kiện cũ chỉ kiểm file .psd1 nên bỏ qua bước cài.
param([string]$Mode = '')
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
if ($Mode -eq 'exclude') { Add-MpPreference -ExclusionPath 'C:\AtomicRedTeam' }

$psd1 = 'C:\AtomicRedTeam\invoke-atomicredteam\Invoke-AtomicRedTeam.psd1'
$yaml = 'C:\AtomicRedTeam\atomics\T1547.001\T1547.001.yaml'

'--- powershell-yaml (phu thuoc bat buoc cua Invoke-AtomicRedTeam)'
if (-not (Get-Module -ListAvailable -Name powershell-yaml)) {
    Get-PackageProvider -Name NuGet -ForceBootstrap | Out-Null
    Set-PSRepository -Name PSGallery -InstallationPolicy Trusted -ErrorAction SilentlyContinue
    Install-Module -Name powershell-yaml -Scope AllUsers -Force -AllowClobber
}
$y = Get-Module -ListAvailable -Name powershell-yaml | Select-Object -First 1
if ($y) { "powershell-yaml $($y.Version) tai $($y.ModuleBase)" } else { 'KHONG cai duoc powershell-yaml' }

'--- Atomic Red Team'
if (-not (Test-Path $psd1) -or -not (Test-Path $yaml)) {
    IEX (IWR 'https://raw.githubusercontent.com/redcanaryco/invoke-atomicredteam/master/install-atomicredteam.ps1' -UseBasicParsing)
    Install-AtomicRedTeam -getAtomics -Force
}
Import-Module $psd1 -Force
Get-Command Invoke-AtomicTest | Format-Table CommandType, Name -AutoSize
"T1547.001.yaml: $(Test-Path $yaml)"
"so file atomics: $(@(Get-ChildItem 'C:\AtomicRedTeam\atomics' -Directory -ErrorAction SilentlyContinue).Count) thu muc ky thuat"
'--- ExclusionPath'
Get-MpPreference | Select-Object -ExpandProperty ExclusionPath
'--- Defender phat hien trong 1 gio qua'
Get-MpThreatDetection | Where-Object { $_.InitialDetectionTime -gt (Get-Date).AddHours(-1) } |
    Format-Table InitialDetectionTime, ThreatID, Resources -AutoSize
