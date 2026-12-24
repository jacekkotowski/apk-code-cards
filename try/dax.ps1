$ErrorActionPreference = 'Continue'; $ProgressPreference = 'SilentlyContinue'; $t0 = Get-Date
function Say($x) { "[{0,4:N0} s] {1}" -f ((Get-Date) - $t0).TotalSeconds, $x }
Say "installing Power BI Desktop"
choco install powerbi -y --no-progress 2>&1 | Select-Object -Last 1
$bin = 'C:\Program Files\Microsoft Power BI Desktop\bin'
[void][Reflection.Assembly]::LoadFrom("$bin\Microsoft.PowerBI.AdomdClient.dll")
$cs = [AppDomain]::CurrentDomain.GetAssemblies() | ForEach-Object { try { $_.GetType('Microsoft.AnalysisServices.AdomdClient.AdomdConnection') } catch {} } | Where-Object { $_ } | Select-Object -First 1
$root = "$env:LOCALAPPDATA\Microsoft\Power BI Desktop\AnalysisServicesWorkspaces"
function Start-Engine($file) {
  if ($file) { Start-Process "$bin\PBIDesktop.exe" -ArgumentList "`"$file`"" } else { Start-Process "$bin\PBIDesktop.exe" }
  foreach ($i in 1..90) { Start-Sleep 1; $f = Get-ChildItem $root -Recurse -Filter '*port.txt' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1; if ($f) { $x = ((Get-Content $f.FullName -Encoding Unicode) -join '').Trim(); if ($x) { return $x } } }
}
function Msg($e) { $m = @(); $x = $e.Exception; while ($x) { $m += $x.Message; $x = $x.InnerException }; ($m | Select-Object -Last 1) }
function Ask($c, $text) { $k = $c.CreateCommand(); $k.CommandText = $text; $r = $k.ExecuteReader(); $n = $r.FieldCount; (0..($n - 1) | ForEach-Object { $r.GetName($_) }) -join ' | '; while ($r.Read()) { (0..($n - 1) | ForEach-Object { if ($r.IsDBNull($_)) { 'BLANK' } else { [string]$r.GetValue($_) } }) -join ' | ' }; $r.Close() }
function Queries($c) { foreach ($q in (Get-Content try/queries.dax -Raw) -split '(?m)^-- *\r?\n') { $t = Get-Date; Say ("QUERY " + ($q.Trim() -replace '\s+', ' ')); try { Ask $c $q } catch { "ERROR " + (Msg $_) }; "  {0:N2} s" -f ((Get-Date) - $t).TotalSeconds } }
$port = Start-Engine $null; Say "engine on port '$port'"
$c = [Activator]::CreateInstance($cs, @("Data Source=localhost:$port")); $c.Open(); Say "connected, server $($c.ServerVersion)"
$ok = $false; $json = Get-Content try/model.json -Raw
foreach ($level in 1600, 1702, 1567, 1500) {
  try { $k = $c.CreateCommand(); $k.CommandText = $json.Replace('1600', "$level"); [void]$k.ExecuteNonQuery(); Say "model created at level $level"
    $k = $c.CreateCommand(); $k.CommandText = '{"refresh":{"type":"full","objects":[{"database":"Cards"}]}}'; [void]$k.ExecuteNonQuery(); Say "model calculated"; $c.ChangeDatabase('Cards'); Queries $c; $ok = $true; break } catch { Say ("level $level failed: " + (Msg $_)) }
}
$c.Close(); Get-Process PBIDesktop, msmdsrv -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 3; Remove-Item $root -Recurse -Force -ErrorAction SilentlyContinue
if (-not $ok) {
  Say "a project file with the model written in it"
  $d = "$PWD\proj"; New-Item -ItemType Directory "$d\Cards.SemanticModel", "$d\Cards.Report" -Force | Out-Null
  '{"version":"1.0","artifacts":[{"report":{"path":"Cards.Report"}}],"settings":{"enableAutoRecovery":true}}' | Set-Content "$d\Cards.pbip" -Encoding utf8
  '{"version":"4.0","settings":{}}' | Set-Content "$d\Cards.SemanticModel\definition.pbism" -Encoding utf8
  '{"version":"4.0","datasetReference":{"byPath":{"path":"../Cards.SemanticModel"}}}' | Set-Content "$d\Cards.Report\definition.pbir" -Encoding utf8
  '{"config":"{\"version\":\"5.55\",\"activeSectionIndex\":0}","layoutOptimization":0,"sections":[{"name":"s1","displayName":"Page 1","width":1280,"height":720,"displayOption":1,"visualContainers":[],"config":"{}","filters":"[]"}]}' | Set-Content "$d\Cards.Report\report.json" -Encoding utf8
  $m = ($json | ConvertFrom-Json).createOrReplace.database; ($m | Select-Object compatibilityLevel, model) | ConvertTo-Json -Depth 20 | Set-Content "$d\Cards.SemanticModel\model.bim" -Encoding utf8
  $port = Start-Engine "$d\Cards.pbip"; Say "engine on port '$port'"; Start-Sleep 25
  Get-Process PBIDesktop -ErrorAction SilentlyContinue | Select-Object ProcessName, Id, MainWindowTitle | Format-Table | Out-String
  try { $c = [Activator]::CreateInstance($cs, @("Data Source=localhost:$port")); $c.Open(); $k = Ask $c 'SELECT [CATALOG_NAME] FROM $SYSTEM.DBSCHEMA_CATALOGS'; "databases: $($k -join ', ')"; if ($k.Count -gt 1) { $c.ChangeDatabase($k[1]); Queries $c; $ok = $true } } catch { Say ("failed: " + (Msg $_)) }
}
Say "done, worked: $ok"; exit 0
