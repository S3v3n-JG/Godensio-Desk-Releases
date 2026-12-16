#!/usr/bin/env python3
"""tap.py "<theme name>" — scrolls the theme store to that theme and taps its Apply button."""
import re, subprocess, sys, time
def dump():
    subprocess.run(["adb","shell","uiautomator","dump","/sdcard/ui.xml"],capture_output=True)
    return subprocess.run(["adb","shell","cat","/sdcard/ui.xml"],capture_output=True,text=True).stdout
def nodes(x):
    for m in re.finditer(r'<node [^>]*>', x):
        n=m.group(0); t=re.search(r' text="([^"]*)"',n); b=re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',n)
        if t and b: yield t.group(1), tuple(map(int,b.groups()))
name=sys.argv[1]
for _ in range(14):
    ns=list(nodes(dump()))
    hit=[b for t,b in ns if t.lower()==name.lower()]
    if hit:
        y=hit[0][1]
        btn=[b for t,b in ns if t.lower() in("apply","applied","in use") and b[1]>=y-20]
        if btn:
            b=min(btn,key=lambda b:b[1])
            subprocess.run(["adb","shell","input","tap",str((b[0]+b[2])//2),str((b[1]+b[3])//2)]); time.sleep(2); sys.exit(0)
    subprocess.run(["adb","shell","input","swipe","500","1400","500","700","300"]); time.sleep(1)
print("theme not found:",name); sys.exit(1)
