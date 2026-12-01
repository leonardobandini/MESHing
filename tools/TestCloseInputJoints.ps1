# Run against the built plugin without opening or modifying a CSI model.
param([string]$TraceDirectory)
$ErrorActionPreference = 'Stop'
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
$assembly = [Reflection.Assembly]::LoadFrom((Join-Path $PSScriptRoot '..\SapQuadTransitionPlugin\bin\Release\net48\SapQuadTransitionPlugin.dll'))
$plugin = $assembly.GetType('SapQuadTransitionPlugin.cPlugin', $true)
$areaType = $plugin.GetNestedType('AreaContext', [Reflection.BindingFlags]'NonPublic')
$pointType = $plugin.GetNestedType('ConstraintPoint', [Reflection.BindingFlags]'NonPublic')
$edgeType = $plugin.GetNestedType('BoundaryPoint', [Reflection.BindingFlags]'NonPublic')
$constructor = $areaType.GetConstructors([Reflection.BindingFlags]'Instance,NonPublic,Public') | Where-Object { $_.GetParameters().Count -eq 4 } | Select-Object -First 1
$pointCtor = $pointType.GetConstructors([Reflection.BindingFlags]'Instance,NonPublic,Public') | Select-Object -First 1
$edgeCtor = $edgeType.GetConstructors([Reflection.BindingFlags]'Instance,NonPublic,Public') | Select-Object -First 1
$listType = ([System.Collections.Generic.List[int]]).GetGenericTypeDefinition().MakeGenericType([type[]]@($areaType))
$find = $plugin.GetMethod('FindCloseInputJoints', [Reflection.BindingFlags]'Static,NonPublic')

function New-Area([string]$name, $corners, [string[]]$names = @('c1','c2','c3','c4')) {
    $coordinates = [double[][]]@($corners)
    $context = $constructor.Invoke([object[]]@([string]$name, $names, $coordinates, $null))
    return $context
}
function Add-Joint($context, $name, $xyz, $edge = 0, $t = 0) {
    if ($edge -gt 0) {
        $list = $areaType.GetField('EdgePoints').GetValue($context).GetValue($edge - 1)
        $entry = $edgeCtor.Invoke([object[]]@($name, [double]$t, [double[]]$xyz))
        $list.Add($entry)
    } else {
        $list = $areaType.GetField('InteriorPoints').GetValue($context)
        $entry = $pointCtor.Invoke([object[]]@($name, [double[]]$xyz))
        $list.Add($entry)
    }
}
function Check-Pairs($contexts, $threshold, $expected) {
    $result = $find.Invoke($null, [object[]]@($contexts, [double]$threshold, 200))
    $found = @($result | ForEach-Object {
        $names = @($_.FirstName, $_.SecondName) | Sort-Object
        $names -join '-'
    } | Sort-Object)
    $wanted = @($expected | Sort-Object)
    if (($found -join ',') -ne ($wanted -join ',')) {
        throw "Wrong nearby pairs at $threshold : found [$($found -join ',')] expected [$($wanted -join ',')]"
    }
    return $result
}
$contexts = [Activator]::CreateInstance($listType)
$area = New-Area 'fixture' @([double[]]@(0,0,0),[double[]]@(100,0,0),[double[]]@(100,100,0),[double[]]@(0,100,0))
$contexts.Add($area)
Add-Joint $area 'A' ([double[]]@(40,40,0))
Add-Joint $area 'B' ([double[]]@(43.342,40,0))
Add-Joint $area 'C' ([double[]]@(60,0,0)) 1 .6
Add-Joint $area 'D' ([double[]]@(61.47,0,0)) 1 .6147
$pairs = Check-Pairs $contexts 30 @('A-B','C-D')
if ([math]::Abs($pairs[0].Distance - 3.342) -gt 1e-7 -and
    [math]::Abs($pairs[1].Distance - 3.342) -gt 1e-7) { throw 'Incorrect fixture distance.' }
Check-Pairs $contexts 1 @() | Out-Null
$shared = New-Area 'shared' @([double[]]@(0,0,0),[double[]]@(100,0,0),[double[]]@(100,100,0),[double[]]@(0,100,0))
$contexts.Add($shared)
Add-Joint $shared 'A' ([double[]]@(40,40,0))
Add-Joint $shared 'B' ([double[]]@(43.342,40,0))
Check-Pairs $contexts 30 @('A-B','C-D') | Out-Null

if ($TraceDirectory) {
    $contexts = [Activator]::CreateInstance($listType)
    foreach ($source in @(Get-ChildItem -LiteralPath $TraceDirectory -Filter 'area-*-boundary.csv' | Sort-Object Name)) {
        $rows = @(Import-Csv -LiteralPath $source.FullName -Header Kind,Edge,Name,T,X,Y,Z)
        $corners = New-Object 'System.Collections.Generic.List[double[]]'
        foreach ($row in $rows | Where-Object Kind -eq 'CORNER') {
            $corners.Add([double[]]@([double]::Parse($row.X,[Globalization.CultureInfo]::InvariantCulture),
                [double]::Parse($row.Y,[Globalization.CultureInfo]::InvariantCulture),
                [double]::Parse($row.Z,[Globalization.CultureInfo]::InvariantCulture)))
        }
        $cornerNames = [string[]]@($rows | Where-Object Kind -eq 'CORNER' | ForEach-Object { $_.Name })
        $area = New-Area $source.BaseName $corners.ToArray() $cornerNames
        $contexts.Add($area)
        foreach ($row in $rows | Where-Object { $_.Kind -eq 'EDGE' -or $_.Kind -eq 'INTERIOR' }) {
            $xyz = [double[]]@([double]::Parse($row.X,[Globalization.CultureInfo]::InvariantCulture),
                [double]::Parse($row.Y,[Globalization.CultureInfo]::InvariantCulture),
                [double]::Parse($row.Z,[Globalization.CultureInfo]::InvariantCulture))
            Add-Joint $area $row.Name $xyz $(if($row.Kind -eq 'EDGE') {[int]$row.Edge} else {0}) $(if($row.Kind -eq 'EDGE') {[double]::Parse($row.T,[Globalization.CultureInfo]::InvariantCulture)} else {0})
        }
    }
    $pairs = Check-Pairs $contexts 30 @('1021-1022','1301-1357')
    'CERNAVODA=PASS pairs=' + $pairs.Count
}
'CLOSE_INPUT_JOINTS=PASS'
