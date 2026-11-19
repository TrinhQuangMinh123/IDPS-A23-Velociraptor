# KS3: đặt và dọn 5 mục persistence/thực thi vô hại trên WIN-01 và DC01 cho bài Compromise Assessment.
# Tất cả đều trỏ tới binary vô hại tự biên dịch từ C# (không ký số -> kiểm được bằng authenticode()).
#   ks3_plant.ps1 plant <Pass>   tạo 5 mục (Pass là mật khẩu tạm cho tài khoản svc_backup)
#   ks3_plant.ps1 check          kiểm trạng thái 5 mục + Prefetch + csc.exe
#   ks3_plant.ps1 clean          xoá sạch cả 5 mục và file trên đĩa
param([string]$Action = 'check', [string]$Pass = '')
$ErrorActionPreference = 'Continue'

$SvcDir   = 'C:\ProgramData\VelolabSvc'
$SvcExe   = 'C:\ProgramData\VelolabSvc\svc.exe'
$PubExe   = 'C:\Users\Public\velolab_run.exe'
$TaskName = 'VelolabUpdater'
$SvcName  = 'VelolabSvc'
$WmiName  = 'VelolabFilter'
$WmiCons  = 'VelolabConsumer'
$UserName = 'svc_backup'

function Build-BenignExe([string]$Dest) {
    $csc = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
    if (-not (Test-Path $csc)) {
        throw "Khong thay $csc de bien dich binary khong ky so"
    }
    $cs = "$env:TEMP\velolab_svc.cs"
    @'
using System;
using System.Threading;
class VelolabBenign {
    static void Main() {
        Console.WriteLine("velolab-ks3-benign");
        Thread.Sleep(300);
    }
}
'@ | Set-Content -Encoding ASCII $cs
    New-Item -ItemType Directory (Split-Path $Dest) -Force | Out-Null
    & $csc /nologo /out:$Dest $cs | Out-Null
    Remove-Item $cs -ErrorAction SilentlyContinue
    if (-not (Test-Path $Dest)) { throw "Bien dich $Dest that bai" }
}

function Show-Status {
    "=== Host: $env:COMPUTERNAME ==="
    "1. Task [$TaskName]: " + $(if (schtasks /query /tn $TaskName 2>$null) { 'CO' } else { 'KHONG' })
    "2. Service [$SvcName]: " + $(if (Get-Service -Name $SvcName -ErrorAction SilentlyContinue) { 'CO' } else { 'KHONG' })
    $f = Get-CimInstance -Namespace root\subscription -ClassName __EventFilter -Filter "Name='$WmiName'" -ErrorAction SilentlyContinue
    $c = Get-CimInstance -Namespace root\subscription -ClassName CommandLineEventConsumer -Filter "Name='$WmiCons'" -ErrorAction SilentlyContinue
    $b = Get-CimInstance -Namespace root\subscription -ClassName __FilterToConsumerBinding -ErrorAction SilentlyContinue |
         Where-Object { $_.Filter -match $WmiName -or $_.Consumer -match $WmiCons }
    "3. WMI [$WmiName]: filter=$([bool]$f) consumer=$([bool]$c) binding=$([bool]$b)"
    $u = net user $UserName 2>$null
    $adm = net localgroup Administrators 2>$null | Select-String -SimpleMatch $UserName
    "4. Admin user [$UserName]: user=$([bool]$u) in_Administrators=$([bool]$adm)"
    $pf = Get-ChildItem 'C:\Windows\Prefetch\VELOLAB_RUN.EXE-*.pf' -ErrorAction SilentlyContinue
    "5. PubExe & Prefetch: exe=$(Test-Path $PubExe) pf_count=$($pf.Count)"
    "SvcExe: $(Test-Path $SvcExe)"
}

switch ($Action) {
    'plant' {
        if (-not $Pass) { throw 'Thieu mat khau tam cho svc_backup' }
        Build-BenignExe $SvcExe
        Copy-Item $SvcExe $PubExe -Force

        # 1. Scheduled task
        schtasks /create /tn $TaskName /tr $SvcExe /sc ONLOGON /ru SYSTEM /f | Out-Null

        # 2. Windows Service (Manual, stopped)
        if (-not (Get-Service -Name $SvcName -ErrorAction SilentlyContinue)) {
            sc.exe create $SvcName binPath= "`"$SvcExe`"" start= demand DisplayName= "Velolab Telemetry Helper" | Out-Null
        }

        # 3. WMI permanent event subscription (Set-WmiInstance tránh lỗi Type mismatch của CimInstance binding)
        Get-WmiObject -Namespace root\subscription -Class __FilterToConsumerBinding -ErrorAction SilentlyContinue |
            Where-Object { $_.Filter -match $WmiName -or $_.Consumer -match $WmiCons } | Remove-WmiObject
        Get-WmiObject -Namespace root\subscription -Class __EventFilter -Filter "Name='$WmiName'" -ErrorAction SilentlyContinue | Remove-WmiObject
        Get-WmiObject -Namespace root\subscription -Class CommandLineEventConsumer -Filter "Name='$WmiCons'" -ErrorAction SilentlyContinue | Remove-WmiObject

        $ef = Set-WmiInstance -Namespace root\subscription -Class __EventFilter -Arguments @{
            Name = $WmiName
            EventNamespace = 'root\cimv2'
            QueryLanguage = 'WQL'
            Query = "SELECT * FROM Win32_VolumeChangeEvent WHERE EventType = 2"
        }
        $ec = Set-WmiInstance -Namespace root\subscription -Class CommandLineEventConsumer -Arguments @{
            Name = $WmiCons
            CommandLineTemplate = $SvcExe
        }
        Set-WmiInstance -Namespace root\subscription -Class __FilterToConsumerBinding -Arguments @{
            Filter = $ef
            Consumer = $ec
        } | Out-Null

        # 4. User + Administrators
        net user $UserName $Pass /add /Y 2>&1 | Out-Null
        net localgroup Administrators $UserName /add 2>&1 | Out-Null

        # 5. Run unsigned exe from C:\Users\Public for Prefetch
        Start-Process -FilePath $PubExe -Wait
        Start-Sleep 1
        Start-Process -FilePath $PubExe -Wait
        Start-Sleep 4
        Show-Status
    }
    'check' {
        Show-Status
    }
    'clean' {
        schtasks /delete /tn $TaskName /f 2>$null | Out-Null
        if (Get-Service -Name $SvcName -ErrorAction SilentlyContinue) {
            sc.exe stop $SvcName 2>$null | Out-Null
            sc.exe delete $SvcName | Out-Null
        }
        Get-WmiObject -Namespace root\subscription -Class __FilterToConsumerBinding -ErrorAction SilentlyContinue |
            Where-Object { $_.Filter -match $WmiName -or $_.Consumer -match $WmiCons } | Remove-WmiObject
        Get-WmiObject -Namespace root\subscription -Class __EventFilter -Filter "Name='$WmiName'" -ErrorAction SilentlyContinue | Remove-WmiObject
        Get-WmiObject -Namespace root\subscription -Class CommandLineEventConsumer -Filter "Name='$WmiCons'" -ErrorAction SilentlyContinue | Remove-WmiObject
        net localgroup Administrators $UserName /delete 2>$null | Out-Null
        net user $UserName /delete 2>$null | Out-Null
        Remove-Item $SvcDir -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item $PubExe -Force -ErrorAction SilentlyContinue
        Remove-Item 'C:\Windows\Prefetch\VELOLAB_RUN.EXE-*.pf' -Force -ErrorAction SilentlyContinue
        Show-Status
    }
    default { throw "Action '$Action' khong hop le (plant|check|clean)" }
}
