# Verify the independent wait window closes before a diagnostic modal opens.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
$assembly=[Reflection.Assembly]::LoadFrom((Join-Path $PSScriptRoot '..\SapQuadTransitionPlugin\bin\Release\net48\SapQuadTransitionPlugin.dll'))
$plugin=$assembly.GetType('SapQuadTransitionPlugin.cPlugin',$true)
$dialogType=$plugin.GetNestedType('MeshOptionsDialog',[Reflection.BindingFlags]'NonPublic')
$axisType=$plugin.GetNestedType('SymmetryAxis',[Reflection.BindingFlags]'NonPublic')
$axes=[Array]::CreateInstance($axisType,0)
$ctor=@($dialogType.GetConstructors([Reflection.BindingFlags]'Instance,Public,NonPublic') |
    Where-Object {$_.GetParameters().Count -eq 6})[0]
$previous=$env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON
$env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON='{}'
$dialog=$null
try {
    $dialog=$ctor.Invoke([object[]]@('mm',$false,[string[]]@(),[string[]]@(),$axes,$true))
    $dialog.Show()
    $dialog.BeginWork('Checking selected objects... Please wait...')
    $field=$dialogType.GetField('cancellationController',[Reflection.BindingFlags]'Instance,NonPublic')
    $controller=$field.GetValue($dialog)
    $controllerType=$plugin.GetNestedType('CancellationController',[Reflection.BindingFlags]'NonPublic')
    Start-Sleep -Milliseconds 1100
    $wait=$controllerType.GetField('window',[Reflection.BindingFlags]'Instance,NonPublic').GetValue($controller)
    if($null -eq $wait -or -not $wait.IsHandleCreated){throw 'Wait window never appeared.'}
    $dialog.PauseProgressForDiagnostic()
    $thread=$controllerType.GetField('thread',[Reflection.BindingFlags]'Instance,NonPublic').GetValue($controller)
    if($thread.IsAlive -or $null -ne $field.GetValue($dialog)){throw 'Old wait window is still active.'}
    Start-Sleep -Milliseconds 1100
    if($thread.IsAlive){throw 'Wait window reappeared during the diagnostic.'}
    $dialog.ResumeProgressAfterDiagnostic()
    if($null -eq $field.GetValue($dialog)){throw 'Wait window was not restored for Generate.'}
    $dialog.Cancelled()
    $dialog.BeginWork('Checking selected objects... Please wait...')
    $quick=$field.GetValue($dialog)
    $dialog.PauseProgressForDiagnostic()
    Start-Sleep -Milliseconds 1100
    $quickWindow=$controllerType.GetField('window',[Reflection.BindingFlags]'Instance,NonPublic').GetValue($quick)
    if($null -ne $quickWindow -or
        $controllerType.GetField('thread',[Reflection.BindingFlags]'Instance,NonPublic').GetValue($quick).IsAlive){
        throw 'A delayed wait window appeared after a fast preflight.'
    }
    $dialog.Cancelled()
    'DIAGNOSTIC_PROGRESS=PASS wait_closed_before_modal=True fast_preflight_no_delayed_window=True'
} finally {
    if($null -ne $dialog){$dialog.Dispose()}
    $env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON=$previous
}
