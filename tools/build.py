"""Build the public macOS application with the bundled illustrated cat."""
import hashlib,os,sys,tempfile,shutil
from pathlib import Path as P
root=P(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'skills/caramel-cat/scripts'))
import cat
out=root/'dist'
if out.exists():raise SystemExit("dist already exists. Move it aside before rebuilding.")
with tempfile.TemporaryDirectory() as work:
    os.chdir(work)
    shutil.copytree(root/'example/frames','frames')
    shutil.copyfile(root/'example/Cat.icns','Cat.icns')
    cat.config={'name':'十五','detail':'焦糖像素','fingerprint':hashlib.sha256(b"CaramelCat-public").hexdigest()}
    cat.save(P('project.json'),cat.config)
    cat.save(P('approved.json'),cat.manifest())
    cat.build(public=True)
    shutil.copytree('release',out)
print(out)
