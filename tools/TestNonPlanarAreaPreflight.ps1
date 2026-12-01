# Read-only regression: synthetic warped area and, optionally, the current SAP selection.
param([int]$SapPid)
$ErrorActionPreference = 'Stop'
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
$plugin = [Reflection.Assembly]::LoadFrom((Join-Path $PSScriptRoot '..\SapQuadTransitionPlugin\bin\Release\net48\SapQuadTransitionPlugin.dll')).GetType('SapQuadTransitionPlugin.cPlugin', $true)
$flags = [Reflection.BindingFlags]'Public,NonPublic,Static'
$plane = $plugin.GetNestedType('Plane', [Reflection.BindingFlags]'NonPublic')
$fromPolygon = $plane.GetMethod('FromPolygon', $flags)
$polygon = [double[][]]@([double[]]@(0,0,0),[double[]]@(1000,0,0),
    [double[]]@(1000,1000,0),[double[]]@(0,1000,.5))
$arguments = [object[]]::new(1); $arguments[0] = $polygon
try { $fromPolygon.Invoke($null, $arguments) | Out-Null; throw 'Warped area was accepted.' }
catch {
    $diagnostic = $_.Exception.InnerException
    if ($diagnostic.GetType().Name -ne 'NonPlanarPolygonException' -or
        $diagnostic.VertexIndex -ne 3 -or [math]::Abs($diagnostic.Deviation - .5) -gt 1e-9) {
        throw "Unexpected planarity diagnostic: $diagnostic"
    }
}
$polygon[3][2] = 0
$fromPolygon.Invoke($null, $arguments) | Out-Null
'EXACT_PLANAR=PASS'
$polygon[3][2] = 0.00000005
$fromPolygon.Invoke($null, $arguments) | Out-Null
$polygon[3][2] = 0
'SYNTHETIC_PLANARITY=PASS vertex=4 deviation=0.5'
if ($SapPid -le 0) { return }
$process = Get-Process -Id $SapPid -ErrorAction Stop
if ($process.ProcessName -ne 'SAP2000') { throw 'PID is not SAP2000.' }
$model = (New-Object CSiAPIv1.Helper).GetObjectProcess('CSI.SAP2000.API.SapObject', $SapPid).SapModel
$count = 0; $types = $null; $names = $null
if ($model.SelectObj.GetSelected([ref]$count,[ref]$types,[ref]$names) -ne 0) { throw 'Cannot read selection.' }
$areas = [string[]]@(for ($i=0; $i -lt $count; $i++) { if ([int]$types[$i] -eq 5) { $names[$i] } })
$points = [string[]]@(for ($i=0; $i -lt $count; $i++) { if ([int]$types[$i] -eq 1) { $names[$i] } })
if (-not $areas.Length) { throw 'There are no selected areas.' }
"SELECTED_OBJECTS=$count SELECTED_AREAS=$($areas.Length) SELECTED_POINTS=$($points.Length)"
$build = $plugin.GetMethod('FindNonPlanarAreas', $flags)
$start = [Diagnostics.Stopwatch]::StartNew()
$diagnostic = $build.Invoke($null, [object[]]@($model, $areas, $null))
if ($null -eq $diagnostic) { throw 'No non-planar areas found in the selected model.' }
if ($diagnostic.GetType().Name -ne 'NonPlanarAreasException') { throw "Unexpected report: $diagnostic" }
    "NONPLANAR=PASS COUNT=$($diagnostic.Areas.Count) INSPECTED=$($diagnostic.Inspected) SELECTED=$($diagnostic.Selected) SECONDS=$($start.Elapsed.TotalSeconds)"
    $ordered = @($diagnostic.Areas | Sort-Object Deviation -Descending)
    "DEVIATION_MM_MAX=$($ordered[0].Deviation) MEDIAN=$($ordered[[int][math]::Floor($ordered.Count / 2)].Deviation) ABOVE_0.01_MM=$(@($ordered | Where-Object Deviation -gt .01).Count) ABOVE_1_MM=$(@($ordered | Where-Object Deviation -gt 1).Count)"
    foreach ($area in $diagnostic.Areas | Select-Object -First 15) {
        "AREA=$($area.Area) VERTEX=$($area.Vertex) DEVIATION=$($area.Deviation) XYZ=$($area.Coordinates -join ',')"
    }
$findPoints = $plugin.GetMethod('FindCloseSelectedJoints', $flags)
$start.Restart()
$close = $findPoints.Invoke($null, [object[]]@($model, $points, [double]30, 200, $null))
"CLOSE_JOINTS=PASS COUNT=$($close.Count) THRESHOLD_MM=30 SECONDS=$($start.Elapsed.TotalSeconds)"
foreach ($pair in $close | Select-Object -First 10) { "PAIR=$($pair.FirstName)-$($pair.SecondName) DISTANCE=$($pair.Distance)" }
$after = 0; $afterTypes = $null; $afterNames = $null
if ($model.SelectObj.GetSelected([ref]$after,[ref]$afterTypes,[ref]$afterNames) -ne 0 -or $after -ne $count) {
    throw 'Selection changed during the read-only inspection.'
}
'SELECTION_UNCHANGED=PASS'
