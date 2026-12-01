# Exercise cancellation via the progress controller on a disposable host model.
param([Parameter(Mandatory=$true)][ValidateSet('SAP2000','CSiBridge')][string]$HostKind,
      [Parameter(Mandatory=$true)][string]$Plugin,
      [Parameter(Mandatory=$true)][string]$ResultsRoot,
      [switch]$Fast)
$ErrorActionPreference='Stop'
$temp=[IO.Path]::GetFullPath((Join-Path $env:TEMP 'opencode')) + '\'
$results=[IO.Path]::GetFullPath($ResultsRoot)
if (-not $results.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -or
    (Test-Path -LiteralPath $results) -or
    -not (Test-Path -LiteralPath (Split-Path -Parent $results) -PathType Container) -or
    -not (Test-Path -LiteralPath $Plugin -PathType Leaf)) { throw 'Unsafe cancel probe paths.' }
$root=Split-Path -Parent $PSScriptRoot
$install="C:\Program Files\Computers and Structures\$HostKind 27"
$exe=Join-Path $install "$HostKind.exe"
$api=Join-Path $install 'CSiAPIv1.dll'
$fixture=Join-Path $root 'examples\atomic\models\nTEST001.sdb'
$original=(Get-FileHash -LiteralPath $fixture -Algorithm SHA256).Hash
New-Item -ItemType Directory -Path $results | Out-Null
$copy=Join-Path $results 'cancel-input.sdb'
$output=Join-Path $results $(if($HostKind -eq 'CSiBridge'){'cancel-model.bdb'}else{'cancel-model.sdb'})
Copy-Item -LiteralPath $fixture -Destination $copy
Add-Type -AssemblyName System.Windows.Forms
Add-Type -Path $api
Add-Type -ReferencedAssemblies $api -TypeDefinition @'
using CSiAPIv1;
public sealed class MESHingCancelCallback : cPluginCallback {
    public bool Finished { get; private set; }
    public int ErrorFlag { get; private set; }
    public void Finish(int error) { Finished = true; ErrorFlag = error; }
}
'@
$old=@{}
foreach($key in @('SAP_QUAD_ATOMIC_SIZE','SAP_QUAD_ATOMIC_FAST','SAP_QUAD_ATOMIC_BACKUP',
    'SAP_QUAD_ATOMIC_UNDO','SAP_QUAD_ATOMIC_PROFILE','SAP_QUAD_PROFILE_DIR',
    'SAP_QUAD_UNDO_TRACE','SAP_QUAD_CANCEL_TRACE_PATH','SAP_GMSH_V2_SETTINGS_PATH',
    'SAP_QUAD_TEST_UPDATE_MANIFEST_JSON','SAP_QUAD_ATOMIC_WORKERS')) {
    $old[$key]=[Environment]::GetEnvironmentVariable($key)
}
$sap=$null
$timer=$null
try {
    $sap=([CSiAPIv1.cHelper](New-Object CSiAPIv1.Helper)).CreateObject($exe)
    if($null -eq $sap -or [int][CSiAPIv1.cOAPI].GetMethod('ApplicationStart',[Type[]]@()).Invoke(
        $sap.PSObject.BaseObject,[object[]]@()) -ne 0){throw 'Cannot start disposable host.'}
    $model=$sap.SapModel
    if($model.File.OpenFile($copy) -ne 0 -or $model.File.Save($output) -ne 0){throw 'Cannot save pre-mesh copy.'}
    $count=0;$names=$null
    if($model.AreaObj.GetNameList([ref]$count,[ref]$names) -ne 0 -or $count -ne 1){throw 'Unexpected fixture areas.'}
    $guid=''; if($model.AreaObj.GetGUID('A1',[ref]$guid) -ne 0){throw 'No source GUID.'}
    $model.SelectObj.ClearSelection() | Out-Null
    if($model.AreaObj.SetSelected('A1',$true,[CSiAPIv1.eItemType]::Objects) -ne 0){throw 'Cannot select the source area.'}
    $env:SAP_QUAD_ATOMIC_SIZE='0.01m'
    $env:SAP_QUAD_ATOMIC_FAST=if($Fast){'1'}else{'0'}
    $env:SAP_QUAD_ATOMIC_BACKUP='0'
    $env:SAP_QUAD_ATOMIC_UNDO='0'
    $env:SAP_QUAD_ATOMIC_PROFILE='General Purpose'
    $env:SAP_QUAD_ATOMIC_WORKERS='1'
    $env:SAP_QUAD_PROFILE_DIR=$results
    $env:SAP_QUAD_UNDO_TRACE=Join-Path $results 'undo.log'
    $env:SAP_QUAD_CANCEL_TRACE_PATH=Join-Path $results 'stages.log'
    $env:SAP_GMSH_V2_SETTINGS_PATH=Join-Path $results 'options.json'
    $env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON='{}'
    $assembly=[Reflection.Assembly]::LoadFrom([IO.Path]::GetFullPath($Plugin))
    $type=$assembly.GetType('SapQuadTransitionPlugin.cPlugin+MeshOptionsDialog',$true)
    $field=$type.GetField('cancellationController',[Reflection.BindingFlags]'Instance,NonPublic')
    $script:requested=$false
    $timer=[Windows.Forms.Timer]::new()
    $timer.Interval=60
    $timer.Add_Tick({
        if($script:requested -or -not(Test-Path -LiteralPath (Join-Path $results 'backend-start.csv'))) {return}
        $dialog=[Windows.Forms.Application]::OpenForms | Where-Object {$_.GetType() -eq $type} | Select-Object -First 1
        if($null -eq $dialog){return}
        $controller=$field.GetValue($dialog)
        if($null -eq $controller){return}
        $script:requested=$true
        $controller.GetType().GetMethod('Request').Invoke($controller,[object[]]@()) | Out-Null
        $timer.Stop()
        'CANCEL_REQUESTED_AFTER_BACKEND_START=PASS'
    })
    $timer.Start()
    $callback=[MESHingCancelCallback]::new()
    $pluginObject=$assembly.CreateInstance('SapQuadTransitionPlugin.cPlugin')
    $null=$pluginObject.GetType().GetMethod('Main').Invoke($pluginObject,
        [object[]]@($model.PSObject.BaseObject,$callback.PSObject.BaseObject))
    $timer.Stop()
    $count=0;$names=$null;$afterGuid='';$selected=0;$types=$null;$selectedNames=$null
    if(-not $script:requested -or -not $callback.Finished -or $callback.ErrorFlag -ne 0 -or
        $model.AreaObj.GetNameList([ref]$count,[ref]$names) -ne 0 -or $count -ne 1 -or
        $names[0] -ne 'A1' -or $model.AreaObj.GetGUID('A1',[ref]$afterGuid) -ne 0 -or
        $afterGuid -ne $guid -or
        $model.SelectObj.GetSelected([ref]$selected,[ref]$types,[ref]$selectedNames) -ne 0 -or
        $selected -ne 1 -or $selectedNames[0] -ne 'A1' -or
        -not(Test-Path -LiteralPath $env:SAP_QUAD_UNDO_TRACE) -or
        (Get-Content -LiteralPath $env:SAP_QUAD_UNDO_TRACE -Raw) -notmatch 'disk-undo-phase=open-saved-model' -or
        (Get-FileHash -LiteralPath $fixture -Algorithm SHA256).Hash -ne $original) {
        throw "Cancel did not reload and restore the original: requested=$script:requested callback=$($callback.ErrorFlag) areas=$count selection=$selected."
    }
    "$HostKind CANCEL_GENERATION=PASS FAST=$Fast GUID=PASS SELECTION=PASS RELOAD_SAVED_MODEL=PASS"
} finally {
    if($timer){$timer.Stop();$timer.Dispose()}
    if($sap){try{$sap.ApplicationExit($false)}catch{}}
    foreach($key in $old.Keys){[Environment]::SetEnvironmentVariable($key,$old[$key])}
}
