[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not $IsWindows -or -not [Environment]::Is64BitProcess) {
    throw 'Detached PE verification requires 64-bit Windows.'
}

$repositoryRoot = Split-Path $PSScriptRoot -Parent
$emitter = Join-Path $repositoryRoot 'experiments/Emit-RyuJitDetachedPE.ps1'
$outputRoot = Join-Path $repositoryRoot 'build/detached-pe'
New-Item -ItemType Directory -Force -Path $outputRoot | Out-Null

function Test-PeShape {
    param([Parameter(Mandatory)][string] $Path)

    $bytes = [IO.File]::ReadAllBytes($Path)
    $peOffset = [BitConverter]::ToInt32($bytes, 0x3C)
    if ([BitConverter]::ToUInt32($bytes, $peOffset) -ne 0x00004550) {
        throw "Output is not a PE image: $Path"
    }
    $sectionCount = [BitConverter]::ToUInt16($bytes, $peOffset + 6)
    $optionalHeader = $peOffset + 24
    $optionalHeaderMagic = [BitConverter]::ToUInt16($bytes, $optionalHeader)
    if ($optionalHeaderMagic -ne 0x020B) { throw "Output is not PE32+: $Path" }
    $clrDirectory = $optionalHeader + 112 + (14 * 8)
    $clrRva = [BitConverter]::ToUInt32($bytes, $clrDirectory)
    $clrSize = [BitConverter]::ToUInt32($bytes, $clrDirectory + 4)
    if ($sectionCount -ne 2 -or $clrRva -ne 0 -or $clrSize -ne 0) {
        throw "Unexpected PE shape: sections=$sectionCount CLR=($clrRva,$clrSize)."
    }
}

$results = [Collections.Generic.List[object]]::new()

foreach ($personality in 'Arithmetic', 'Remedy', 'CalculatorDisplay') {
    $path = Join-Path $outputRoot "$personality.exe"
    $result = & $emitter -OutputPath $path -Personality $personality
    Test-PeShape -Path $path

    $expected = if ($personality -eq 'Arithmetic') {
        [uint32]$result.ExpectedRyuJitResult
    } else {
        [uint32]0
    }
    if ($result.Status -ne 'PASS' -or [uint32]$result.ExitCode -ne $expected) {
        throw "$personality exit code $($result.ExitCode) did not equal $expected."
    }
    $results.Add($result)
}

$publicationExitCode = [uint32]73
$manifestName = "DirectPort_Producer_Manifest_$PID"
$mapping = [IO.MemoryMappedFiles.MemoryMappedFile]::CreateNew($manifestName, 4096)
$view = $mapping.CreateViewAccessor()
try {
    $view.Write(0, [uint64]$publicationExitCode)
    $view.Flush()
    $path = Join-Path $outputRoot 'Publication.exe'
    $result = & $emitter -OutputPath $path -Personality Publication -ProducerPid $PID
    Test-PeShape -Path $path
    if ($result.Status -ne 'PASS' -or [uint32]$result.ExitCode -ne $publicationExitCode) {
        throw "Publication exit code $($result.ExitCode) did not equal $publicationExitCode."
    }
    $results.Add($result)
}
finally {
    $view.Dispose()
    $mapping.Dispose()
}

if ($results.Count -ne 4) {
    throw "Expected four personality results; received $($results.Count)."
}

[pscustomobject]@{
    Passed = $true
    Personalities = $results.ToArray()
    AssertedExitCodes = [ordered]@{
        Arithmetic = 'detached process ID + 0x1234'
        Publication = $publicationExitCode
        Remedy = 0
        CalculatorDisplay = 0
    }
}
