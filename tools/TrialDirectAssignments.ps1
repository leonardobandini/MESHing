# Exercise FAST final numeric names and disk rollback with object assignments.
param([Parameter(Mandatory=$true)][string]$ResultsRoot, [switch]$Undo, [switch]$Design,
      [switch]$LegacyFast,
      [string]$Plugin='')
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$temp=[IO.Path]::GetFullPath((Join-Path $env:TEMP 'opencode')) + [IO.Path]::DirectorySeparatorChar
$results=[IO.Path]::GetFullPath($ResultsRoot)
if (-not $results.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -or
    (Test-Path -LiteralPath $results) -or
    -not (Test-Path -LiteralPath (Split-Path -Parent $results) -PathType Container)) {
    throw 'The result must be a new folder under TEMP\opencode.'
}
if (-not $Plugin) { $Plugin=Join-Path $root 'SapQuadTransitionPlugin\bin\Release\net48\SapQuadTransitionPlugin.dll' }
$fixture=Join-Path $root 'examples\atomic\models\nTEST001.sdb'
$hash=(Get-FileHash -LiteralPath $fixture -Algorithm SHA256).Hash
New-Item -ItemType Directory -Path $results | Out-Null
$copy=Join-Path $results 'nTEST001-input.sdb'
$output=Join-Path $results 'nTEST001-result.sdb'
Copy-Item -LiteralPath $fixture -Destination $copy
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
[Reflection.Assembly]::LoadFrom((Join-Path $root 'bin\Release\net48\RunTest01Fast.dll')) | Out-Null
$keys=@('SAP_QUAD_ATOMIC_PARENT_FIXTURE','SAP_QUAD_ATOMIC_EDGE_FIXTURE',
    'SAP_QUAD_ATOMIC_DESIGN_FIXTURE','SAP_QUAD_ATOMIC_ALLOW_DESIGN_LOSS',
    'SAP_QUAD_ATOMIC_UNDO','SAP_QUAD_ATOMIC_BACKUP','SAP_QUAD_TRIAL_DIRECT_COMMIT',
    'SAP_QUAD_PROFILE_DIR','SAP_GMSH_V2_SETTINGS_PATH','SAP_QUAD_UNDO_TRACE')
$previous=@{}
foreach ($key in $keys) { $previous[$key]=[Environment]::GetEnvironmentVariable($key) }
$started=$false
try {
    $env:SAP_QUAD_ATOMIC_PARENT_FIXTURE='1'
    $env:SAP_QUAD_ATOMIC_EDGE_FIXTURE='1'
    $env:SAP_QUAD_ATOMIC_DESIGN_FIXTURE=if ($Design) { '1' } else { '0' }
    $env:SAP_QUAD_ATOMIC_ALLOW_DESIGN_LOSS='1'
    $env:SAP_QUAD_ATOMIC_UNDO=if ($Undo) { '1' } else { '0' }
    $env:SAP_QUAD_ATOMIC_BACKUP='0'
    $env:SAP_QUAD_TRIAL_DIRECT_COMMIT=if ($LegacyFast) { '0' } else { '1' }
    $env:SAP_QUAD_PROFILE_DIR=$results
    $env:SAP_GMSH_V2_SETTINGS_PATH=Join-Path $results 'options.json'
    $env:SAP_QUAD_UNDO_TRACE=Join-Path $results 'undo.log'
    [RunTest01Fast]::StartIsolatedPersistentSap(); $started=$true
    [RunTest01Fast]::RunAtomicExampleWithTimeout($copy,$output,$Plugin,
        [string[]]@('A1'),[string[]]@(),[string[]]@(),'0.2m','',
        '0.05m','',$false,$true,'General Purpose','xy','',600)
    if ((Get-FileHash -LiteralPath $fixture -Algorithm SHA256).Hash -ne $hash -or
        -not (Test-Path -LiteralPath $output -PathType Leaf)) {
        throw 'Fixture changed or result missing.'
    }
    "DIRECT_ASSIGNMENT_PASS undo=$Undo result=$output"
} finally {
    if ($started) { [RunTest01Fast]::StopIsolatedPersistentSap() }
    foreach ($key in $keys) { [Environment]::SetEnvironmentVariable($key,$previous[$key]) }
}
