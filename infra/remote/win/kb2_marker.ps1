# T4.5: đặt file chứa VELOLAB-KB2-MARKER ở đường dẫn mà giá trị Atomic trong khoá Run trỏ tới
# và một bản đổi tên trong C:\Users\Public\. Đường dẫn đọc từ registry, không đoán.
#   kb2_marker.ps1 add | kb2_marker.ps1 remove
param([string]$Action = 'add', [string]$ValueName = 'Atomic Red Team')
$copy = 'C:\Users\Public\svc-cache.dat'
$state = 'C:\Velolab\kb2_marker.txt'
if ($Action -eq 'remove') {
    if (Test-Path $state) { Get-Content $state | ForEach-Object { Remove-Item $_ -ErrorAction SilentlyContinue } }
    Remove-Item $copy, $state -ErrorAction SilentlyContinue
    "còn file: $(Test-Path $copy)"
    exit 0
}
$data = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name $ValueName -ErrorAction Stop).$ValueName
$target = ($data -replace '^"([^"]+)".*$', '$1') -replace '^(\S+\.exe).*$', '$1'
New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
Set-Content -Path $target -Value 'MZ placeholder VELOLAB-KB2-MARKER' -Encoding ASCII
Copy-Item $target $copy -Force
Set-Content -Path $state -Value $target
"target=$target"
"copy=$copy"
Get-Item $target, $copy | Format-Table FullName, Length -AutoSize
