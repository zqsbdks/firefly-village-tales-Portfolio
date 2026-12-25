from pathlib import Path
from copy import deepcopy
import json, collections, sys, zipfile
P=Path(__file__).resolve().parent
sys.path.insert(0,str(P))
from reference_selector import annual_variant,eligible,choose_annual,list_story_reactions,request_story,commit_display,new_addon_state,advance_addon
def read(f):return json.loads((P/f).read_text('utf-8'))
entries=read('data/dialogues.json')['entries'];lookup={e['id']:e for e in entries}
old=read('sources/festival_dialogues_v1_1.json')['entries']
new=[e for e in entries if e.get('source_version')=='festival_expansion_v1.2']
annual=[e for e in new if e['dialogue_slot']=='annual'];stories=[e for e in new if e['dialogue_slot']=='story_reaction']
people=read('data/npc_identity_lock.json')['people'];ids={p['id'] for p in people}
programs=read('data/annual_variants.json')['programs']
assert len(old)==1775 and len(new)==1486 and len(entries)==3261
assert len(lookup)==len(entries)
for e in old:assert lookup[e['id']]==e,'V1.1 entry changed: '+e['id']
assert len(annual)==1008 and len(stories)==370
assert len({e['text'][0] for e in annual})==1008,'duplicate authored annual NPC text'
assert len({e['text'][0] for e in stories})==370,'duplicate personal-event text'
source=read('data/source_event_lock.json')['events'];source_by={e['event_id']:e for e in source}
assert len(source)==370 and {e['source_event_id'] for e in stories}==set(source_by)
with zipfile.ZipFile(P/'sources/clear_farm_npc_v4_1_original.zip') as z:
 raw=json.loads(z.read('清透农场_NPC_V4.1/source_v3_3/farm_npc_characters_v3_3.json').decode('utf-8'))
 raw_events={e['event_id']:{'npc_id':p['id'],**e} for p in raw['people'] for e in p['events']}
 assert raw_events==source_by
 known_flags={x['flag'] for x in raw['shared_fact_ledger']}
 known_flags|={b['record_flag'] for p in raw['people'] for e in p['events'] for b in e.get('romance_beats_v3_3',[])}
fids={p['festival_id'] for p in programs};assert len(fids)==9 and len(programs)==18
for fid in fids:
 for v in ('B','C'):
  rows=[e for e in annual if e['festival_id']==fid and e['conditions']['annual_variant']==v]
  assert len(rows)==56 and {e['speaker_npc_id'] for e in rows}==ids
for e in stories:
 s=source_by[e['source_event_id']];c=e['conditions']
 assert e['speaker_npc_id']==s['npc_id'] and c['required_events']==[s['event_id']]
 assert c['relationship_requirement']==s['required_relationship']
 assert set(c['forbidden_events'])<=set(source_by)
 assert set(c['required_flags']+c['forbidden_flags'])<=known_flags
 assert s['event_id'] not in c['forbidden_events']
 assert e['source_anchor'] and e['festival_link_reason']

checks=0
def ck(result):
 global checks
 assert result
 checks+=1
def context_for(e):
 c=e['conditions'];ctx={'festival_id':e['festival_id'],'speaker_npc_id':e['speaker_npc_id'],'context_tags':c.get('required_context_tags',[]),
 'completed_event_ids':c.get('required_events',[]),'narrative_flags':{f:True for f in c.get('required_flags',[])},
 'adult':True,'marriage_candidate':True,'relationship_facts_valid':True}
 for k in ['annual_variant','festival_phase','source_event_id','addon_state','option_id']:
  if k in c:ctx[k]=c[k]
 if c.get('relationship_requirement')=='married':ctx['current_spouse_npc_id']=e['speaker_npc_id']
 elif c.get('relationship_requirement')=='dating_or_married':ctx['current_dating_npc_ids']=[e['speaker_npc_id']]
 return ctx
for e in new:
 assert not e['runtime_enabled'] and e['slots']==[] and e['physical_action']=='none_from_text_alone'
 ctx=context_for(e);ck(eligible(e,ctx))
 wrong=deepcopy(ctx);wrong['festival_id']='festival.unrelated';ck(not eligible(e,wrong))
 wrong=deepcopy(ctx);wrong['speaker_npc_id']='npc.unrelated';ck(not eligible(e,wrong))
 for tag in e['conditions'].get('required_context_tags',[]):
  wrong=deepcopy(ctx);wrong['context_tags']=[t for t in ctx['context_tags'] if t!=tag];ck(not eligible(e,wrong))
 bad=deepcopy(e);bad['conditions']['unknown_hard_condition']=True;ck(not eligible(bad,ctx))
 before={'ordinary_talk_count_today':3,'completed_event_ids':[], 'accepted_contact_flags':[], 'gold':100,'affection':0}
 ck(commit_display(before,e,False)==before)
 after=commit_display(before,e,True)
 ck(all(after[k]==v for k,v in before.items()))
 ck(commit_display(after,e,True)==after)
 if e['dialogue_slot']=='annual':
  ck(choose_annual(annual,ctx)['id']==e['id'])
  wrong=deepcopy(ctx);wrong['annual_variant']='A';ck(choose_annual(annual,wrong) is None)
  wrong=deepcopy(ctx);wrong['festival_phase']='after_core';ck(not eligible(e,wrong))
 if e['dialogue_slot']=='story_reaction':
  wrong=deepcopy(ctx);wrong['completed_event_ids']=[];wrong['heart_level']=20;wrong['completed_wish_ids']=['all'];ck(not eligible(e,wrong))
  ck(request_story(stories,ctx,e['source_event_id'])['id']==e['id'])
  ck(all(x['source_event_id'] in ctx['completed_event_ids'] for x in list_story_reactions(stories,ctx)))
  ck(list_story_reactions(stories,wrong)==[])
  for flag in e['conditions']['required_flags']:
   wrong=deepcopy(ctx);wrong['narrative_flags'].pop(flag);ck(not eligible(e,wrong))
  for event_id in e['conditions']['forbidden_events']:
   wrong=deepcopy(ctx);wrong['completed_event_ids'].append(event_id);ck(not eligible(e,wrong))
  for flag in e['conditions']['forbidden_flags']:
   wrong=deepcopy(ctx);wrong['narrative_flags'][flag]=True;ck(not eligible(e,wrong))
  if e['conditions']['relationship_requirement']!='any':
   wrong=deepcopy(ctx);wrong['current_spouse_npc_id']='npc.other';wrong['current_dating_npc_ids']=[];wrong['heart_level']=20;ck(not eligible(e,wrong))
   wrong=deepcopy(ctx);wrong['relationship_facts_valid']=False;ck(not eligible(e,wrong))
   wrong=deepcopy(ctx);wrong['adult']=False;ck(not eligible(e,wrong))
  if e['conditions']['relationship_requirement']=='dating_or_married':
   late=deepcopy(ctx);late['current_dating_npc_ids']=[];late['current_spouse_npc_id']=e['speaker_npc_id'];ck(eligible(e,late))
for y in range(1,31):ck(annual_variant(y)==('A','B','C')[(y-1)%3])
ck(annual_variant(2,legacy_active=True)=='A');ck(annual_variant(99,frozen_variant='B')=='B')
for invalid in [0,-1,True,1.5,None,'2']:
 try:annual_variant(invalid)
 except ValueError:ck(True)
 else:raise AssertionError('invalid year accepted')
for p in programs:
 assert set(p['npc_participation']['helper_npc_ids'])<=ids
 assert p['entry']['position'] is None and p['entry']['map_id'] is None
 assert p['entry']['anchor_binding_status']=='candidate_replaceable'
 assert p['rewards']['gold']==0 and p['rewards']['affection']==0 and not p['rewards']['inventory_items']
 assert p['rewards']['affects_base_memo'] is False and p['rewards']['affects_achievement_completion'] is False
 choices=p['options']+[p['skip_choice']];all_ids=[x['id'] for x in choices]
 if p['quiet_story_option']:all_ids.append(p['quiet_story_option']['id'])
 for o in choices:assert o['response_dialogue_id'] in lookup
 assert p['host_intro_dialogue_id'] in lookup and p['host_close_dialogue_id'] in lookup
 for choice in all_ids:
  s=new_addon_state();s=advance_addon(s,'open');s=advance_addon(s,'skip_visual');ck(s['choice_id'] is None)
  s=advance_addon(s,'leave_for_now');s=advance_addon(s,'open');s=advance_addon(s,'segment_finished');ck(s['state']=='CHOOSING' and s['choice_id'] is None)
  s=advance_addon(s,'confirm_choice',all_ids,choice);ck(s['state']=='COMMITTED' and s['choice_id']==choice)
  ck(advance_addon(s,'confirm_choice',all_ids,'tamper')==s)
  ck(advance_addon(s,'reopen')==s)
 s=advance_addon(new_addon_state(),'open');s=advance_addon(s,'close_window');ck(s['state']=='CLOSED_UNCHOSEN' and s['choice_id'] is None)
 s=advance_addon(advance_addon(advance_addon(new_addon_state(),'open'),'skip_visual'),'skip_visual')
 try:advance_addon(s,'confirm_choice',all_ids,'missing')
 except ValueError:ck(True)
 else:raise AssertionError('unknown choice accepted')

report={'status':'passed','engine_execution':False,'scope':'authored coverage, exact V1.1 preservation, original event lock, selector negatives and optional-program state transactions',
 'preserved_dialogue_entries':1775,'annual_programs_added':18,'annual_npc_lines':1008,'personal_event_reactions':370,'personal_event_npc_coverage':len({e['speaker_npc_id'] for e in stories}),'host_and_choice_entries':108,'new_entries':1486,'total_entries':3261,'source_events_unchanged':370,'missing_annual_npcs':[],'missing_source_event_reactions':[],'reference_contract_checks':checks,
 'limitations':['Godot integration and actual UI/scene verification remain unexecuted','Final editorial review and asset/map bindings remain external work; all requested annual and 370-event reaction texts are authored']}
(P/'EXPANSION_VALIDATION_V1.2.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print(json.dumps(report,ensure_ascii=False,indent=2))
