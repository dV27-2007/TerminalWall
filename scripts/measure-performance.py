import pathlib,subprocess,json,time,os,signal
import sys,tempfile
if not os.environ.get("TW_RUN"):
 guard=pathlib.Path(__file__).with_name("test-guard.py")
 os.execv(sys.executable,[sys.executable,str(guard),"run","80","performance",sys.executable,*sys.argv])
def stop_test(*_):raise InterruptedError("Performance test interrupted")
for sig in (signal.SIGTERM,signal.SIGHUP,signal.SIGINT):signal.signal(sig,stop_test)
src=pathlib.Path(__file__).resolve().parents[1];build=pathlib.Path(sys.argv[1]).resolve();output=pathlib.Path(sys.argv[2]).resolve()
container=tempfile.TemporaryDirectory(prefix='tw-performance-');base=pathlib.Path(container.name);runtime=base/'runtime';runtime.mkdir(mode=0o700)
config=json.loads((src/'Config/presets/classic.json').read_text())
config['desktop']['dockerSeconds']=20
for n in ['config.json','applied.json']:(runtime/n).write_text(json.dumps(config));(runtime/n).chmod(0o600)
log=(base/'performance.log').open('w')
p=subprocess.Popen([str(build/'TerminalWall.app/Contents/MacOS/TerminalWall'),'--runtime',str(runtime),'--background'],stdout=log,stderr=log,start_new_session=True)
def table():
 out=subprocess.check_output(['/bin/ps','-ax','-o','pid=,ppid=,%cpu=,rss=,time=,comm='],text=True)
 rows=[]
 for line in out.splitlines():
  f=line.split(None,5)
  if len(f)==6:
   rows.append({'pid':int(f[0]),'ppid':int(f[1]),'cpu_percent_snapshot':float(f[2]),'rss_kib':int(f[3]),'cpu_seconds':sum(float(x)*m for x,m in zip(f[4].split(':')[::-1],[1,60,3600])),'name':pathlib.Path(f[5]).name})
 return rows
def collect_target():
 rows=table();collector=next((r for r in rows if r['ppid']==p.pid and r['name']=='collector'),None)
 # tmux daemonizes; identify its own socket through exact namespace argument, then include descendants.
 session=runtime/'tui-classic';h=14695981039346656037
 # Match Foundation standardizedFileURL on the Darwin /tmp symlink.
 namespace=str(session)
 if namespace.startswith('/private/tmp/'):namespace=namespace[len('/private'):]
 for b in namespace.encode():h=((h^b)*1099511628211)&((1<<64)-1)
 sock=f'/private/tmp/tw-{os.getuid()}-{h:x}/s'
 cmds=subprocess.check_output(['/bin/ps','-ax','-o','pid=,command='],text=True)
 server_ids=set()
 for line in cmds.splitlines():
  f=line.strip().split(None,1)
  if len(f)==2 and sock in f[1] and 'tmux' in f[1]:server_ids.add(int(f[0]))
 ids={p.pid}|({collector['pid']} if collector else set())|server_ids
 for _ in range(4):
  ids|={r['pid'] for r in rows if r['ppid'] in ids}
 return {r['pid']:r for r in rows if r['pid'] in ids}
report={'interval_seconds':20,'configuration':'Classic, terminal=1s, Docker=20s; background management window closed','measurements':{}}
try:
 time.sleep(5)
 assert p.poll() is None, 'Background app did not launch'
 start=collect_target();t=time.monotonic();time.sleep(20);end=collect_target();elapsed=time.monotonic()-t
 for pid,after in end.items():
  before=start.get(pid)
  if before:
   label=after['name']
   if label in report['measurements']:label+='-helper'
   report['measurements'][label]={'mean_cpu_percent_one_core':round(100*(after['cpu_seconds']-before['cpu_seconds'])/elapsed,3),'rss_mib':round(after['rss_kib']/1024,2),'cpu_percent_ps_snapshot':after['cpu_percent_snapshot']}
 report['measured_interval_seconds']=round(elapsed,3)
 assert {'TerminalWall','collector','tmux','btop'} <= report['measurements'].keys(), 'Incomplete active measurement'
 assert sum(r['name']=='collector' for r in end.values())==1
 # Empty layout stops expensive providers and still keeps the clock-independent runtime responsive.
 config['widgets']=[];tmp=runtime/'.new';tmp.write_text(json.dumps(config));os.replace(tmp,runtime/'applied.json')
 time.sleep(4);start=collect_target();t=time.monotonic();time.sleep(15);end=collect_target();elapsed=time.monotonic()-t
 report['empty_layout']={'measured_interval_seconds':round(elapsed,3),'processes':{}}
 for pid,after in end.items():
  before=start.get(pid)
  if before:report['empty_layout']['processes'][after['name']]={'mean_cpu_percent_one_core':round(100*(after['cpu_seconds']-before['cpu_seconds'])/elapsed,3),'rss_mib':round(after['rss_kib']/1024,2)}
 assert not any(r['name'] in ['tmux','btop'] for r in end.values()),'Empty layout left a terminal provider running'
 assert {'TerminalWall','collector'} <= report['empty_layout']['processes'].keys()
 report['empty_layout_provider_cleanup_verified']=True
 report['energy_measurement']='Not measured; no battery/energy claim'
finally:
 if p.poll() is None:p.terminate()
 try:p.wait(timeout=10)
 except subprocess.TimeoutExpired:p.kill();p.wait()
 log.close();container.cleanup()
output.parent.mkdir(parents=True,exist_ok=True);output.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2))
