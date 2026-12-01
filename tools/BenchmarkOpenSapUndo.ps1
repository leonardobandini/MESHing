# SPDX-License-Identifier: GPL-2.0-or-later
# Mesh the selected objects from an open SAP model on an isolated, disposable copy.
param([int]$SapPid,
      [Parameter(Mandatory=$true)][string]$Plugin,
      [Parameter(Mandatory=$true)][string]$ResultsRoot,
      [string]$Size='0.5m', [int]$TimeoutSeconds=1200,
      [string]$ReferenceCopy, [switch]$Apply, [int]$FirstAreas,
      [switch]$Standard, [switch]$LegacyFast, [switch]$Backup)
$ErrorActionPreference='Stop'
$temp=[IO.Path]::GetFullPath((Join-Path $env:TEMP 'opencode')) + [IO.Path]::DirectorySeparatorChar
$results=[IO.Path]::GetFullPath($ResultsRoot)
if (-not $results.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -or
    (Test-Path -LiteralPath $results) -or
    -not (Test-Path -LiteralPath (Split-Path -Parent $results) -PathType Container) -or
    -not (Test-Path -LiteralPath $Plugin -PathType Leaf) -or
    $TimeoutSeconds -lt 60) { throw 'Expected a new disposable directory under TEMP\opencode.' }
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
[Reflection.Assembly]::LoadFrom((Join-Path (Split-Path -Parent $PSScriptRoot) 'bin\Release\net48\RunTest01Fast.dll')) | Out-Null
if ($ReferenceCopy) {
    $source=[IO.Path]::GetFullPath($ReferenceCopy)
    if (-not $source.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -or
        -not (Test-Path -LiteralPath $source -PathType Leaf)) {
        throw 'The reference copy must exist under TEMP\opencode.'
    }
} else {
    if ($SapPid -le 0) { throw 'Specify the open SAP2000 process ID.' }
    $process=Get-Process -Id $SapPid -ErrorAction Stop
    if ($process.ProcessName -ne 'SAP2000') { throw 'The specified process is not SAP2000.' }
    $active=(New-Object CSiAPIv1.Helper).GetObjectProcess('CSI.SAP2000.API.SapObject',$SapPid).SapModel
    $source=$active.GetModelFilename($true)
}
if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw 'Save the open model before benchmarking.' }
$sourceHash=(Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
$areas=@(); $points=@(); $frames=@()
if (-not $ReferenceCopy) {
    $count=0; $types=$null; $names=$null
    if ($active.SelectObj.GetSelected([ref]$count,[ref]$types,[ref]$names) -ne 0) { throw 'Cannot read the open selection.' }
    for ($i=0; $i -lt $count; $i++) {
        switch ([int]$types[$i]) {
            5 { $areas += [string]$names[$i] }
            1 { $points += [string]$names[$i] }
            2 { $frames += [string]$names[$i] }
        }
    }
    if (-not $areas.Count) { throw 'Select at least one area in the open SAP model.' }
}
$active=$null
New-Item -ItemType Directory -Path $results | Out-Null
$copy=Join-Path $results 'input.sdb'; $output=Join-Path $results 'restored.sdb'
Copy-Item -LiteralPath $source -Destination $copy
if ((Get-FileHash -LiteralPath $copy -Algorithm SHA256).Hash -ne $sourceHash) { throw 'Input copy differs.' }
$old=@{}
foreach ($key in @('SAP_QUAD_ATOMIC_UNDO','SAP_QUAD_ATOMIC_BACKUP',
    'SAP_QUAD_ATOMIC_ALLOW_UNCONNECTED_SELECTED_POINTS',
    'SAP_QUAD_ATOMIC_ALLOW_UNCONNECTED_SELECTED_FRAMES','SAP_GMSH_V2_SETTINGS_PATH',
    'SAP_QUAD_PROFILE_DIR','SAP_QUAD_UNDO_TRACE','SAP_QUAD_COMPLETION_TRACE',
    'SAP_QUAD_TRIAL_DIRECT_COMMIT')) {
    $old[$key]=[Environment]::GetEnvironmentVariable($key)
}
$started=$false
try {
    $env:SAP_QUAD_ATOMIC_UNDO=if ($Apply) { $null } else { '1' }
    $env:SAP_QUAD_ATOMIC_BACKUP=if ($Backup) { '1' } else { '0' }
    $env:SAP_QUAD_ATOMIC_ALLOW_UNCONNECTED_SELECTED_POINTS='1'
    $env:SAP_QUAD_ATOMIC_ALLOW_UNCONNECTED_SELECTED_FRAMES='1'
    $env:SAP_GMSH_V2_SETTINGS_PATH=Join-Path $results 'options.json'
    $env:SAP_QUAD_PROFILE_DIR=$results
    $env:SAP_QUAD_UNDO_TRACE=Join-Path $results 'undo-phases.log'
    $env:SAP_QUAD_COMPLETION_TRACE=Join-Path $results 'generation.txt'
    $env:SAP_QUAD_TRIAL_DIRECT_COMMIT=if ($LegacyFast) { '0' } else { '1' }
    [RunTest01Fast]::StartIsolatedPersistentSap(); $started=$true
    if ($ReferenceCopy) {
        $model=[RunTest01Fast].GetField('persistentSap',
            [Reflection.BindingFlags]'Static,NonPublic').GetValue($null).SapModel
        if ($model.File.OpenFile($copy) -ne 0) { throw 'Cannot open reference copy.' }
        $count=0; $areas=$null; $points=$null; $frames=$null
        if ($model.AreaObj.GetNameList([ref]$count,[ref]$areas) -ne 0 -or $count -ne 110 -or
            $model.PointObj.GetNameList([ref]$count,[ref]$points) -ne 0 -or $count -ne 376 -or
            $model.FrameObj.GetNameList([ref]$count,[ref]$frames) -ne 0 -or $count -ne 281) {
            throw 'Reference copy no longer matches the measured model inventory.'
        }
        if ($FirstAreas -gt 0) {
            if ($FirstAreas -gt $areas.Count) { throw 'Too many requested source areas.' }
            $areas=[string[]]@($areas | Select-Object -First $FirstAreas)
            $points=[string[]]@(); $frames=[string[]]@()
        }
    }
    $ownedPid=[RunTest01Fast].GetField('persistentSapPid',
        [Reflection.BindingFlags]'Static,NonPublic').GetValue($null)
    "BENCHMARK_OWNED_SAP_PID=$ownedPid SELECTED_AREAS=$($areas.Count) POINTS=$($points.Count) FRAMES=$($frames.Count)"
    $clock=[Diagnostics.Stopwatch]::StartNew()
    [RunTest01Fast]::RunAtomicExampleWithTimeout($copy,$output,$Plugin,
        [string[]]$areas,[string[]]$points,[string[]]$frames,$Size,'','0.05m','',
        $false,(!$Standard),'General Purpose','xy','',$TimeoutSeconds)
    "BENCHMARK_TOTAL_SECONDS=$($clock.Elapsed.TotalSeconds)"
    if (-not (Test-Path -LiteralPath $output -PathType Leaf) -or
        (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $sourceHash -or
        (Get-FileHash -LiteralPath $copy -Algorithm SHA256).Hash -ne $sourceHash) {
        throw 'Restored copy absent or the input/original changed.'
    }
    if ($Backup -and @([IO.Directory]::GetFiles($results,'restored.MESHing-backup-*.sdb')).Count -ne 1) {
        throw 'The optional numbered pre-save backup is missing.'
    }
    if ($Apply) {
        $summary=[IO.File]::ReadAllText((Join-Path $results 'generation.txt'))
        $expected=[regex]::Match($summary,'after_mesh_areas=(\d+)')
        if (-not $expected.Success) { throw 'The generated inventory trace is missing.' }
        $expectedCount=[int]$expected.Groups[1].Value
        # The preview deliberately excludes an unchanged Standard source area;
        # after Apply that original area is still present in the model.
        if ($Standard -and $FirstAreas -eq 1 -and $summary -match '(?m)^elements=0\s*$') {
            $expectedCount++
        }
        $model=[RunTest01Fast].GetField('persistentSap',
            [Reflection.BindingFlags]'Static,NonPublic').GetValue($null).SapModel
        $areaCount=0; $areaNames=$null
        if ($model.AreaObj.GetNameList([ref]$areaCount,[ref]$areaNames) -ne 0 -or
            $areaCount -ne $expectedCount -or
            @($areaNames | Where-Object { $_ -like 'QTUNDO*' -or $_ -like 'QTB*' }).Count) {
            throw 'Apply did not commit the expected shell inventory.'
        }
        'BENCHMARK_APPLIED=PASS ORIGINAL_UNCHANGED=PASS'
    } else {
        'BENCHMARK_RESTORED=PASS ORIGINAL_UNCHANGED=PASS'
    }
} finally {
    if ($started) { [RunTest01Fast]::StopIsolatedPersistentSap() }
    foreach ($key in $old.Keys) { [Environment]::SetEnvironmentVariable($key,$old[$key]) }
}
