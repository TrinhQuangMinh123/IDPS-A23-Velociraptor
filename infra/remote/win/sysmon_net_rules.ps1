# In các luật include của NetworkConnect khớp một số tên tiến trình hay dùng, và các luật theo cổng.
$x = [xml](Get-Content 'C:\Velolab\sysmonconfig.xml')
$want = 'powershell|cmd\.exe|certutil|curl|bitsadmin|mshta|rundll32|regsvr32|wscript|cscript|ncat|nc\.exe|python'
foreach ($g in $x.Sysmon.EventFiltering.RuleGroup) {
  foreach ($n in $g.ChildNodes) {
    if ($n.LocalName -eq 'NetworkConnect') {
      "=== onmatch=$($n.onmatch)"
      foreach ($r in $n.ChildNodes) {
        if ($r.LocalName -eq 'Rule') {
          foreach ($c in $r.ChildNodes) {
            if ($c.LocalName -ne '#comment' -and ($c.'#text' -match $want -or $c.LocalName -like 'Destination*')) {
              "   [Rule $($r.name)] $($c.LocalName) $($c.condition) = $($c.'#text')"
            }
          }
        } elseif ($r.LocalName -ne '#comment') {
          if ($r.'#text' -match $want -or $r.LocalName -like 'Destination*') { "   $($r.LocalName) $($r.condition) = $($r.'#text')" }
        }
      }
    }
  }
}
