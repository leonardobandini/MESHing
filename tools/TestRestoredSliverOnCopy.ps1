# Stage only the backend change and run Generate on a disposable copy of the open selection.
param([Parameter(Mandatory=$true)][int]$SapPid)
$ErrorActionPreference='Stop'
$parent=Join-Path $env:TEMP 'opencode'
$root=Split-Path -Parent $PSScriptRoot
$installed=Join-Path $env:LOCALAPPDATA 'Programs\SAP2000QuadMesher'
$backend=Join-Path $root 'SapQuadTransitionPlugin\sap_gmsh_mesher.py'
$stage=Join-Path $parent ('sliver-restored-package-'+[Guid]::NewGuid().ToString('N'))
$results=Join-Path $parent ('sliver-restored-run-'+[Guid]::NewGuid().ToString('N'))
if(-not (Test-Path -LiteralPath $parent -PathType Container) -or
   -not (Test-Path -LiteralPath $installed -PathType Container) -or
   -not (Test-Path -LiteralPath $backend -PathType Leaf) -or
   (Test-Path -LiteralPath $stage) -or (Test-Path -LiteralPath $results)){
    throw 'Expected installed plugin, restored backend, and fresh TEMP\opencode destinations.'
}
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
$active=(New-Object CSiAPIv1.Helper).GetObjectProcess('CSI.SAP2000.API.SapObject',$SapPid).SapModel
$source=$active.GetModelFilename($true)
$hash=(Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
$count=0;$types=$null;$names=$null
if($active.SelectObj.GetSelected([ref]$count,[ref]$types,[ref]$names) -ne 0){throw 'Cannot read selected objects.'}
$signature=@(for($i=0;$i -lt $count;$i++){[string]$types[$i]+':'+$names[$i]}) -join '|'
Copy-Item -LiteralPath $installed -Destination $stage -Recurse
try {
    Copy-Item -LiteralPath $backend -Destination (Join-Path $stage 'sap_gmsh_mesher.py') -Force
    $env:SAP_QUAD_BOUNDARY_TRACE_DIR=$results
    $env:SAP_GMSH_V2_SETTINGS_TRACE_DIR=$results
    $env:SAP_QUAD_MESH_TRACE_DIR=$results
    $env:SAP_QUAD_FAST_IMPORT_LOG_PATH=Join-Path $results 'fast-import.log'
    try {
        & (Join-Path $root 'tools\BenchmarkOpenSapUndo.ps1') -SapPid $SapPid `
            -Plugin (Join-Path $stage 'SapQuadTransitionPlugin.dll') -ResultsRoot $results `
            -Size '0.6m' -TimeoutSeconds 1200 -Apply
        throw 'Generate unexpectedly reached SAP import.'
    } catch {
        if($_.Exception.ToString() -notmatch 'Near-collinear triangle at') {throw}
    }
    if(Test-Path -LiteralPath (Join-Path $results 'fast-import.log') -PathType Leaf){
        throw 'FAST import ran after the collinearity diagnostic.'
    }
    $after=0;$afterTypes=$null;$afterNames=$null
    if($active.SelectObj.GetSelected([ref]$after,[ref]$afterTypes,[ref]$afterNames) -ne 0 -or
       $after -ne $count -or
       (@(for($i=0;$i -lt $after;$i++){[string]$afterTypes[$i]+':'+$afterNames[$i]}) -join '|') -ne $signature -or
       (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $hash){
        throw 'Open model or its original selection changed.'
    }
    "RESTORED_SLIVER=PASS NO_FAST_IMPORT=PASS ORIGINAL_UNCHANGED=PASS RESULTS=$results"
} finally {
    Remove-Item Env:SAP_QUAD_BOUNDARY_TRACE_DIR,Env:SAP_GMSH_V2_SETTINGS_TRACE_DIR,Env:SAP_QUAD_MESH_TRACE_DIR,Env:SAP_QUAD_FAST_IMPORT_LOG_PATH -ErrorAction SilentlyContinue
    # The runner loads this DLL in the present PowerShell process; Windows may
    # keep that one staged file locked until the test process exits.
    Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
}
