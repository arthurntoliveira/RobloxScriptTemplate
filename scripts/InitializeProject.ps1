[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Z][A-Za-z0-9]*$')]
    [string]$ProjectName,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[a-z0-9-]+/[a-z0-9-]+$')]
    [string]$PackageName,

    [ValidatePattern('^[A-Za-z][A-Za-z0-9_]*$')]
    [string]$DataStoreName = 'PlayerData',

    [ValidateScript({ ($_ | Where-Object { $_ -le 0 }).Count -eq 0 })]
    [long[]]$ProductionPlaceIds = @()
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repositoryRoot = Split-Path -Parent $PSScriptRoot
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)

function Read-ProjectFile {
    param([string]$RelativePath)

    $path = Join-Path $repositoryRoot $RelativePath
    return [System.IO.File]::ReadAllText($path)
}

function Write-ProjectFile {
    param(
        [string]$RelativePath,
        [string]$Content
    )

    $path = Join-Path $repositoryRoot $RelativePath
    [System.IO.File]::WriteAllText($path, $Content, $utf8NoBom)
}

function Replace-Required {
    param(
        [string]$Content,
        [string]$Pattern,
        [string]$Replacement,
        [string]$Description
    )

    if (-not [regex]::IsMatch($Content, $Pattern)) {
        throw "Could not update $Description. The template format may have changed."
    }

    return [regex]::Replace($Content, $Pattern, $Replacement, 1)
}

$defaultProject = Read-ProjectFile 'default.project.json'
$defaultProject = Replace-Required $defaultProject '(?m)^  "name": "[^"]+",' "  `"name`": `"$ProjectName`"," 'default.project.json'

$testProject = Read-ProjectFile 'test.project.json'
$testProject = Replace-Required $testProject '(?m)^  "name": "[^"]+",' "  `"name`": `"${ProjectName}Tests`"," 'test.project.json'

$gameConfig = Read-ProjectFile 'src/Shared/Config/GameConfig.luau'
$gameConfig = Replace-Required $gameConfig 'ProjectName = "[^"]+"' "ProjectName = `"$ProjectName`"" 'GameConfig.ProjectName'
$gameConfig = Replace-Required $gameConfig '(?m)^\t\tName = "[^"]+"' "`t`tName = `"$DataStoreName`"" 'GameConfig.DataStore.Name'
$placeIdList = ($ProductionPlaceIds | ForEach-Object { $_.ToString() }) -join ', '
$formattedPlaceIds = if ($placeIdList.Length -eq 0) { '{}' } else { "{ $placeIdList }" }
$gameConfig = Replace-Required $gameConfig 'ProductionPlaceIds = \{[^\r\n]*\} :: \{ number \},' "ProductionPlaceIds = $formattedPlaceIds :: { number }," 'ProductionPlaceIds'

$wallyManifest = Read-ProjectFile 'wally.toml'
$wallyManifest = Replace-Required $wallyManifest '(?m)^name = "[^"]+"$' "name = `"$PackageName`"" 'wally.toml package name'

$wallyLock = Read-ProjectFile 'wally.lock'
$wallyLock = Replace-Required $wallyLock '(?ms)(\[\[package\]\]\r?\nname = ")[^"]+("\r?\nversion = "0\.1\.0")' "`${1}$PackageName`${2}" 'wally.lock root package name'

Write-ProjectFile 'default.project.json' $defaultProject
Write-ProjectFile 'test.project.json' $testProject
Write-ProjectFile 'src/Shared/Config/GameConfig.luau' $gameConfig
Write-ProjectFile 'wally.toml' $wallyManifest
Write-ProjectFile 'wally.lock' $wallyLock

Write-Host "Project initialized as $ProjectName."
Write-Host 'Review GameConfig, DataSchema, and Definitions before implementing gameplay.'
Write-Host 'Run: rokit install; wally install; rojo build default.project.json -o build.rbxl'
