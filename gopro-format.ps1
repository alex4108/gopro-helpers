# Run as Administrator to validate and format the GoPro SD card safely.
param(
    [string]$DriveLetter = 'D',
    [string]$NewLabel = 'GOPRO',
    [switch]$Force # Optional override if formatting a brand-new or blank card for the first time
)

$ErrorActionPreference = 'Stop'
$DriveLetter = $DriveLetter.TrimEnd(':')
$rootPath = "${DriveLetter}:\"

# 1. Ensure script is running as Administrator
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    throw "Administrator privileges are required to format a volume. Please restart PowerShell as Administrator."
}

# 2. Validate the volume exists and is Removable
$volume = Get-Volume -DriveLetter $DriveLetter -ErrorAction SilentlyContinue
if (-not $volume) {
    throw "Drive ${DriveLetter}: was not found."
}
if ($volume.DriveType -ne 'Removable') {
    throw "SAFETY STOP: Drive ${DriveLetter}: is '$($volume.DriveType)', not 'Removable'. Aborting."
}

# 3. Validate GoPro Card Signatures
$goproFolder  = Join-Path $rootPath 'DCIM\100GOPRO'
$versionFile  = Join-Path $rootPath 'MISC\version.txt'
$hasGoproDir  = Test-Path -LiteralPath $goproFolder -PathType Container
$hasVersion   = Test-Path -LiteralPath $versionFile -PathType Leaf
$isGoproLabel = $volume.FileSystemLabel -match 'GOPRO'

$cameraModel = 'Unknown'
if ($hasVersion) {
    # GoPro writes JSON-like camera/firmware details into MISC\version.txt
    $rawVersion = Get-Content -LiteralPath $versionFile -Raw -ErrorAction SilentlyContinue
    if ($rawVersion -match '"camera type"\s*:\s*"([^"]+)"') {
        $cameraModel = $Matches[1]
    }
}

# Require at least one strong GoPro indicator unless -Force is explicitly passed
if (-not ($hasGoproDir -or $hasVersion -or $isGoproLabel) -and -not $Force) {
    throw "SAFETY STOP: Drive ${DriveLetter}: does not appear to be a GoPro SD card (missing DCIM\100GOPRO, MISC\version.txt, and 'GOPRO' volume label). Use -Force if you are certain."
}

# 4. Display verified GoPro card details & file count
$mediaFiles = @()
if ($hasGoproDir) {
    $mediaFiles = Get-ChildItem -LiteralPath $goproFolder -File -Recurse -ErrorAction SilentlyContinue
}

Write-Host "=== Verified GoPro SD Card ===" -ForegroundColor Cyan
Write-Host "Drive Letter : ${DriveLetter}:"
Write-Host "Current Label: $($volume.FileSystemLabel)"
Write-Host "Camera Model : $cameraModel"
Write-Host "File System  : $($volume.FileSystem)"
Write-Host "Total Size   : $([math]::Round($volume.Size / 1GB, 2)) GB"
Write-Host "Files in DCIM: $($mediaFiles.Count) file(s)"
Write-Host "===============================" -ForegroundColor Cyan

$confirm = Read-Host "`nType 'YES' in all caps to permanently erase and format ${DriveLetter}: as exFAT"
if ($confirm -ne 'YES') {
    Write-Host "Format aborted by user. No changes were made." -ForegroundColor Yellow
    exit 1
}

# 5. Format the volume as exFAT
Write-Host "`nFormatting ${DriveLetter}: as exFAT with label '$NewLabel'..."
Format-Volume -DriveLetter $DriveLetter -FileSystem exFAT -NewFileSystemLabel $NewLabel -Confirm:$false | Out-Null

# 6. Recreate standard GoPro folder structure
New-Item -Path $goproFolder -ItemType Directory -Force | Out-Null

Write-Host "Format complete! ${DriveLetter}: is ready for your GoPro." -ForegroundColor Green
exit 0
