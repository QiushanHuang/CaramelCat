"""CaramelCat v1: fixed animation slots, no executable files or source photos."""
import base64,hashlib,json,struct
from pathlib import Path
from contract import entries

def export_cat(project,meta,destination):
    name=meta["name"]
    if not (0<len(name)<=32 and name.strip()==name and all(c.isalnum() or c in " -_·" for c in name)):
        raise ValueError("Invalid cat name")
    frames={}
    for key in entries():
        data=(Path(project)/'frames'/key).read_bytes()
        if len(data)>524288 or not data.startswith(bytes.fromhex('89504e470d0a1a0a0000000d49484452')+struct.pack('>II',192,208)):
            raise ValueError('Invalid sprite '+key)
        frames[key]=base64.b64encode(data).decode()
    body=json.dumps(dict(name=name,frames=frames),sort_keys=True,separators=(',',':'),ensure_ascii=False).encode()
    if len(body)>64*1024**2:raise ValueError("Pack exceeds 64 MiB")
    with Path(destination).open('xb') as output:
        output.write(b'CCAT1\n'+hashlib.sha256(body).digest()+body)
    print(destination)
