#!/usr/bin/env python3
"""Synchronize native btop configuration with a validated refresh interval."""
import json, pathlib, re, sys, os, tempfile
root=pathlib.Path(sys.argv[1]); config=json.loads(pathlib.Path(sys.argv[2]).read_text())
source=(root/'btop.conf').read_text()
# Original renderer validates CPU/MEM/PROC landmarks. Keep this layout in v1.
if config["terminal"].get("provider","btop") == "btop" and (config["desktop"]["showBtop"] or config["lock"]["showBtop"]) and not re.search(r'^\s*shown_boxes\s*=\s*"cpu mem proc"\s*$', source, re.M):
    sys.exit('btop.conf must retain shown_boxes = "cpu mem proc" in this release')
source=re.sub(r'^\s*update_ms\s*=.*$', '', source, flags=re.M)
source=source.rstrip()+f'\nupdate_ms = {round(config["terminal"]["refreshSeconds"]*1000)}\n'
for target in [root/'btop-runtime.conf',root/'btop-config/btop/btop.conf']:
    target.parent.mkdir(parents=True,exist_ok=True)
    fd,temp=tempfile.mkstemp(dir=target.parent,prefix='.btop-')
    with os.fdopen(fd,'w') as f: f.write(source)
    os.replace(temp,target)
