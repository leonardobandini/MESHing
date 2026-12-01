# Generate an API-derived 3D diagram from an isolated SAP copy for the local PDF.
param([Parameter(Mandatory=$true)][string]$Source,
      [Parameter(Mandatory=$true)][string]$OutputSvg)
$ErrorActionPreference='Stop'
$temp=[IO.Path]::GetFullPath((Join-Path $env:TEMP 'opencode')) + [IO.Path]::DirectorySeparatorChar
$sourceFull=[IO.Path]::GetFullPath($Source)
$outputFull=[IO.Path]::GetFullPath($OutputSvg)
if (-not $sourceFull.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -or
    -not $outputFull.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -or
    -not (Test-Path -LiteralPath $sourceFull -PathType Leaf) -or
    -not (Test-Path -LiteralPath (Split-Path -Parent $outputFull) -PathType Container) -or
    [IO.Path]::GetExtension($outputFull) -ne '.svg') {
    throw 'Use a verified source copy and an existing output directory under TEMP\opencode.'
}
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
[Reflection.Assembly]::LoadFrom((Join-Path (Split-Path -Parent $PSScriptRoot) 'bin\Release\net48\RunTest01Fast.dll')) | Out-Null
$hash=(Get-FileHash -LiteralPath $sourceFull -Algorithm SHA256).Hash
$started=$false
try {
    [RunTest01Fast]::StartIsolatedPersistentSap(); $started=$true
    $sap=[RunTest01Fast].GetField('persistentSap',[Reflection.BindingFlags]'Static,NonPublic').GetValue($null)
    $model=$sap.SapModel
    if ($model.File.OpenFile($sourceFull) -ne 0) { throw 'Unable to open model copy.' }
    # A geometry-only illustration: do not inherit the atomic runner's
    # unrelated default point selection (11-14).
    foreach ($field in @('selectedAreas','selectedPoints','selectedFrames')) {
        [RunTest01Fast].GetField($field,[Reflection.BindingFlags]'Static,NonPublic').SetValue(
            $null,[string[]]@())
    }
    $method=[RunTest01Fast].GetMethod('RenderDetailedModelDiagram',
        [Reflection.BindingFlags]'Static,NonPublic')
    $method.Invoke($null,[object[]]@($model,$outputFull,'3d',
        'SAP2000 - modello 29/tutto.sdb - geometria originale',$false)) | Out-Null
    if (-not (Test-Path -LiteralPath $outputFull -PathType Leaf) -or
        -not (Test-Path -LiteralPath ([IO.Path]::ChangeExtension($outputFull,'.png')) -PathType Leaf) -or
        (Get-FileHash -LiteralPath $sourceFull -Algorithm SHA256).Hash -ne $hash) {
        throw 'Diagram incomplete or source copy changed.'
    }
    "MODEL_DIAGRAM=$([IO.Path]::ChangeExtension($outputFull,'.png'))"
} finally {
    if ($started) { [RunTest01Fast]::StopIsolatedPersistentSap() }
}
