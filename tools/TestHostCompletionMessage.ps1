$ErrorActionPreference = 'Stop'
[Reflection.Assembly]::LoadFrom('C:\Program Files\Computers and Structures\SAP2000 27\CSiAPIv1.dll') | Out-Null
$plugin = [Reflection.Assembly]::LoadFrom((Join-Path $PSScriptRoot '..\SapQuadTransitionPlugin\bin\Release\net48\SapQuadTransitionPlugin.dll'))
$type = $plugin.GetType('SapQuadTransitionPlugin.cPlugin', $true)
$match = $type.GetMethod('IsSapCompletionMessage', [Reflection.BindingFlags]'Static,NonPublic')
foreach ($text in @('Plugin completed successfully.', 'Plugin completato correttamente.')) {
    if (-not $match.Invoke($null, [object[]]@($text))) { throw "Expected completion message: $text" }
}
foreach ($text in @('Plugin failed to run.', 'Impossibile eseguire il plugin.', 'Plugin completato correttamente', 'Plugin completato correttamente. Errore')) {
    if ($match.Invoke($null, [object[]]@($text))) { throw "Unexpected match: $text" }
}
'HOST_COMPLETION_MESSAGE=PASS'
