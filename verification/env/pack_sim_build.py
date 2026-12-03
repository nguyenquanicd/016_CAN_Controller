"""Losslessly archive completed-run generated build intermediates to recover disk space.
Usage: python verification/env/pack_sim_build.py RUN_NAME [...]. Logs, sources, waves and executables stay.
Only flat generated C++/object/PCH files inside verification/sim are eligible. Every ZIP member is
SHA-256 verified before its original is removed. Exit 0 success; errors abort before removal.
"""
from pathlib import Path
import hashlib,json,sys,zipfile
root=Path(__file__).resolve().parents[1]/'sim'
for name in sys.argv[1:]:
 d=(root/name).resolve();assert d.parent==root.resolve() and d.is_dir()
 assert (d/'receipt.json').exists(),'Only completed retained runs are eligible'
 z=d/'generated_build.zip';assert not z.exists()
 files=[p for p in d.iterdir() if p.is_file() and p.suffix in ['.o','.cpp','.h','.d','.gch','.a','.mk','.dat']]
 hashes={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in files}
 with zipfile.ZipFile(z,'x',zipfile.ZIP_DEFLATED,compresslevel=6) as archive:
  for p in files:archive.write(p,p.name)
 with zipfile.ZipFile(z) as archive:
  for p in files:assert hashlib.sha256(archive.read(p.name)).hexdigest()==hashes[p.name]
 (d/'generated_build_manifest.json').write_text(json.dumps({'operation':'verified lossless archive; generated intermediates only','files':hashes},indent=2))
 for p in files:p.unlink()
 print(name,'archived',len(files),'generated files;',z.stat().st_size,'bytes')
