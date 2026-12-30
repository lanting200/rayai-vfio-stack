#!/usr/bin/python3
import json,socket,sys,pathlib,os,hashlib,datetime
from pathlib import Path
W=Path(__file__).resolve().parent
pid=int((W/'qemu.pid').read_text()); proc=Path('/proc')/str(pid)
if (proc/'exe').resolve()!=Path('/usr/bin/qemu-system-x86_64') or str(W/'system.qcow2').encode() not in (proc/'cmdline').read_bytes(): raise SystemExit('Unexpected VM')
s=socket.socket(socket.AF_UNIX);s.settimeout(8);s.connect(str(W/'qmp.sock'))
if s.getsockopt(socket.SOL_SOCKET,socket.SO_PEERCRED,12)[:4] != pid.to_bytes(4,'little'):raise SystemExit('QMP peer mismatch')
f=s.makefile('rwb',buffering=0)
def read():
 while True:
  d=json.loads(f.readline())
  if 'event' not in d: return d
def q(op,**opts):
 f.write(json.dumps({'execute':op,'arguments':opts}).encode()+b'\r\n'); x=read()
 if 'error' in x: raise RuntimeError(x['error'])
 return x['return']
g=read();q('qmp_capabilities')
if len(sys.argv)>1 and sys.argv[1]=='powerdown': print(q('system_powerdown'));sys.exit()
info={'time':datetime.datetime.now().astimezone().isoformat(),'pid':pid,'exe':str((proc/'exe').resolve()),'sha':hashlib.file_digest((proc/'exe').open('rb'),'sha256').hexdigest(),'argv':(proc/'cmdline').read_bytes().decode().split('\0')[:-1]}
for k in ['status','pci','vnc','block','kvm']:
 info[k]=q('query-'+k)
info['pci_text']=q('human-monitor-command',**{'command-line':'info pci'})
print(info['time'],pid,info['sha'],info['status'],info['kvm'],info['vnc'].get('host'))
log=W/'logs'/('qmp-'+datetime.datetime.now().strftime('%Y%m%d-%H%M%S-%f')+'.json');log.write_text(json.dumps(info,indent=2));print(log)
print(info['pci_text'][:4400]);print([(b['device'],b.get('inserted',{}).get('file','')[:100],b.get('inserted',{}).get('ro')) for b in info['block']]);s.close()
