# T0.4/T0.6: join domain (đổi tên máy cùng lúc nếu có NewName), khởi động lại sau 15 giây.
param([string]$Domain, [string]$User, [string]$Pass, [string]$NewName = '')
$ErrorActionPreference = 'Stop'
$cs = Get-CimInstance Win32_ComputerSystem
if ($cs.PartOfDomain) { "$($cs.Name) da o domain $($cs.Domain)"; exit 0 }
$cred = New-Object System.Management.Automation.PSCredential("$Domain\$User",
          (ConvertTo-SecureString $Pass -AsPlainText -Force))
if ($NewName -and $NewName -ne $cs.Name) {
    Add-Computer -DomainName $Domain -Credential $cred -NewName $NewName -Force -PassThru
} else {
    Add-Computer -DomainName $Domain -Credential $cred -Force -PassThru
}
shutdown /r /t 15 /c "velolab: join domain"
