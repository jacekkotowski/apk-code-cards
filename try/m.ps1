$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'; $t0 = Get-Date
$v = '2.160.2'; Invoke-WebRequest "https://api.nuget.org/v3-flatcontainer/microsoft.powerquery.sdktools/$v/microsoft.powerquery.sdktools.$v.nupkg" -OutFile sdk.zip; Expand-Archive sdk.zip -DestinationPath sdk
$pq = (Get-ChildItem sdk -Recurse -Filter PQTest.exe | Select-Object -First 1).FullName
$box = [IO.File]::ReadAllText("$PWD/try/q.json", [Text.Encoding]::UTF8) | ConvertFrom-Json
$list = ($box | ForEach-Object { '"' + $_.t.Replace('#(', '#(#)(').Replace('"', '""').Replace("`r", '').Replace("`n", '#(lf)') + '"' }) -join ",`n"
$m = [IO.File]::ReadAllText("$PWD/try/wrap.pq").Replace('LIST', $list); [IO.File]::WriteAllText("$PWD/all.query.pq", $m)
$t = Get-Date; $o = & $pq run-test -q all.query.pq -p | Out-String; "exit $LASTEXITCODE, {0:N1} s, {1} characters" -f ((Get-Date) - $t).TotalSeconds, $o.Length
$b = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($o)); for ($i = 0; $i -lt $b.Length; $i += 4000) { 'DATA ' + $b.Substring($i, [Math]::Min(4000, $b.Length - $i)) }
exit 0
