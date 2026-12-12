"""Run with Python 3.10+. All user material stays in the named project."""
import csv,hashlib,html,json,os,plistlib,re,shutil,subprocess,sys,tempfile
from pathlib import Path as P
from contract import groups,paths,entries
HOME=P(__file__).resolve().parents[1]
def require(ok,why):
    if not ok:raise SystemExit(why)
def run(*args):subprocess.run(list(map(str,args)),check=True)
def sha(p):
    h=hashlib.sha256()
    with p.open('rb') as f:
        for b in iter(lambda:f.read(1024**2),b''):h.update(b)
    return h.hexdigest()
def save(p,v):p.write_text(json.dumps(v,ensure_ascii=False,indent=2)+'\n')
def load(p):return json.loads(p.read_text())
def batch(root):
    require(root.is_dir(),'Missing photo folder')
    files=sorted(p for p in root.rglob('*') if p.suffix.lower() in ['.jpg','.jpeg','.png','.heic','.webp','.tiff','.tif'] and p.is_file() and not p.is_symlink() and not any(x.startswith('.') for x in p.relative_to(root).parts))
    require(files,'Empty input')
    return [(p,sha(p)) for p in files]
def digest(files):return hashlib.sha256('\n'.join(sorted(b for _,b in files)).encode()).hexdigest()
def select(root,name):
    require(name and len(name)<=32 and all(c.isalnum() or c in ' -_·' for c in name) and name.strip()==name,'Use a short plain name')
    source=batch(root);save(P('project.json'),dict(name=name,detail='焦糖像素',fingerprint=digest(source),identity='',mirroring=False))
    for d in ['inputs','thumbs','masks','local','gpt','art','jobs','frames','qa','selected']:P(d).mkdir()
    records=[]
    for i,(p,h) in enumerate(source,1):
        k=f'{i:02d}';jpg=P('thumbs',k+'.jpg')
        run('magick',p.absolute(),'-auto-orient','-thumbnail','1200x1200>','-strip',jpg)
        records.append([k,str(p.absolute()),h,'待分类','','', '0 0 100 100 50 50'])
    with open('photos.csv','w',encoding='utf-8-sig') as f:
        w=csv.writer(f);w.writerow(['id','source','sha256','group','role','choice','crop']);w.writerows(records)
    run('magick','montage','-font','/System/Library/Fonts/Supplemental/Arial.ttf','-set','label','%t',*[P('thumbs',r[0]+'.jpg') for r in records],'-tile','5x','-geometry','210x160+3+4','contact.jpg')
    print('Photos:',len(source),'Unique:',len(set(h for _,h in source)))
def photos():
    rows=list(csv.DictReader(open('photos.csv',encoding='utf-8-sig')))
    for n,r in enumerate(rows,1):
        require(r['id']==f'{n:02d}' and sha(P(r['source']))==r['sha256'],'Wrong order or changed original')
    require(digest([(None,r['sha256']) for r in rows])==config['fingerprint'],'Source set changed')
    return rows
def cut(ids):
    rows=photos()
    run('swiftc','-O',HOME/'scripts/vision.swift','-o','masks/vision')
    for n,r in enumerate(rows):
        if not ids or r['id'] in ids:
            k=r['id'];v=list(map(float,r['crop'].split()))
            require(len(v)>=6 and 0<=v[0]<v[4]<v[2]<=100 and 0<=v[1]<v[5]<v[3]<=100,'Bad crop '+k)
            with tempfile.TemporaryDirectory(dir='masks') as temp:
                folder=P(temp);(folder/'inputs').mkdir();(folder/'masks').mkdir()
                (folder/'masks/crop.txt').write_text('01 '+r['crop']+'\n')
                src=P(r['source'])
                if src.suffix.lower() in ['.jpg','.png','.jpeg']:os.symlink(src.absolute(),folder/('inputs/01'+src.suffix))
                else:run('magick',src,'-auto-orient',folder/'inputs/01.png')
                subprocess.run([P('masks/vision').absolute(),'1'],cwd=temp,check=True)
                geo=folder/'masks/01-geometry.txt'
                require(geo.exists(),'No subject '+k+'; review crop and seed')
                _,box,sz=geo.read_text().splitlines()
                mask=P('masks',k+'.png');shutil.copyfile(folder/'masks/01-mask.png',mask)
                custom=P('masks',k+'-clean.png')
                run('magick',src,'-auto-orient','-crop',box,'+repage','-alpha','off','(',custom if custom.exists() else mask,'-alpha','off','-resize',sz+'!',')','-compose','CopyOpacity','-composite','-compose','Over','-bordercolor','none','-border','3','-channel','Alpha','-trim','+channel','+repage','-border','12','-strip','PNG32:local/'+k+'.png')
def choose(file):
    rows=photos();choices=load(file)
    require(len(rows)==len(choices),'Selection length mismatch')
    for r,c in zip(rows,choices):
        require(r['id']==c['id'] and r['sha256']==c['sha256'],'Photo mismatch')
        require(c['choice'] in ('','local','gpt','both','skip') and c['role'] in ('','face','body','profile','tail','paw','rest','action','exclude'),'Invalid selection')
        for version in ('local','gpt'):
            if c['choice'] in (version,'both'):require(P(version,r['id']+'.png').is_file(),'Missing asset')
        r.update(role=c['role'],choice=c['choice'])
    with tempfile.NamedTemporaryFile(mode='w',dir='.',encoding='utf-8-sig',newline='',delete=False) as f:
        w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)
    os.replace(f.name,'photos.csv')
    gallery()
def gallery():
    cards=[]
    revision=sha(P('photos.csv'))[:16]
    chosen=P('selected',revision)
    chosen.mkdir(exist_ok=True)
    for r in photos():
        k=r['id']
        card={n:r[n] for n in ['id','sha256','role','choice','group']}
        for d in ['local','gpt']:
            p=P(d,k+'.png');card[d]=p.is_file()
            if r['choice'] in [d,'both']:
                require(p.exists(),'Missing '+str(p));shutil.copyfile(p,chosen/(k+'-'+d+'.png'))
        cards.append(card)
    print('Selection:',chosen)
    html=(HOME/'assets/select.html').read_text().replace('__REV__',revision).replace('__ROWS__',json.dumps(cards,ensure_ascii=False).replace('<',r'\u003c'))
    P('photos.html').write_text(html)
def plan():
    rows=photos();require(config['identity'].strip() and any(r['role']=='face' and r['choice'] in ('local','gpt','both') for r in rows),'Confirm face and identity first')
    jobset=dict(groups)
    if not config['mirroring']:
        for k,g in groups.items():
            if g['mirror']:
                jobset[g['mirror']]={**g,'action':g['action'].replace('right','LEFT').replace('at left','at RIGHT')+' Travel screen LEFT. Keep anatomical markings on original sides.','mirror':None}
    for k in ['dashL','oldleft','tailWalkL']:
        if k not in jobset and P('jobs',k+'.json').exists():
            raise SystemExit('Mirror policy changed. Preserve existing art and start a new run.')
    for key,g in jobset.items():
        names=paths(key) if key in groups else [s.replace(src,key) for src,v in groups.items() if v['mirror']==key for s in paths(src)]
        names=[n+".png" for n in names]
        rev=[s.replace(key,g['mirror']) for s in names] if g['mirror'] and config['mirroring'] else None
        prompt=f"""One sheet of exactly {g['cols']} columns by {g['rows']} rows, reading order. Same individual cat as approved anchor in all poses. {config['identity']}. Fine 96px caramel pixel portrait with small deliberate stepped edges and detailed clusters, soft warm brown contour. Keep real coat colours. {g['action']} Natural weight transfer, lids, gaze, ears and tail follow action. Two forelegs attached at shoulders, two hind legs under hips. No extra paws. For asleep poses eyes stay closed, slight breathing, ear and tail twitch. Constant body scale and stable support line, full silhouettes with transparent gutters all around. Real RGBA, no ground shadows, grid, text, effects or unrequested objects."""
        save(P('jobs',key+'.json'),dict(key=key,cols=g['cols'],rows=g['rows'],names=names,reverse=rev,prompt=prompt))
def split(keys):
    require(P('art/base.png').is_file(),'Missing approved anchor')
    for job in sorted(P('jobs').glob('*.json')):
        if keys and job.stem not in keys:continue
        data=load(job);sheet=P('art',job.stem+'.png')
        require(sheet.exists(),'Missing '+str(sheet))
        for f in data['names']:
            require(f in set(entries()),'Bad target')
            P('frames',f).parent.mkdir(parents=True,exist_ok=True)
        require(all(f in set(entries()) for f in data['reverse'] or []),'Bad mirror target')
        run('node',HOME/'scripts/split.cjs',sheet,job,'frames')
        fs=[P('frames',n) for n in data['names']]
        run('magick','montage','-font','/System/Library/Fonts/Supplemental/Arial.ttf',*fs,'-tile',str(data['cols'])+'x','-geometry','+2+2','-background','#efe4d2',P('qa',job.stem+'.jpg'))
        run('magick','-dispose','background','-delay','12',*fs,'-loop','0',P('qa',job.stem+'.gif'))
    if keys:require(not set(keys)-{p.stem for p in P('jobs').glob('*.json')},'Unknown key')
def icon():
    with tempfile.TemporaryDirectory() as d:
        folder=P(d)/'Cat.iconset';folder.mkdir()
        for size in [16,32,128,256,512]:
            for scale in [1,2]:
                w=size*scale
                run('magick','art/icon.png','-resize',f'{w}x{w}','-gravity','center','-background','none','-extent',f'{w}x{w}','-strip','PNG32:'+str(folder/f"icon_{size}x{size}{'@2x' if scale==2 else ''}.png"))
        run('iconutil','-c','icns',folder,'-o','Cat.icns')
def manifest():
    files=list(entries());missing=[f for f in files if not P('frames',f).is_file()]
    require(not missing,f'{len(missing)} missing, first: {missing[:8]}')
    return {'centers':{f.name:sha(f) for f in sorted(P('jobs').glob('*.centers'))},'frames':{f:sha(P('frames',f)) for f in files},'icon':sha(P('Cat.icns')) if P('Cat.icns').is_file() else None,'project':sha(P('project.json'))}
def build(public=False):
    require(P("Cat.icns").is_file(),"Run icon, review and approve before building")
    require(manifest()==load(P('approved.json')),'Changed after approval')
    name=config['name'];detail=config['detail']
    require(0<len(name)<=32 and name.strip()==name and all(c.isalnum() or c in ' -_·' for c in name),'Bad name')
    require(isinstance(detail,str) and len(detail)<80 and not any(ord(c)<32 for c in detail),'Bad detail')
    require(len(config['fingerprint'])==64 and re.fullmatch('[a-f0-9]+',config['fingerprint']),'Bad fingerprint')
    dest=P('release');require(not dest.exists(),'Use a fresh release directory')
    with tempfile.TemporaryDirectory(dir='.') as tmp:
        folder=P(tmp);app=folder/('CaramelCat.app' if public else name+'.app');root=app/'Contents';binary=root/'MacOS/Caramel'
        binary.parent.mkdir(parents=True)
        for f in entries():
            target=root/'Resources/biscuit'/f;target.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(P('frames',f),target)
        shutil.copyfile('Cat.icns',root/'Resources/Cat.icns')
        bundle='local.caramel.cat'+hashlib.sha256((name+config['fingerprint']).encode()).hexdigest()[:16]
        if public: bundle='io.github.qiushanhuang.caramelcat'
        save(root/'Resources/slots.json',sorted(entries()))
        plist=dict(CFBundleName=name,CFBundleDisplayName=name,CFBundleIdentifier=bundle,CFBundleExecutable='Caramel',CFBundleIconFile='Cat.icns',CFBundlePackageType='APPL',CFBundleShortVersionString='1.4.0',CFBundleVersion='6',LSMinimumSystemVersion='14.0',LSUIElement=True,NSHighResolutionCapable=True)
        if public:plist.update(CFBundleName="CaramelCat",CFBundleDisplayName="CaramelCat")
        (root/'Info.plist').write_bytes(plistlib.dumps(plist))
        src=folder/'src';src.mkdir()
        for p in (HOME/'assets/app').glob('*.swift'):
            text=p.read_text().replace('__CAT__',name).replace('__DETAIL__',detail.replace(chr(92),chr(92)*2).replace(chr(34),chr(92)+chr(34)))
            (src/p.name).write_text(text)
        for stem in ['jump','dash']:
            centers=P('jobs',stem+'.json.centers')
            if centers.exists():
                v=[round(f[1]) for f in load(centers)]
                require(len(v)==12 and all(0<i<208 for i in v),'Bad centers')
                motion=src/'Motion.swift'
                motion.write_text(re.sub(r'('+stem+r'CenterY:\[CGFloat\]=)\[.*?\]',lambda m:m[1]+str(v),motion.read_text()))
        run('swiftc','-O','-target','arm64-apple-macos14.0',*sorted(src.glob('*.swift')),'-o',binary)
        run('codesign','--force','--sign','-','--timestamp=none',app)
        run('codesign','--verify','--deep','--strict',app)
        log=subprocess.check_output([binary,'--self-test'],text=True)
        require(log.rstrip().endswith('PASS'),'Self test failed')
        (folder/'tests.log').write_text(log)
        run('ditto','-c','-k','--keepParent','--norsrc',app,folder/(app.stem+'.zip'))
        folder.rename(dest)
    print(dest.absolute(),bundle)
def freeze(out):
    require(not out.exists(),'Cache exists')
    m=manifest();require(m==load(P('approved.json')),'Stale assets')
    out.mkdir(parents=True)
    for f in ['project.json','Cat.icns','approved.json']:
        if P(f).is_file():shutil.copyfile(f,out/f)
    for f in entries():
        (out/'frames'/f).parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(P('frames',f),out/'frames'/f)
    for p in P('jobs').glob('*.centers'):
        (out/'jobs').mkdir(exist_ok=True);shutil.copyfile(p,out/'jobs'/p.name)
    if P('selection.json').is_file():shutil.copyfile('selection.json',out/'selection.json')
    if P('photos.csv').exists():
        rows=photos()
        for r in rows:r.pop('source')
        save(out/'selection.json',rows)
def replay(root,cache):
    require(digest(batch(root))==load(cache/'project.json')['fingerprint'],'Input fingerprints differ. Do not reuse this cat.')
    require(not P('project.json').exists(),'Use empty directory')
    for f in ['project.json','Cat.icns','approved.json','selection.json']:
        if (cache/f).is_file():shutil.copyfile(cache/f,f)
    for f in entries():
        P('frames',f).parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(cache/'frames'/f,P('frames',f))
    for f in (cache/'jobs').glob('*.centers'):
        P('jobs').mkdir(exist_ok=True);shutil.copyfile(f,P('jobs',f.name))
    require(manifest()==load(P('approved.json')),'Cache damaged')
def review():
    m=manifest()
    q=P('qa');q.mkdir(exist_ok=True)
    items=[]
    for k,g in groups.items():
        fs=[P('frames',n+'.png') for n in paths(k)]
        for f in fs:
            require(f.read_bytes()[:8]==bytes.fromhex('89504e470d0a1a0a') and f.read_bytes()[16:24]==bytes.fromhex('000000c0000000d0'),'Bad PNG geometry '+str(f))
        if k!='rest':require(len({sha(f) for f in fs})>=2,'Frozen motion '+k)
        run('magick','-dispose','background','-delay',str(42 if k in ['sleep','sideNap','belly','curl'] else 11),*fs,'-loop','0',q/(k+'.gif'))
        items.append(f'<article><img src="{k}.gif" alt="{k}"><b>{g["title"]}</b> · {len(fs)} 帧</article>')
    (q/'index.html').write_text('<meta charset=utf-8><title>动作审片</title><style>body{font:15px system-ui;background:#fbf6ef;color:#693321}main{display:grid;grid-template-columns:repeat(auto-fit,minmax(215px,1fr));gap:10px}article{padding:15px;text-align:center;border-radius:14px;background:#f1e3d0}article:hover{background:#333;color:white}img{display:block;margin:auto}</style><h2>'+html.escape(config['name'])+' · 焦糖像素</h2><p>姿势审片 · 匀速显示，实际节奏和位移以应用为准</p><main>'+''.join(items)+'</main>')
    save(q/'reviewed-inputs.json',m)
    print(len(items),'groups /',len(m['frames']),'files')
if __name__=='__main__':
    require(len(sys.argv)>=3,'cat.py COMMAND WORK [ARGS] — see SKILL.md')
    cmd=sys.argv[1];work=P(sys.argv[2]).absolute();args=sys.argv[3:]
    if cmd=='match':
        files=batch(work);finger=digest(files)
        print('Fingerprint',finger)
        candidates=[work.parent/'十五 Skill'/'十五私有复现包',work.parent/'caramel-cache',*[P(a) for a in args]]
        for folder in candidates:
            if (folder/'project.json').is_file() and load(folder/'project.json').get('fingerprint')==finger:
                print('MATCH',folder.absolute())
        sys.exit(0)
    if cmd in ['init','replay']:
        source=P(args[0]).resolve()
        require(not work.exists() and not work.is_relative_to(source),'Use a new directory outside photos')
        work.mkdir(parents=True)
        if cmd=='replay': cache=P(args[1]).resolve()
    if cmd in ('freeze','choose'):out=P(args[0]).resolve()
    require(work.is_dir(),'Missing project directory')
    os.chdir(work)
    if cmd=='init':select(source,args[1])
    elif cmd=='replay':replay(source,cache)
    else:
        config=load(P('project.json'))
        if cmd=='review':review()
        elif cmd=='cut':cut(args)
        elif cmd=='gallery':gallery()
        elif cmd=='choose':choose(out)
        elif cmd=='plan':plan()
        elif cmd=='split':split(args)
        elif cmd=='icon':icon()
        elif cmd=='approve':
            require(args==['--reviewed'],'Confirm visual review with --reviewed')
            m=manifest()
            require(load(P('qa/reviewed-inputs.json'))==m,'Run review again after changing art')
            save(P('approved.json'),m)
        elif cmd=='export':
            require(manifest()==load(P('approved.json')),'Review and approve before exporting')
            from package import export_cat
            export_cat(P.cwd(),config,P.cwd()/'MyCat.caramelcat')
        elif cmd=='build':build()
        elif cmd=='freeze':freeze(out)
        else:raise SystemExit('Unknown command')
