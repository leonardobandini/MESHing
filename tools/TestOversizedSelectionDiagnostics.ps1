# The Generate action must remain available for diagnostics with Select All.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
$assembly = [Reflection.Assembly]::LoadFrom((Join-Path $PSScriptRoot '..\SapQuadTransitionPlugin\bin\Release\net48\SapQuadTransitionPlugin.dll'))
$plugin = $assembly.GetType('SapQuadTransitionPlugin.cPlugin', $true)
$dialogType = $plugin.GetNestedType('MeshOptionsDialog', [Reflection.BindingFlags]'NonPublic')
$axisType = $plugin.GetNestedType('SymmetryAxis', [Reflection.BindingFlags]'NonPublic')
$axes = [Array]::CreateInstance($axisType, 0)
$constructor = @($dialogType.GetConstructors([Reflection.BindingFlags]'Instance,Public,NonPublic') |
    Where-Object { $_.GetParameters().Count -eq 6 })[0]
$old = $env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON
$env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON = '{}'
$dialog = $null
try {
    $dialog = $constructor.Invoke([object[]]@('mm',$false,[string[]]@(),[string[]]@(),$axes,$true))
    $dialog.SetRequiresSavedModel($false)
    $dialog.UpdateOversizedSelection(36644,666,4227,58904,500)
    $generate = $dialogType.GetField('generate',[Reflection.BindingFlags]'Instance,NonPublic').GetValue($dialog)
    if (-not $generate.Enabled -or -not $dialog.CanRefreshSelection) {
        throw 'Generate should be enabled for selection diagnostics.'
    }
    'OVERSIZED_DIAGNOSTICS=PASS GenerateEnabled=True'
} finally {
    if ($null -ne $dialog) { $dialog.Dispose() }
    $env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON = $old
}
