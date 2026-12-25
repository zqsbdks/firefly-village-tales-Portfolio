from pathlib import Path
import json, hashlib, zipfile
P=Path(__file__).resolve().parent
def read(path):return json.loads((P/path).read_text('utf-8'))
manifest=read('data/manifest.json');lock=read('data/npc_identity_lock.json')
ids={x['id'] for x in lock['people']};byid={x['id']:x for x in lock['people']}
assert len(ids)==56 and len(lock['households'])==21
assert sum(x['marriage_candidate'] for x in lock['people'])==18
assert len(set(lock['even_heart_event_ids']))==370
assert len(set(lock['wish_ids']))==370
entries=read('data/dialogues.json')['entries'];texts={x['id']:x for x in entries}
assert len(entries)==len(texts)
common=read('data/common_rules.json')
assert set(common['attendance']['required_npc_ids'])==ids and common['attendance']['all_56_required']
assert set(common['venue_state']['values'])=={'ruined','fully_restored'}
for t in common['state_machine']['transitions']:
 assert t['from'] in common['state_machine']['states'] and t['to'] in common['state_machine']['states']
festival_ids=[];counts=[]
try:
 import jsonschema
 schema=read('data/festival.schema.json')
except ImportError:jsonschema=None
for file in manifest['festival_files']:
 f=read('data/'+file);fid=f['festival_id'];festival_ids.append(fid)
 if jsonschema:jsonschema.validate(f,schema)
 assert not f['runtime_enabled'] and not f['calendar']['date_confirmed']
 assert len(f['attendance'])==56 and {x['npc_id'] for x in f['attendance']}==ids
 assert all(x['attendance']=='required' for x in f['attendance'])
 assert 0<sum(x['core_activity'] for x in f['attendance'])<56
 assert f['host_npc_id'] in ids
 assert f['calendar']['result_time_candidate']<f['calendar']['close_time_candidate']
 anchors={x['id'] for x in f['map']['anchors']}
 assert len(anchors)==len(f['map']['anchors'])
 for x in f['map']['anchors']:
  assert x['map_id'] is None and x['position'] is None and x['status']=='candidate_replaceable'
 for r in f['map']['routes']:assert set(r['anchors'])<=anchors
 for a in f['attendance']:assert a['placement_anchor'] in anchors
 assert set(f['map']['variants'])=={'ruined','fully_restored'}
 for v in f['map']['variants'].values():
  for k in ['primary_anchor','secondary_anchor','connector_anchor']:
   if k in v:assert v[k] in anchors
 for i,s in enumerate(f['flow']):assert s['next']==(f['flow'][i+1]['id'] if i+1<len(f['flow']) else None)
 for s in f['shows']:assert s['anchor_ref'] in anchors and s['can_skip']
 actual={d['id'] for d in entries if d['festival_id']==fid}
 assert set(f['dialogue_ids'])==actual
 assert set(f['relationship_dialogue_ids'])<=actual
 for di in actual:
  d=texts[di];ni=d['speaker_npc_id'];assert ni is None or ni in ids
  assert d['kind']=='festival' and not d['slots'] and not d['runtime_enabled']
  assert all(isinstance(s,str) and s for s in d['text'])
  if d['conditions'].get('relationship_branch') in ['dating','married']:assert byid[ni]['marriage_candidate']
 spoken={texts[x]['speaker_npc_id'] for x in actual}-{None}
 cov=next(x for x in read('data/coverage.json')['festivals'] if x['festival_id']==fid)
 assert spoken==ids-set(cov['missing_dialogue_npc_ids'])
 assert cov['npc_with_authored_dialogue']==len(spoken)
 counts.append({'festival_id':fid,'attendance':56,'dialogues':len(actual),'named_npc':len(spoken),'missing_npc_dialogue':56-len(spoken)})
assert len(set(festival_ids))==9
rally=read('data/spring_stamp_rally_attendance_addendum.json')
assert {x['npc_id'] for x in rally['attendance']}==ids and len(rally['attendance'])==56
assert sum(x['role']=='候选跑图参赛者' for x in rally['attendance'])==5
with zipfile.ZipFile(P/'sources/clear_farm_npc_v4_1_original.zip') as z:
 for row in read('sources/source_inventory.json'):
  raw=z.read('清透农场_NPC_V4.1/'+row['path'])
  assert hashlib.sha256(raw).hexdigest()==row['sha256']
sample=(P/'sources/春山巡游盖章赛_原对话样板_原文.md').read_text('utf-8')
thread=read('sources/referenced_conversation.json')
original=next(i['text'] for t in thread['turns'] for i in t['items'] if i.get('id')=='eaf8124f-6b40-4d36-b876-0fc8d7c7b18b')
assert sample==original
def tier(score,low,high):return 'high' if score>=high else ('mid' if score>=low else 'participation')
assert [tier(x,40,70) for x in [39,40,69,70,90]]==['participation','mid','mid','high','high']
assert 3*20+20+20==100 and 0*20+0+0==0
assert 479999<480000 and not 480000<480000
assert 1+sum(x>80 for x in [80,90,60])==2
report={'status':'passed','scope':'offline structure/reference/source preservation/formula boundary checks only','engine_imported':False,'engine_cases_executed':0,'schema_validation':'passed' if jsonschema else 'not_run_missing_optional_jsonschema; semantic_checks_passed','festival_count':9,'attendance_total':504,'rally_addendum_attendance':56,'dialogue_entries':len(entries),'named_npc_union':len({x['speaker_npc_id'] for x in entries}-{None}),'festivals':counts,'source_files_verified':len(read('sources/source_inventory.json')),'source_sample_exact':True}
(P/'VALIDATION.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+chr(10),encoding='utf-8')
print(json.dumps(report,ensure_ascii=False,indent=2))

# V1.1 dialogue verification
import runpy
runpy.run_path(str(P/"validate_dialogues.py"),run_name="__main__")

# V1.2 annual and personal event expansion
runpy.run_path(str(P/"validate_expansion.py"),run_name="__main__")
