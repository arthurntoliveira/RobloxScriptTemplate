[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Z][A-Za-z0-9]*$')]
    [string]$ProjectName,

    # Display name of your studio or team, for example "Dungeon Forge" or "DungeonForge".
    # Saved to GameConfig.StudioName and used as the Wally scope ("dungeon-forge").
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Za-z0-9]([A-Za-z0-9 .-]{0,48}[A-Za-z0-9.])?$')]
    [string]$StudioName,

    # Optional. Defaults to "<studio-scope>/<project-name>", for example "dungeon-forge/dungeon-heroes".
    [ValidatePattern('^[a-z0-9-]+/[a-z0-9-]+$')]
    [string]$PackageName,

    [ValidatePattern('^[A-Za-z][A-Za-z0-9_]*$')]
    [string]$DataStoreName = 'PlayerData',

    # Required on purpose: pass the live place IDs, or @() explicitly if the game is not
    # published yet. Unlisted places save to the isolated Development store.
    [Parameter(Mandatory = $true)]
    [AllowEmptyCollection()]
    [ValidateScript({ @($_ | Where-Object { $_ -le 0 }).Count -eq 0 })]
    [long[]]$ProductionPlaceIds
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

# "DungeonForge", "No Brains Productions" or "dungeon.forge" become "dungeon-forge", "no-brains-productions" and "dungeon-forge".
function ConvertTo-KebabCase {
    param([string]$Value)

    $words = [regex]::Replace($Value, '(?<=[a-z0-9])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])', '-')
    $kebab = [regex]::Replace($words.ToLowerInvariant(), '[^a-z0-9]+', '-').Trim('-')
    if ($kebab.Length -eq 0) {
        throw "Could not derive a Wally name from '$Value'."
    }

    return $kebab
}

$studioScope = ConvertTo-KebabCase $StudioName
if (-not $PackageName) {
    $PackageName = "$studioScope/$(ConvertTo-KebabCase $ProjectName)"
}

$defaultProject = Read-ProjectFile 'default.project.json'
$defaultProject = Replace-Required $defaultProject '(?m)^  "name": "[^"]+",' "  `"name`": `"$ProjectName`"," 'default.project.json'

$testProject = Read-ProjectFile 'test.project.json'
$testProject = Replace-Required $testProject '(?m)^  "name": "[^"]+",' "  `"name`": `"${ProjectName}Tests`"," 'test.project.json'

$gameConfig = Read-ProjectFile 'src/Shared/Config/GameConfig.luau'
$gameConfig = Replace-Required $gameConfig 'ProjectName = "[^"]+"' "ProjectName = `"$ProjectName`"" 'GameConfig.ProjectName'
$gameConfig = Replace-Required $gameConfig 'StudioName = "[^"]+"' "StudioName = `"$StudioName`"" 'GameConfig.StudioName'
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

Write-Host "Project initialized as $ProjectName by $StudioName (Wally package $PackageName)."
if ($ProductionPlaceIds.Count -eq 0) {
    Write-Warning 'No production place IDs were given: every live server will use the Development store. Add them to GameConfig.DataStore.ProductionPlaceIds before launch.'
}
Write-Host 'Next steps:'
Write-Host '  1. Review GameConfig, DataSchema, Definitions, Products, and GamePasses.'
Write-Host '  2. Remove the Ping example (PingService, PingController, Ping/Pong definitions).'
Write-Host '  3. In Creator Hub, register the RTBF key template "<KeyPrefix>{UserId}" for the player data stores.'
Write-Host '  4. Run: rokit install; wally install; .\scripts\RunTests.ps1'
Write-Host 'See docs/getting-started.md for the full guide and launch checklist.'

