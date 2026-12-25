# 找工作目录里换行符被改成 CRLF、但提交里是 LF 的文本文件（2026-11-24）。加 --fix 换回 LF。用法：python -X utf8 tools/test/find_crlf.py [--fix]
import os, subprocess, sys
fix = "--fix" in sys.argv
exts = (".gd",".gdshader",".json",".tres",".tscn",".py",".cfg",".godot",".md",".csv",".txt",".import",".uid",".shader")
files = subprocess.run(["git","ls-files","-z"],capture_output=True).stdout.decode("utf-8").split("\0")
bad=[]
for f in files:
    if not f.endswith(exts) or not os.path.isfile(f): continue
    b=open(f,"rb").read()
    if b"\r\n" not in b: continue
    blob=subprocess.run(["git","cat-file","-p","HEAD:"+f],capture_output=True).stdout
    if b"\r\n" in blob: continue
    bad.append(f)
    if fix: open(f,"wb").write(b.replace(b"\r\n",b"\n"))
print(len(bad)); print("\n".join(bad))
