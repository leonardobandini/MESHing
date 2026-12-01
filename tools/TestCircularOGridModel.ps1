# Local SAP2000 regression on a disposable model copy; never opens the source for editing.
param([Parameter(Mandatory=$true)][string]$Source,
      [Parameter(Mandatory=$true)][string]$Plugin,
      [Parameter(Mandatory=$true)][string]$Results,
      [string[]]$Areas=@('1','2','3'),
      [int]$MinimumChords=8, [decimal]$WidthDiameters=1,
      [string]$Size='0.01m', [string]$Diameter='0.02m',
      [string]$HoleGroup='BOLTS', [string]$OpeningGroup='SHAFT',
      [switch]$DisableOptimize, [switch]$DisableReposition, [switch]$UseDefaults)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$temp=[IO.Path]::GetFullPath((Join-Path $env:TEMP 'opencode')).TrimEnd('\')+'\'
$destination=[IO.Path]::GetFullPath($Results)
if (-not $destination.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -or
    (Test-Path -LiteralPath $destination) -or
    -not (Test-Path -LiteralPath (Split-Path -Parent $destination) -PathType Container) -or
    -not (Test-Path -LiteralPath $Source -PathType Leaf) -or
    -not (Test-Path -LiteralPath $Plugin -PathType Leaf)) { throw 'Use existing source/plugin and a new results folder under TEMP\opencode.' }
$runner=Join-Path $root 'bin\Release\net48\RunTest01Fast.dll'
if (-not (Test-Path -LiteralPath $runner -PathType Leaf)) { throw 'Build RunTest01Fast.csproj first.' }
$hash=(Get-FileHash -LiteralPath $Source -Algorithm SHA256).Hash
New-Item -ItemType Directory -Path $destination | Out-Null
$input=Join-Path $destination 'Steel_Plate-input.sdb'
$output=Join-Path $destination 'Steel_Plate-meshed.sdb'
Copy-Item -LiteralPath $Source -Destination $input
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
[Reflection.Assembly]::LoadFrom($runner) | Out-Null
$settings=@{
    SAP_GMSH_V2_ATOMIC_OGRID='1'; SAP_GMSH_V2_ATOMIC_MINIMUM_CHORDS=[string]$MinimumChords
    SAP_GMSH_V2_ATOMIC_WIDTH_DIAMETERS=$WidthDiameters.ToString([Globalization.CultureInfo]::InvariantCulture)
    SAP_QUAD_ATOMIC_BACKUP='0'
    SAP_GMSH_V2_SETTINGS_TRACE_DIR=$destination; SAP_GMSH_V2_SETTINGS_PATH=(Join-Path $destination 'options.json')
    SAP_QUAD_MESH_TRACE_DIR=$destination; SAP_QUAD_BOUNDARY_TRACE_DIR=$destination
    SAP_QUAD_FAST_IMPORT_LOG_PATH=(Join-Path $destination 'fast-import.log')
    SAP_QUAD_ATOMIC_CLOSE_APPLY='1'; SAP_QUAD_LEAVE_COMPLETED_DIALOG='0'
    SAP_GMSH_V2_ATOMIC_UI_PREVIEW='1'; SAP_GMSH_V2_ATOMIC_UI_SCREENSHOT=(Join-Path $destination 'ui.png')
    SAP_QUAD_COMPLETION_TRACE=(Join-Path $destination 'completed.txt')
}
if ($UseDefaults) {
    $settings.SAP_GMSH_V2_ATOMIC_MINIMUM_CHORDS = $null
    $settings.SAP_GMSH_V2_ATOMIC_WIDTH_DIAMETERS = $null
}
if ($DisableOptimize -or $DisableReposition) {
    $settings.SAP_GMSH_V2_ATOMIC_PREVIEW_VALUES_JSON = @{
        MaxMeters=0.01;MinMeters=0;Algorithm=5;SwitchOnFailure=$true
        Recombine=$true;Recombination=0;NodeRepositioning=(-not $DisableReposition);Optimize=(-not $DisableOptimize)
        Optimizer=0;SmoothingSteps=1
    } | ConvertTo-Json -Compress
}
$old=@{}
foreach($key in $settings.Keys){$old[$key]=[Environment]::GetEnvironmentVariable($key);[Environment]::SetEnvironmentVariable($key,$settings[$key])}
$started=$false
try {
    [RunTest01Fast]::StartIsolatedPersistentSap(); $started=$true
    [RunTest01Fast]::RunAtomicExampleWithTimeout($input,$output,$Plugin,
        [string[]]$Areas,[string[]]@(),[string[]]@(),$Size,
        $HoleGroup,$Diameter,$OpeningGroup,$false,$true,
        'General Purpose','xy',(Join-Path $destination 'model40-result.svg'),600)
    if (-not (Test-Path -LiteralPath $output -PathType Leaf)) { throw 'Meshed model missing.' }
    "MODEL40=PASS OUTPUT=$output"
} finally {
    if($started){[RunTest01Fast]::StopIsolatedPersistentSap()}
    foreach($key in $old.Keys){[Environment]::SetEnvironmentVariable($key,$old[$key])}
    if((Get-FileHash -LiteralPath $Source -Algorithm SHA256).Hash -ne $hash){throw 'Source model changed.'}
}
