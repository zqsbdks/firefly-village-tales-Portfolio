"""Executable reference for V1.2 contracts. Does not call Godot or mutate game facts."""
from copy import deepcopy

KNOWN_CONDITIONS = {
    'required_context_tags', 'forbidden_context_tags', 'festival_phase',
    'annual_variant', 'required_events', 'forbidden_events', 'required_flags',
    'forbidden_flags', 'relationship_requirement', 'adult', 'source_event_id',
    'addon_state', 'option_id',
}

def annual_variant(year, frozen_variant=None, legacy_active=False):
    # legacy_active includes V1.1 instances already publicly announced, even if
    # the opening hour has not arrived; unpublished future calendar rows do not.
    if isinstance(year, bool) or not isinstance(year, int) or year < 1:
        raise ValueError('year must be a positive calendar year')
    if frozen_variant is not None:
        if frozen_variant not in ('A', 'B', 'C'):
            raise ValueError('unknown frozen annual variant')
        return frozen_variant
    if legacy_active:
        return 'A'
    return ('A', 'B', 'C')[(year - 1) % 3]

def eligible(entry, ctx):
    """Every declared hard condition is ANDed; unknown conditions reject the line."""
    if ctx.get('festival_id') != entry['festival_id']:
        return False
    if ctx.get('speaker_npc_id') != entry.get('speaker_npc_id'):
        return False
    cond = entry.get('conditions', {})
    if set(cond) - KNOWN_CONDITIONS:
        return False
    tags = set(ctx.get('context_tags', []))
    events = set(ctx.get('completed_event_ids', []))
    flags = ctx.get('narrative_flags', {})
    for key, value in cond.items():
        if key == 'required_context_tags':
            if not set(value) <= tags: return False
        elif key == 'forbidden_context_tags':
            if set(value) & tags: return False
        elif key == 'required_events':
            if not set(value) <= events: return False
        elif key == 'forbidden_events':
            if set(value) & events: return False
        elif key == 'required_flags':
            if any(flags.get(f) is not True for f in value): return False
        elif key == 'forbidden_flags':
            # An explicitly forbidden TRUE state is absent when unknown. Required
            # evidence must always be stated in required_flags instead.
            if any(flags.get(f) is True for f in value): return False
        elif key == 'relationship_requirement':
            ni = entry['speaker_npc_id']
            if value == 'any': continue
            if not ctx.get('adult') or not ctx.get('marriage_candidate'): return False
            if not ctx.get('relationship_facts_valid', False): return False
            spouse = ctx.get('current_spouse_npc_id')
            # Adapter supplies only currently authoritative, nonconflicting facts;
            # this module does not invent a single- or multi-dating policy.
            dating = set(ctx.get('current_dating_npc_ids', []))
            if value == 'married':
                if spouse != ni: return False
            elif value == 'dating_or_married':
                if spouse != ni and ni not in dating: return False
            else: return False
        elif key == 'adult':
            if ctx.get('adult') is not value: return False
        elif ctx.get(key) != value:
            return False
    return True

def choose_annual(entries, ctx):
    matches = [e for e in entries if e.get('dialogue_slot') == 'annual' and eligible(e, ctx)]
    if len(matches) > 1:
        raise ValueError('annual entry key is not unique')
    return matches[0] if matches else None

def list_story_reactions(entries, ctx):
    """Only already eligible event titles may be exposed in the memory submenu."""
    matches=[]
    for e in entries:
        if e.get('dialogue_slot') != 'story_reaction': continue
        c=deepcopy(ctx)
        c['source_event_id']=e['source_event_id']
        if eligible(e,c): matches.append(e)
    return sorted(matches,key=lambda e:(e['source_event_id'],e['id']))

def request_story(entries, ctx, event_id):
    c=deepcopy(ctx);c['source_event_id']=event_id
    matches=[e for e in entries if e.get('dialogue_slot')=='story_reaction'
             and e['source_event_id']==event_id and eligible(e,c)]
    if len(matches)>1: raise ValueError('story reaction key is not unique')
    return matches[0] if matches else None

def commit_display(record, entry, display_confirmed):
    """Return new text history only; never mark source events/contacts/rewards."""
    out=deepcopy(record)
    if display_confirmed:
        out['shown_dialogue_ids']=sorted(set(out.get('shown_dialogue_ids',[]))|{entry['id']})
    return out

def new_addon_state():
    return {'state':'AVAILABLE','cursor':0,'choice_id':None}

def advance_addon(state, event, valid_option_ids=(), option_id=None):
    """Pure state transition contract. Caller persists with the owning save policy."""
    out=deepcopy(state)
    s=out['state']
    if s=='AVAILABLE' and event=='open': out['state']='PRESENTING'
    elif s=='PRESENTING' and event in ('segment_finished','skip_visual'):
        out['cursor']+=1
        if out['cursor']>=2: out['state']='CHOOSING'
    elif s=='CHOOSING' and event=='confirm_choice':
        if option_id not in valid_option_ids: raise ValueError('invalid option')
        out.update(state='COMMITTED',choice_id=option_id)
    elif s in ('AVAILABLE','PRESENTING','CHOOSING') and event=='leave_for_now':
        out['state']='AVAILABLE' # cursor is retained; opening can resume remaining visuals
    elif s=='AVAILABLE' and event=='close_window': out['state']='CLOSED_UNCHOSEN'
    elif s in ('PRESENTING','CHOOSING') and event=='close_window': out['state']='CLOSED_UNCHOSEN'
    elif s=='COMMITTED' and event in ('reopen','confirm_choice','close_window'):
        pass # read-only replay never changes a confirmed option
    else: raise ValueError('invalid addon transition')
    if out['state']=='PRESENTING' and out['cursor']>=2: out['state']='CHOOSING'
    return out
