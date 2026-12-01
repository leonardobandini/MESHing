"""Verify final local 3.0.18 assets against the package and public sources."""
import hashlib
import zipfile
from pathlib import Path

root = Path(__file__).resolve().parent.parent
candidate = root / 'artifacts' / 'candidate-v3.0.18'
stage = root / 'artifacts' / 'Sap2000QuadMesher-3.0.18'
names = ('MESHing-3.0.18.zip', 'MESHing-latest.zip',
         'MESHing-3.0.18-source.zip', 'gmsh-4.15.2-source.tgz',
         'mmg-5.5.2-source.tar.gz')


def digest(data):
    return hashlib.sha256(data).hexdigest()


for name in names:
    actual = digest((candidate / name).read_bytes())
    checksum = (candidate / (name + '.sha256')).read_text(encoding='ascii').split()
    if checksum != [actual, name]:
        raise AssertionError('Invalid checksum: ' + name)
if sorted(path.name for path in candidate.iterdir()) != sorted(
        item for name in names for item in (name, name + '.sha256')):
    raise AssertionError('Candidate does not contain precisely 10 assets')
if (candidate / names[0]).read_bytes() != (candidate / names[1]).read_bytes():
    raise AssertionError('Latest alias differs from versioned installer')

with zipfile.ZipFile(candidate / names[0]) as archive:
    if archive.testzip() is not None:
        raise AssertionError('Installer ZIP has an invalid member')
    files = {path.relative_to(stage).as_posix(): path for path in stage.rglob('*') if path.is_file()}
    packed = {info.filename for info in archive.infolist() if not info.is_dir()}
    if files.keys() != packed:
        raise AssertionError('Installer ZIP differs from staged package files')
    for name, file in files.items():
        if digest(archive.read(name)) != digest(file.read_bytes()):
            raise AssertionError('Installer ZIP member differs: ' + name)
    if any(name.lower().endswith(('.sdb', '.bdb', '.sbk')) for name in packed):
        raise AssertionError('Model file leaked into installer')
    print('INSTALLER_ZIP=PASS FILES=' + str(len(files)))

source_checks = ('README.md', 'CHANGELOG.md', 'SapQuadTransitionPlugin/PluginV2.cs',
                 'SapQuadTransitionPlugin/sap_gmsh_mesher.py',
                 'SapQuadTransitionPlugin/README-GMSH-V2.md',
                 'SapQuadTransitionPlugin/SapGmshReplacement.csproj',
                 'docs/help-gmsh-v2/index-it.html', 'docs/help-gmsh-v2/index-en.html',
                 'docs/help-gmsh-v2/assets/interface-v318-it-general.png',
                 'docs/help-gmsh-v2/assets/interface-v318-en-general.png',
                 'packaging/SOURCE_BUILD.md', 'tools/VerifyGmshV2Help.py')
with zipfile.ZipFile(candidate / names[2]) as archive:
    if archive.testzip() is not None:
        raise AssertionError('Source ZIP has an invalid member')
    source_names = set(archive.namelist())
    if any(name.startswith(('docs/v2-archive/', 'reports/')) or
           name.lower().endswith(('.sdb', '.bdb', '.sbk')) for name in source_names):
        raise AssertionError('Private historical references or models leaked into sources')
    for name in source_checks:
        if name not in source_names or digest(archive.read(name)) != digest((root / name).read_bytes()):
            raise AssertionError('Corresponding source differs: ' + name)
    print('SOURCE_ZIP=PASS FILES=' + str(len(source_names)))
print('RELEASE_ASSETS=PASS COUNT=10 SHA256=' + digest((candidate / names[0]).read_bytes()))
