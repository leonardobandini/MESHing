param()
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
$plugin = [Reflection.Assembly]::LoadFrom((Join-Path $PSScriptRoot '..\SapQuadTransitionPlugin\bin\Release\net48\SapQuadTransitionPlugin.dll'))
$type = $plugin.GetType('SapQuadTransitionPlugin.cPlugin+MeshOptionsDialog', $true)
$axis = $plugin.GetType('SapQuadTransitionPlugin.cPlugin+SymmetryAxis', $true)
$ctor = @($type.GetConstructors([Reflection.BindingFlags]'Instance,Public,NonPublic') | Where-Object { $_.GetParameters().Count -eq 6 })[0]
$flags = [Reflection.BindingFlags]'Instance,NonPublic'
$skip = $type.GetField('skipGenerateBackupWarning', $flags)
$backup = $type.GetField('createBackup', $flags)
$save = $type.GetMethod('RememberOptions', $flags)
$reset = $type.GetMethod('ResetGmshOptions', $flags)
$oldPath = $env:SAP_GMSH_V2_SETTINGS_PATH
$oldAtomic = $env:SAP_QUAD_ATOMIC_SIZE
$oldManifest = $env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON
$settings = Join-Path (Join-Path $env:TEMP 'opencode') ('backup-warning-' + [Guid]::NewGuid().ToString('N') + '.json')
$env:SAP_GMSH_V2_SETTINGS_PATH = $settings
$env:SAP_QUAD_ATOMIC_SIZE = $null
$env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON = '{}'
function New-Dialog { $ctor.Invoke([object[]]@('mm', $false, [string[]]@(), [string[]]@(), [Array]::CreateInstance($axis, 0), $true)) }
try {
    $dialog = New-Dialog
    try {
        if ($skip.GetValue($dialog)) { throw 'Warning must be enabled by default.' }
        $backup.GetValue($dialog).Checked = $false
        $skip.SetValue($dialog, $true)
        $save.Invoke($dialog, [object[]]@()) | Out-Null
    } finally { $dialog.Dispose() }
    $dialog = New-Dialog
    try {
        if (-not $skip.GetValue($dialog) -or $backup.GetValue($dialog).Checked) { throw 'Backup warning preference was not restored.' }
        $reset.Invoke($dialog, [object[]]@()) | Out-Null
        if ($skip.GetValue($dialog) -or -not $backup.GetValue($dialog).Checked) { throw 'Reset did not restore backup warning defaults.' }
        $save.Invoke($dialog, [object[]]@()) | Out-Null
    } finally { $dialog.Dispose() }
    $dialog = New-Dialog
    try {
        if ($skip.GetValue($dialog)) { throw 'Reset warning preference was not persisted.' }
    } finally { $dialog.Dispose() }
    'BACKUP_WARNING_PERSISTENCE=PASS'
} finally {
    $env:SAP_GMSH_V2_SETTINGS_PATH = $oldPath
    $env:SAP_QUAD_ATOMIC_SIZE = $oldAtomic
    $env:SAP_QUAD_TEST_UPDATE_MANIFEST_JSON = $oldManifest
    if (Test-Path -LiteralPath $settings) { Remove-Item -LiteralPath $settings -Force }
}
