"""Frame groups. Catalog keys are also the on-disk filenames."""
groups = {}
def add(group,key,title,cols,rows,action,mirror=None):
    groups[key]=dict(section=group,title=title,cols=cols,rows=rows,action=action,mirror=mirror)
for key,title,action in [
 ('idle','呼吸眨眼','Plant both forepaws. Gentle breathing, round open eyes until frame 4 half closed, frame 5 closed, frame 6 opening. Subtle ear and tail tip motion.'),
 ('wave','挥爪','Front facing. Follow the screen-right paw with eyes. Lift that ONE paw gradually to cheek height, show pads, close eyes in frame 8, lower it. Only screen-left paw grounded during lift, hind feet hidden.'),
 ('jump','扑跳','In-place front jump. 1–2 crouch looking up, 3 hind feet push off, 4–6 extend in air, 7 tuck, 8–9 look down and reach, 10 land on forepaws, 11–12 absorb and stand. Tail on right. Engine supplies vertical travel.'),
 ('knead','踩奶','Hind feet hidden. Both front paws on floor. Alternate pressure: left extends in 2–5, weight shifts in 6–7, right extends in 8–10. Blink contentedly, return.'),
 ('groom','洗脸','Head leads towards screen-right paw. Only that paw lifts on 3, licks 4–5, wipes cheek then ear 6–9, returns 10–12. Left forepaw planted. No third paw.'),
 ('dash','追球','Full right-facing profile gallop. 1–3 gather and push, 4–7 flight, 8 reach, 9 front paws contact, 10 compress eyes shut, 11–12 collect. Tail trails left, ears and eyes follow effort.')]:
    add('motion',key,title,4,3,action,'dashL' if key=='dash' else None)
add('motion','look','视线',4,4,'Clockwise in viewer coordinates. Row 1 straight UP through upper right. Row 2 RIGHT through lower right. Row 3 DOWN through lower left. Row 4 LEFT through upper left. Turn head and eyes in 22.5 degree steps. Chest, paws and tail fixed.')
for key,title,action in [
 ('oldidle','原版眨眼','Eyes open, half shut, closed, open. Stable seated silhouette.'),
 ('oldright','沿桌散步','Facing right in profile, tail behind. Four different gait beats: extend, land, gather, push off.'),
 ('oldsad','垂耳趴下','Sit, lower ears, close eyes, settle chin flat on forepaws.'),
 ('focus','歪头观察','Follow a point low to left, tilt head, low right, then upright.'),
 ('sleep','打盹','Doze with slow breathing, eyes closed, slight ear movement.'),
 ('rest','休息定格','Four still poses in order: sit upright, low crouch, sit with paws together, chin flat down.'),
 ('beg','求关注','Look up gently, ears perk up, small open-mouthed meow, pink tongue, half close eyes, settle. Paws stay down.')]:
    add('',key,title,3 if key=='beg' else 2,2,action,'oldleft' if key=='oldright' else None)
for key,title,action in [
 ('foodFlat','平尾吃粮','Tail lies horizontal to right. Terracotta bowl with brown kibble at left, touching paws. Lower head, bite, chew, lift, swallow and lick.'),
 ('foodUp','翘尾吃粮','Same terracotta kibble bowl and cycle. Tail held upright above back, tip curved.'),
 ('tailRaise','起身翘尾','From seated flat tail, rise slowly to stand with tail held high in a question mark.'),
 ('tailSway','翘尾回头','Stand, tail stays up with tip swaying. Turn head gently to right, blink, return.'),
 ('tailWalk','翘尾散步','Walk in profile to screen right. Tail up behind at left. Alternating support, one full grounded walking cycle.'),
 ('curl','蜷成团','Sleeping curled into ball with tail folded around nose.'),
 ('sideNap','侧卧熟睡','Sleep stretched out on one side, head left, tail right.'),
 ('belly','露肚睡','Sleeping on back, four paws accurately foreshortened. Hind pads appear in middle.'),
 ('chinRest','下巴贴地','Alert chin flat down. Blink slowly, flick tail tip.'),
 ('loaf','揣手香箱','Loaf with both front paws tucked away. Slow blink.'),
 ('stretch','伸懒腰','Sitting, extend forelegs and lower chest, hips and tail raised in middle, return to sitting.'),
 ('yawn','打哈欠','Seated yawn, mouth opens, ears relax, eyes close then reopen, paws fixed.')]:
    add('life',key,title,3,3,action,'tailWalkL' if key=='tailWalk' else None)
for tail,t in [('Flat','平尾'),('Up','翘尾')]:
    for eye,e in [('Open','睁眼'),('Closed','闭眼')]:
        add('life','water'+tail+eye,t+e+'喝水',3,3,'Blue ceramic bowl, white rim, water at left touching paw silhouette. Lap with tiny pink tongue on frames 4 and 6. Lift to swallow. ALL frames: eyes '+eye.lower()+', tail '+('fully upright' if tail=='Up' else 'horizontal along floor')+'.')
def paths(key):
    g=groups[key];prefix=(g['section']+'/') if g['section'] else ''
    return [prefix+name for name in (['sit3','low0','sit0','low3'] if key=='rest' else [key+str(i) for i in range(g['cols']*g['rows'])]) ]
def entries():
    for k,g in groups.items():
        for i,f in enumerate(paths(k)):
            yield f+'.png'
            if g['mirror']:yield f.replace(k,g['mirror'])+'.png'
