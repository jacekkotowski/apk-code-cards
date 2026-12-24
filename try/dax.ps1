$ErrorActionPreference = 'Continue'; $ProgressPreference = 'SilentlyContinue'; $t0 = Get-Date
function Say($x) { "[{0,4:N0} s] {1}" -f ((Get-Date) - $t0).TotalSeconds, $x }
Say "installing Power BI Desktop"
choco install powerbi -y --no-progress 2>&1 | Select-Object -Last 8
$as = Get-ChildItem 'C:\Program Files\Microsoft Power BI Desktop*', 'C:\Program Files (x86)\Microsoft Power BI Desktop*' -Recurse -Filter msmdsrv.exe -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $as) { Say "no msmdsrv.exe after choco; trying winget"; winget install --id Microsoft.PowerBI -e --silent --accept-package-agreements --accept-source-agreements 2>&1 | Select-Object -Last 5
  $as = Get-ChildItem 'C:\Program Files\', 'C:\Program Files (x86)\' -Recurse -Filter msmdsrv.exe -ErrorAction SilentlyContinue | Select-Object -First 1 }
if (-not $as) { Say "NO ENGINE FOUND"; exit 0 }
Say ("engine " + $as.FullName + " " + $as.VersionInfo.FileVersion)
Invoke-WebRequest 'https://api.nuget.org/v3-flatcontainer/microsoft.analysisservices.adomdclient/19.120.4/microsoft.analysisservices.adomdclient.19.120.4.nupkg' -OutFile adomd.zip
Expand-Archive adomd.zip -DestinationPath adomd -Force
$dll = Get-ChildItem adomd -Recurse -Filter Microsoft.AnalysisServices.AdomdClient.dll | Where-Object FullName -match 'net4' | Select-Object -First 1
Say ("client " + $dll.FullName); Add-Type -Path $dll.FullName
$ok = $false
foreach ($mode in 2, 3, 1) {
  $d = "C:\as$mode"; New-Item -ItemType Directory $d -Force | Out-Null
  @"
<ConfigurationSettings>
  <DataDir>$d</DataDir><TempDir>$d</TempDir><LogDir>$d</LogDir><BackupDir>$d</BackupDir><CrashReportsFolder>$d</CrashReportsFolder><AllowedBrowsingFolders>$d</AllowedBrowsingFolders>
  <Port>0</Port><PrivateProcess>$PID</PrivateProcess><InstanceVisible>0</InstanceVisible><DeploymentMode>$mode</DeploymentMode><TMCompatibilitySKU>1</TMCompatibilitySKU><Language>1033</Language>
</ConfigurationSettings>
"@ | Set-Content "$d\msmdsrv.ini" -Encoding utf8
  $p = Start-Process $as.FullName -ArgumentList "-c -n cards$mode -s `"$d`"" -PassThru -WindowStyle Hidden -RedirectStandardOutput "$d\out.txt" -RedirectStandardError "$d\err.txt"
  $port = $null; foreach ($i in 1..30) { Start-Sleep 1; $f = Get-ChildItem $d -Filter '*port.txt' -ErrorAction SilentlyContinue | Select-Object -First 1; if ($f) { $port = ((Get-Content $f.FullName -Encoding Unicode) -join '').Trim(); if ($port) { break } }; if ($p.HasExited) { break } }
  Say "mode $mode port '$port' exited $($p.HasExited) code $($p.ExitCode)"
  if (-not $port) { Get-ChildItem $d | Select-Object Name, Length | Format-Table | Out-String; Get-Content "$d\msmdsrv.log" -ErrorAction SilentlyContinue | Select-Object -Last 12; Get-Content "$d\out.txt", "$d\err.txt" -ErrorAction SilentlyContinue | Select-Object -Last 8; continue }
  try {
    $c = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdConnection "Data Source=localhost:$port"; $c.Open(); Say "connected, server $($c.ServerVersion)"
    function Run($text) { $k = $c.CreateCommand(); $k.CommandText = $text; [void]$k.ExecuteNonQuery() }
    function Ask($text) { $k = $c.CreateCommand(); $k.CommandText = $text; $r = $k.ExecuteReader(); $n = $r.FieldCount; (0..($n - 1) | ForEach-Object { $r.GetName($_) }) -join ' | '; while ($r.Read()) { (0..($n - 1) | ForEach-Object { if ($r.IsDBNull($_)) { 'BLANK' } else { [string]$r.GetValue($_) } }) -join ' | ' }; $r.Close() }
    Run (Get-Content try/model.json -Raw); Say "model created"
    Run '{"refresh":{"type":"full","objects":[{"database":"Cards"}]}}'; Say "model calculated"
    $c.ChangeDatabase('Cards')
    foreach ($q in (Get-Content try/queries.dax -Raw) -split '(?m)^-- *\r?\n') { $t = Get-Date; Say ("QUERY " + ($q.Trim() -replace '\s+', ' ')); try { Ask $q } catch { "ERROR " + $_.Exception.InnerException.Message + $_.Exception.Message }; "  {0:N2} s" -f ((Get-Date) - $t).TotalSeconds }
    $c.Close(); $ok = $true
  } catch { Say ("FAILED " + $_.Exception.Message + ' ' + $_.Exception.InnerException.Message) }
  Stop-Process -Id $p.Id -ErrorAction SilentlyContinue
  if ($ok) { break }
}
Say "done, worked: $ok"; exit 0
