$t0 = Get-Date
$v = '2.160.2'
Invoke-WebRequest "https://api.nuget.org/v3-flatcontainer/microsoft.powerquery.sdktools/$v/microsoft.powerquery.sdktools.$v.nupkg" -OutFile sdk.zip
"download MB: {0:N0}" -f ((Get-Item sdk.zip).Length / 1MB)
Expand-Archive sdk.zip -DestinationPath sdk
$pq = (Get-ChildItem sdk -Recurse -Filter PQTest.exe | Select-Object -First 1).FullName
"PQTest: $pq; ready after {0:N0} s" -f ((Get-Date) - $t0).TotalSeconds
& $pq version
New-Item -ItemType Directory ext | Out-Null
'[Version = "1.0.0"] section Cards; shared Cards.Nothing = () => 1;' | Set-Content ext/Cards.m -Encoding ascii
Compress-Archive ext/Cards.m cards.zip; Move-Item cards.zip cards.mez
@'
let
    sales = #table(type table [store = text, amount = number], {{"A", 10}, {"A", 30}, {"B", 20}}),
    r = Table.Group(sales, {"store"}, {{"total", each List.Sum([amount]), type number}})
in
    r
'@ | Set-Content a.query.pq -Encoding utf8
@'
let
    cities = #table(type table [city = nullable text, temp = number], {{"Rome", 20}, {null, 18}, {"Oslo", 5}}),
    r = Table.SelectRows(cities, each [city] <> "Rome")
in
    r
'@ | Set-Content b.query.pq -Encoding utf8
foreach ($q in 'a', 'b') {
  "=== $q without an extension"; $t = Get-Date; & $pq run-test -q "$q.query.pq" -p; "exit $LASTEXITCODE, {0:N1} s" -f ((Get-Date) - $t).TotalSeconds
  "=== $q with an empty extension"; $t = Get-Date; & $pq run-test -e cards.mez -q "$q.query.pq" -p; "exit $LASTEXITCODE, {0:N1} s" -f ((Get-Date) - $t).TotalSeconds
}
exit 0
