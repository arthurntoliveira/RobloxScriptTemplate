[CmdletBinding()]
param(
    [ValidateRange(10, 900)]
    [int]$TimeoutSeconds = 120,

    [switch]$SkipDependencyInstall
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$testProjectPath = Join-Path $projectRoot "test.project.json"
$testRunnerPath = Join-Path $projectRoot "tests\RunTests.cli.luau"
$temporaryPrefix = "RobloxProject-Tests-"
$temporaryRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("{0}{1}" -f $temporaryPrefix, [guid]::NewGuid())
$testPlacePath = Join-Path $temporaryRoot "test.rbxl"
$outputPath = Join-Path $temporaryRoot "testez-output.log"
$studioProcess = $null

function Invoke-ProjectTool {
    param(
        [Parameter(Mandatory)]
        [string]$Command,

        [Parameter(Mandatory)]
        [string[]]$Arguments
    )

    & $Command @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "Command failed: $Command $($Arguments -join ' ')"
    }
}

function Find-RobloxStudio {
    $versionsDirectory = Join-Path $env:LOCALAPPDATA "Roblox\Versions"
    if (-not (Test-Path -LiteralPath $versionsDirectory -PathType Container)) {
        throw "Roblox Studio installation directory was not found."
    }

    $studio = Get-ChildItem -LiteralPath $versionsDirectory -Filter "RobloxStudioBeta.exe" -File -Recurse |
        Sort-Object LastWriteTimeUtc -Descending |
        Select-Object -First 1

    if ($null -eq $studio) {
        throw "RobloxStudioBeta.exe was not found. Install or update Roblox Studio and try again."
    }

    return $studio.FullName
}

function Get-TestSummary {
    param(
        [Parameter(Mandatory)]
        [string]$Output
    )

    $summaryMatch = [regex]::Match($Output, "TESTEZ_RUN_FINISHED failures=(\d+)")
    if (-not $summaryMatch.Success) {
        throw "Roblox Studio exited without a TestEZ completion marker. Review the output above."
    }

    return [int]$summaryMatch.Groups[1].Value
}

try {
    Set-Location $projectRoot
    New-Item -ItemType Directory -Path $temporaryRoot | Out-Null

    if (-not $SkipDependencyInstall) {
        Write-Host "Installing locked dependencies..."
        $lockfilePath = Join-Path $projectRoot "wally.lock"
        $lockHashBefore = (Get-FileHash -LiteralPath $lockfilePath -Algorithm SHA256).Hash
        Invoke-ProjectTool -Command "wally" -Arguments @("install")
        $lockHashAfter = (Get-FileHash -LiteralPath $lockfilePath -Algorithm SHA256).Hash

        if ($lockHashBefore -ne $lockHashAfter) {
            throw "wally.lock changed during installation. Review and commit the dependency update before testing again."
        }
    }

    Write-Host "Building the isolated test place..."
    Invoke-ProjectTool -Command "rojo" -Arguments @("build", $testProjectPath, "-o", $testPlacePath)

    $studioPath = Find-RobloxStudio
    $studioArguments = @(
        "--task", "RunScript",
        "--localPlaceFile", ('"{0}"' -f $testPlacePath),
        "--runScriptFile", ('"{0}"' -f $testRunnerPath),
        "--outputFile", ('"{0}"' -f $outputPath),
        "--quitAfterExecution"
    )

    Write-Host "Running TestEZ in Roblox Studio..."
    $studioProcess = Start-Process `
        -FilePath $studioPath `
        -ArgumentList $studioArguments `
        -WindowStyle Hidden `
        -PassThru

    if (-not $studioProcess.WaitForExit($TimeoutSeconds * 1000)) {
        Stop-Process -Id $studioProcess.Id -Force -ErrorAction SilentlyContinue
        throw "Roblox Studio did not finish within $TimeoutSeconds seconds."
    }

    if (-not (Test-Path -LiteralPath $outputPath -PathType Leaf)) {
        throw "Roblox Studio did not create the TestEZ output file."
    }

    $testOutput = Get-Content -LiteralPath $outputPath -Raw
    Write-Host $testOutput

    $failureCount = Get-TestSummary -Output $testOutput
    if ($failureCount -gt 0) {
        throw "TestEZ reported $failureCount failing test(s)."
    }

    Write-Host "TestEZ passed with 0 failures." -ForegroundColor Green
}
finally {
    Set-Location $projectRoot

    if ($null -ne $studioProcess -and -not $studioProcess.HasExited) {
        Stop-Process -Id $studioProcess.Id -Force -ErrorAction SilentlyContinue
    }

    $resolvedTempBase = [System.IO.Path]::GetFullPath([System.IO.Path]::GetTempPath())
    $resolvedTemporaryRoot = [System.IO.Path]::GetFullPath($temporaryRoot)
    if (
        $resolvedTemporaryRoot.StartsWith($resolvedTempBase, [System.StringComparison]::OrdinalIgnoreCase) -and
        (Split-Path -Leaf $resolvedTemporaryRoot).StartsWith($temporaryPrefix, [System.StringComparison]::Ordinal)
    ) {
        Remove-Item -LiteralPath $resolvedTemporaryRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
