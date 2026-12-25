#!/usr/bin/env python3
"""Portable V1.4 mail semantic validator (standard library, no engine execution).

Usage: python validate_mail_v14.py [PACKAGE_ROOT] [--report PATH] [--cases PATH]
The default package root is this script's directory. Incomplete authored counts
are reported as pending, never silently relaxed to a successful final delivery.
Exit 0 = all static checks passed; 1 = invalid or incomplete handoff.
"""
import argparse
from collections import Counter
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import sys
import zipfile


# Independently captured from the completed V1.3 package, not calculated from
# the files under validation. These snapshots make the validator portable.
V13_HASHES = {
    'data/dialogues.json': '7bde57bd6facb490d77e1d6b023fa8efeb83fddd47d3ffa30488b7528829bc78',
    'data/annual_variants.json': 'f85c4dc18fe91fd7a59fac42a2c529e68e5c534db4be16b91eac3e140d83693f',
    'data/story_reactions.json': '11d377b1a5e1fc8b6c2d737623d177645ff63d5c7b198c461532ba95db6798e3',
    'data/common_rules.json': '7dcd83b1b575b63a3e9d891f0932c38896590d1d62c0b9ec886761c68d6203a1',
    'data/coverage.json': 'eacd3c707f1797068e7a8c438a56dabd16e6273872e8973d40de888009f30782',
    'data/spring_stamp_rally_attendance_addendum.json': 'e05e50f0febafa91da5b7f461ee2859c6a7c5dd2c83204eb02649478824818a4',
    'sources/clear_farm_npc_v4_1_original.zip': 'b3db857657ff7c162f9cde5e13fdd2f8f62f725232ec9968dd8c71bc423d4adc',
    'sources/春山巡游盖章赛_原对话样板_原文.md': '692df4d5558ed480568ddaf43f61d8b610ca4ad72bb5840b7d1bee47bb778e2e',
    'data/festivals/autumn_fishing.json': '93d7b4b1a3cde304c23051a83b8b95a54172573b09c88b560cb17623d8f7dc3f',
    'data/festivals/autumn_harvest.json': '99958b613b7bca13fe568072f86fde64c0a856a10cfd9708ba9bb3ef79b2c197',
    'data/festivals/autumn_night_parade.json': 'cb0980dd3f8502b2e2ba3a17322d15cff60eeb1785fb50fda308ccb8aeb3c4f6',
    'data/festivals/sea_boat_banquet.json': 'bbe705b868473ced4bbc0663cedee3498cd6c16a7d4ad937b243e9291427630a',
    'data/festivals/spring_circus.json': 'c48c7a3407175d305b6b027b6e5c0800d645ea2d82b9457bc8d83be903463e38',
    'data/festivals/spring_water_fireworks.json': '1d4608059e79d5fda82f9513eb593d3bf38c7722f4b6ae6d2f90d1a6356276bc',
    'data/festivals/summer_insect_tournament.json': 'ef1fe744f31b56a85ed2709f9edb29d288f99b3c1d38cd160734aaacd11cf2ab',
    'data/festivals/winter_craft_exhibition.json': '5ea664dbb5247460e3073a4ae1419402cd24bd7d0f39ae8c8b6e8777477b6661',
    'data/festivals/year_end_prayer.json': 'f8bb0d4c4d53552318039ab3dd0cf12e8a2f999a1d8ff3c2913c688a15a20126',
    'sources/历史邮件方案_V1.3/daily_mail_catalog.json': 'c6b0975bf770bec58082adba922c86e2255c5959d2b9c969c5a5a6c2ef955bd2',
}
EXPECTED_NEW = {'wish_offer': 370, 'wish_progress': 370, 'wish_thanks': 370,
                'story_invitation': 370, 'seasonal_letter': 224, 'annual_letter': 112,
                'dating_letter': 36, 'married_letter': 36}
EXPECTED_BASE = {'social': 56, 'invitation': 56, 'recipe': 11, 'gift': 12, 'service_notice': 6}
MAP_FIELDS = ('map_id', 'area_id', 'display_name', 'player_anchor', 'npc_anchor', 'path_id', 'coordinates')
OPS = {
    'adapter_ready', 'npc_met', 'definition_not_delivered', 'hearts_at_least',
    'source_wish_state', 'source_wish_mail_context_valid', 'original_wish_runtime_mapped',
    'original_wish_active_days_at_least', 'wish_reminders_enabled', 'known_completion_after_activation',
    'source_event_ready', 'source_event_unseen', 'source_event_context_valid', 'event_location_bound',
    'actual_sender_relationship', 'relationship_age_days_at_least', 'current_spouse_is',
    'farm_cohabitation_active', 'previous_mail_delivered_days_at_least',
    'current_season_is', 'not_delivered_in_game_year', 'farm_residency_year_is',
}


class Audit:
    def __init__(self):
        self.checks, self.inputs, self.counts = [], [], {}

    def check(self, ident, condition, detail=None, completeness=False):
        result = 'pass' if bool(condition) else ('pending' if completeness else 'fail')
        row = {'id': ident, 'result': result}
        if detail is not None:
            row['detail'] = detail
        self.checks.append(row)
        return bool(condition)

    def read(self, path):
        try:
            raw = path.read_bytes()
            obj = json.loads(raw.decode('utf-8-sig'))
            self.check('input.' + path.name, isinstance(obj, dict))
            self.inputs.append({'path': str(path.resolve()), 'sha256': hashlib.sha256(raw).hexdigest()})
            return obj if isinstance(obj, dict) else {}
        except (OSError, UnicodeError, json.JSONDecodeError) as exc:
            self.check('input.' + path.name, False, str(exc))
            return {}

    def array(self, obj, field, prefix):
        value = obj.get(field)
        valid = isinstance(value, list) and all(isinstance(x, dict) for x in value)
        self.check(prefix + '.' + field + '.shape', valid)
        return value if valid else []

    def index(self, rows, field, prefix):
        ids = [x.get(field) for x in rows]
        valid = all(isinstance(x, str) and x for x in ids)
        self.check(prefix + '.ids_valid_unique', valid and len(set(ids)) == len(ids))
        return {x[field]: x for x in rows if isinstance(x.get(field), str)}

    def report(self):
        results = Counter(x['result'] for x in self.checks)
        return {
            'schema_version': '1.0.0', 'package_version': '1.4.0',
            'generated_at_utc': datetime.now(timezone.utc).isoformat(),
            'validation_mode': 'offline_static_semantic_and_source_comparison',
            'engine_executed': False, 'engine_acceptance_status': 'needs_engine_execution',
            'static_result': 'fail' if results['fail'] else ('incomplete' if results['pending'] else 'pass'),
            'check_count': len(self.checks), 'passed_checks': results['pass'],
            'failed_checks': results['fail'], 'pending_completeness_checks': results['pending'],
            'counts': self.counts, 'inputs': self.inputs, 'checks': self.checks,
            'limits': ['No game, UI, save migration, scheduler or scene was executed.',
                       'Raw targets are read from the hash-locked original NPC ZIP, not inferred from hearts or compared only to their own snapshots.',
                       'Static guards and declarations do not establish that their host-engine implementations behave correctly.',
                       'Final authored totals are mandatory; pending completeness never counts as a successful final package.',
                       'Separate JSON Schema validation is not performed by this standard-library script.'],
        }


def matches(conditions, op, **arguments):
    return any(x.get('op') == op and all(x.get(k) == v for k, v in arguments.items()) for x in conditions if isinstance(x, dict))


def strings(value):
    if isinstance(value, str):
        yield value
    elif isinstance(value, dict):
        for part in value.values():
            yield from strings(part)
    elif isinstance(value, list):
        for part in value:
            yield from strings(part)


def within(root, relative):
    path = (root / relative).resolve()
    if not path.is_relative_to(root.resolve()):
        raise ValueError('Package reference escapes root: ' + relative)
    return path


def original_sources(audit, root, links):
    archive_path = within(root, links.get('source_archive', 'sources/clear_farm_npc_v4_1_original.zip'))
    try:
        with zipfile.ZipFile(archive_path) as archive:
            def read_member(suffix):
                names = [n for n in archive.namelist() if n.endswith('/' + suffix)]
                if len(names) != 1:
                    raise ValueError('Original ZIP needs exactly one member: ' + suffix)
                return json.loads(archive.read(names[0]).decode('utf-8-sig'))
            character_data = read_member('source_v3_3/farm_npc_characters_v3_3.json')
            wish_data = read_member('all_npc_odd_heart_wishes_v4_1.json')
        people = character_data['people']
        wishes = {w['id']: w for p in wish_data['characters'] for w in p['wishes']}
        events = {e['event_id']: e for p in people for e in p['events']}
        event_owners = {e['event_id']: p['id'] for p in people for e in p['events']}
        audit.check('original_zip.parse', True)
        return {p['id']: p for p in people}, wishes, events, event_owners
    except (OSError, zipfile.BadZipFile, UnicodeError, json.JSONDecodeError, ValueError, KeyError, TypeError) as exc:
        audit.check('original_zip.parse', False, str(exc))
        return {}, {}, {}, {}


def validate(audit, root, cases_path):
    index = audit.read(root / 'data/mail_runtime_index.json')
    base = audit.read(root / 'data/daily_mail_catalog.json')
    extra = audit.read(root / 'data/mail_expansion_catalog.json')
    links = audit.read(root / 'data/mail_source_links.json')
    retired = audit.read(root / 'data/mail_retirement_map.json')
    history = audit.read(root / 'sources/历史邮件方案_V1.3/daily_mail_catalog.json')
    cases = audit.read(cases_path)
    audit.check('runtime.load_files_exact_current_two', index.get('load_files') == ['data/daily_mail_catalog.json', 'data/mail_expansion_catalog.json'])
    audit.check('runtime.target_and_retirement_paths', index.get('identity_and_original_targets') == 'data/mail_source_links.json' and index.get('retirement_file') == 'data/mail_retirement_map.json')
    audit.check('runtime.history_excluded', index.get('do_not_load') == ['sources/历史邮件方案_V1.3/**'])
    for relative, digest in V13_HASHES.items():
        path = within(root, relative)
        audit.check('preservation.' + relative, path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest() == digest)
    festival = audit.read(root / 'data/dialogues.json')
    audit.check('preservation.festival_3261', len(festival.get('entries', [])) == 3261)
    people, wishes, events, event_owners = original_sources(audit, root, links)
    candidates = {key for key, p in people.items() if p.get('marriage_candidate') is True}
    minors = {key for key, p in people.items() if p.get('life_stage') in {'儿童', '青少年'}}
    audit.check('source.original_totals', len(people) == 56 and len(wishes) == 370 and len(events) == 370)
    audit.check('source.18_adult_candidates', len(candidates) == 18 and not candidates & minors)
    link_people = audit.array(links, 'people', 'links')
    audit.index(link_people, 'id', 'links.people')
    audit.check('source.identity_matches_original_zip', {p['id']: p for p in link_people} == {key: {k: p.get(k) for k in ('id', 'name', 'life_stage', 'marriage_candidate')} for key, p in people.items()})
    raw_links = audit.array(links, 'links', 'links')
    link_index = audit.index(raw_links, 'id', 'links')
    audit.check('source.740_original_links', set(link_index) == set(wishes) | set(events))
    for target, link in link_index.items():
        source = wishes.get(target) if target in wishes else events.get(target)
        owner = source.get('npc_id') if target in wishes and source else event_owners.get(target)
        audit.check(target + '.raw_object_equal_zip', bool(source) and link.get('original') == source)
        audit.check(target + '.source_ownership', link.get('npc_id') == owner and link.get('kind') == ('wish' if target in wishes else 'event'))
        expected_file = 'all_npc_odd_heart_wishes_v4_1.json' if target in wishes else 'source_v3_3/farm_npc_characters_v3_3.json'
        audit.check(target + '.source_path_runtime', link.get('source_file') == expected_file and link.get('runtime_enabled') is False)
    base_rows = audit.array(base, 'letters', 'base')
    rows = audit.array(extra, 'letters', 'extra')
    all_rows = base_rows + rows
    mails = audit.index(all_rows, 'id', 'active_mail')
    old_mails = audit.index(audit.array(history, 'letters', 'history'), 'id', 'history')
    base_kinds, new_kinds = Counter(x.get('kind') for x in base_rows), Counter(x.get('kind') for x in rows)
    audit.check('base.141_kind_counts', dict(base_kinds) == EXPECTED_BASE)
    for kind, count in EXPECTED_NEW.items():
        audit.check('completion.' + kind, new_kinds[kind] == count, {'actual': new_kinds[kind], 'expected': count}, completeness=True)
    audit.check('extra.no_unknown_kinds', set(new_kinds) <= set(EXPECTED_NEW))
    audit.check('completion.active_total_2029', len(all_rows) == 2029, {'actual': len(all_rows), 'expected': 2029}, completeness=True)
    audit.check('runtime.index_counts_match_actual', index.get('base_active_letters') == len(base_rows) and index.get('expansion_letters') == len(rows) and index.get('active_total') == len(all_rows) and index.get('expected_final_active_total') == 2029)
    audit.check('runtime.index_original_counts', index.get('new_commissions') == 0 and index.get('original_wish_count') == 370 and index.get('original_event_count') == 370)
    for name, value in (('index', index), ('base', base), ('extra', extra), ('base_policy', base.get('policy', {})), ('extra_policy', extra.get('policy', {}))):
        audit.check(name + '.runtime_disabled', value.get('runtime_enabled') is False)
    for npc in people:
        audit.check(npc + '.base_social_invite', all(sum(x.get('npc_id') == npc and x.get('kind') == kind for x in base_rows) == 1 for kind in ('social', 'invitation')))
        audit.check(npc + '.four_seasons', Counter(x.get('slot') for x in rows if x.get('npc_id') == npc and x.get('kind') == 'seasonal_letter') == Counter(dict.fromkeys(('spring', 'summer', 'autumn', 'winter'), 1)), completeness=True)
        audit.check(npc + '.two_years', Counter(x.get('slot') for x in rows if x.get('npc_id') == npc and x.get('kind') == 'annual_letter') == {'year2': 1, 'year3': 1}, completeness=True)
        romance = [x for x in rows if x.get('npc_id') == npc and x.get('kind') in {'dating_letter', 'married_letter'}]
        expected = Counter({(kind, variant): 1 for kind in ('dating_letter', 'married_letter') for variant in (1, 2)}) if npc in candidates else Counter()
        audit.check(npc + '.relationship_letter_coverage', Counter((x.get('kind'), x.get('variant')) for x in romance) == expected, completeness=npc in candidates)
    for wish_id in wishes:
        audit.check(wish_id + '.three_phase_coverage', Counter(x.get('kind') for x in rows if x.get('target_id') == wish_id) == {'wish_offer': 1, 'wish_progress': 1, 'wish_thanks': 1}, completeness=True)
    for event_id in events:
        audit.check(event_id + '.one_invitation', sum(x.get('kind') == 'story_invitation' and x.get('target_id') == event_id for x in rows) == 1, completeness=True)

    event_locations = audit.array(extra, 'event_location_bindings', 'extra')
    location_index = audit.index(event_locations, 'id', 'event_locations')
    audit.check('event_locations.exact_370', Counter(x.get('event_id') for x in event_locations) == Counter(dict.fromkeys(events, 1)))
    for loc in event_locations:
        key = str(loc.get('id'))
        event = events.get(loc.get('event_id'), {})
        audit.check(key + '.source_actor_and_cast', loc.get('npc_id') == event_owners.get(loc.get('event_id')) and loc.get('original_cast_ids') == event.get('cast_ids'))
        audit.check(key + '.all_maps_time_unbound', all(k in loc and loc[k] is None for k in MAP_FIELDS + ('time_window',)))
        audit.check(key + '.original_scene_authority', loc.get('status') == 'candidate_replaceable_unbound' and loc.get('authority') == 'original_event_scene_binding' and loc.get('can_override_original_scene') is False)
        audit.check(key + '.minor_context_declared', loc.get('minor_context') == 'host_must_validate_original_safe_scene_context_no_private_adult_child_date')
    for loc in base.get('location_bindings', []):
        audit.check(str(loc.get('id')) + '.base_map_unbound', all(k in loc and loc[k] is None for k in MAP_FIELDS) and loc.get('status') == 'candidate_replaceable_unbound')

    bodies = []
    for letter in all_rows:
        key = str(letter.get('id'))
        npc = people.get(letter.get('npc_id'), {})
        body = letter.get('body')
        audit.check(key + '.source_npc', bool(npc))
        valid_body = isinstance(body, list) and len(body) == 2 and all(isinstance(p, str) and p.strip() for p in body)
        audit.check(key + '.two_paragraphs_and_title', valid_body and isinstance(letter.get('subject'), str) and bool(letter['subject'].strip()))
        signature = letter.get('signoff')
        audit.check(key + '.canonical_signature', isinstance(signature, str) and bool(signature.strip()) and bool(npc.get('name')) and (npc['name'] in signature or npc['name'].endswith(signature)))
        audit.check(key + '.disabled_no_read_delivery_effects', letter.get('runtime_enabled') is False and letter.get('on_read_effects') == [] and letter.get('on_delivery_effects') == [])
        bodies.append('\n'.join(body) if valid_body else '')
        audit.check(key + '.no_retired_task_link', letter.get('linked_commission_id') is None and letter.get('linked_new_commission_id') is None)
    audit.check('active_mail.full_bodies_unique', len(set(bodies)) == len(bodies))

    for letter in rows:
        key, kind, npc_id = letter.get('id'), letter.get('kind'), letter.get('npc_id')
        target = letter.get('target_id')
        audit.check(key + '.no_expansion_attachments', letter.get('attachments') == [])
        audit.check(key + '.candidate_metadata_is_not_romance_permission', letter.get('sender_is_marriage_candidate') is (npc_id in candidates) and 'romance_allowed' not in letter)
        audit.check(key + '.namespace_and_channel', key.startswith('mail.ext.') and letter.get('channel_policy') == 'current_spouse_home_note_if_supported_else_mailbox')
        conditions = letter.get('qualification', {}).get('all', [])
        valid_conditions = isinstance(conditions, list) and all(isinstance(c, dict) and c.get('op') in OPS for c in conditions)
        audit.check(key + '.known_condition_ops', valid_conditions)
        audit.check(key + '.adapter_and_met', matches(conditions, 'adapter_ready', capability='mail.full_body_and_receipts') and matches(conditions, 'npc_met', npc_id=npc_id))
        for i, cond in enumerate(conditions):
            valid_refs = all(cond.get(field) in source for field, source in (('npc_id', people), ('wish_id', wishes), ('event_id', events), ('mail_id', mails), ('binding_id', location_index)) if field in cond)
            audit.check(f'{key}.condition.{i}.references', valid_refs)
            if 'npc_id' in cond:
                audit.check(f'{key}.condition.{i}.same_sender', cond['npc_id'] == npc_id)
        scheduling = letter.get('scheduling', {})
        audit.check(key + '.unified_budget_live_recheck', scheduling.get('global_budget_ref') == 'unified_ordinary_mail_2_per_day' and scheduling.get('recheck_before_delivery') is True and scheduling.get('rng') is None and scheduling.get('delay_eligible_game_days') == 1)
        actions = letter.get('actions', [])
        audit.check(key + '.action_ids_unique', isinstance(actions, list) and all(isinstance(a, dict) for a in actions) and len({a.get('id') for a in actions}) == len(actions))
        action_types = {a.get('type') for a in actions}
        expected_actions = {'archive_mail'}
        if kind in {'wish_offer', 'wish_progress'}:
            expected_actions.add('open_original_wish')
        elif kind == 'story_invitation':
            expected_actions |= {'open_original_event_arrangement', 'defer_original_event_invitation'}
        audit.check(key + '.only_authorized_actions', action_types == expected_actions)
        for action in actions:
            if action.get('type') == 'open_original_wish':
                audit.check(key + '.action_original_wish', action.get('wish_id') == target and target in wishes)
            elif action.get('type') in {'open_original_event_arrangement', 'defer_original_event_invitation'}:
                audit.check(key + '.action_original_event.' + action['type'], action.get('event_id') == target and target in events)
        body = ''.join(letter.get('body', []))
        tokens = set(re.findall(r'\{([^{}]*)\}', body))
        expected_tokens = {'event_place', 'event_window'} if kind == 'story_invitation' else set()
        residue = re.sub(r'\{(?:event_place|event_window)\}', '', body)
        audit.check(key + '.text_tokens', tokens == expected_tokens and all(body.count('{' + token + '}') == 1 for token in expected_tokens) and '{' not in residue and '}' not in residue)
        repeat = letter.get('repeat_policy', {})
        if kind != 'seasonal_letter':
            audit.check(key + '.once_per_save', repeat.get('mode') == 'once_per_save' and repeat.get('instance_key') == key and matches(conditions, 'definition_not_delivered', mail_id=key))
        if kind.startswith('wish_'):
            source = wishes.get(target, {})
            state = {'wish_offer': 'available', 'wish_progress': 'active', 'wish_thanks': 'completed'}[kind]
            audit.check(key + '.wish_target_owner', source.get('npc_id') == npc_id and letter.get('source_ref') == target and letter.get('linked_wish_id') == target and letter.get('linked_event_id') is None)
            audit.check(key + '.raw_wish_goal_conditions_exact', letter.get('source_conditions_snapshot') == source.get('conditions') and letter.get('source_goal_snapshot') == source.get('goal') and letter.get('source_required_heart') == source.get('required_heart'))
            audit.check(key + '.real_wish_phase_and_context', matches(conditions, 'source_wish_state', wish_id=target, state=state) and matches(conditions, 'source_wish_mail_context_valid', wish_id=target, phase=kind) and matches(conditions, 'original_wish_runtime_mapped', wish_id=target) and matches(conditions, 'adapter_ready', capability='mail.original_wish_notifications'))
            audit.check(key + '.source_authority_no_rewards', letter.get('source_relation_policy') == 'exact_source_or_explicit_authoritative_late_access_branch; unknown_blocks' and letter.get('reward_policy') == 'no_mail_reward_or_heart_write; only_original_wish_owns_completion')
            audit.check(key + '.stale_queue_cancelled', letter.get('on_source_state_advance') == 'cancel_stale_queued_offer_or_progress; historical_delivered_letter_stays')
            if kind == 'wish_progress':
                audit.check(key + '.optional_seven_day_reminder', matches(conditions, 'original_wish_active_days_at_least', wish_id=target, days=7) and matches(conditions, 'wish_reminders_enabled'))
            if kind == 'wish_thanks':
                audit.check(key + '.no_historical_completion_inference', matches(conditions, 'known_completion_after_activation', wish_id=target))
        elif kind == 'story_invitation':
            source = events.get(target, {})
            audit.check(key + '.event_target_owner', event_owners.get(target) == npc_id and letter.get('source_ref') == target and letter.get('linked_event_id') == target and letter.get('linked_wish_id') is None)
            audit.check(key + '.event_source_gates_exact', all(letter.get(field) == source.get(original) for field, original in (('source_required_relationship', 'required_relationship'), ('source_previous_event_id', 'previous_event_id'), ('source_required_heart', 'heart'), ('source_cast_ids', 'cast_ids'))))
            audit.check(key + '.real_ready_unseen_context', all(matches(conditions, op, event_id=target) for op in ('source_event_ready', 'source_event_unseen', 'source_event_context_valid')) and matches(conditions, 'adapter_ready', capability='mail.original_story_invitation'))
            binding = location_index.get(letter.get('location_binding_id'), {})
            audit.check(key + '.matching_scene_binding', binding.get('event_id') == target and binding.get('npc_id') == npc_id and matches(conditions, 'event_location_bound', binding_id=binding.get('id')))
            audit.check(key + '.optional_original_access_retained', letter.get('source_access_policy') == 'mail_optional_original_trigger_remains_accessible_no_permanent_miss' and letter.get('premise_policy') == 'only_pre_scene_motive_no_spoiled_outcome; ready_includes_original_start_state_and_selected_branch' and letter.get('rearrange_policy') == 'reuse_original_letter_action_card_no_repeated_letter_or_second_scene_state')
        else:
            audit.check(key + '.unlinked_life_letter', all(letter.get(field) is None for field in ('source_ref', 'linked_wish_id', 'linked_event_id', 'target_id')))
            if kind in {'dating_letter', 'married_letter'}:
                rel = 'dating' if kind == 'dating_letter' else 'married'
                variant = letter.get('variant')
                audit.check(key + '.adult_candidate_actual_relationship', npc_id in candidates and npc_id not in minors and variant in (1, 2) and matches(conditions, 'actual_sender_relationship', npc_id=npc_id, value=rel))
                audit.check(key + '.relationship_age_not_hearts', matches(conditions, 'relationship_age_days_at_least', npc_id=npc_id, value=7 if variant == 1 else 21) and not any(c.get('op') == 'hearts_at_least' for c in conditions))
                if variant == 2:
                    predecessor = key.rsplit('.', 1)[0] + '.1'
                    audit.check(key + '.previous_letter_seven_days', matches(conditions, 'previous_mail_delivered_days_at_least', mail_id=predecessor, days=7) and mails.get(predecessor, {}).get('npc_id') == npc_id)
                if kind == 'married_letter':
                    audit.check(key + '.current_spouse_cohabitation', matches(conditions, 'current_spouse_is', npc_id=npc_id) and matches(conditions, 'farm_cohabitation_active', npc_id=npc_id))
                audit.check(key + '.relationship_change_guard', letter.get('relationship_history_policy') == 'real_current_state_only; breakup_blocks_queued_mail; delivered_text_historical')
            elif kind == 'seasonal_letter':
                season = letter.get('slot')
                audit.check(key + '.season_window_and_year_receipt', season in ('spring', 'summer', 'autumn', 'winter') and matches(conditions, 'current_season_is', season=season) and matches(conditions, 'not_delivered_in_game_year', mail_id=key) and not matches(conditions, 'definition_not_delivered', mail_id=key))
                audit.check(key + '.repeat_same_written_season', repeat == {'mode': 'once_per_matching_season_per_game_year', 'instance_key': key + '/{game_year}', 'text': 'fixed_authored_season_letter_reused_in_later_years', 'missed_window': 'defer_to_next_matching_season_no_wrong_season_delivery'})
            elif kind == 'annual_letter':
                year = {'year2': 2, 'year3': 3}.get(letter.get('slot'))
                audit.check(key + '.actual_farm_year_no_backfill', year is not None and repeat.get('year') == year and matches(conditions, 'farm_residency_year_is', year=year) and repeat.get('missed_window') == 'do_not_backfill_wrong_year; later_matching_season_mail_remains')

    expected_retired_letters = {x['id'] for x in history.get('letters', []) if x.get('kind') in {'commission_offer', 'commission_thanks'} or x['id'] == 'mail.daily.notice.commission_tip'}
    expected_retired_tasks = {x['id'] for x in history.get('commissions', [])}
    audit.check('retirement.exact_25_old_letters', len(expected_retired_letters) == 25 and set(retired.get('retired_letter_ids', [])) == expected_retired_letters)
    audit.check('retirement.exact_12_old_commissions', len(expected_retired_tasks) == 12 and set(retired.get('retired_commission_ids', [])) == expected_retired_tasks)
    audit.check('retirement.no_active_new_commissions', base.get('commissions') == [] and retired.get('new_commissions') == [] and base.get('policy', {}).get('new_commissions_allowed') is False and extra.get('policy', {}).get('new_commissions_allowed') is False)
    active_strings = set(strings(base)) | set(strings(extra))
    audit.check('retirement.no_retired_id_references', not active_strings & (expected_retired_letters | expected_retired_tasks), sorted(active_strings & (expected_retired_letters | expected_retired_tasks)))
    retired_actions = {'accept_commission', 'decline_commission', 'commission_offerable', 'commission_reward_settled', 'commission_not_completed', 'mail.ordinary_commission', 'commission_tip'}
    audit.check('retirement.no_old_actions_or_conditions', not active_strings & retired_actions)
    audit.check('retirement.no_commission_state_or_ui', base.get('policy', {}).get('commission_state') == [] and 'commission' not in base.get('state_transitions', {}) and not any(k.startswith('commission_') for k in base.get('ui_text', {})))
    audit.check('retirement.new_wish_tip_only', retired.get('replacement_notice') == {'old_id': 'mail.daily.notice.commission_tip', 'new_id': 'mail.daily.notice.wish_tip'} and 'mail.daily.notice.wish_tip' in mails and 'wish_tip' in base.get('service_triggers', {}) and mails['mail.daily.notice.wish_tip'].get('service_trigger') == 'wish_tip')
    expected_preserved = set(old_mails) - expected_retired_letters
    audit.check('base.exact_140_preserved_plus_tip', len(expected_preserved) == 140 and {x['id'] for x in base_rows} == expected_preserved | {'mail.daily.notice.wish_tip'})
    text_fields = ('npc_id', 'kind', 'subject', 'body', 'signoff', 'meeting_topic', 'arrival_line', 'finish_line', 'attachments')
    for ident in expected_preserved:
        audit.check(ident + '.v13_text_and_attachments_preserved', all(mails.get(ident, {}).get(field) == old_mails[ident].get(field) for field in text_fields))
        delivery_fields = ('actions', 'conditions', 'schedule', 'repeat', 'dedupe_key', 'recipe_id', 'recipe_requirements', 'source_acquisition')
        audit.check(ident + '.v13_actions_and_delivery_preserved', all(mails.get(ident, {}).get(field) == old_mails[ident].get(field) for field in delivery_fields))
    for field in ('invitations', 'location_bindings', 'recipe_recovery'):
        audit.check('base.v13_' + field + '_preserved', base.get(field) == history.get(field))
    audit.check('base.existing_attachment_letters_23', sum(bool(x.get('attachments')) for x in base_rows) == 23)

    policy = extra.get('policy', {})
    declarations = {
        'new_commissions_allowed': False, 'only_existing_wish_targets': True,
        'text_generation': 'all_fixed_authored_text_no_runtime_generation',
        'daily_delivery_limit': 2, 'per_sender_per_day': 1, 'sender_nonurgent_cooldown_game_days': 7,
        'unknown_condition': 'fail_closed_and_report_diagnostic_never_treat_unknown_as_true',
        'source_conditions': 'preserve_exact_raw_conditions; authoritative_explicit_late_access_only; no_inferred_marriage_adaptation',
        'story_start_authority': 'original_event_system_only; letter_does_not_start_or_mark_seen',
        'priority_does_not_gate_original_access': 'original_wishes_and_events_accessible_without_waiting_for_mail',
        'cohabitation': 'married_today_means_farm_cohabitation_today; note_channel_uses_same_delivery_key',
        'relationship_change': 'recheck_before_delivery_and_action; never_rewrite_delivered_history; no_intimacy_from_hearts_or_letter_read',
        'seasons': '4_named_game_seasons; no_real_world_clock; current_season_only; later_years_reuse_explicitly_authored_season_text',
        'annual_letters': 'one_year2_and_one_year3_per_npc_in_actual_farm_residency_year; no_year4_new_text_implied',
    }
    for field, value in declarations.items():
        audit.check('policy.' + field, policy.get(field) == value)
    audit.check('policy.original_state_never_mutated', set(policy.get('mail_does_not_mutate', [])) == {'npc_identity', 'relationship', 'spouse', 'original_wish_goal', 'heart_gate', 'event_seen', 'shared_story_fact', 'source_rewards', 'optional_choice_flags'})
    old = policy.get('old_save', {})
    expected_old = {
        'activation_snapshot_required': True, 'retain_original_logs': True,
        'source_offer': 'current_available_and_real_context_valid_can_queue',
        'source_progress': 'active_observed_or_migrated_with_known_acceptance_day; unknown_age_wait_7_days_after_activation',
        'source_thanks': 'no_backfill_from_hearts_or_old_event_seen; old_completed_without_observed_receipt_not_sent',
        'story': 'only_current_unseen_ready_real_source_event',
        'romance': 'known_current_relationship_start_or_use_activation_baseline_delay; never_invent_start_date',
        'annual': 'only_matching_current_farm_year_known_by_host',
        'seasonal': 'current_season_only_no_backlog_burst',
        'withdrawn_commissions': 'do_not_load; explicit_host_reconciliation_if_unreleased_v1_3_was_imported',
    }
    for field, value in expected_old.items():
        audit.check('migration.' + field, old.get(field) == value)
    complete = dict(new_kinds) == EXPECTED_NEW
    audit.check('coverage.current_count_truthful', extra.get('coverage', {}).get('letters') == len(rows) and extra.get('coverage', {}).get('kinds') == dict(new_kinds))
    audit.check('coverage.completeness_claim_truthful', extra.get('coverage', {}).get('authoring_complete') is complete and policy.get('requested_text_scope_complete') is complete)
    audit.check('policy.runtime_missing_declared', 'engine_tests' in policy.get('runtime_missing', []) and 'formal_maps_and_schedules' in policy.get('runtime_missing', []))
    case_rows = audit.array(cases, 'cases', 'acceptance')
    audit.index(case_rows, 'id', 'acceptance')
    audit.check('acceptance.exact_30', len(case_rows) == 30)
    for case in case_rows:
        key = str(case.get('id'))
        audit.check(key + '.needs_engine_execution', case.get('status') == 'needs_engine_execution' and case.get('engine_executed') is False)
        audit.check(key + '.executable_specification', all(isinstance(case.get(field), list) and case[field] and all(isinstance(x, str) and x.strip() for x in case[field]) for field in ('preconditions', 'steps', 'expected')))
    audit.counts = {'original_npcs': len(people), 'adult_marriage_candidates': len(candidates), 'original_wishes': len(wishes), 'original_events': len(events), 'base_letters': len(base_rows), 'new_letters': len(rows), 'active_letters': len(all_rows), 'expected_active_letters': 2029, 'new_kind_counts': dict(new_kinds), 'preserved_v13_letters': len(expected_preserved), 'retired_letters_including_old_notice': len(expected_retired_letters), 'retired_new_commissions': len(expected_retired_tasks), 'active_new_commissions': len(base.get('commissions', [])), 'festival_dialogues': len(festival.get('entries', [])), 'engine_acceptance_cases': len(case_rows), 'engine_cases_executed': 0}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('package_root', nargs='?', type=Path, default=Path(__file__).resolve().parent)
    parser.add_argument('--report', type=Path)
    parser.add_argument('--cases', type=Path)
    args = parser.parse_args(argv)
    root = args.package_root.resolve()
    audit = Audit()
    try:
        validate(audit, root, args.cases or root / 'data/mail_v14_acceptance_cases.json')
    except (KeyError, TypeError, ValueError, AttributeError) as exc:
        audit.check('invalid_schema_stopped_remaining_checks', False, f'{type(exc).__name__}: {exc}')
    report = audit.report()
    destination = args.report or root / 'MAIL_V1.4_VALIDATION.json'
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text(json.dumps(report, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f"Static {report['static_result']}: {report['passed_checks']}/{report['check_count']}; failures={report['failed_checks']}; pending={report['pending_completeness_checks']}; engine_executed=false")
    for row in audit.checks:
        if row['result'] == 'fail':
            print('FAIL ' + row['id'] + (': ' + str(row['detail']) if 'detail' in row else ''))
    print(str(destination.resolve()))
    return 0 if report['static_result'] == 'pass' else 1


if __name__ == '__main__':
    sys.exit(main())
