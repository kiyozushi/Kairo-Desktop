import sys,os,subprocess as sp,json,base64,hashlib,re,sqlite3,threading,queue,signal
from pathlib import Path
from urllib.parse import urlsplit
os.umask(0o077)
MAX=8*1024*1024
dbfile=Path.home()/'.local/state/kairo-kokei/archive/pins.sqlite'
def receive(kind):
    if os.getenv('CLIPBOARD_STATE','data')!='data':return
    b=sys.stdin.buffer.read((MAX if kind=='image' else 524288)+1)
    if not b or len(b)>(MAX if kind=='image' else 524288):return
    print(base64.b64encode(b).decode(),flush=True)

def decode(kind,b):
    uid=hashlib.sha256(kind.encode()+b).hexdigest()
    icon=swatch=''
    if kind=='image':
        from PySide6.QtCore import QBuffer,QByteArray,QIODevice,Qt
        from PySide6.QtGui import QImageReader
        buf=QBuffer();buf.setData(b);buf.open(QIODevice.ReadOnly)
        reader=QImageReader(buf)
        fmt=bytes(reader.format()).decode()
        if fmt not in ('png','jpeg','webp','bmp','gif'):return
        size=reader.size()
        if not size.isValid() or size.width()*size.height()>24000000:return
        reader.setScaledSize(size.scaled(160,100,Qt.KeepAspectRatio))
        img=reader.read()
        if img.isNull():return
        out=QBuffer();out.open(QIODevice.WriteOnly);img.save(out,'PNG')
        icon='data:image/png;base64,'+base64.b64encode(bytes(out.data())).decode()
        title=f'{size.width()} × {size.height()}  /  {fmt.upper()}'
        detail=f'{len(b)/1024:.0f} KiB';label='IMAGE';mime='image/'+fmt
    else:
        try:t=b.decode()
        except UnicodeError:return
        if not t.strip() or '\0' in t:return
        title=' '.join(t.split())[:190]
        detail=f'{len(t)} CHARS';label='TEXT';mime='text/plain;charset=utf-8'
        if re.fullmatch('#(?:[a-fA-F0-9]{3}|[a-fA-F0-9]{6})',t.strip()):
            label='COLOUR';swatch=t.strip();detail='HEX'
        elif re.fullmatch(r'https?://\S+',t.strip(),re.I):
            try:
                host=urlsplit(t.strip()).hostname
                if host:label='LINK';detail=host[:55]
            except ValueError:pass
    return dict(uid=uid,kind=label,title=title,detail=detail,icon=icon,swatch=swatch,pinned=False),b,mime

class Archive:
    def __init__(self,path):
        self.rows={};self.paused=False;self.issue=''
        path.parent.mkdir(mode=0o700,parents=True,exist_ok=True)
        self.db=sqlite3.connect(path)
        self.db.execute('pragma secure_delete=ON')
        self.db.execute('create table if not exists pins(id text unique,kind text,data blob)')
        for k,b in self.db.execute('select kind,data from pins order by rowid'):
            self.add(k,b,True)
    def add(self,k,b,pinned=False):
        if self.paused:return
        row=decode(k,b)
        if not row:return
        obj=row[0];uid=obj['uid'];prev=self.rows.pop(uid,None)
        obj['pinned']=pinned or bool(prev and prev[0]['pinned'])
        self.rows[uid]=row
        free=[i for i,r in self.rows.items() if not r[0]['pinned']]
        total=sum(len(self.rows[i][1]) for i in free)
        while len(free)>60 or total>32*1024*1024:
            total-=len(self.rows.pop(free.pop(0))[1])
    def snapshot(self):
        return dict(rows=sorted([r[0] for r in reversed(self.rows.values())],key=lambda x:not x['pinned']),paused=self.paused,issue=self.issue)
    def action(self,op,uid):
        if op=='pause':self.paused=not self.paused
        elif op=='clear':self.rows={k:r for k,r in self.rows.items() if r[0]['pinned']}
        elif uid in self.rows:
            obj,b,mime=self.rows[uid]
            if op=='copy':
                sp.run(['wl-copy','--type',mime],input=b,timeout=4,check=True,stdout=sp.DEVNULL,stderr=sp.DEVNULL)
                return True
            if op in ('pin','remove'):
                pin=op=='pin' and not obj['pinned']
                if pin and sum(r[0]['pinned'] for r in self.rows.values())>=12:raise ValueError('12 pins')
                with self.db:
                    if pin:self.db.execute('insert into pins values(?,?,?)',(uid,'image' if obj['kind']=='IMAGE' else 'text',b))
                    else:self.db.execute('delete from pins where id=?',(uid,))
                obj['pinned']=pin
                if op=='remove':del self.rows[uid]
        return False
def main():
    store=Archive(dbfile)
    inbox=queue.Queue(12);children=[]
    def watch(k,f):
        for line in f:
            if not store.paused:inbox.put((k,line))
        inbox.put(('error',k))
    def controls():
        for line in sys.stdin:inbox.put(('action',line))
        inbox.put(('stop',None))
    def push(**more):print(json.dumps(dict(store.snapshot(),**more),ensure_ascii=True),flush=True)
    signal.signal(signal.SIGTERM,lambda *_:sys.exit())
    try:
        for k in ('text','image'):
            p=sp.Popen(['wl-paste','--type',k,'--watch',sys.executable,__file__,'--read',k],stdin=sp.DEVNULL,stdout=sp.PIPE,stderr=sp.DEVNULL)
            children.append(p)
            threading.Thread(target=watch,args=(k,p.stdout),daemon=True).start()
        threading.Thread(target=controls,daemon=True).start()
        push()
        while True:
            k,v=inbox.get()
            if k=='stop':break
            try:
                if k=='action':
                    op,uid=json.loads(v)
                    if store.action(op,uid):push(copied=True);continue
                elif k=='error':store.issue=k.upper()+' WATCH STOPPED'
                else:store.add(k,base64.b64decode(v))
                push()
            except (Exception,) as exc:
                push(message='PIN LIMIT  /  12' if str(exc)=='12 pins' else 'ACTION FAILED')
    finally:
        for p in children:
            if p.poll() is None:p.terminate()
        store.db.close()
if __name__=='__main__':
    if sys.argv[1:2]==['--read']:receive(sys.argv[2])
    else:main()
