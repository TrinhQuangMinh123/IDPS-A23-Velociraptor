# KS1: chạy các test Atomic Red Team theo chuỗi kỹ thuật (T1087.002, T1482, T1569.002, T1047, T1490)
# và tạo/đổi tên thư mục mồi vô hại để kiểm định thời gian cô lập trước khi tác động.
#   atomic_ks1.ps1 list <Tech>
#   atomic_ks1.ps1 prereq <Tech> [Num]
#   atomic_ks1.ps1 run <Tech> <Num> [ExtraKey=Val]
#   atomic_ks1.ps1 cleanup <Tech> [Num]
#   atomic_ks1.ps1 decoy-make [Dir]
#   atomic_ks1.ps1 decoy-impact [Dir]
#   atomic_ks1.ps1 decoy-undo [Dir]
#   atomic_ks1.ps1 decoy-count [Dir]
#   atomic_ks1.ps1 decoy-clean [Dir]
param(
    [string]$Action = 'decoy-count',
    [string]$Arg1 = '',
    [string]$Arg2 = '',
    [string]$Arg3 = '',
    [string]$Arg4 = '',
    [string]$Arg5 = '',
    [string]$Arg6 = ''
)
$ErrorActionPreference = 'Continue'
$psd1 = 'C:\AtomicRedTeam\invoke-atomicredteam\Invoke-AtomicRedTeam.psd1'
$DefaultDir = 'C:\Velolab\share'

function Show-T0 { "T0=$([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() / 1000)" }
function Get-TargetDir([string]$d) { if ($d) { $d } else { $DefaultDir } }

switch ($Action) {
    'list' {
        Import-Module $psd1 -Force
        Invoke-AtomicTest $Arg1 -ShowDetailsBrief
    }
    'prereq' {
        Import-Module $psd1 -Force
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        if ($Arg2) {
            Invoke-AtomicTest $Arg1 -TestNumbers ([int]$Arg2) -GetPrereqs
            Invoke-AtomicTest $Arg1 -TestNumbers ([int]$Arg2) -CheckPrereqs
        } else {
            Invoke-AtomicTest $Arg1 -GetPrereqs
        }
    }
    'run' {
        Import-Module $psd1 -Force
        Show-T0
        $kv = @{}
        foreach ($a in @($Arg3, $Arg4, $Arg5, $Arg6)) {
            if ($a -match '^([^=]+)=(.+)$') {
                $kv[$Matches[1]] = $Matches[2]
            }
        }
        if ($kv.Count -gt 0) {
            Invoke-AtomicTest $Arg1 -TestNumbers ([int]$Arg2) -InputArgs $kv
        } else {
            Invoke-AtomicTest $Arg1 -TestNumbers ([int]$Arg2)
        }
    }
    'cleanup' {
        Import-Module $psd1 -Force
        if ($Arg2) {
            Invoke-AtomicTest $Arg1 -TestNumbers ([int]$Arg2) -Cleanup
        } else {
            Invoke-AtomicTest $Arg1 -Cleanup
        }
    }
    'decoy-make' {
        $dir = Get-TargetDir $Arg1
        New-Item -ItemType Directory $dir -Force | Out-Null
        Remove-Item "$dir\*" -Force -ErrorAction SilentlyContinue
        1..200 | ForEach-Object {
            $n = '{0:D3}' -f $_
            "Velolab benign decoy document $n" | Set-Content -Encoding ASCII "$dir\doc_$n.txt"
        }
        "dir=$dir txt=$((Get-ChildItem "$dir\*.txt").Count) locked=$((Get-ChildItem "$dir\*.locked" -ErrorAction SilentlyContinue).Count)"
    }
    'decoy-impact' {
        $dir = Get-TargetDir $Arg1
        Show-T0
        $files = Get-ChildItem "$dir\*.txt" -ErrorAction SilentlyContinue
        foreach ($f in $files) {
            Add-Content -Encoding ASCII -Path $f.FullName -Value 'VELOLAB-KS1-DECOY-MARKER'
            Rename-Item -Path $f.FullName -NewName ($f.Name + '.locked')
        }
        "T_end=$([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() / 1000)"
        "dir=$dir txt=$((Get-ChildItem "$dir\*.txt" -ErrorAction SilentlyContinue).Count) locked=$((Get-ChildItem "$dir\*.locked" -ErrorAction SilentlyContinue).Count)"
    }
    'decoy-undo' {
        $dir = Get-TargetDir $Arg1
        Get-ChildItem "$dir\*.locked" -ErrorAction SilentlyContinue | ForEach-Object {
            $orig = $_.Name -replace '\.locked$', ''
            Rename-Item -Path $_.FullName -NewName $orig -Force
        }
        "dir=$dir txt=$((Get-ChildItem "$dir\*.txt" -ErrorAction SilentlyContinue).Count) locked=$((Get-ChildItem "$dir\*.locked" -ErrorAction SilentlyContinue).Count)"
    }
    'decoy-count' {
        $dir = Get-TargetDir $Arg1
        if (Test-Path $dir) {
            "dir=$dir txt=$((Get-ChildItem "$dir\*.txt" -ErrorAction SilentlyContinue).Count) locked=$((Get-ChildItem "$dir\*.locked" -ErrorAction SilentlyContinue).Count)"
        } else {
            "dir=$dir ton_tai=False"
        }
    }
    'decoy-clean' {
        $dir = Get-TargetDir $Arg1
        Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
        "dir=$dir ton_tai=$(Test-Path $dir)"
    }
    default { throw "Action '$Action' khong hop le" }
}
