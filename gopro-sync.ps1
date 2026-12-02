# Place this script beside rclone.exe. Run with the SD card mounted as D:.
# Reuse the same DumpDate when retrying the same card dump.
param(
    [string]$Source = 'D:\DCIM\100GOPRO',
    [string]$DumpDate = (Get-Date -Format 'yyyy-MM-dd')
    [string]$RcloneTarget = "nc:/GoPro Dumping Ground/Raw Footages"
)

Write-Host "Dump Date: $DumpDate"
$ErrorActionPreference = 'Stop'
$rclone = Join-Path $PSScriptRoot 'rclone.exe'
$logFile = Join-Path $PSScriptRoot "gopro-$DumpDate.log"
$destination = "$RcloneTarget/$DumpDate"

if ($DumpDate -notmatch '^\d{4}-\d{2}-\d{2}$') {
    throw 'DumpDate must use YYYY-MM-DD format.'
}
if (-not (Test-Path -LiteralPath $rclone -PathType Leaf)) {
    throw "rclone.exe not found beside this script: $rclone"
}
if (-not (Test-Path -LiteralPath $Source -PathType Container)) {
    throw "SD card source folder not found: $Source"
}

# 1. Copy only: skip any files that already exist in destination so nothing is overwritten.
Write-Host "Starting copy to $destination..."
& $rclone copy $Source $destination --ignore-existing --progress --stats 5s --verbose --transfers 2 --retries 10 --retries-sleep 10s --log-file $logFile
$copyExit = $LASTEXITCODE
if ($copyExit -ne 0) {
    Write-Warning "Copy failed (exit $copyExit). Keep the SD card intact. Review $logFile and rerun with `-DumpDate $DumpDate`."
    exit $copyExit
}

# 2. Verify: compare source and destination hashes/sizes (one-way check ignores extra files on remote).
Write-Host "Copy completed. Verifying files..."
& $rclone check $Source $destination --one-way --progress --stats 5s --verbose --log-file $logFile
$checkExit = $LASTEXITCODE
if ($checkExit -ne 0) {
    Write-Warning "Verification failed (exit $checkExit)! Some files did not match or failed checksums. DO NOT erase the SD card. Review $logFile."
    exit $checkExit
}

Write-Host "Copy and verification succeeded! Log: $logFile"
Write-Host 'SD card files were NOT deleted. Safe to format/erase the card if desired.'
exit 0
