param([Parameter(Mandatory=$true)][string]$ResourcePath)
$ErrorActionPreference='Stop'
$root=(Resolve-Path -LiteralPath $ResourcePath).Path
if(!(Test-Path -LiteralPath (Join-Path $root 'fxmanifest.lua'))){throw 'Resource folder does not contain fxmanifest.lua.'}
$cachePath=Join-Path $root 'site-cache.json'
$pages=@{}
if(Test-Path -LiteralPath $cachePath){try{$prior=Get-Content -LiteralPath $cachePath -Raw | ConvertFrom-Json; if($prior.pages){foreach($prop in $prior.pages.PSObject.Properties){if($prop.Value.body){$pages[$prop.Name]=$prop.Value}}}}catch{}}
$base='https://www.astroroleplay.net'
$watch=[Diagnostics.Stopwatch]::StartNew()
function Get-OfficialDocument([string]$Path){
    if($Path.Length -gt 220 -or $Path -notmatch '^/[A-Za-z0-9_/-]+(?:\.md|\.txt)$' -or $Path.Contains('..') -or $Path.Contains('//')){return $false}
    $targets=@($Path)
    if($Path -eq '/welcome-to-astro-roleplay.md'){$targets+= '/'}elseif($Path.EndsWith('.md')){$targets+=$Path.Substring(0,$Path.Length-3)}
    foreach($target in $targets){
        if($watch.Elapsed.TotalSeconds -gt 45){return $false}
        try{
            $response=Invoke-WebRequest -Uri ($base+$target) -UseBasicParsing -Headers @{Accept='text/markdown, text/plain;q=0.9'} -TimeoutSec 6 -MaximumRedirection 2 -ErrorAction Stop
            $finalUri=$null
            if($response.BaseResponse.ResponseUri){$finalUri=$response.BaseResponse.ResponseUri}elseif($response.BaseResponse.RequestMessage.RequestUri){$finalUri=$response.BaseResponse.RequestMessage.RequestUri}
            if($finalUri -and ($finalUri.Scheme -ne 'https' -or $finalUri.Host -notin @('astroroleplay.net','www.astroroleplay.net'))){continue}
            $body=if($response.Content -is [byte[]]){[Text.Encoding]::UTF8.GetString($response.Content)}else{[string]$response.Content}
            if([string]::IsNullOrWhiteSpace($body) -or $body -match '^\s*(?:<!DOCTYPE\s+html|<html\b|<head\b|<body\b)'){continue}
            if($body.Length -gt 50000){$body=$body.Substring(0,50000)}
            $pages[$Path]=@{body=$body;fetchedAt=[DateTime]::UtcNow.ToString('o')}
            Write-Host "Saved $Path" -ForegroundColor Green
            return $true
        }catch{Write-Host "Unable to retrieve $target" -ForegroundColor DarkYellow}
    }
    return $false
}
Write-Host 'Saving the official public Astro website documents for in-city viewing...'
$homeDownloaded=Get-OfficialDocument '/welcome-to-astro-roleplay.md'
if($homeDownloaded -or $pages.Count -gt 0){
    $rules=Get-OfficialDocument '/rp-rules/general-rules.md'
    $index=Get-OfficialDocument '/llms.txt'
    if($index){
        $matchesFound=[regex]::Matches([string]$pages['/llms.txt'].body,'(?:https://(?:www\.)?astroroleplay\.net)?(/[-A-Za-z0-9_/.]+\.md)')
        foreach($entry in $matchesFound){if($pages.Count -ge 12 -or $watch.Elapsed.TotalSeconds -gt 40){break};$path=$entry.Groups[1].Value;if(!$pages.ContainsKey($path)) {[void](Get-OfficialDocument $path)}}
    }
}
$payload=@{pages=$pages;generatedAt=[DateTime]::UtcNow.ToString('o')} | ConvertTo-Json -Depth 8 -Compress
[IO.File]::WriteAllText($cachePath,$payload,[Text.UTF8Encoding]::new($false))
Write-Host "Saved $($pages.Count) official page(s) to site-cache.json."
if($pages.Count -eq 0){Write-Warning 'No official pages could be downloaded. The local browser will still display its quick links and external-site option without hanging.'}

