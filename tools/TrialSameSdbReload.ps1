# Probe same-path SAP File.OpenFile on an owned, disposable process and SDB copy.
param([Parameter(Mandatory=$true)][string]$Source,
      [Parameter(Mandatory=$true)][string]$TrialDirectory)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$parent=[IO.Path]::GetFullPath((Join-Path $env:TEMP 'opencode')) + [IO.Path]::DirectorySeparatorChar
$folder=[IO.Path]::GetFullPath($TrialDirectory)
if (-not $folder.StartsWith($parent,[StringComparison]::OrdinalIgnoreCase) -or
    (Test-Path -LiteralPath $folder) -or
    -not (Test-Path -LiteralPath (Split-Path -Parent $folder) -PathType Container) -or
    -not (Test-Path -LiteralPath $Source -PathType Leaf)) { throw 'Unsafe reload trial path.' }
New-Item -ItemType Directory -Path $folder | Out-Null
$copy=Join-Path $folder 'reload-trial.sdb'
Copy-Item -LiteralPath $Source -Destination $copy
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
[Reflection.Assembly]::LoadFrom((Join-Path $root 'bin\Release\net48\RunTest01Fast.dll')) | Out-Null
$started=$false
try {
    [RunTest01Fast]::StartIsolatedPersistentSap(); $started=$true
    $pidOwned=[RunTest01Fast].GetField('persistentSapPid',
        [Reflection.BindingFlags]'Static,NonPublic').GetValue($null)
    "OWNED_SAP_PID=$pidOwned"
    $model=[RunTest01Fast].GetField('persistentSap',
        [Reflection.BindingFlags]'Static,NonPublic').GetValue($null).SapModel
    if ($model.File.OpenFile($copy) -ne 0 -or $model.File.Save($copy) -ne 0) {
        throw 'Failed to open and save the disposable pre-mesh model.'
    }
    $hash=(Get-FileHash -LiteralPath $copy -Algorithm SHA256).Hash
    $areaCount=0; $names=$null
    if ($model.AreaObj.GetNameList([ref]$areaCount,[ref]$names) -ne 0 -or $areaCount -ne 110) {
        throw 'Unexpected source inventory.'
    }
    $area=[string]$names[0]; $guid=''
    if ($model.AreaObj.GetGUID($area,[ref]$guid) -ne 0 -or
        $model.AreaObj.Delete($area,[CSiAPIv1.eItemType]::Objects) -ne 0) {
        throw 'Could not delete the trial area in memory.'
    }
    $current=0; $altered=$null
    if ($model.AreaObj.GetNameList([ref]$current,[ref]$altered) -ne 0 -or
        $current -ne 109 -or $altered -contains $area) { throw 'Trial change was not applied in memory.' }
    $clock=[Diagnostics.Stopwatch]::StartNew()
    $code=$model.File.OpenFile($copy)
    $clock.Stop()
    $restored=0; $restoredNames=$null; $restoredGuid=''
    if ($code -ne 0 -or $model.AreaObj.GetNameList([ref]$restored,[ref]$restoredNames) -ne 0 -or
        $restored -ne 110 -or $restoredNames -notcontains $area -or
        $model.AreaObj.GetGUID($area,[ref]$restoredGuid) -ne 0 -or $guid -ne $restoredGuid -or
        (Get-FileHash -LiteralPath $copy -Algorithm SHA256).Hash -ne $hash -or
        -not [string]::Equals($model.GetModelFilename($true),$copy,[StringComparison]::OrdinalIgnoreCase)) {
        throw "Same-path reload did not restore the saved area: code=$code areaCount=$restored."
    }
    "RELOAD_SAME_SDB=PASS SECONDS=$($clock.Elapsed.TotalSeconds) AREA_GUID_PRESERVED=PASS SOURCE_HASH_UNCHANGED=PASS"
} finally {
    if ($started) { [RunTest01Fast]::StopIsolatedPersistentSap() }
}
