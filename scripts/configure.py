#!/usr/bin/env python3
"""Atomic edits to a complete, validated JSON configuration; no runtime side effects."""
import json, os, pathlib, subprocess, sys, tempfile

def validated_write(dest, value, validator):
    fd, temp = tempfile.mkstemp(prefix='.config-', dir=dest.parent)
    try:
        with os.fdopen(fd, 'w') as f:
            json.dump(value, f, indent=2, ensure_ascii=False); f.write('\n')
        subprocess.run([str(validator), 'validate', temp], check=True)
        os.replace(temp, dest)
    finally:
        if os.path.exists(temp): os.unlink(temp)

def main():
    root, path, action, *args = sys.argv[1:]
    root, path = pathlib.Path(root), pathlib.Path(path)
    if action == 'migrate' and len(args) == 1:
        value = json.loads(path.read_text()); defaults = json.loads(pathlib.Path(args[0]).read_text())
        for group, entries in defaults.items():
            if isinstance(entries, dict):
                for key, default in entries.items(): value.setdefault(group, {}).setdefault(key, default)
            elif group != "widgets": value.setdefault(group, entries)
    elif action == 'source' and args:
        value = json.loads(path.read_text()); term=value['terminal']; desk=value['desktop']
        if args == ['btop']:
            term.update(provider='btop',executable='',arguments=[],label='Terminal');desk['showBtop']=True
        elif args == ['off']: desk['showBtop']=False;value['lock']['showBtop']=False
        elif len(args)>=2 and args[0]=='command':
            term.update(provider='command',executable=args[1],arguments=args[2:],label=pathlib.Path(args[1]).name)
            desk['showBtop']=True;value['lock']['allowCustomTerminal']=False
        else: raise ValueError('Usage: source btop | off | command /absolute/path [args...]')
    elif action == 'panel' and args:
        value = json.loads(path.read_text()); desk=value['desktop']
        if args == ['docker']: desk.update(panelProvider='docker',showDocker=True,panelExecutable='',panelArguments=[],panelTitle='Custom panel')
        elif args == ['off']: desk['showDocker']=False
        elif len(args)>=2 and args[0]=='command': desk.update(panelProvider='command',showDocker=True,panelExecutable=args[1],panelArguments=args[2:],panelTitle=pathlib.Path(args[1]).name)
        else: raise ValueError('Usage: panel docker | off | command /absolute/path [args...]')
    elif action == 'set' and len(args) == 2:
        value = json.loads(path.read_text()); node = value
        parts = args[0].split('.')
        for part in parts[:-1]: node = node[part]
        if not isinstance(node, dict) or parts[-1] not in node: raise ValueError('Unknown configuration key')
        node[parts[-1]] = json.loads(args[1])
    elif action == 'configure' and not args:
        value = json.loads(path.read_text())
        fields = [(group,key) for group,entries in value.items() if isinstance(entries,dict) for key in entries]
        while True:
            print("\nTerminalWall preferences — type a number, or save/cancel")
            for i,(group,key) in enumerate(fields,1):
                print(f"{i:2}. {group}.{key:<20} {json.dumps(value[group][key],ensure_ascii=False)}")
            choice = input("Selection: ").strip().lower()
            if choice == 'cancel': return
            if choice == 'save': break
            if not choice.isdecimal() or not 1 <= int(choice) <= len(fields):
                print('Invalid selection'); continue
            group,key=fields[int(choice)-1]; old=value[group][key]
            if isinstance(old,bool): value[group][key]=not old; continue
            raw=input('New value (JSON for numbers/arrays; plain text for strings): ')
            try: value[group][key]=raw if isinstance(old,str) else json.loads(raw)
            except ValueError: print('Invalid JSON; value unchanged')
    elif action == 'preset'  and len(args) == 1 and args[0] in ('starter','classic','wide','amber','minimal','privacy','blank','amber-terminal','carbon','catppuccin-mocha','developer-dashboard','devops-command-center','focus','midnight','minimal-time','monochrome','nord-workspace','paper','tokyo-night'):
        value = json.loads((root/'presets'/(args[0]+'.json')).read_text())
    else: raise ValueError('Usage: set section.key JSON_VALUE | preset NAME')
    validated_write(path, value, root/'config-tool')

if __name__ == '__main__':
    try: main()
    except (ValueError, KeyError, TypeError, OSError, EOFError, subprocess.CalledProcessError) as e:
        sys.exit('Config unchanged: '+str(e))
