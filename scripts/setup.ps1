# Windows version of setup.sh
param([switch]$Update)
Set-Location (Join-Path $PSScriptRoot "..")
$dest = "resources/[qb]"
New-Item -ItemType Directory -Force $dest | Out-Null
Get-Content resources.txt | Where-Object { $_ -and $_ -notmatch '^\s*#' } | ForEach-Object {
  $name,$repo,$ref = $_ -split '\|'
  $dir = Join-Path $dest $name
  if (Test-Path "$dir/.git") {
    if ($Update) { git -C $dir fetch --depth 1 origin $ref; git -C $dir checkout -q FETCH_HEAD }
  } else { git clone --depth 1 --branch $ref $repo $dir }
}
if (-not (Test-Path "$dest/oxmysql") -or $Update) {
  $zip = Join-Path $env:TEMP "oxmysql.zip"
  Invoke-WebRequest https://github.com/overextended/oxmysql/releases/latest/download/oxmysql.zip -OutFile $zip
  if (Test-Path "$dest/oxmysql") { Remove-Item -Recurse -Force "$dest/oxmysql" }
  Expand-Archive $zip -DestinationPath $dest
}
Write-Host "Done. Next: database + secrets.cfg (see README)."
