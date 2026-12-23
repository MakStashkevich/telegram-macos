import os,subprocess as sp,glob
cli=glob.glob('/build/core-linux-deps/*/debug/LinuxDialogs')[0]
p=sp.Popen([cli,'--stdio'],stdin=sp.PIPE,stdout=sp.PIPE)
try:
 request=p.stdout.read(32)
 assert len(request)==32
 result=sp.run(['/build/live-dialogs'],input=request,stdout=sp.PIPE,timeout=35)
 print('Transport exit',result.returncode,'response bytes',len(result.stdout))
 if result.stdout:
  p.stdin.write(result.stdout)
  p.stdin.close()
  raise SystemExit(p.wait(timeout=5))
 else:
  print('No dialog page received')
  raise SystemExit(result.returncode or 4)
finally:
 if p.poll() is None:p.terminate()
 p.wait()
