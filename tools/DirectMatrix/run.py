"""Run the packaged .NET 8 plugin with nine isolated CSI processes and copied fixtures."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import os
import subprocess
import sys
import tempfile
import shutil

root = Path(__file__).resolve().parents[2]
suite = Path(tempfile.mkdtemp(prefix="meshing-direct-matrix-", dir=Path(os.environ["TEMP"]) / "opencode"))
plugin = Path(sys.argv[1]).resolve(strict=True)
runner = Path(__file__).parent / "bin/Release/net8.0-windows/DirectMatrix.exe"
print(suite, flush=True)

def worker(spec):
    product, ver, group = spec
    name = f"{product}-{ver}-{group}"
    exe = Path(os.environ["ProgramFiles"]) / "Computers and Structures" / f"{product} {ver}" / (product + ".exe")
    seed = suite / (name+"-startup.sdb")
    shutil.copyfile(root/"examples/atomic/models/nTEST001.sdb", seed)
    host = subprocess.Popen([str(exe), str(seed)])
    cases = [f"nTEST{i:03}" for i in range(1+12*group,13+12*group)]
    if group == 0:
        cases.append("undo:nTEST001")
    try:
        with (suite / (name+".log")).open("w") as log:
            p = subprocess.run([str(runner), str(host.pid), product, str(ver), str(root),
                                str(suite/name), str(plugin), *cases], stdout=log, stderr=subprocess.STDOUT,
                               timeout=3600)
        lines=(suite/(name+".log")).read_text(errors="replace").splitlines()
        passed=[s.split()[1] for s in lines if s.startswith("PASS ")]
        ok=p.returncode==0 and passed==cases
        print(name, f"{len(passed)}/{len(cases)}", "PASS" if ok else "\n".join(lines[-5:]), flush=True)
        return ok
    finally:
        if host.poll() is None:
            host.terminate()
            host.wait(timeout=30)

with ThreadPoolExecutor(max_workers=9) as pool:
    outcomes=list(pool.map(worker, [(p,v,g) for p,v in [("SAP2000",27),("SAP2000",28),("CSiBridge",27)] for g in range(3)]))
sys.exit(0 if all(outcomes) else 1)
