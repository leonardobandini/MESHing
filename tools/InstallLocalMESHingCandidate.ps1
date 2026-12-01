# Install the versioned local ZIP after verifying its checksum and preserving a rollback copy.
param([Parameter(Mandatory=$true)][string]$Zip)
$ErrorActionPreference='Stop'
$zipPath=[IO.Path]::GetFullPath($Zip)
$match=[regex]::Match([IO.Path]::GetFileName($zipPath),'^MESHing-(?<version>3\.\d+\.\d+)\.zip$')
if(-not $match.Success){throw 'Expected a versioned MESHing 3.x ZIP.'}
$version=$match.Groups['version'].Value
$parent=Join-Path $env:TEMP 'opencode'
$installed=Join-Path $env:LOCALAPPDATA 'Programs\SAP2000QuadMesher'
$stage=Join-Path $parent ('meshing-install-'+$version+'-'+[Guid]::NewGuid().ToString('N'))
$backup=Join-Path $parent ('meshing-before-'+$version+'-'+[Guid]::NewGuid().ToString('N'))
if(-not (Test-Path -LiteralPath $parent -PathType Container) -or
   -not (Test-Path -LiteralPath $zipPath -PathType Leaf) -or
   -not (Test-Path -LiteralPath ($zipPath+'.sha256') -PathType Leaf) -or
   -not (Test-Path -LiteralPath $installed -PathType Container) -or
   (Test-Path -LiteralPath $stage) -or (Test-Path -LiteralPath $backup)){
    throw 'ZIP, checksum, installation or fresh temporary destinations missing.'
}
if(@(Get-Process SAP2000,CSiBridge -ErrorAction SilentlyContinue).Count){
    throw 'Close SAP2000 and CSiBridge before installation.'
}
$expected=([IO.File]::ReadAllText($zipPath+'.sha256') -split '\s+')[0]
if((Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash -ine $expected){throw 'Candidate ZIP checksum mismatch.'}
New-Item -ItemType Directory -Path $stage | Out-Null
try {
    Expand-Archive -LiteralPath $zipPath -DestinationPath $stage
    $installer=Join-Path $stage 'SQMPluginInstaller.exe'
    & $installer verify $stage
    if($LASTEXITCODE -ne 0){throw 'Extracted package verification failed.'}
    $before=(Get-FileHash -LiteralPath (Join-Path $installed 'SapQuadTransitionPlugin.dll') -Algorithm SHA256).Hash
    Copy-Item -LiteralPath $installed -Destination $backup -Recurse
    & (Join-Path $backup 'SQMPluginInstaller.exe') verify $backup
    if($LASTEXITCODE -ne 0 -or
       (Get-FileHash -LiteralPath (Join-Path $backup 'SapQuadTransitionPlugin.dll') -Algorithm SHA256).Hash -ne $before){
        throw 'Rollback copy verification failed; installation not started.'
    }
    if(@(Get-Process SAP2000,CSiBridge -ErrorAction SilentlyContinue).Count){throw 'CSI host reopened during staging.'}
    & $installer install $stage
    if($LASTEXITCODE -ne 0){throw "Installation failed; rollback copy: $backup"}
    foreach($file in @('SapQuadTransitionPlugin.dll','sap_gmsh_mesher.py','mesher\SapQuadMesherBackend.exe',
            'docs\help-gmsh-v2\index-it.html','docs\help-gmsh-v2\index-en.html',
            'docs\help-gmsh-v2\assets\interface-v318-it-general.png',
            'docs\help-gmsh-v2\assets\interface-v318-en-general.png')){
        $a=(Get-FileHash -LiteralPath (Join-Path $stage $file) -Algorithm SHA256).Hash
        $b=(Get-FileHash -LiteralPath (Join-Path $installed $file) -Algorithm SHA256).Hash
        if($a -ne $b){throw "Installed file differs from package: $file; rollback: $backup"}
    }
    $dll=Join-Path $installed 'SapQuadTransitionPlugin.dll'
    $registered=Get-ItemProperty -LiteralPath 'HKCU:\Software\Classes\CLSID\{D64E6254-E9B2-46C8-8C0E-C8A5C78D94AA}\InprocServer32'
    if((Get-Item -LiteralPath $dll).VersionInfo.FileVersion -ne "$version.0" -or
       ([uri]$registered.CodeBase).LocalPath -ne $dll){throw 'Installed version or COM registration differs.'}
    "LOCAL_INSTALLED_VERSION=$version ROLLBACK_COPY=$backup ZIP_SHA256=$expected DLL_SHA256=$((Get-FileHash -LiteralPath $dll -Algorithm SHA256).Hash)"
} finally {
    if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Recurse -Force}
}
