import os, pathlib, json, subprocess, time, signal, shutil
import sys, tempfile
import signal as lifecycle_signal
def cancel_test(*_):raise InterruptedError("Integration test interrupted")
for sig in (lifecycle_signal.SIGTERM,lifecycle_signal.SIGHUP):lifecycle_signal.signal(sig,cancel_test)
src=pathlib.Path(__file__).resolve().parents[1]
build=pathlib.Path(sys.argv[1]).resolve()
container=tempfile.TemporaryDirectory(prefix='tw-collector-integration-')
base=pathlib.Path(container.name);root=base/'runtime';root.mkdir(mode=0o700)
resources=build/'TerminalWall.app/Contents/Resources/Runtime'
conf=json.loads((src/'Config/presets/classic.json').read_text());conf['terminal']['refreshSeconds']=.5;conf['desktop']['dockerSeconds']=2;conf['lock']['dockerSeconds']=2
# Classic baseline explicitly restores terminal visibility, in an isolated bridge.
def write(c):
 f=root/'.config-new';f.write_text(json.dumps(c));f.chmod(0o600);os.replace(f,root/'applied.json')
(root/'config.json').write_text(json.dumps(conf));write(conf)
log=(base/'collector.log').open('w')
p=subprocess.Popen([str(build/'collector'),str(root),str(resources)],stdout=log,stderr=log)
report={'pid_stable':p.pid,'classic_terminal_restored':conf['desktop']['showBtop'] and conf['lock']['showBtop']}
def heartbeat(): (root/'test').write_text('test');(root/'desktop-request').write_text('active')
def sample(seconds):
 results=[]
 for _ in range(int(seconds*2)):
  heartbeat();time.sleep(.5)
  row={}
  for n in ['btop','docker','widgets','health']:
   try:row[n]=json.loads((root/(n+'.json')).read_text())
   except (OSError,ValueError):pass
  results.append(row)
 return results
try:
 samples=sample(9)
 bt=[x['btop']['date'] for x in samples if 'btop'in x];dk=[x['docker']['date'] for x in samples if 'docker'in x]
 report['classic_btop_distinct_timestamps']=len(set(bt));report['classic_docker_distinct_timestamps']=len(set(dk))
 assert len(set(bt))>=4,report
 assert len(set(dk))>=3,report
 h=14695981039346656037
 # Match Foundation standardizedFileURL on the Darwin /tmp symlink.
 namespace=str(root/'tui-classic')
 if namespace.startswith('/private/tmp/'):namespace=namespace[len('/private'):]
 for b in namespace.encode():h=((h^b)*1099511628211)&((1<<64)-1)
 sock=f'/private/tmp/tw-{os.getuid()}-{h:x}/s'
 server_pid=int(subprocess.check_output([(shutil.which('tmux') or '/opt/homebrew/bin/tmux'),'-S',sock,'display-message','-p','#{pid}'],text=True).strip())
 pane_pid=int(subprocess.check_output([(shutil.which('tmux') or '/opt/homebrew/bin/tmux'),'-S',sock,'list-panes','-t','widget:0.0','-F','#{pane_pid}'],text=True).strip())
 duplicate=subprocess.run([str(build/'collector'),str(root),str(resources)],capture_output=True,timeout=3);assert duplicate.returncode!=0;report['duplicate_collector_rejected']=True
 conf['theme']['background']='#191919';write(conf);more=sample(3);assert json.loads((root/'collector-applied.json').read_text())['theme']['background']=='#191919';assert p.poll() is None
 report['classic_hot_reload']=True
 # Invalid apply leaves last valid config and collecting process alive.
 (root/'applied.json').write_text('{}');sample(6);assert p.poll() is None;assert json.loads((root/'health.json').read_text())['configurationError'] is not None
 write(conf);sample(2);report['invalid_configuration_recovery']=True
 # Command snapshots and duplicate provider sharing.
 widget={'id':'command-1','name':'Date command','kind':'command','enabled':True,'desktop':True,'lock':True,'frame':{'x':.1,'y':.3,'width':.5,'height':.3},'lockFrame':{'x':.1,'y':.3,'width':.5,'height':.3},'font':'Menlo-Regular','fontSize':16,'foreground':'#D5D5D5','background':'#141414','opacity':1,'padding':8,'alignment':'left','refreshSeconds':.5,'borderColor':'#74C29D','borderWidth':1,'cornerRadius':4,'text':'','format':'HH:mm:ss','executable':'/bin/date','arguments':['+%s'],'approved':True,'timeoutSeconds':1,'outputLimit':65536,'columns':84,'rows':28}
 other=dict(widget,id='command-2');conf['widgets']=[widget,other];write(conf);ws=sample(4)
 texts=[x['widgets']['samples'].get('command-1',{}).get('text') for x in ws if 'widgets'in x];assert len(set(texts)-{None})>=2
 latest=json.loads((root/'widgets.json').read_text())['samples'];assert latest['command-1']['date']==latest['command-2']['date'] or abs(latest['command-1']['date']-latest['command-2']['date'])<.001
 assert not (root/'tui-classic').exists()
 for pid in [server_pid,pane_pid]:
  state=subprocess.run(['/bin/ps','-p',str(pid),'-o','stat='],capture_output=True,text=True).stdout.strip()
  assert not state or state.startswith('Z'),('provider leaked',pid,state)
 report['tmux_and_btop_exit_verified']=True
 report['command_updates']=True;report['identical_widget_providers_shared']=True;report['classic_session_cleaned_on_layout_change']=True
 for w in conf['widgets']:w.update(executable='/bin/pwd',arguments=[],workingDirectory=str(root))
 write(conf);sample(3);latest=json.loads((root/'widgets.json').read_text())['samples']
 assert pathlib.Path(latest['command-1']['text'].strip()).resolve()==root.resolve()
 report['working_directory']=True
 # Trust revocation is a new key and must never retain output as live.
 for w in conf['widgets']:w['approved']=False
 write(conf);sample(2);latest=json.loads((root/'widgets.json').read_text())['samples'];assert latest['command-1']['state']=='Command approval required';assert latest['command-1']['text']==''
 report['command_revocation']=True
 conf['widgets']=[];write(conf);sample(2);assert p.poll() is None;report['empty_layout_no_dependencies']=True
 report['collector_ps']=subprocess.check_output(['/bin/ps','-p',str(p.pid),'-o','%cpu=,rss=,time='],text=True).strip()
finally:
 if p.poll() is None:p.terminate()
 try:p.wait(timeout=10)
 except subprocess.TimeoutExpired:p.kill();p.wait();report['forced_termination']=True
 log.close()
report['clean_exit']=p.returncode==0

print(json.dumps(report,indent=2));container.cleanup()
