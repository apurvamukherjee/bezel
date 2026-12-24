import json, sys, glob, os
files = sorted(glob.glob(os.path.expanduser('~/Library/Logs/DiagnosticReports/Bezel*.ips')), key=os.path.getmtime)
if not files: print('no crash report'); sys.exit()
text = open(files[-1]).read().split('\n', 1)[1]
r = json.loads(text)
print(r.get('exception'), r.get('termination'), json.dumps(r.get('asi')))
t = r['threads'][r.get('faultingThread', 0)]
print('thread', t.get('name'), t.get('queue'))
imgs = r['usedImages']
for f in t['frames'][:28]:
    print('  ', imgs[f['imageIndex']].get('name'), f.get('symbol', hex(f.get('imageOffset', 0))), f.get('sourceFile', ''), f.get('sourceLine', ''))
