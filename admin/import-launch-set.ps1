# Imports the launch set (admin/launch-set.tsv) into the hosted catalog and marks those books as the launch set.
#
# Run it yourself, from the repo folder, in PowerShell:
#   powershell -ExecutionPolicy Bypass -File .\admin\import-launch-set.ps1
# (-ExecutionPolicy Bypass applies to this one run only; Windows blocks unsigned scripts by default.)
# It asks for a secret key: Supabase dashboard > Project Settings > API Keys > Secret keys, the "default" key
# (starts with sb_secret_). The legacy service_role key ("eyJ...") works too. The key is only held in memory for
# this run: never save it in a file.
#
# Safe to run again: the importer merges books it already holds and never overwrites curated fields.

param(
  [string]$ProjectUrl = "https://pbrikgyfpmmxjfevjczb.supabase.co",
  [string]$List = (Join-Path $PSScriptRoot "launch-set.tsv")
)

$ErrorActionPreference = "Stop"

$secure = Read-Host "Paste the secret key (input is hidden)" -AsSecureString
$key = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))
$key = "$key".Trim()
if (-not $key) { throw "No key given." }
if ($key.StartsWith("sb_publishable_")) {
  throw "That is the publishable key. Copy the one under 'Secret keys' (named default, starts with sb_secret_)."
}
if (-not ($key.StartsWith("sb_secret_") -or $key.StartsWith("eyJ"))) {
  throw "That doesn't look like a secret key: it should start with sb_secret_. Copy it with the Copy button."
}
Write-Host ("Key accepted locally: starts with {0}, {1} characters." -f $key.Substring(0, 10), $key.Length)
# New secret keys (sb_secret_...) are not JWTs: they go in apikey only. The legacy service_role JWT also goes as the
# bearer token, which the database API needs for it.
$headers = @{ apikey = $key; "Content-Type" = "application/json" }
if (-not $key.StartsWith("sb_")) { $headers.Authorization = "Bearer $key" }

$rows = Import-Csv -Path $List -Delimiter "`t" -Encoding UTF8
Write-Host "$($rows.Count) books in $List"

# Home cottages first, then the extra cottages (the importer refuses the same ISBN twice in one call).
$requests = @($rows | ForEach-Object { @{ isbn13 = $_.isbn13; genre = $_.cottage } })
$requests += @($rows | Where-Object { $_.also_in } | ForEach-Object { @{ isbn13 = $_.isbn13; genre = $_.also_in } })

$slugs = @{}
$problems = @()
for ($i = 0; $i -lt $requests.Count; $i += 25) {
  $batch = $requests[$i..([Math]::Min($i + 24, $requests.Count - 1))]
  $body = @{ books = $batch } | ConvertTo-Json -Depth 4 -Compress
  Write-Host ("Importing {0}-{1} of {2}..." -f ($i + 1), ($i + $batch.Count), $requests.Count)
  try {
    $res = Invoke-RestMethod -Method Post -Uri "$ProjectUrl/functions/v1/import-open-library" -Headers $headers `
      -Body ([Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 160
  } catch {
    Write-Host "  The import call failed: $($_.Exception.Message)" -ForegroundColor Red
    if ($_.ErrorDetails.Message) { Write-Host "  Server said: $($_.ErrorDetails.Message)" -ForegroundColor Red }
    Write-Host "  403 means that is not a secret key for this project. Nothing after this batch was sent." -ForegroundColor Red
    exit 1
  }
  foreach ($r in $res.results) {
    if ($r.status -eq "imported") { $slugs[$r.isbn13] = $r.slug }
    else { $problems += "$($r.isbn13): $($r.status) $($r.error)" }
  }
}

# Mark every imported book as part of the launch set.
$all = @($slugs.Values | Sort-Object -Unique)
$marked = 0
for ($i = 0; $i -lt $all.Count; $i += 50) {
  $part = $all[$i..([Math]::Min($i + 49, $all.Count - 1))]
  $filter = [Uri]::EscapeDataString("in.(" + (($part | ForEach-Object { '"' + $_ + '"' }) -join ",") + ")")
  try {
    # return=representation sends back the rows changed, so the count below is what the database actually marked.
    $changed = Invoke-RestMethod -Method Patch -Uri "$ProjectUrl/rest/v1/works?slug=$filter&select=slug" `
      -Headers ($headers + @{ Prefer = "return=representation" }) -Body '{"launch_set":true}'
    $marked += @($changed).Count
  } catch {
    Write-Host "  Marking the launch set failed: $($_.Exception.Message)" -ForegroundColor Red
    if ($_.ErrorDetails.Message) { Write-Host "  Server said: $($_.ErrorDetails.Message)" -ForegroundColor Red }
  }
}

$key = $null
Write-Host ""
Write-Host "Imported $($slugs.Count) of $($rows.Count) books; the database marked $marked as the launch set." -ForegroundColor Green
if ($marked -lt $all.Count) {
  Write-Host "Only $marked of $($all.Count) books were marked as the launch set." -ForegroundColor Yellow
}
if ($problems.Count -gt 0) {
  Write-Host "Not imported:" -ForegroundColor Yellow
  $problems | ForEach-Object { Write-Host "  $_" }
}
