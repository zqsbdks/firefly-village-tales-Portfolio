from pathlib import Path
import json,collections,re
P=Path(__file__).resolve().parent
def read(p):return json.loads((P/p).read_text('utf-8'))
people=read('data/npc_identity_lock.json')['people']
ids={p['id'] for p in people};romance={p['id'] for p in people if p['marriage_candidate']}
entries=read('data/dialogues.json')['entries'];lookup={d['id']:d for d in entries}
new=[d for d in entries if d.get('source_version')=='festival_dialogue_expansion_v1.1']
assert len(entries)>=1775 and len(lookup)==len(entries) and len(new)==1494
old=read('sources/festival_dialogues_v1_0.json')['entries']
assert len(old)==281
for d in old:
 assert lookup[d['id']]['text']==d['text']
 assert lookup[d['id']]['speaker_npc_id']==d['speaker_npc_id']
assert len({tuple(d['text']) for d in new})==len(new),'Duplicate newly written texts'
counts=[]
for f in read('data/manifest.json')['festival_files']:
 data=read('data/'+f);fid=data['festival_id']
 subset=[d for d in new if d['festival_id']==fid]
 assert len(subset)==166
 pairs={(d['speaker_npc_id'],d['dialogue_slot']) for d in subset}
 assert len(pairs)==166
 assert pairs=={(ni,s) for ni in ids for s in ['pre','post']}|{(ni,s) for ni in romance for s in ['friend','dating','married']}
 counts.append({'festival_id':fid,'before_core_npcs':56,'after_core_npcs':56,'friend_npcs':18,'dating_npcs':18,'married_npcs':18,'missing_baseline_npcs':[],'new_entries':166})

# 条件合同的参考实现，仅供离线验证，不是Godot实际选择器。
KNOWN={'required_context_tags','festival_phase','relationship_branch','companion_npc_id','actual_dating_npc_id','marriage_candidate','adult','current_spouse_npc_id'}
def eligible(d,ctx):
 for key,value in d['conditions'].items():
  if key not in KNOWN:return False
  if key=='required_context_tags':
   if not set(value)<=set(ctx.get('context_tags',[])):return False
  elif ctx.get(key)!=value:return False
 return True
tests=0
manifest_ids=set(read('data/dialogue_expansion_manifest.json')['new_ids'])
for d in new:
 assert d['kind']=='festival' and d['slots']==[] and not d['runtime_enabled']
 assert d['physical_action']=='none_from_text_alone'
 assert d['speaker_npc_id'] in ids
 cond=d['conditions'];ctx={k:v for k,v in cond.items() if k!='required_context_tags'}
 ctx['context_tags']=list(cond['required_context_tags'])
 assert eligible(d,ctx);tests+=1
 missing=dict(ctx);missing['context_tags']=[]
 assert not eligible(d,missing);tests+=1
 if 'festival_phase' in cond:
  wrong=dict(ctx);wrong['festival_phase']='after_core' if cond['festival_phase']=='before_core' else 'before_core'
  assert not eligible(d,wrong);tests+=1
 if d['dialogue_slot'] in ['dating','married']:
  assert d['speaker_npc_id'] in romance
  wrong=dict(ctx);wrong['adult']=False
  assert not eligible(d,wrong);tests+=1
  wrong=dict(ctx);wrong['actual_dating_npc_id' if d['dialogue_slot']=='dating' else 'current_spouse_npc_id']=None
  wrong['heart_level']=20
  assert not eligible(d,wrong);tests+=1
 if d['dialogue_slot']=='friend':
  assert 'min_heart' not in cond and cond['relationship_branch']=='friend_or_neutral';tests+=1
 bad=dict(d);bad['conditions']=dict(cond,unknown_hard_condition=True)
 assert not eligible(bad,ctx);tests+=1
 assert d['id'] in manifest_ids

conditions_used=sorted({tag for d in new for tag in d['conditions'].get('required_context_tags',[])})
report={'status':'passed','scope':'offline complete roster coverage, fixed text preservation, duplication and condition contract tests','engine_execution':False,'old_ids_and_text_unchanged':281,'new_entries':1494,'total_entries':len(entries),'duplicate_new_texts':0,'reference_condition_checks':tests,'festival_coverage':counts,'context_tags_requiring_engine_mapping':conditions_used,'limitations':['Does not constitute Godot runtime validation','Final user editorial approval pending','V1.2 annual and source-event reaction extension is checked by validate_expansion.py']}
(P/'DIALOGUE_VALIDATION.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+chr(10),encoding='utf-8')
print(json.dumps({k:v for k,v in report.items() if k!='festival_coverage'},ensure_ascii=False,indent=2))
