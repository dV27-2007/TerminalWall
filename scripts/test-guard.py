"""Run a single local TerminalWall QA case with scoped recovery."""
import sys,os,pathlib,subprocess as sp,tempfile,signal,time,json,uuid,shutil,fcntl,re
# Keep local manifests outside the checkout and all distribution archives.
D=pathlib.Path(os.environ.get("TW_QA_DIRECTORY",str(pathlib.Path.home()/"Library/Caches/TerminalWall-QA")))
D.mkdir(mode=0o700,parents=True,exist_ok=True)
if not D.is_absolute() or D.is_symlink() or D.stat().st_uid!=os.getuid() or D.stat().st_mode & 0o077:
 raise SystemExit("Use an absolute, private QA directory (0700)")
logs=D/'runs'
logs.mkdir(exist_ok=True,mode=0o700)
if logs.is_symlink() or logs.stat().st_uid!=os.getuid() or logs.stat().st_mode & 0o077:
 raise SystemExit('Unsafe QA log directory')
os.umask(0o077)
def table():
 rows={}
 for line in sp.check_output(['/bin/ps','-axww','-o','uid=,pid=,ppid=,lstart=,command='],text=True,errors='replace',timeout=5).splitlines():
  f=line.split(None,8)
  if len(f)==9 and f[0]==str(os.getuid()):
   rows[int(f[1])]=(int(f[2]),' '.join(f[3:8]),f[8])
 return rows
def emit(log,**v):
 with log.open('a') as f:f.write(json.dumps(dict(t=time.time(),**v))+'\n')
def scan(log,root,known,leader=None):
 rows=table()
 scoped={i for i,(_,ts,c) in rows.items() if i!=os.getpid() and (i==leader or str(root)+'/' in c or (i in known and ts==known[i]['start'] and c==known[i]['cmd']))}
 for _ in range(9):
  new={i for i,(p,_,_) in rows.items() if p in scoped}
  if new<=scoped:break
  scoped.update(new)
 scoped.discard(os.getpid())
 for i in sorted(scoped):
  p,ts,c=rows[i]
  if not c or c.startswith('('):continue
  if i not in known or known[i]['cmd']!=c:
   v=dict(pid=i,ppid=p,start=ts,cmd=c,runtime=str(root))
   known[i]=v;emit(log,**v)
 return {i:rows[i] for i in scoped if i in known and rows[i][1:]==(known[i]['start'],known[i]['cmd'])}
def send(i,identity,sig):
 live=table().get(i)
 if live and live[1:]==identity[1:] and i!=os.getpid():
  try:os.kill(i,sig)
  except ProcessLookupError:pass
def cleanup(log,root,known,child=None):
 if root.parent!=pathlib.Path('/private/tmp') or not re.fullmatch(r'tw3-check-[0-9a-f]{32}',root.name):
  raise RuntimeError("Unknown test directory")
 if root.is_symlink() or (root.exists() and (not root.is_dir() or root.stat().st_uid!=os.getuid())):
  raise RuntimeError("Unexpected ownership or directory type")
 for j in range(44):
  if child:child.poll()
  live=scan(log,root,known)
  if not live:break
  if j in (0,10,26,38):
   for i,v in live.items():
    if j==0 and ('/Contents/MacOS/TerminalWall' not in v[2] and 'soak_run.py' not in v[2]):continue
    send(i,v,signal.SIGKILL if j==38 else signal.SIGTERM)
  time.sleep(.25)
 if live:raise RuntimeError('Surviving test PIDs '+str(list(live)))
 emit(log,complete=True,remaining=0)
 if root.exists():shutil.rmtree(root)
def recover():
 for log in sorted(logs.glob('*.jsonl')):
  events=[json.loads(x) for x in log.read_text().splitlines() if x.endswith('}')]
  if not events or events[-1].get('complete'):continue
  h=events[0];root=pathlib.Path(h['runtime'])
  if (row:=table().get(h['guard'])) and row[1]==h['start'] and 'guard.py' in row[2]:
   if sys.argv[1]!='clean': raise RuntimeError('QA already running')
   send(h['guard'],row,signal.SIGTERM)
   for _ in range(100):
    if not root.exists():break
    time.sleep(.25)
   if root.exists() and table().get(h['guard'])==row:raise RuntimeError('Supervisor still active')
   if not root.exists():continue
  cleanup(log,root,{x['pid']:x for x in events if 'pid' in x})
def run():
 if sys.argv[1:2]!=['clean'] and (len(sys.argv)<5 or sys.argv[1]!='run' or not re.fullmatch('[a-zA-Z0-9-]+',sys.argv[3])):
  raise SystemExit("test-guard.py clean | run TIMEOUT_SECONDS LABEL COMMAND [ARGS...]")
 if sys.argv[1]=='clean':
  recover();print('No active test runs remain');return 0
 with (logs/'lock').open('w') as lock:
  fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
  recover()
  seconds=int(sys.argv[2]);label=sys.argv[3];args=sys.argv[4:]
  root=pathlib.Path('/private/tmp')/('tw3-check-'+uuid.uuid4().hex)
  log=logs/(label+'-'+root.name[-8:]+'.jsonl')
  emit(log,runtime=str(root),guard=os.getpid(),start=table()[os.getpid()][1],argv=args)
  root.mkdir(mode=0o700)
  known={};child=None;stop=[]
  for sig in [signal.SIGTERM,signal.SIGHUP,signal.SIGINT]:signal.signal(sig,lambda n,_:stop.append(n))
  try:
   env=dict(os.environ,TMPDIR=str(root)+'/',TW_RUN=str(root))
   # xcrun's Python injects SDKROOT. Let swiftc select its matching macro runtime.
   env.pop("SDKROOT",None)
   child=sp.Popen(args,env=env,start_new_session=True)
   deadline=time.monotonic()+seconds
   while child.poll() is None:
    scan(log,root,known,child.pid)
    if time.monotonic()>deadline or stop:
     child.terminate()
     try:child.wait(6)
     except sp.TimeoutExpired:pass
     return 130 if stop else 124
    time.sleep(1.5 if label=='soak' else .3)
   return child.returncode
  finally:
   cleanup(log,root,known,child)
   print('CLEAN',label,len(known),'observed test PIDs, no survivors',flush=True)
if __name__=='__main__':sys.exit(run())
