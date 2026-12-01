# Verify General options defaults, persistence, enablement, and Reset defaults without SAP.
param([string]$Screenshot, [switch]$Italian)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
$plugin=[Reflection.Assembly]::LoadFrom((Join-Path $PSScriptRoot '..\SapQuadTransitionPlugin\bin\Release\net48\SapQuadTransitionPlugin.dll'))
$pluginType=$plugin.GetType('SapQuadTransitionPlugin.cPlugin',$true)
if($Italian){$pluginType.GetField('useItalian',[Reflection.BindingFlags]'Static,NonPublic').SetValue($null,$true)}
$dialogType=$plugin.GetType('SapQuadTransitionPlugin.cPlugin+MeshOptionsDialog',$true)
$axisType=$plugin.GetType('SapQuadTransitionPlugin.cPlugin+SymmetryAxis',$true)
$axes=[Array]::CreateInstance($axisType,0)
$ctor=@($dialogType.GetConstructors([Reflection.BindingFlags]'Instance,Public,NonPublic') |
    Where-Object {$_.GetParameters().Count -eq 6})[0]
$oldPath=$env:SAP_GMSH_V2_SETTINGS_PATH
$oldAtomic=$env:SAP_QUAD_ATOMIC_SIZE
$oldManifest=$env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON
$parent=Join-Path $env:TEMP 'opencode'
if(-not (Test-Path -LiteralPath $parent -PathType Container)){throw 'Missing TEMP\opencode.'}
$settings=Join-Path $parent ('general-diagnostics-'+[Guid]::NewGuid().ToString('N')+'.json')
$env:SAP_GMSH_V2_SETTINGS_PATH=$settings
$env:SAP_QUAD_ATOMIC_SIZE=$null
$env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON='{}'
try {
    $dialog=$ctor.Invoke([object[]]@('mm',$false,[string[]]@(),[string[]]@(),$axes,$true))
    try {
        $language=$dialogType.GetField('language',[Reflection.BindingFlags]'Instance,NonPublic').GetValue($dialog)
        $language.SelectedIndex=if($Italian){1}else{0}
        $dialog.SetRequiresSavedModel($false)
        if(-not $dialog.CheckSelectedGeometry -or $dialog.CloseJointPercent -ne 5){throw 'Wrong default diagnostics.'}
        if($Screenshot){
            if(-not (Test-Path -LiteralPath (Split-Path -Parent $Screenshot) -PathType Container)){
                throw 'Screenshot parent folder is missing.'
            }
            $dialog.Show()
            $tabs=$dialogType.GetField('gmshPreviewTabs',[Reflection.BindingFlags]'Instance,NonPublic').GetValue($dialog)
            $tabs.SelectedIndex=2
            [Windows.Forms.Application]::DoEvents()
            $bitmap=[Drawing.Bitmap]::new($dialog.Width,$dialog.Height)
            try {$dialog.DrawToBitmap($bitmap,[Drawing.Rectangle]::new(0,0,$dialog.Width,$dialog.Height));$bitmap.Save($Screenshot)}
            finally {$bitmap.Dispose()}
        }
        $checkbox=$dialogType.GetField('checkSelectedGeometry',[Reflection.BindingFlags]'Instance,NonPublic').GetValue($dialog)
        $percent=$dialogType.GetField('closeJointPercent',[Reflection.BindingFlags]'Instance,NonPublic').GetValue($dialog)
        $checkbox.Checked=$false
        if($percent.Enabled){throw 'Inactive check should disable the percentage.'}
        $percent.Value=12.5
        $dialogType.GetMethod('RememberOptions',[Reflection.BindingFlags]'Instance,NonPublic').Invoke($dialog,[object[]]@())
    } finally {$dialog.Dispose()}
    $restored=$ctor.Invoke([object[]]@('mm',$false,[string[]]@(),[string[]]@(),$axes,$true))
    try {
        if($restored.CheckSelectedGeometry -or $restored.CloseJointPercent -ne 12.5){throw 'Diagnostics settings were not restored.'}
        $restoredType=$restored.GetType()
        $restoredType.GetMethod('ResetGmshOptions',[Reflection.BindingFlags]'Instance,NonPublic').Invoke($restored,[object[]]@())
        if(-not $restored.CheckSelectedGeometry -or $restored.CloseJointPercent -ne 5){throw 'Reset did not restore the recommended defaults.'}
        'GENERAL_DIAGNOSTICS=PASS default=on,5% persisted=off,12.5% reset=on,5%'
    } finally {$restored.Dispose()}
} finally {
    $env:SAP_GMSH_V2_SETTINGS_PATH=$oldPath
    $env:SAP_QUAD_ATOMIC_SIZE=$oldAtomic
    $env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON=$oldManifest
    if(Test-Path -LiteralPath $settings){Remove-Item -LiteralPath $settings -Force}
}
