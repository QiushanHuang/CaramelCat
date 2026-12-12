"""Check a local build and the production reader with a temporary, data-only sample."""
import pathlib,sys,subprocess,tempfile
root=pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'skills/caramel-cat/scripts'))
from package import export_cat
exe=root/'dist/CaramelCat.app/Contents/MacOS/Caramel'
with tempfile.TemporaryDirectory() as tmp:
    sample=pathlib.Path(tmp)/'Test.caramelcat'
    export_cat(root/'example',dict(name='测试猫'),sample)
    subprocess.run([exe,'--self-test','--test-pack',sample],check=True)
    sample.write_bytes(sample.read_bytes()[:300])
    if subprocess.run([exe,'--self-test','--test-pack',sample]).returncode != 2:
        raise SystemExit('Expected a clean rejection of a truncated pack')
    print('PASS: truncated pack rejected')
