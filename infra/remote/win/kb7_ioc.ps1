# KB7a (buổi 3): đặt lại / gỡ file đánh dấu VELOLAB-KB2-MARKER ở C:\Users\Public\svc-cache.dat khi
# dấu vết KB2 đã bị dọn giữa các buổi. Không phụ thuộc giá trị khoá Run (khác kb2_marker.ps1);
# KB7a chỉ cần một file chứa chuỗi marker để luật YARA của KB2 bắt được trên đúng một máy (WIN-01).
#   kb7_ioc.ps1            đặt marker (mặc định)
#   kb7_ioc.ps1 remove     gỡ marker (T11.1 dọn lab)
param([string]$Mode = 'add')
$ErrorActionPreference = 'Stop'
$copy = 'C:\Users\Public\svc-cache.dat'
if ($Mode -eq 'remove') {
    Remove-Item $copy -ErrorAction SilentlyContinue
    "marker=$copy con_ton_tai=$(Test-Path $copy)"
} else {
    Set-Content -Path $copy -Value 'MZ placeholder VELOLAB-KB2-MARKER' -Encoding ASCII
    "marker=$copy ton_tai=$(Test-Path $copy) bytes=$((Get-Item $copy).Length)"
}
