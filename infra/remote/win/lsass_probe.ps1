# KB11 chuan bi 1: chung minh Sysmon ghi EID 10 cho lsass bang mot phep mo handle lanh tinh.
# Mo PROCESS_QUERY_LIMITED_INFORMATION|VM_READ (0x1010, mat na mimikatz hay dung, nam trong danh
# sach sysmon-modular ghi), doc bo nho bang 0 byte roi dong ngay. Khong tao file dump, khong doc
# thong tin dang nhap. Sau do doc EID 10 moi nhat toi lsass.
$ErrorActionPreference = 'Continue'
Add-Type -Namespace Velolab -Name K32 -MemberDefinition @'
[DllImport("kernel32.dll", SetLastError=true)] public static extern IntPtr OpenProcess(uint a, bool i, int pid);
[DllImport("kernel32.dll")] public static extern bool CloseHandle(IntPtr h);
'@
$lsass = (Get-Process lsass).Id
$t0 = [DateTime]::UtcNow
"T0_probe=$($t0.ToString('o')) lsass_pid=$lsass"
$h = [Velolab.K32]::OpenProcess(0x1010, $false, $lsass)
"OpenProcess(lsass, 0x1010) -> handle $h (0 = that bai)"
if ($h -ne [IntPtr]::Zero) { [void][Velolab.K32]::CloseHandle($h) }
Start-Sleep 5
'--- EID 10 toi lsass sau phep mo handle (TimeCreated > T0_probe moi la do phep nay sinh ra)'
$ev = Get-WinEvent -LogName Microsoft-Windows-Sysmon/Operational -MaxEvents 300 |
    Where-Object { $_.Id -eq 10 -and $_.Message -match 'lsass' -and $_.TimeCreated.ToUniversalTime() -ge $t0.AddSeconds(-2) }
if ($ev) {
    "SO EID 10 lsass moi: $($ev.Count)"
    $ev | Select-Object -First 3 TimeCreated,
        @{n='Src';e={($_.Message -split "`n" | Select-String 'SourceImage:').ToString().Trim()}},
        @{n='Granted';e={($_.Message -split "`n" | Select-String 'GrantedAccess:').ToString().Trim()}} | Format-List
} else { 'KHONG co EID 10 lsass moi: cau hinh Sysmon dang loc mat, phai sua truoc khi chay bai tan cong' }
