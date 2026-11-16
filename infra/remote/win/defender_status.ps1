# Đọc trạng thái Defender/Tamper Protection trên WIN-01 (chỉ đọc, không đổi gì).
$s = Get-MpComputerStatus
[pscustomobject]@{
  TamperProtected      = $s.IsTamperProtected
  TamperSource         = $s.TamperProtectionSource
  RealTimeProtection   = $s.RealTimeProtectionEnabled
  BehaviorMonitor      = $s.BehaviorMonitorEnabled
  AntivirusEnabled     = $s.AntivirusEnabled
} | Format-List
