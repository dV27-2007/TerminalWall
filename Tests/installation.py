#!/usr/bin/env python3
import pathlib, tempfile, subprocess, os, shutil
source=pathlib.Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='tw-install-test-') as temp:
    root=pathlib.Path(temp); home=root/'home';home.mkdir();bin=root/'bin';bin.mkdir();bridge=root/'bridge'
    script=(source/'scripts/manage-installation.sh').read_text().replace('BRIDGE="/Users/Shared/TerminalWall-v1-$(id -u)"','BRIDGE="'+str(bridge)+'"')
    # Exercise native plist validation and filesystem transaction, but replace OS service and signing operations.
    script=script.replace('codesign ', 'mock_codesign ').replace('launchctl ', 'mock_launchctl ').replace('$(uname -s)', 'Darwin')
    script=script.replace('safe_bundle(){', 'original_safe_bundle(){')
    script=script.replace('case "${1:-}" in', '''safe_bundle(){ [[ -d "$1" && ! -L "$1" ]]; }
mock_codesign(){ return 0; }
mock_launchctl(){
  local action=$1; shift
  case "$action" in
    print) [[ -f "$MOCK_STATE/loaded-${1##*.}" ]] && echo 'state = running' ;;
    bootstrap) if [[ -f "$MOCK_STATE/fail" ]]; then return 1; fi; touch "$MOCK_STATE/loaded-${2##*.terminalwall.v1.}"; local n; n=$(basename "$2" .plist); touch "$MOCK_STATE/loaded-${n##*.}" ;;
    bootout) rm -f "$MOCK_STATE/loaded-${1##*.}" ;;
    print-disabled) for x in desktop collector; do if [[ -f "$MOCK_STATE/off-$x" ]]; then echo "\\"com.local.terminalwall.v1.$x\\" => disabled"; fi; done ;;
    enable) rm -f "$MOCK_STATE/off-${1##*.}" ;;
    disable) touch "$MOCK_STATE/off-${1##*.}" ;;
    *) return 1 ;;
  esac
}
case "${1:-}" in''')
    entry=root/'manage.sh';entry.write_text(script)
    app=root/'TerminalWall.app';runtime=app/'Contents/Resources/Runtime';dist=app/'Contents/Resources/Distribution';runtime.mkdir(parents=True);dist.mkdir()
    for name in ['TerminalWall v1.saver','TerminalWall Lock v1.app']:(dist/name/'Contents/Resources').mkdir(parents=True)
    (runtime/'presets').mkdir();(runtime/'btop-config/btop').mkdir(parents=True);(runtime/'btop-config/btop/btop.conf').write_text('original')
    for n in ['collector','terminalwall','configure.py','runtime-config.py','services.sh','manage.command','VERSION','uninstall.sh','btop.conf','tmux.conf','watchdog.sh']:(runtime/n).write_text('#!/bin/bash\nexit 0\n');(runtime/n).chmod(0o700)
    (runtime/'VERSION').write_text('1.0.0-rc.3\n')
    (runtime/'default.json').write_text('{}')
    # Stand-in config-tool exercises installer file routing and guards; Swift config-tool is covered separately.
    tool=runtime/'config-tool';tool.write_text('''#!/bin/bash
set -eu
case "$1" in
 validate) [[ -f "$2" ]] ;;
 apply) cp "$2/config.json" "$2/applied.json" ;;
 services) for n in desktop collector; do touch "$5/com.local.terminalwall.v1.$n.plist"; done ;;
esac
''');tool.chmod(0o700)
    state=root/'state';state.mkdir();env=dict(os.environ,HOME=str(home),MOCK_STATE=str(state))
    def run(*args,ok=True):
        r=subprocess.run(['/bin/bash',str(entry),*args],env=env,capture_output=True,text=True,timeout=30)
        assert (r.returncode==0)==ok,(r.returncode,r.stdout,r.stderr)
        return r
    run('install',str(app))
    installed=home/'Library/Application Support/TerminalWall/v1'
    assert (bridge/'config.json').exists() and (installed/'TerminalWall.app').is_symlink()
    assert not (installed/'lock-enabled').exists(),'experimental integration must remain absent'
    (bridge/'config.json').write_text('{"personal":"preserved"}')
    (installed/'btop.conf').write_text('user preferences')
    (installed/'presets/local.json').write_text('private')
    (bridge/'my-presets').mkdir()
    (bridge/'my-presets/personal.json').write_text('private')
    run('login-off')
    (installed/'my-user-script').write_text('unrelated')
    run('install',str(app));assert (bridge/'config.json').read_text()=='{"personal":"preserved"}';assert (installed/'btop.conf').read_text()=='user preferences'
    assert (bridge/'applied.json').read_text()=='{}', 'upgrade must not publish a saved draft'
    assert all((state/('off-'+n)).exists() for n in ['desktop','collector'])
    assert (installed/'presets/local.json').read_text()=='private'
    # Fail service startup on upgrade and verify exact configuration and existing runtime return.
    (state/'fail').touch();run('install',str(app),ok=False);(state/'fail').unlink()
    assert (bridge/'config.json').read_text()=='{"personal":"preserved"}'
    assert (installed/'my-user-script').read_text()=='unrelated'
    run('install-lock-helper',str(app));assert (installed/'lock-enabled').exists();run('install-lock-helper',str(app))
    run('login-off');run('login-on')
    run('uninstall');assert (bridge/'config.json').exists() and (installed/'my-user-script').exists();assert not (home/'Applications/TerminalWall.app').exists()
    assert (bridge/'my-presets/personal.json').read_text()=='private'
    print('PASS: isolated installer fresh install, upgrade preservation, rollback on service failure, login controls, no experimental enable, scoped uninstall')
