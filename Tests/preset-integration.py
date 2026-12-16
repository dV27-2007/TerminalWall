"""Exercise the unmodified shipping app and its child with disposable configuration."""
import json
import os
import pathlib
import plistlib
import subprocess
import sys
import tempfile
import time

import signal as lifecycle_signal
def cancel_test(*_):raise InterruptedError("Integration test interrupted")
for sig in (lifecycle_signal.SIGTERM,lifecycle_signal.SIGHUP):lifecycle_signal.signal(sig,cancel_test)
build = pathlib.Path(sys.argv[1]).resolve()
app = build / 'TerminalWall.app/Contents'
runtime = app / 'Resources/Runtime'
exe = app / 'MacOS/TerminalWall'
legacy = {'starter', 'classic', 'amber', 'wide', 'blank', 'minimal', 'privacy'}
presets = sorted(p for p in (runtime / 'presets').glob('*.json') if p.stem not in legacy)
assert len(presets) == 12
assert plistlib.loads((app / 'Info.plist').read_bytes())['LSUIElement']

def eventually(condition, timeout=8):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if condition():
            return
        time.sleep(.15)
    raise AssertionError('Timed out waiting for ' + condition.__name__)

with tempfile.TemporaryDirectory(prefix='tw-shipping-') as temporary:
    root = pathlib.Path(temporary)
    argv = [exe, '--runtime', root, '--background']
    def read(name):
        try:
            return json.loads((root / name).read_text())
        except FileNotFoundError:
            return {}

    process = subprocess.Popen(argv, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        def started():
            return read('health.json') and (root / 'desktop-request').is_file()
        eventually(started)
        assert not (root / 'welcome-seen').exists()
        child = int(subprocess.check_output(['/usr/bin/pgrep', '-P', str(process.pid), '-x', 'collector']))
        duplicate = subprocess.run(argv, capture_output=True, timeout=5)
        assert duplicate.returncode != 0 and b'Already running' in duplicate.stderr
        saved = (root / 'config.json').read_bytes()
        for preset in presets:
            config = json.loads(preset.read_text())
            tmp = root / 'candidate'
            tmp.write_bytes(preset.read_bytes())
            tmp.chmod(0o600)
            os.replace(tmp, root / 'applied.json')
            def acknowledged():
                return read('collector-applied.json').get('widgets') == config['widgets']
            eventually(acknowledged)
            ids = [w['id'] for w in config['widgets'] if w['enabled'] and w['kind'] in ('docker','metrics')]
            def sampled():
                return all(key in read('widgets.json').get('samples',{}) for key in ids)
            eventually(sampled)
            assert not list(root.glob('tui-*'))
            assert process.poll() is None
            assert int(subprocess.check_output(['/usr/bin/pgrep', '-P', str(process.pid), '-x', 'collector'])) == child
        assert saved == (root / 'config.json').read_bytes()
    finally:
        if process.poll() is None:
            process.terminate()
            try:
                process.wait(timeout=12)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=3)
                raise
    def exited():
        try:
            os.kill(child, 0)
        except ProcessLookupError:
            return True
        return False
    eventually(exited)
    assert process.returncode == 0
    print('PASS: shipping background app, duplicate desktop rejection, 12 live preset acknowledgements, metrics/Docker samples, one stable collector, untouched draft, no TUI and clean exit')
