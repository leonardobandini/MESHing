# Validate that a non-default diagnostic percentage is reflected in the warning.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
$assembly=[Reflection.Assembly]::LoadFrom((Join-Path $PSScriptRoot '..\SapQuadTransitionPlugin\bin\Release\net48\SapQuadTransitionPlugin.dll'))
$plugin=$assembly.GetType('SapQuadTransitionPlugin.cPlugin',$true)
$dialogType=$plugin.GetNestedType('MeshOptionsDialog',[Reflection.BindingFlags]'NonPublic')
$axisType=$plugin.GetNestedType('SymmetryAxis',[Reflection.BindingFlags]'NonPublic')
$pointType=$plugin.GetNestedType('ConstraintPoint',[Reflection.BindingFlags]'NonPublic')
$pairType=$plugin.GetNestedType('CloseInputJoint',[Reflection.BindingFlags]'NonPublic')
$listType=([Collections.Generic.List[int]]).GetGenericTypeDefinition().MakeGenericType([type[]]@($pairType))
$pairs=[Activator]::CreateInstance($listType)
$pointCtor=$pointType.GetConstructors([Reflection.BindingFlags]'Public,NonPublic,Instance')[0]
$pairCtor=$pairType.GetConstructors([Reflection.BindingFlags]'Public,NonPublic,Instance')[0]
$a=$pointCtor.Invoke([object[]]@('A',[double[]]@(0,0,0)))
$b=$pointCtor.Invoke([object[]]@('B',[double[]]@(2,0,0)))
$pairs.Add($pairCtor.Invoke([object[]]@('1',$a,$b,[double]2)))
$axes=[Array]::CreateInstance($axisType,0)
$ctor=@($dialogType.GetConstructors([Reflection.BindingFlags]'Public,NonPublic,Instance') |
    Where-Object {$_.GetParameters().Count -eq 6})[0]
$old=$env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON
$env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON='{}'
$dialog=$null
$timer=[Windows.Forms.Timer]::new();$timer.Interval=80
$script:checked=$false
$timer.Add_Tick({
    foreach($form in [Windows.Forms.Application]::OpenForms){
        if($form.Text -notmatch 'closely spaced model joints|troppo vicini'){continue}
        $description=@($form.Controls | Where-Object {$_ -is [Windows.Forms.Label] -and $_.Top -lt 40})[0]
        if($null -eq $description -or $description.Text -notmatch '12[,.]5%'){
            throw "Warning does not show 12.5%: $($description.Text)"
        }
        $script:checked=$true
        $timer.Stop()
        $form.Close()
        return
    }
})
try {
    $dialog=$ctor.Invoke([object[]]@('mm',$false,[string[]]@(),[string[]]@(),$axes,$true))
    $dialog.Show()
    $dialogType.GetField('closeJointPercent',[Reflection.BindingFlags]'Instance,NonPublic').GetValue($dialog).Value=12.5
    $timer.Start()
    $result=$dialog.ConfirmCloseInputJoints($pairs,[double]75,$false)
    if(-not $script:checked -or $result -ne [Windows.Forms.DialogResult]::Cancel){throw 'Warning was not dismissed as expected.'}
    'CLOSE_JOINT_WARNING=PASS configured_percent=12.5'
} finally {
    $timer.Stop();$timer.Dispose()
    if($null -ne $dialog){$dialog.Dispose()}
    $env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON=$old
}
