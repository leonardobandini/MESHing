# Verify the production bulk selector on a disposable SAP2000 copy only.
param([Parameter(Mandatory=$true)][string]$SourceCopy, [int]$AreaCount=6127,
    [switch]$LockBeforeSelection)
$ErrorActionPreference='Stop'
$safe=[IO.Path]::GetFullPath((Join-Path $env:TEMP 'opencode')).TrimEnd('\')+'\'
$source=[IO.Path]::GetFullPath($SourceCopy)
if(-not $source.StartsWith($safe,[StringComparison]::OrdinalIgnoreCase) -or
    -not (Test-Path -LiteralPath $source -PathType Leaf) -or $AreaCount -lt 1){throw 'Use a disposable source under TEMP\opencode.'}
$hash=(Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
[Reflection.Assembly]::LoadFrom((Join-Path $PSScriptRoot '..\bin\Release\net48\RunTest01Fast.dll')) | Out-Null
$assembly=[Reflection.Assembly]::LoadFrom((Join-Path $PSScriptRoot '..\SapQuadTransitionPlugin\bin\Release\net48\SapQuadTransitionPlugin.dll'))
$selector=$assembly.GetType('SapQuadTransitionPlugin.cPlugin',$true).GetMethod('SelectDiagnosticAreasByTemporaryGroup',
    [Reflection.BindingFlags]'NonPublic,Static')
$started=$false
try {
    [RunTest01Fast]::StartIsolatedPersistentSap();$started=$true
    $owned=[RunTest01Fast].GetField('persistentSap',[Reflection.BindingFlags]'Static,NonPublic').GetValue($null)
    if($owned.SapModel.File.OpenFile($source) -ne 0){throw 'Cannot open disposable model.'}
    $sapPid=[RunTest01Fast].GetField('persistentSapPid',[Reflection.BindingFlags]'Static,NonPublic').GetValue($null)
    $model=(New-Object CSiAPIv1.Helper).GetObjectProcess('CSI.SAP2000.API.SapObject',$sapPid).SapModel
    $count=0;$all=$null
    if($model.AreaObj.GetNameList([ref]$count,[ref]$all) -ne 0 -or $count -lt $AreaCount){throw 'Not enough areas.'}
    $target=[string[]]@($all | Select-Object -First $AreaCount)
    $groups=0;$groupNames=$null
    if($model.GroupDef.GetNameList([ref]$groups,[ref]$groupNames) -ne 0){throw 'Cannot read original groups.'}
    $existing='SAP_wall 700mm - MESH';$before=0;$types=$null;$members=$null
    if($model.GroupDef.GetAssignments($existing,[ref]$before,[ref]$types,[ref]$members) -ne 0){throw 'Cannot read existing assignments.'}
    if($LockBeforeSelection -and $model.SetModelIsLocked($true) -ne 0){throw 'Cannot lock test model.'}
    $timer=[Diagnostics.Stopwatch]::StartNew()
    $selector.Invoke($null,[object[]]@($model,$target)) | Out-Null
    $selected=0;$selectedTypes=$null;$selectedNames=$null
    if($model.SelectObj.GetSelected([ref]$selected,[ref]$selectedTypes,[ref]$selectedNames) -ne 0 -or
        $selected -ne $AreaCount -or @($selectedTypes | Where-Object {$_ -ne 5}).Count){throw 'Bulk selection differs.'}
    $groupCount=0;$afterGroups=$null
    if($model.GroupDef.GetNameList([ref]$groupCount,[ref]$afterGroups) -ne 0 -or
        $groupCount -ne $groups -or @($afterGroups | Where-Object {$_ -notin $groupNames}).Count){throw 'Temporary group remains.'}
    $after=0;$afterTypes=$null;$afterNames=$null
    if($model.GroupDef.GetAssignments($existing,[ref]$after,[ref]$afterTypes,[ref]$afterNames) -ne 0 -or
        $after -ne $before){throw 'An existing group changed.'}
    "FAST_DIAGNOSTIC_SELECTION=PASS areas=$AreaCount seconds=$($timer.Elapsed.TotalSeconds) existing_group=$after"
    try {
        $selector.Invoke($null,[object[]]@($model,[string[]]@($target[0],'__MESHing_missing_area__'))) | Out-Null
        throw 'Expected invalid-area failure.'
    } catch {
        if($_.Exception.InnerException -eq $null -or
            $_.Exception.InnerException.Message -notmatch 'assigning diagnostic area') { throw }
    }
    $post=0;$postNames=$null
    if($model.GroupDef.GetNameList([ref]$post,[ref]$postNames) -ne 0 -or
        $post -ne $groups){throw 'Failure left a temporary group.'}
    $stillSelected=0;$stillTypes=$null;$stillNames=$null
    if($model.SelectObj.GetSelected([ref]$stillSelected,[ref]$stillTypes,[ref]$stillNames) -ne 0 -or
        $stillSelected -ne $AreaCount){throw 'Failed selection changed the previous selection.'}
    'FAILURE_CLEANUP=PASS'
} finally {
    if($started){[RunTest01Fast]::StopIsolatedPersistentSap()}
    if((Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $hash){throw 'Disposable file changed.'}
}
