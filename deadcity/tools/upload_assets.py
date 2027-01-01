#!/usr/bin/env python3
"""Uploads images ONLY if a person approved that exact file, and stops for good at the first refusal.

  upload_assets.py sheet OUT.jpg FILE...   numbered contact sheet to review
  upload_assets.py approve FILE...         run only after the owner said yes to these files
  upload_assets.py send USER_ID FILE...    sends approved files one by one
Approval is tied to the file's content: any change needs a new approval. Authentication comes from the environment, never from here.
"""
import hashlib, json, os, subprocess, sys, time
DB = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'approved_uploads.json')
load = lambda: json.load(open(DB)) if os.path.exists(DB) else {}
digest = lambda f: hashlib.sha256(open(f, 'rb').read()).hexdigest()
def curl(*a):
    r = subprocess.run(['curl', '-s', '-m', '60', '-w', '\n%{http_code}', *a], capture_output=True, text=True).stdout.rsplit('\n', 1)
    if r[-1] != '200': sys.exit(f'STOPPED, nothing else will be sent. HTTP {r[-1]}: {r[0][:300]}')
    return json.loads(r[0])
def sheet(out, files):
    from PIL import Image, ImageDraw
    n = 6; W = Image.new('RGB', (n * 320, -(-len(files) // n) * 340))
    for i, f in enumerate(files):
        x, y = i % n * 320, i // n * 340; W.paste(Image.open(f).convert('RGB').resize((316, 316)), (x, y)); ImageDraw.Draw(W).text((x + 4, y + 320), f'{i + 1}. {os.path.basename(f)}', fill='white')
    W.save(out)
def send(user, files):
    db = load(); missing = [f for f in files if digest(f) not in db]
    if missing: sys.exit('NOT APPROVED, nothing sent: ' + ', '.join(missing))
    for f in files:
        entry = db[digest(f)]
        if entry.get('id'): continue
        req = json.dumps(dict(assetType='Image', displayName='game texture', description='Game texture', creationContext=dict(creator=dict(userId=user))))
        op = curl('-X', 'POST', 'https://apis.roblox.com/assets/v1/assets', '-F', 'request=' + req, '-F', f'fileContent=@{f};type=image/' + ('png' if f.endswith('png') else 'jpeg'))['operationId']
        for _ in range(30):
            time.sleep(2); j = curl(f'https://apis.roblox.com/assets/v1/operations/{op}')
            if j.get('done'): break
        else: sys.exit('STOPPED: no answer for ' + f)
        if 'response' not in j: sys.exit(f'STOPPED: {f}: {json.dumps(j)[:300]}')
        entry['id'] = j['response']['assetId']; json.dump(db, open(DB, 'w'), indent=1)
        state = j['response'].get('moderationResult', {}).get('moderationState'); print(f, entry['id'], state)
        if state not in ('Approved', 'Reviewing'): sys.exit('STOPPED: moderation answered ' + str(state))
if __name__ == '__main__':
    cmd, a = sys.argv[1], sys.argv[2:]
    if cmd == 'sheet': sheet(a[0], a[1:])
    elif cmd == 'approve':
        db = load(); db.update({digest(f): db.get(digest(f), {'file': os.path.basename(f)}) for f in a}); json.dump(db, open(DB, 'w'), indent=1)
    elif cmd == 'send': send(a[0], a[1:])
