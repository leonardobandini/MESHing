# Explore SAP group-assignment table on a disposable SDB copy. Never touches the open user model.
param([Parameter(Mandatory=$true)][string]$SourceCopy, [switch]$Trial, [int]$SelectedAreas=5,
    [switch]$IndividualGroup, [switch]$LockBeforeGroup)
$ErrorActionPreference='Stop'
$safe=[IO.Path]::GetFullPath((Join-Path $env:TEMP 'opencode')).TrimEnd('\')+'\'
$source=[IO.Path]::GetFullPath($SourceCopy)
if(-not $source.StartsWith($safe,[StringComparison]::OrdinalIgnoreCase) -or
    -not (Test-Path -LiteralPath $source -PathType Leaf)){throw 'Use an existing disposable model under TEMP\opencode.'}
$sourceHash=(Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
[Reflection.Assembly]::LoadFrom((Join-Path $PSScriptRoot '..\bin\Release\net48\RunTest01Fast.dll')) | Out-Null
Add-Type -ReferencedAssemblies 'C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll' -TypeDefinition @'
public static class MESHingBulkGroupTrial {
    public static int Create(CSiAPIv1.cSapModel model,string name) { return model.GroupDef.SetGroup(name); }
    public static int Delete(CSiAPIv1.cSapModel model,string name) { return model.GroupDef.Delete(name); }
    public static int Select(CSiAPIv1.cSapModel model,string name) { return model.SelectObj.Group(name); }
}
'@
$started=$false
try {
    [RunTest01Fast]::StartIsolatedPersistentSap();$started=$true
    $model=[RunTest01Fast].GetField('persistentSap',[Reflection.BindingFlags]'Static,NonPublic').GetValue($null).SapModel
    if($model.File.OpenFile($source) -ne 0){throw 'Cannot open disposable model.'}
    $ownedPid=[RunTest01Fast].GetField('persistentSapPid',[Reflection.BindingFlags]'Static,NonPublic').GetValue($null)
    $model=(New-Object CSiAPIv1.Helper).GetObjectProcess('CSI.SAP2000.API.SapObject',$ownedPid).SapModel
    $table='Groups 2 - Assignments';$version=0;$fields=$null;$count=0;$data=$null
    $code=$model.DatabaseTables.GetTableForEditingArray($table,'',[ref]$version,[ref]$fields,[ref]$count,[ref]$data)
    "TABLE_CODE=$code VERSION=$version RECORDS=$count FIELDS=$($fields -join '|')"
    if($code -ne 0){throw 'Editing group assignments is unavailable.'}
    $width=$fields.Length
    for($i=0;$i -lt [math]::Min(3,$count);$i++){
        "ROW_$i=$(@($data[($i*$width)..($i*$width+$width-1)]) -join '|')"
    }
    if(-not $Trial){return}
    if(($fields -join '|') -ne 'GroupName|ObjectType|ObjectLabel'){throw 'Unexpected editable group table schema.'}
    $originalCount=$count
    $originalData=[string[]]$data
    $existingGroup='SAP_wall 700mm - MESH'
    $existingCount=0;$existingTypes=$null;$existingNames=$null
    if($model.GroupDef.GetAssignments($existingGroup,[ref]$existingCount,[ref]$existingTypes,[ref]$existingNames) -ne 0){throw 'Cannot read existing group.'}
    $areaCount=0;$names=$null
    if($model.AreaObj.GetNameList([ref]$areaCount,[ref]$names) -ne 0 -or $areaCount -lt $SelectedAreas -or
        $SelectedAreas -lt 1){throw 'Cannot read requested areas.'}
    $chosen=[string[]]@($names | Select-Object -First $SelectedAreas)
    $group='MESHing_BULK_TRIAL_'+[guid]::NewGuid().ToString('N').Substring(0,8)
    $timer=[Diagnostics.Stopwatch]::StartNew()
    if($LockBeforeGroup -and $model.SetModelIsLocked($true) -ne 0){throw 'Cannot lock disposable model.'}
    if([MESHingBulkGroupTrial]::Create($model,$group) -ne 0){throw 'Cannot create temporary group.'}
    if($IndividualGroup){
        foreach($name in $chosen){
            if($model.AreaObj.SetGroupAssign($name,$group,$false,[CSiAPIv1.eItemType]::Objects) -ne 0){throw "Cannot assign $name"}
        }
        "INDIVIDUAL_GROUP_ASSIGNMENTS=PASS COUNT=$($chosen.Length) SECONDS=$($timer.Elapsed.TotalSeconds)"
    } else {
        $versionForSet=$version;$fieldsForSet=[string[]]$fields
        $extra=[string[]]@($chosen | ForEach-Object { $group;'Area';$_ })
        $merged=[string[]]@($data+$extra)
        $set=$model.DatabaseTables.SetTableForEditingArray($table,[ref]$versionForSet,[ref]$fieldsForSet,
            $originalCount+$chosen.Length,[ref]$merged)
        $fatal=0;$errors=0;$warnings=0;$information=0;$log=''
        $applied=$model.DatabaseTables.ApplyEditedTables($true,[ref]$fatal,[ref]$errors,[ref]$warnings,[ref]$information,[ref]$log)
        "IMPORT set=$set apply=$applied fatal=$fatal errors=$errors warnings=$warnings seconds=$($timer.Elapsed.TotalSeconds) log=$log"
        if($set -ne 0 -or $applied -ne 0 -or $fatal -or $errors -or $warnings){throw 'Bulk table assignment failed.'}
    }
    $memberCount=0;$types=$null;$members=$null
    if($model.GroupDef.GetAssignments($group,[ref]$memberCount,[ref]$types,[ref]$members) -ne 0 -or
        $memberCount -ne $chosen.Length -or @($members | Where-Object {$_ -notin $chosen}).Count){throw 'Temporary group differs.'}
    if($model.SelectObj.ClearSelection() -ne 0 -or [MESHingBulkGroupTrial]::Select($model,$group) -ne 0){throw 'Bulk selection failed.'}
    $selectedCount=0;$selectedTypes=$null;$selectedNames=$null
    if($model.SelectObj.GetSelected([ref]$selectedCount,[ref]$selectedTypes,[ref]$selectedNames) -ne 0 -or
        $selectedCount -ne $chosen.Length -or @($selectedNames | Where-Object {$_ -notin $chosen}).Count){throw 'Selected areas differ.'}
    "BULK_SELECTION=PASS COUNT=$selectedCount SECONDS=$($timer.Elapsed.TotalSeconds)"
    if([MESHingBulkGroupTrial]::Delete($model,$group) -ne 0){throw 'Cannot remove temporary group.'}
    $version=0;$fields=$null;$count=0;$data=$null
    if($model.DatabaseTables.GetTableForEditingArray($table,'',[ref]$version,[ref]$fields,[ref]$count,[ref]$data) -ne 0){throw 'Cannot verify group cleanup.'}
    $afterCount=0;$afterTypes=$null;$afterNames=$null
    $preserved=0;$preservedTypes=$null;$preservedNames=$null
    $preservedCode=$model.GroupDef.GetAssignments($existingGroup,[ref]$preserved,[ref]$preservedTypes,[ref]$preservedNames)
    $different=-1
    if($count -eq $originalCount){
        for($i=0;$i -lt $data.Length;$i++){
            if($data[$i] -cne $originalData[$i]){$different=$i;break}
        }
    }
    "POST_EDIT_TABLE_COUNT=$count ORIGINAL=$originalCount EXISTING_GROUP_COUNT=$preserved EXPECTED=$existingCount CODE=$preservedCode"
    if($model.SelectObj.GetSelected([ref]$afterCount,[ref]$afterTypes,[ref]$afterNames) -ne 0 -or
        $afterCount -ne $chosen.Length -or $preservedCode -ne 0 -or
        $preserved -ne $existingCount){throw "Cleanup altered existing assignments or selection: selection=$afterCount group=$preserved expected=$existingCount"}
    "TABLE_FIRST_DIFFERENCE_FROM_ORIGINAL=$different"
    if($different -ge 0){"ORIGINAL_VALUE=$($originalData[$different]) AFTER_VALUE=$($data[$different])"}
    $originalRows=[string[]]@(for($row=0;$row -lt $originalCount;$row++){
        $offset=$row*$width; $originalData[$offset]+'|'+$originalData[$offset+1]+'|'+$originalData[$offset+2]
    })
    $afterRows=[string[]]@(for($row=0;$row -lt $count;$row++){
        $offset=$row*$width; $data[$offset]+'|'+$data[$offset+1]+'|'+$data[$offset+2]
    })
    [Array]::Sort($originalRows,[StringComparer]::Ordinal)
    [Array]::Sort($afterRows,[StringComparer]::Ordinal)
    $rowMismatch=-1
    for($row=0;$row -lt $originalRows.Length;$row++){
        if($originalRows[$row] -cne $afterRows[$row]){$rowMismatch=$row;break}
    }
    "TABLE_CONTENT_MISMATCH=$rowMismatch"
    if($rowMismatch -ge 0){throw "Original assignment contents changed at sorted row $rowMismatch"}
    "CLEANUP=PASS EXISTING_GROUP=$preserved SELECTED=$afterCount SECONDS=$($timer.Elapsed.TotalSeconds)"
} finally {
    if($started){[RunTest01Fast]::StopIsolatedPersistentSap()}
    if((Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $sourceHash){throw 'Disposable SDB file changed.'}
}
