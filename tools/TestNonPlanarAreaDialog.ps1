# Exercise the non-planarity table with a synthetic report; no SAP model access.
param([string]$Screenshot, [switch]$Combined, [switch]$Italian)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
$assembly = [Reflection.Assembly]::LoadFrom((Join-Path $PSScriptRoot '..\SapQuadTransitionPlugin\bin\Release\net48\SapQuadTransitionPlugin.dll'))
$plugin = $assembly.GetType('SapQuadTransitionPlugin.cPlugin', $true)
if($Italian){$plugin.GetField('useItalian',[Reflection.BindingFlags]'Static,NonPublic').SetValue($null,$true)}
$areaType = $plugin.GetNestedType('NonPlanarArea', [Reflection.BindingFlags]'NonPublic')
$reportType = $plugin.GetNestedType('NonPlanarAreasException', [Reflection.BindingFlags]'NonPublic')
$areaCtor = $areaType.GetConstructors([Reflection.BindingFlags]'Instance,Public,NonPublic')[0]
$reportCtor = $reportType.GetConstructors([Reflection.BindingFlags]'Instance,Public,NonPublic')[0]
$listType = ([System.Collections.Generic.List[int]]).GetGenericTypeDefinition().MakeGenericType([type[]]@($areaType))
$areas = [Activator]::CreateInstance($listType)
$areas.Add($areaCtor.Invoke([object[]]@('974','1119',[double]0.0037558,[double[]]@(4649.966,14289.967,2375))))
$areas.Add($areaCtor.Invoke([object[]]@('975','1010',[double]0.001282,[double[]]@(4649.97,14289.97,2575))))
if ([math]::Abs($areas[0].Deviation - .0037558) -gt 1e-9) { throw "Unexpected synthetic deviation $($areas[0].Deviation)" }
$report = $reportCtor.Invoke([object[]]@($areas,36644,36644))
$show = $plugin.GetMethod('ShowNonPlanarAreas',[Reflection.BindingFlags]'Static,NonPublic')
$close = $null
if($Combined){
    $pointType = $plugin.GetNestedType('ConstraintPoint', [Reflection.BindingFlags]'NonPublic')
    $pairType = $plugin.GetNestedType('CloseInputJoint', [Reflection.BindingFlags]'NonPublic')
    $pointCtor = $pointType.GetConstructors([Reflection.BindingFlags]'Instance,Public,NonPublic')[0]
    $pairCtor = $pairType.GetConstructors([Reflection.BindingFlags]'Instance,Public,NonPublic')[0]
    $listType = ([System.Collections.Generic.List[int]]).GetGenericTypeDefinition().MakeGenericType([type[]]@($pairType))
    $close = [Activator]::CreateInstance($listType)
    $first = $pointCtor.Invoke([object[]]@('1021',[double[]]@(7796.624,26000,3450)))
    $second = $pointCtor.Invoke([object[]]@('1022',[double[]]@(7799.966,26000,3450)))
    $close.Add($pairCtor.Invoke([object[]]@('1',$first,$second,[double]3.342)))
    $show = $plugin.GetMethod('ShowCombinedDiagnostics',[Reflection.BindingFlags]'Static,NonPublic')
}
$timer = New-Object Windows.Forms.Timer
$timer.Interval = 100
$script:seen = $false
$timer.Add_Tick({
    foreach ($form in [Windows.Forms.Application]::OpenForms) {
        if ($form.Text -notmatch 'non complanari|Non-planar selected areas|Selected-object diagnostics|Controlli degli oggetti') { continue }
        if ($Combined) {
            $tabs = @($form.Controls | Where-Object { $_ -is [Windows.Forms.TabControl] })[0]
            if ($null -eq $tabs -or $tabs.TabPages.Count -ne 2 -or
                @($tabs.TabPages[0].Controls | Where-Object {$_ -is [Windows.Forms.DataGridView]})[0].Rows.Count -ne 2 -or
                @($tabs.TabPages[1].Controls | Where-Object {$_ -is [Windows.Forms.DataGridView]})[0].Rows.Count -ne 1 -or
                @($form.Controls | Where-Object { $_ -is [Windows.Forms.Button] }).Count -ne 3) {
                throw 'Combined diagnostic tabs differ from expected.'
            }
        } else {
            $grid = @($form.Controls | Where-Object { $_ -is [Windows.Forms.DataGridView] })[0]
            if ($null -eq $grid -or $grid.Rows.Count -ne 2 -or $grid.Columns.Count -ne 6 -or
                @($form.Controls | Where-Object { $_ -is [Windows.Forms.Button] }).Count -ne 2) {
                throw 'Planarity diagnostic table layout differs from expected.'
            }
        }
        $script:seen = $true
        if ($Screenshot) {
            if (-not (Test-Path -LiteralPath (Split-Path -Parent $Screenshot) -PathType Container)) {
                throw 'Screenshot parent directory is missing.'
            }
            $bitmap = New-Object Drawing.Bitmap($form.Width,$form.Height)
            try { $form.DrawToBitmap($bitmap,(New-Object Drawing.Rectangle(0,0,$form.Width,$form.Height))); $bitmap.Save($Screenshot) }
            finally { $bitmap.Dispose() }
        }
        $timer.Stop()
        $form.Close()
        return
    }
})
try {
    $timer.Start()
    $result = if($Combined){$show.Invoke($null,[object[]]@($report,$close,[double]30,'mm',$null))}
        else {$show.Invoke($null,[object[]]@($report,'mm',$null))}
    if (-not $script:seen -or $result -ne [Windows.Forms.DialogResult]::Cancel) { throw 'Dialog did not open and close correctly.' }
    if($Combined){'COMBINED_DIAGNOSTICS=PASS tabs=2 areas=2 close_pairs=1'}
    else {'NONPLANAR_DIALOG=PASS rows=2 columns=6'}
} finally { $timer.Stop(); $timer.Dispose() }
