# Three targeted Undo cases per host, one in each independent SAP/Bridge worker.
param([Parameter(Mandatory=$true)][string]$PluginPath,
      [Parameter(Mandatory=$true)][string]$ResultsRoot,
      [int]$CaseTimeoutSeconds=600)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$parent=[IO.Path]::GetFullPath((Join-Path $env:TEMP 'opencode')).TrimEnd('\')+'\'
$results=[IO.Path]::GetFullPath($ResultsRoot)
$plugin=[IO.Path]::GetFullPath($PluginPath)
$catalog=Join-Path $root 'examples\atomic\models'
$manifest=Join-Path $root 'examples\atomic\manifest.json'
if(-not $results.StartsWith($parent,[StringComparison]::OrdinalIgnoreCase) -or
   (Test-Path -LiteralPath $results) -or
   -not (Test-Path -LiteralPath $parent -PathType Container) -or
   -not (Test-Path -LiteralPath $plugin -PathType Leaf) -or
   -not (Test-Path -LiteralPath $catalog -PathType Container) -or
   -not (Test-Path -LiteralPath $manifest -PathType Leaf) -or
   (Get-Item -LiteralPath $plugin).VersionInfo.FileVersion -ne '3.0.18.0' -or
   $CaseTimeoutSeconds -lt 60 -or
   @(Get-Process SAP2000,CSiBridge -ErrorAction SilentlyContinue).Count){
    throw 'Need a new TEMP result, packaged 3.0.18 DLL and no pre-existing CSI host.'
}
$ids=@('nTEST001','nTEST013','nTEST025')
$hashes=@{}
foreach($id in $ids){$hashes[$id]=(Get-FileHash -LiteralPath (Join-Path $catalog ($id+'.sdb')) -Algorithm SHA256).Hash}
New-Item -ItemType Directory -Path $results | Out-Null
$workers=@()
try {
    foreach($hostKind in @('sap','bridge')){
        for($i=0;$i -lt 3;$i++){
            $id=$ids[$i]
            $folder=Join-Path $results ($hostKind+'-group-'+($i+1))
            $stdout=$folder+'.out.log';$stderr=$folder+'.err.log'
            $arguments=if($hostKind -eq 'sap'){
                '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Ids "{1}" -PluginPath "{2}" -RunDirectory "{3}" -InputModelDirectory "{4}" -ManifestPath "{5}" -ExpectedSapVersion 27.1 -CaseTimeoutSeconds {6} -Undo' -f `
                    (Join-Path $PSScriptRoot 'RunGmshV2Regression.ps1'),$id,$plugin,$folder,$catalog,$manifest,$CaseTimeoutSeconds
            }else{
                '-NoProfile -ExecutionPolicy Bypass -File "{0}" -HostKind CSiBridge -Plugin "{1}" -ResultsRoot "{2}" -Ids "{3}" -AllAtomic -InputModelDirectory "{4}" -ManifestPath "{5}" -Undo' -f `
                    (Join-Path $PSScriptRoot 'TestFEMeshHosts.ps1'),$plugin,$folder,$id,$catalog,$manifest
            }
            $process=Start-Process powershell.exe -ArgumentList $arguments -PassThru `
                -RedirectStandardOutput $stdout -RedirectStandardError $stderr
            $workers += [pscustomobject]@{Host=$hostKind;Id=$id;Folder=$folder;Process=$process;Output=$stdout;Error=$stderr}
            "UNDO_STARTED HOST=$hostKind ID=$id WORKER_PID=$($process.Id)"
        }
    }
    foreach($worker in $workers){
        if(-not $worker.Process.WaitForExit(($CaseTimeoutSeconds+180)*1000)){
            throw "Undo worker timed out: $($worker.Host)/$($worker.Id) $($worker.Folder)"
        }
        $text=Get-Content -LiteralPath $worker.Output -Raw
        $bad=@(Get-Content -LiteralPath $worker.Error -ErrorAction SilentlyContinue | Where-Object {
            $_.Trim() -and $_ -notmatch '^Cannot open file$' -and
            $_ -notmatch '^BufferFileIn::BufferFileIn\(\):\s*$' -and
            $_ -notmatch '^fileName = .+\.Y_$'
        })
        if($worker.Host -eq 'sap'){
            $summary=Join-Path $worker.Folder 'summary.csv'
            $rows=@(Import-Csv -LiteralPath $summary)
            if($rows.Count -ne 1 -or $rows[0].id -ne $worker.Id -or
               $rows[0].status -ne 'PASS' -or $rows[0].mode -ne 'UNDO' -or
               $rows[0].model -ne 'True' -or $rows[0].backendJson -ne '1' -or
               -not (Test-Path -LiteralPath (Join-Path $worker.Folder ($worker.Id+'\undo-method.txt')))){
                throw "SAP Undo summary failed: $summary"
            }
        }elseif($text -notmatch ('(?m)^CSiBridge/'+$worker.Id+' PASS MODE=UNDO\b') -or
                $text -notmatch 'CSiBridge MATRIX=PASS COUNT=1' -or
                -not (Test-Path -LiteralPath (Join-Path $worker.Folder ($worker.Id+'\'+$worker.Id+'.bdb')))){
            throw "Bridge Undo failed: $($worker.Output)"
        }
        if($bad.Count -or $worker.Process.ExitCode -ne 0 -and $worker.Host -eq 'bridge'){
            if($bad.Count){throw "Undo error log $($worker.Error): $($bad -join ' | ')"}
            Write-Warning "Bridge worker returned optional .Y_ messages (exit $($worker.Process.ExitCode)); case verified."
        }
        if((Get-FileHash -LiteralPath (Join-Path $catalog ($worker.Id+'.sdb')) -Algorithm SHA256).Hash -ne $hashes[$worker.Id]){
            throw "Original fixture changed: $($worker.Id)"
        }
        "UNDO_PASS HOST=$($worker.Host) ID=$($worker.Id) DIR=$($worker.Folder)"
    }
    'TARGETED_UNDO=PASS SAP=3/3 BRIDGE=3/3 TOTAL=6/6'
} finally {foreach($worker in $workers){$worker.Process.Dispose()}}
