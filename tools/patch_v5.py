import os
def edit(path, pairs):
    if not os.path.exists(path): print('SKIP (missing)', path); return
    s = open(path).read(); ok = True
    for label, old, new in pairs:
        if new in s and old not in s: continue
        if old not in s: print('  !! anchor not found:', path, '->', label); ok = False; continue
        s = s.replace(old, new, 1)
    open(path, 'w').write(s); print(('patched ' if ok else 'PARTIAL ') + path)

edit('app_src/lib/create.dart', [('gender',
 "'emoji': emoji, 'color': color, 'nsfw': nsfw, 'public': pub, 'age': a, 'tags': tags.toList(),",
 "'emoji': emoji, 'color': color, 'nsfw': nsfw, 'public': pub, 'age': a, 'tags': tags.toList(),\n        'gender': gender == 'woman' ? 'Female' : gender == 'man' ? 'Male' : 'Non-binary',")])

p = 'site/admin.html'
if os.path.exists(p):
    s = open(p).read()
    i = s.find('async announce(){'); j = s.find('async store(){')
    k = s.find(" if(a==='saveapp'){"); l = s.find('\n', k) if k > 0 else -1
    if i > 0 and j > i and k > 0 and 'id="bn"' not in s:
        new_view = ("async announce(){const d=await getDoc(doc(db,'config','app'));const x=d.exists()?d.data():{};\n"
 " C.innerHTML=`<h2>App settings</h2><div class=\"panel\">Announcement (Home + Notifications; empty = hidden):<textarea id=\"an\" rows=\"2\">${esc(x.announce||'')}</textarea><br><br>"
 "Home banners (JSON list):<textarea id=\"bn\" rows=\"6\">${esc(JSON.stringify(x.banners||[],null,1))}</textarea><br><br>"
 "Events / notifications (JSON list):<textarea id=\"ev\" rows=\"6\">${esc(JSON.stringify(x.events||[],null,1))}</textarea><br><br>"
 "<label><input type=\"checkbox\" id=\"mt\" style=\"width:auto\" ${x.maintenance?'checked':''}> Maintenance mode (blocks the app)</label><br><br><button class=\"b\" data-a=\"saveapp\">Save</button>"
 "<p style=\"color:var(--m)\">Banner example: {\"title\":\"Black Friday: 2x coins\",\"text\":\"This weekend only\",\"color\":4294918052}<br>Event example: {\"emoji\":\"🎉\",\"title\":\"Weekend party\",\"text\":\"Double love XP\"}</p></div>`},\n")
        new_act = " if(a==='saveapp'){await setDoc(doc(db,'config','app'),{announce:$('#an').value,maintenance:$('#mt').checked,banners:JSON.parse($('#bn').value||'[]'),events:JSON.parse($('#ev').value||'[]')},{merge:true});alert('Saved')}"
        s = s[:k] + new_act + s[l:]            # later index first
        s = s[:i] + new_view + s[j:]
        open(p, 'w').write(s); print('patched', p)
    else:
        print('admin: already patched or anchors missing')
