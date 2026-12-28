"""Kōkei workspace bridge. One Niri connection for all outputs."""
import json, os, socket, sys

def request(stream,value):
    stream.write(json.dumps(value).encode()+b'\n')
    stream.flush()
    reply=json.loads(stream.readline())
    if 'Err' in reply: raise RuntimeError(reply['Err'])

def update(rows,event):
    if 'WorkspacesChanged' in event:
        rows.clear()
        rows.update((w['id'],w) for w in event['WorkspacesChanged']['workspaces'])
    elif 'WorkspaceActivated' in event:
        info=event['WorkspaceActivated']
        current=rows.get(info['id'])
        if current is None: return False
        for w in rows.values():
            if w['output']==current['output']: w['is_active']=w is current
            if info['focused']: w['is_focused']=w is current
    elif 'WorkspaceActiveWindowChanged' in event:
        info=event['WorkspaceActiveWindowChanged']
        if info['workspace_id'] not in rows: return False
        rows[info['workspace_id']]['active_window_id']=info['active_window_id']
    elif 'WorkspaceUrgencyChanged' in event:
        info=event['WorkspaceUrgencyChanged']
        if info['id'] not in rows: return False
        rows[info['id']]['is_urgent']=info['urgent']
    else: return False
    return True

def snapshot(rows):
    outputs={}
    for w in sorted(rows.values(),key=lambda w:w['idx']):
        if not w.get('output'): continue
        outputs.setdefault(w['output'],[]).append(dict(uid=str(w['id']),active=w['is_active'],
            occupied=w.get('active_window_id') is not None,urgent=w.get('is_urgent',False)))
    return outputs

def main():
    with socket.socket(socket.AF_UNIX) as sock:
        sock.connect(os.environ['NIRI_SOCKET'])
        with sock.makefile('rwb') as stream:
            if len(sys.argv)==2:
                request(stream,{'Action':{'FocusWorkspace':{'reference':{'Id':int(sys.argv[1])}}}})
                return
            request(stream,'EventStream')
            rows={}
            prev=None
            for line in stream:
                if not line.startswith(b'{"Workspace'): continue
                if update(rows,json.loads(line)):
                    data=snapshot(rows)
                    if data!=prev:
                        print(json.dumps(data),flush=True)
                        prev=data

if __name__=='__main__': main()
