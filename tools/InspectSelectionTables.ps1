# Read-only inspection of available SAP2000 model tables in the connected process.
param([int]$SapPid, [string]$SourceCopy)
$ErrorActionPreference='Stop'
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
$started=$false
if($SourceCopy){
    $safe=[IO.Path]::GetFullPath((Join-Path $env:TEMP 'opencode'))+'\'
    $source=[IO.Path]::GetFullPath($SourceCopy)
    if(-not $source.StartsWith($safe,[StringComparison]::OrdinalIgnoreCase) -or
        -not (Test-Path -LiteralPath $source -PathType Leaf)){throw 'Use a disposable source under TEMP\opencode.'}
    [Reflection.Assembly]::LoadFrom((Join-Path $PSScriptRoot '..\bin\Release\net48\RunTest01Fast.dll')) | Out-Null
    [RunTest01Fast]::StartIsolatedPersistentSap();$started=$true
    $model=[RunTest01Fast].GetField('persistentSap',[Reflection.BindingFlags]'Static,NonPublic').GetValue($null).SapModel
    if($model.File.OpenFile($source) -ne 0){throw 'Cannot open disposable source.'}
} else {
    $process=Get-Process -Id $SapPid -ErrorAction Stop
    if($process.ProcessName -ne 'SAP2000'){throw 'Expected SAP2000.'}
    $model=(New-Object CSiAPIv1.Helper).GetObjectProcess('CSI.SAP2000.API.SapObject',$SapPid).SapModel
}
try {
$count=0; $keys=$null; $names=$null; $types=$null; $empty=$null
$code=$model.DatabaseTables.GetAllTables([ref]$count,[ref]$keys,[ref]$names,[ref]$types,[ref]$empty)
if($code -ne 0){throw "GetAllTables code=$code"}
for($i=0;$i -lt $count;$i++){
    if($keys[$i] -match 'select|group' -or $names[$i] -match 'select|group'){
        "TABLE=$($keys[$i]) NAME=$($names[$i]) IMPORT=$($types[$i]) EMPTY=$($empty[$i])"
    }
}
} finally {if($started){[RunTest01Fast]::StopIsolatedPersistentSap()}}
