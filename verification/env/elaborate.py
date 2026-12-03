"""Run slang independently of the simulation compiler's MSYS2 runtime path."""
from pathlib import Path
import os
import subprocess
import sys

ip = Path(__file__).resolve().parents[2]
tool = sys.argv[1] if len(sys.argv)>1 else 'C:/Tools/oss-cad-suite/bin/slang.exe'
runtime = str(Path(tool).resolve().parent.parent/'lib')
environment = dict(os.environ)
environment['PATH'] = runtime + os.pathsep + environment.get('PATH','')
with (ip/'lint/slang_elaboration.log').open('w', encoding='utf-8') as log:
    result = subprocess.run([tool,'--top','m_canfd_top','-f','filelist.f'],
                            cwd=ip/'rtl',env=environment,stdout=log,stderr=subprocess.STDOUT)
print('slang m_canfd_top: exit',result.returncode)
sys.exit(result.returncode)
