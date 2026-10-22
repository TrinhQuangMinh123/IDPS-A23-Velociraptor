# T0.4 (DC01, lần 1): cài AD DS + DNS, nâng DC01 thành domain controller đầu tiên của forest.
# Khởi động lại sau 15 giây để vmrun kịp lấy output.
param([string]$Domain, [string]$Netbios, [string]$SafePass)
$ErrorActionPreference = 'Stop'
if ((Get-CimInstance Win32_ComputerSystem).DomainRole -ge 4) {
    "DC01 da la domain controller cua $((Get-ADDomain).DNSRoot)"; exit 0
}
Install-WindowsFeature AD-Domain-Services, DNS -IncludeManagementTools |
    Format-Table Success, RestartNeeded, ExitCode -AutoSize
Import-Module ADDSDeployment
Install-ADDSForest -DomainName $Domain -DomainNetbiosName $Netbios -InstallDns `
    -SafeModeAdministratorPassword (ConvertTo-SecureString $SafePass -AsPlainText -Force) `
    -NoRebootOnCompletion -Force | Format-List Status, Message
shutdown /r /t 15 /c "velolab: ADDS"
