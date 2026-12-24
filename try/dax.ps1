$ErrorActionPreference = 'Continue'; $ProgressPreference = 'SilentlyContinue'; $t0 = Get-Date
function Say($x) { "[{0,4:N0} s] {1}" -f ((Get-Date) - $t0).TotalSeconds, $x }
Say "installing Power BI Desktop"
choco install powerbi -y --no-progress 2>&1 | Select-Object -Last 3
$bin = 'C:\Program Files\Microsoft Power BI Desktop\bin'; $exe = "$bin\msmdsrv.exe"
Say ("engine there: " + (Test-Path $exe))
Get-ChildItem 'C:\Program Files\Microsoft Power BI Desktop' -Recurse -Filter 'offgem*' | Select-Object FullName, Length | Format-List | Out-String
Get-ChildItem $bin -Filter '*Adomd*' -Recurse | Select-Object -ExpandProperty FullName
$dll = (Get-ChildItem $bin -Recurse -Filter '*AdomdClient.dll' | Select-Object -First 1).FullName
Say "client $dll"
try { [void][Reflection.Assembly]::LoadFrom($dll) } catch { "client: " + $_.Exception.Message }
$cs = [AppDomain]::CurrentDomain.GetAssemblies() | ForEach-Object { try { $_.GetType('Microsoft.AnalysisServices.AdomdClient.AdomdConnection') } catch {} } | Where-Object { $_ } | Select-Object -First 1
Say "client type $($cs.FullName)"
function Try-Port($port) {
  $c = [Activator]::CreateInstance($cs, @("Data Source=localhost:$port")); $c.Open(); Say "connected, server $($c.ServerVersion)"
  $run = { param($text) $k = $c.CreateCommand(); $k.CommandText = $text; [void]$k.ExecuteNonQuery() }
  $ask = { param($text) $k = $c.CreateCommand(); $k.CommandText = $text; $r = $k.ExecuteReader(); $n = $r.FieldCount; (0..($n - 1) | ForEach-Object { $r.GetName($_) }) -join ' | '; while ($r.Read()) { (0..($n - 1) | ForEach-Object { if ($r.IsDBNull($_)) { 'BLANK' } else { [string]$r.GetValue($_) } }) -join ' | ' }; $r.Close() }
  try { & $run (Get-Content try/model.json -Raw); Say "model created"; & $run '{"refresh":{"type":"full","objects":[{"database":"Cards"}]}}'; Say "model calculated"; $c.ChangeDatabase('Cards') }
  catch { Say ("MODEL FAILED " + $_.Exception.Message + ' ' + $_.Exception.InnerException.Message); "databases:"; & $ask 'SELECT [CATALOG_NAME] FROM $SYSTEM.DBSCHEMA_CATALOGS' }
  foreach ($q in (Get-Content try/queries.dax -Raw) -split '(?m)^-- *\r?\n') { $t = Get-Date; Say ("QUERY " + ($q.Trim() -replace '\s+', ' ')); try { & $ask $q } catch { "ERROR " + $_.Exception.Message + ' ' + $_.Exception.InnerException.Message }; "  {0:N2} s" -f ((Get-Date) - $t).TotalSeconds }
  $c.Close()
}
$ok = $false; $env:PATH = "$bin;$env:PATH"
$d = 'C:\as'; New-Item -ItemType Directory $d -Force | Out-Null
@"
<ConfigurationSettings>
  <DataDir>$d</DataDir><TempDir>$d</TempDir><LogDir>$d</LogDir><BackupDir>$d</BackupDir><CrashReportsFolder>$d</CrashReportsFolder><AllowedBrowsingFolders>$d</AllowedBrowsingFolders>
  <Port>0</Port><PrivateProcess>$PID</PrivateProcess><InstanceVisible>0</InstanceVisible><DeploymentMode>2</DeploymentMode><TMCompatibilitySKU>1</TMCompatibilitySKU><Language>1033</Language>
</ConfigurationSettings>
"@ | Set-Content "$d\msmdsrv.ini" -Encoding utf8
function Port-In($folder, $p, $s) { foreach ($i in 1..$s) { Start-Sleep 1; $f = Get-ChildItem $folder -Recurse -Filter '*port.txt' -ErrorAction SilentlyContinue | Select-Object -First 1; if ($f) { $x = ((Get-Content $f.FullName -Encoding Unicode) -join '').Trim(); if ($x) { return $x } }; if ($p -and $p.HasExited) { return $null } } }
Say "way 1: the engine alone, started in its own folder"
$p = Start-Process $exe -ArgumentList "-c -n cards -s `"$d`"" -WorkingDirectory $bin -PassThru -WindowStyle Hidden -RedirectStandardOutput "$d\out.txt" -RedirectStandardError "$d\err.txt"
$port = Port-In $d $p 40; Say "port '$port' exited $($p.HasExited)"
if ($port) { try { Try-Port $port; $ok = $true } catch { Say ("FAILED " + $_.Exception.Message + ' ' + $_.Exception.InnerException.Message) } } else { Get-Content "$d\msmdsrv.log" -ErrorAction SilentlyContinue | Where-Object { $_ -match 'cannot|fail|error' } | Select-Object -Last 6 }
if (-not $p.HasExited) { Stop-Process -Id $p.Id }
if (-not $ok) {
  Say "way 2: Power BI Desktop itself, with an empty report"
  $w = Start-Process "$bin\PBIDesktop.exe" -PassThru
  $port = $null; foreach ($i in 1..18) { foreach ($r in "$env:LOCALAPPDATA\Microsoft\Power BI Desktop\AnalysisServicesWorkspaces", "$env:USERPROFILE\Microsoft\Power BI Desktop Store App\AnalysisServicesWorkspaces") { if (Test-Path $r) { $port = Port-In $r $null 1; if ($port) { break } } }; if ($port) { break }; Start-Sleep 5 }
  Say "port '$port'"; Get-Process | Where-Object { $_.ProcessName -match 'PBI|msmdsrv|Mashup' } | Select-Object ProcessName, Id, MainWindowTitle | Format-Table | Out-String
  if ($port) { try { Try-Port $port; $ok = $true } catch { Say ("FAILED " + $_.Exception.Message + ' ' + $_.Exception.InnerException.Message) } }
}
Say "done, worked: $ok"; exit 0
