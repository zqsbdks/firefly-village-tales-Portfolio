#!/usr/bin/env python3
"""Validate the authored daily-mail handoff, never the game runtime.

Packaged usage: python validate_daily_mail.py [PACKAGE_ROOT]
Optional --report and --cases paths are useful when reviewing a read-only package.
Only Python's standard library is required. Exit 0 means static checks passed;
it does not mean the adapter, save migration, UI, or engine tests were executed.
"""
from __future__ import annotations

import argparse
from collections import Counter
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import sys


EXPECTED_KINDS = {
    "social": 56, "invitation": 56, "recipe": 11, "gift": 12,
    "commission_offer": 12, "commission_thanks": 12, "service_notice": 6,
}
CONDITION_OPS = {
    "adapter_ready", "npc_met", "hearts_at_least", "mail_not_delivered",
    "location_ready", "npc_available_window", "open_invites_below",
    "recipe_not_known", "recipe_page_not_owned_or_pending", "commission_offerable",
    "commission_reward_settled", "service_trigger", "normal_item_has_reachable_source",
    "commission_not_completed",
}
ACTION_TYPES = {
    "archive_mail", "propose_visit", "reschedule_visit", "decline_visit",
    "claim_attachment", "accept_commission", "defer_action", "decline_commission", "repurchase_recipe_copy",
}
PLACEHOLDERS = {"meeting_place", "meeting_window"}
MAP_FIELDS = ("map_id", "area_id", "display_name", "player_anchor", "npc_anchor", "path_id", "coordinates")


class Audit:
    def __init__(self):
        self.checks = []
        self.input_files = []
        self.counts = {}
        self.warnings = []

    def check(self, key, passed, detail=None):
        row = {"id": key, "result": "pass" if bool(passed) else "fail"}
        if detail is not None:
            row["detail"] = detail
        self.checks.append(row)
        return bool(passed)

    def read_json(self, path):
        try:
            raw = path.read_bytes()
            value = json.loads(raw.decode("utf-8-sig"))
            self.check("input." + path.name, isinstance(value, dict), "JSON root must be an object")
            self.input_files.append({"path": str(path.resolve()), "sha256": hashlib.sha256(raw).hexdigest()})
            return value if isinstance(value, dict) else {}
        except (OSError, UnicodeError, json.JSONDecodeError) as exc:
            self.check("input." + path.name, False, str(exc))
            return {}

    def array(self, obj, key, scope):
        value = obj.get(key)
        valid = isinstance(value, list) and all(isinstance(x, dict) for x in value)
        self.check(scope + "." + key + ".object_array", valid)
        return value if valid else []

    def report(self):
        failed = sum(x["result"] == "fail" for x in self.checks)
        return {
            "schema_version": "1.0.0",
            "generated_at_utc": datetime.now(timezone.utc).isoformat(),
            "validation_mode": "offline_static_data_only",
            "engine_executed": False,
            "runtime_acceptance_result": "needs_engine_execution",
            "static_result": "pass" if not failed else "fail",
            "check_count": len(self.checks),
            "passed_checks": len(self.checks) - failed,
            "failed_checks": failed,
            "counts": self.counts,
            "input_files": self.input_files,
            "warnings": self.warnings,
            "limits": [
                "Checks compare package data with its bundled identity/resource locks, not a live game installation.",
                "Existing-source paths and hashes are evidence snapshots; this script does not claim to re-open or execute them.",
                "Static success does not establish save atomicity, UI behavior, scheduling, map accessibility, or dialogue delivery.",
                "Engine acceptance cases are pending specifications, not simulated or completed engine tests.",
            ],
            "checks": self.checks,
        }


def positive_int(value):
    return type(value) is int and value > 0


def index_unique(audit, rows, field, scope):
    values = [r.get(field) for r in rows]
    valid = all(isinstance(v, str) and v for v in values)
    audit.check(scope + ".ids_nonempty", valid)
    audit.check(scope + ".ids_unique", valid and len(set(values)) == len(values))
    return {r[field]: r for r in rows if isinstance(r.get(field), str)}


def condition_list(audit, tree, scope, npc_id, indexes):
    valid = isinstance(tree, dict) and isinstance(tree.get("all"), list)
    audit.check(scope + ".conditions_shape", valid)
    rows = tree["all"] if valid else []
    for i, cond in enumerate(rows):
        key = f"{scope}.condition.{i}"
        if not audit.check(key + ".object", isinstance(cond, dict)):
            continue
        op = cond.get("op")
        audit.check(key + ".known_operator", op in CONDITION_OPS, op)
        required_fields = {
            "adapter_ready": ("capability",), "npc_met": ("npc_id",),
            "hearts_at_least": ("npc_id", "value"), "mail_not_delivered": ("mail_id",),
            "location_ready": ("binding_id",), "npc_available_window": ("npc_id",),
            "open_invites_below": ("value",), "recipe_not_known": ("recipe_id",),
            "recipe_page_not_owned_or_pending": ("recipe_id",),
            "commission_offerable": ("commission_id",), "commission_reward_settled": ("commission_id",),
            "service_trigger": ("trigger",), "normal_item_has_reachable_source": ("item_id",),
            "commission_not_completed": ("commission_id",),
        }
        audit.check(key + ".required_arguments", all(field in cond for field in required_fields.get(op, ())))
        if "npc_id" in cond:
            audit.check(key + ".sender_reference", cond["npc_id"] in indexes["npc"] and cond["npc_id"] == npc_id)
        for field, collection in (("mail_id", "mail"), ("binding_id", "location"), ("commission_id", "commission"), ("recipe_id", "recipe"), ("item_id", "item")):
            if field in cond:
                audit.check(key + "." + field, cond[field] in indexes[collection])
        if op == "adapter_ready":
            audit.check(key + ".capability", cond.get("capability") in {
                "mail.full_body_and_receipts", "mail.social_visit", "mail.item_attachment", "mail.ordinary_commission", "mail.recipe_copy_repurchase"})
        if op == "service_trigger":
            audit.check(key + ".trigger", cond.get("trigger") in indexes["trigger"])
        if op in {"hearts_at_least", "open_invites_below"}:
            audit.check(key + ".value", type(cond.get("value")) is int and cond["value"] >= 0)
    return rows


def has_condition(rows, op, **fields):
    return any(isinstance(r, dict) and r.get("op") == op and all(r.get(k) == v for k, v in fields.items()) for r in rows)


def validate(audit, root, cases_path):
    data = audit.read_json(root / "data" / "daily_mail_catalog.json")
    identity = audit.read_json(root / "data" / "daily_mail_identity_lock.json")
    resources = audit.read_json(root / "data" / "daily_mail_resource_lock.json")
    cases = audit.read_json(cases_path)
    people = audit.array(identity, "people", "identity")
    items = audit.array(resources, "items", "resources")
    recipes = audit.array(resources, "recipes", "resources")
    letters = audit.array(data, "letters", "catalog")
    invitations = audit.array(data, "invitations", "catalog")
    commissions = audit.array(data, "commissions", "catalog")
    locations = audit.array(data, "location_bindings", "catalog")
    recovery = audit.array(data, "recipe_recovery", "catalog")
    policy = data.get("policy", {})
    if not audit.check("policy.object", isinstance(policy, dict)):
        policy = {}
    triggers = data.get("service_triggers", {})
    if not audit.check("service_triggers.object", isinstance(triggers, dict)):
        triggers = {}
    indexes = {
        "npc": index_unique(audit, people, "id", "identity"),
        "item": index_unique(audit, items, "id", "items"),
        "recipe": index_unique(audit, recipes, "recipe_id", "recipes"),
        "mail": index_unique(audit, letters, "id", "letters"),
        "invitation": index_unique(audit, invitations, "id", "invitations"),
        "commission": index_unique(audit, commissions, "id", "commissions"),
        "location": index_unique(audit, locations, "id", "locations"),
        "recovery": index_unique(audit, recovery, "id", "recovery"),
        "trigger": triggers,
    }
    audit.check("identity.canonical_56", len(people) == identity.get("count") == 56)
    audit.check("identity.names_nonempty_unique", all(isinstance(x.get("name"), str) and x["name"] for x in people) and len({x.get("name") for x in people}) == 56)
    minor_ids = {x["id"] for x in people if x.get("life_stage") in {"儿童", "青少年"}}
    audit.check("identity.minor_count", len(minor_ids) == 6)
    audit.check("identity.marriage_candidates_adult", sum(x.get("marriage_candidate") is True for x in people) == 18 and not any(x.get("marriage_candidate") and x["id"] in minor_ids for x in people))
    counts = Counter(x.get("kind") for x in letters)
    audit.check("catalog.kind_counts", dict(counts) == EXPECTED_KINDS, dict(counts))
    audit.check("catalog.165_letters", len(letters) == 165)
    audit.check("catalog.56_invitations", len(invitations) == 56)
    audit.check("catalog.12_commissions", len(commissions) == 12)
    audit.check("catalog.56_unbound_locations", len(locations) == 56)
    audit.check("catalog.11_existing_recipes", len(recipes) == 11)
    all_ids = [x.get("id") for rows in (letters, invitations, commissions, locations, recovery) for x in rows]
    audit.check("catalog.definition_ids_globally_unique", len(set(all_ids)) == len(all_ids))
    audit.check("catalog.runtime_disabled", data.get("runtime_enabled") is False and policy.get("runtime_enabled") is False)
    for name, rows, prefix in (("letters", letters, "mail.daily."), ("invitations", invitations, "mailvisit."), ("commissions", commissions, "mailquest.daily."), ("locations", locations, "mail_location."), ("recovery", recovery, "mailcopy.")):
        audit.check(name + ".namespace", all(isinstance(x.get("id"), str) and x["id"].startswith(prefix) for x in rows))
    for npc_id in indexes["npc"]:
        audit.check(npc_id + ".one_social_one_invitation", all(sum(x.get("npc_id") == npc_id and x.get("kind") == k for x in letters) == 1 for k in ("social", "invitation")))
        audit.check(npc_id + ".one_visit_one_location", all(sum(x.get("npc_id") == npc_id for x in rows) == 1 for rows in (invitations, locations)))

    all_texts = []
    for mail in letters:
        mid = mail.get("id", "missing_mail_id")
        npc_id, kind = mail.get("npc_id"), mail.get("kind")
        npc = indexes["npc"].get(npc_id, {})
        audit.check(mid + ".sender", npc_id in indexes["npc"])
        body = mail.get("body")
        body_ok = isinstance(body, list) and len(body) in (2, 3) and all(isinstance(p, str) and p.strip() for p in body)
        audit.check(mid + ".body_paragraphs", body_ok)
        text = "\n".join(body) if body_ok else ""
        all_texts.append(text)
        # A first-name signature such as "纱穗" is still the locked person's
        # name. This does not create an alias or remap the canonical npc_id.
        signature = mail.get("signoff")
        signature_ok = isinstance(signature, str) and bool(signature.strip()) and bool(npc.get("name")) and (npc["name"] in signature or npc["name"].endswith(signature))
        audit.check(mid + ".subject_and_signature", isinstance(mail.get("subject"), str) and bool(mail["subject"].strip()) and signature_ok)
        found = set(re.findall(r"\{([^{}]*)\}", text))
        expected = PLACEHOLDERS if kind == "invitation" else set()
        residue = re.sub(r"\{(?:meeting_place|meeting_window)\}", "", text)
        audit.check(mid + ".placeholder_contract", found == expected and "{" not in residue and "}" not in residue)
        if kind in {"social", "invitation"}:
            length = len(re.findall(r"[\u3400-\u9fff]", text))
            audit.check(mid + ".authored_length_60_to_120_han", 60 <= length <= 120, length)
        audit.check(mid + ".runtime_disabled", mail.get("runtime_enabled") is False)
        audit.check(mid + ".explicit_read_delivery_no_effects", mail.get("on_read_effects") == [] and mail.get("on_delivery_effects") == [])
        audit.check(mid + ".original_story_wish_not_bound", "linked_wish_id" in mail and mail["linked_wish_id"] is None and "linked_event_id" in mail and mail["linked_event_id"] is None)
        audit.check(mid + ".once_per_save", mail.get("repeat") == "once_per_save" and mail.get("dedupe_key") == mid)
        audit.check(mid + ".neutral_relationship", mail.get("dating_or_marriage_required") is False)
        audit.check(mid + ".cohabitation_channel", mail.get("channel_policy") == "current_spouse_home_note_if_supported_else_mailbox")
        conditions = condition_list(audit, mail.get("conditions"), mid, npc_id, indexes)
        audit.check(mid + ".mandatory_delivery_guards", all((
            has_condition(conditions, "adapter_ready", capability="mail.full_body_and_receipts"),
            has_condition(conditions, "npc_met", npc_id=npc_id),
            has_condition(conditions, "hearts_at_least", npc_id=npc_id, value=mail.get("minimum_hearts")),
            has_condition(conditions, "mail_not_delivered", mail_id=mid),
        )))
        schedule = mail.get("schedule", {})
        audit.check(mid + ".persisted_game_clock_schedule", isinstance(schedule, dict) and schedule.get("delivery_clock") == "game_day_start" and schedule.get("rng") is None and schedule.get("qualification") == "current_state_recheck_at_queue_and_delivery" and type(schedule.get("delay_after_eligible_days")) is int and schedule["delay_after_eligible_days"] >= 1)
        attachments = audit.array(mail, "attachments", mid)
        attachment_index = index_unique(audit, attachments, "id", mid + ".attachments")
        actions = audit.array(mail, "actions", mid)
        index_unique(audit, actions, "id", mid + ".actions")
        for i, action in enumerate(actions):
            key = f"{mid}.action.{i}"
            audit.check(key + ".known_type", action.get("type") in ACTION_TYPES)
            required_reference = {
                "propose_visit": "invitation_id", "reschedule_visit": "invitation_id", "decline_visit": "invitation_id",
                "claim_attachment": "attachment_id", "accept_commission": "commission_id",
                "decline_commission": "commission_id", "repurchase_recipe_copy": "recovery_id",
            }.get(action.get("type"))
            audit.check(key + ".required_reference", required_reference is None or required_reference in action)
            for field, collection in (("invitation_id", "invitation"), ("commission_id", "commission")):
                if field in action:
                    target = indexes[collection].get(action[field], {})
                    audit.check(key + "." + field, bool(target) and target.get("npc_id") == npc_id)
                    audit.check(key + ".matches_letter_link", action[field] == mail.get("linked_" + field))
            if action.get("type") == "claim_attachment":
                audit.check(key + ".attachment_reference", action.get("attachment_id") in attachment_index)
            if action.get("type") == "repurchase_recipe_copy":
                target = indexes["recovery"].get(action.get("recovery_id"), {})
                audit.check(key + ".recovery_reference", bool(target) and kind == "recipe" and target.get("mail_id") == mid and target.get("recipe_id") == mail.get("recipe_id"))
        audit.check(mid + ".archive_available", any(a.get("type") == "archive_mail" for a in actions))
        if kind in {"social", "service_notice", "gift", "recipe"}:
            expected_actions = {"archive_mail"} | ({"claim_attachment"} if kind in {"gift", "recipe"} else set()) | ({"repurchase_recipe_copy"} if kind == "recipe" else set())
            audit.check(mid + ".actions_fit_letter_kind", {a.get("type") for a in actions} == expected_actions)
        for attachment in attachments:
            key = mid + ".attachment." + str(attachment.get("id"))
            audit.check(key + ".existing_item", attachment.get("item_id") in indexes["item"])
            audit.check(key + ".positive_integer_quantity", positive_int(attachment.get("quantity")))
            audit.check(key + ".explicit_claim_only", attachment.get("auto_claim_on_read") is False and attachment.get("runtime_enabled") is False and attachment.get("grant_type") == "inventory_item")
            audit.check(key + ".atomic_pending_contract", attachment.get("full_inventory_policy") == "keep_entire_attachment_pending" and attachment.get("claim_key_scope") == "save_id/mail_instance_id/attachment_id" and attachment.get("quality") == "normal")
            audit.check(key + ".claim_button", sum(a.get("type") == "claim_attachment" and a.get("attachment_id") == attachment.get("id") for a in actions) == 1)
        if kind == "recipe":
            recipe = indexes["recipe"].get(mail.get("recipe_id"), {})
            audit.check(mid + ".recipe_reference", bool(recipe))
            audit.check(mid + ".one_existing_recipe_page", len(attachments) == 1 and attachments[0].get("item_id") == recipe.get("recipe_item_id") and attachments[0].get("recipe_id") == recipe.get("recipe_id") and attachments[0].get("quantity") == 1)
            audit.check(mid + ".recipe_requirements_preserved", mail.get("recipe_requirements") == {"ingredients": recipe.get("ingredients"), "kitchen_id": recipe.get("kitchen_id"), "house_level": recipe.get("required_house_level")})
            audit.check(mid + ".recipe_source_preserved", recipe.get("current_acquisition", {}).get("preserve_existing_sources") is True and mail.get("source_acquisition") == recipe.get("current_acquisition", {}).get("status"))
            audit.check(mid + ".recipe_duplicate_guards", has_condition(conditions, "recipe_not_known", recipe_id=mail.get("recipe_id")) and has_condition(conditions, "recipe_page_not_owned_or_pending", recipe_id=mail.get("recipe_id")) and all(a.get("duplicate_recipe_policy") == "known_or_page_owned_no_duplicate_grant" for a in attachments))
            audit.check(mid + ".recipe_recovery_guard_and_button", has_condition(conditions, "adapter_ready", capability="mail.recipe_copy_repurchase") and sum(a.get("type") == "repurchase_recipe_copy" for a in actions) == 1)
        elif kind == "gift":
            audit.check(mid + ".single_small_gift", len(attachments) == 1 and attachments[0].get("recipe_id") is None)
        else:
            audit.check(mid + ".no_attachments", attachments == [])
        if kind == "invitation":
            visit = indexes["invitation"].get(mail.get("linked_invitation_id"), {})
            audit.check(mid + ".matching_visit", visit.get("mail_id") == mid and visit.get("npc_id") == npc_id and all(mail.get(a) == visit.get(b) for a, b in (("meeting_topic", "topic"), ("arrival_line", "arrival_line"), ("finish_line", "finish_line"))))
            audit.check(mid + ".visit_delivery_guards", has_condition(conditions, "adapter_ready", capability="mail.social_visit") and has_condition(conditions, "location_ready", binding_id=visit.get("location_binding_id")) and has_condition(conditions, "npc_available_window", npc_id=npc_id) and has_condition(conditions, "open_invites_below", value=3))
            audit.check(mid + ".visit_buttons", {a.get("type") for a in actions} == {"archive_mail", "propose_visit", "reschedule_visit", "decline_visit"})
        else:
            audit.check(mid + ".no_visit_text", all(mail.get(k) is None for k in ("meeting_topic", "arrival_line", "finish_line")))
        if kind in {"commission_offer", "commission_thanks"}:
            commission = indexes["commission"].get(mail.get("linked_commission_id"), {})
            target_field = "offer_mail_id" if kind == "commission_offer" else "thanks_mail_id"
            op = "commission_offerable" if kind == "commission_offer" else "commission_reward_settled"
            audit.check(mid + ".matching_commission", commission.get(target_field) == mid and commission.get("npc_id") == npc_id)
            audit.check(mid + ".commission_guard", has_condition(conditions, op, commission_id=commission.get("id")))
            expected_actions = {"archive_mail", "accept_commission", "defer_action", "decline_commission"} if kind == "commission_offer" else {"archive_mail"}
            audit.check(mid + ".commission_buttons", {a.get("type") for a in actions} == expected_actions)
        if kind == "service_notice":
            audit.check(mid + ".service_trigger", mail.get("service_trigger") in triggers and has_condition(conditions, "service_trigger", trigger=mail.get("service_trigger")))
    audit.check("letters.full_bodies_unique", len(set(all_texts)) == len(all_texts))
    audit.check("recipes.exactly_one_letter_each", Counter(x.get("recipe_id") for x in letters if x.get("kind") == "recipe") == Counter({k: 1 for k in indexes["recipe"]}))

    audit.check("recovery.11_one_per_recipe", len(recovery) == 11 and Counter(x.get("recipe_id") for x in recovery) == Counter({k: 1 for k in indexes["recipe"]}))
    audit.check("recovery.seven_existing_four_candidate_prices", Counter(x.get("price_status") for x in recovery) == {"existing_shop_price_snapshot": 7, "new_candidate_price_requires_balance_review": 4})
    expected_guards = {
        "letter_delivered", "initial_attachment_resolved", "recipe_unknown",
        "no_recipe_page_in_any_owned_storage_or_pending_mail_or_shipping",
        "repurchase_price_at_least_current_shipping_price", "inventory_has_capacity", "gold_sufficient",
    }
    for copy in recovery:
        key = copy.get("id", "missing_recovery_id")
        recipe = indexes["recipe"].get(copy.get("recipe_id"), {})
        mail = indexes["mail"].get(copy.get("mail_id"), {})
        audit.check(key + ".existing_recipe_item", bool(recipe) and copy.get("item_id") == recipe.get("recipe_item_id") and copy.get("item_id") in indexes["item"] and type(copy.get("quantity")) is int and copy["quantity"] == 1)
        audit.check(key + ".matching_original_recipe_letter", mail.get("kind") == "recipe" and mail.get("recipe_id") == copy.get("recipe_id") and sum(a.get("type") == "repurchase_recipe_copy" and a.get("recovery_id") == key for a in mail.get("actions", [])) == 1)
        price, floor = copy.get("price_gold"), copy.get("known_shipping_price_gold_snapshot")
        audit.check(key + ".price_floor_50", positive_int(price) and floor == 50 and price >= floor)
        acquisition = recipe.get("current_acquisition", {})
        if acquisition.get("status") == "existing_shop_source":
            audit.check(key + ".existing_shop_price_preserved", copy.get("price_status") == "existing_shop_price_snapshot" and price == acquisition.get("price_g"))
        else:
            audit.check(key + ".new_candidate_price_explicit", copy.get("price_status") == "new_candidate_price_requires_balance_review")
        audit.check(key + ".all_live_guards", isinstance(copy.get("guards"), list) and set(copy["guards"]) == expected_guards and len(copy["guards"]) == len(expected_guards))
        audit.check(key + ".atomic_idempotent_transaction", copy.get("transaction") == "currency_debit_and_one_recipe_page_credit_and_purchase_receipt_atomic" and copy.get("idempotency") == "unique_action_nonce_persisted_no_double_debit_or_credit")
        audit.check(key + ".no_new_map_or_relationship_gate", copy.get("location_required") is False and copy.get("friendship_recheck") is False and copy.get("sender_relation_recheck") is False)
        audit.check(key + ".runtime_disabled", copy.get("runtime_enabled") is False)
    audit.check("policy.recipe_loss_recovery_defined", policy.get("recipe_page_loss_policy") == "paid_repurchase_from_original_delivered_letter_when_unlearned_and_no_copy_owned_or_in_transit")

    for visit in invitations:
        key = visit.get("id", "missing_visit_id")
        location = indexes["location"].get(visit.get("location_binding_id"), {})
        audit.check(key + ".identity_location", visit.get("npc_id") in indexes["npc"] and location.get("npc_id") == visit.get("npc_id"))
        audit.check(key + ".neutral_conversation", visit.get("content_type") == "neutral_social_conversation" and visit.get("on_complete_effects") == [] and visit.get("normal_chat_slots_consumed") == 0 and visit.get("friendship_points") == 0 and visit.get("player_chosen_opinion_required") is False)
        audit.check(key + ".explicit_completion", visit.get("dialogue_sequence") == ["arrival_line", "finish_line"] and visit.get("completion") == "explicit_listen_choice_then_finish_line_acknowledged" and visit.get("player_choices") == [{"id": "listen", "label": "聊一会儿", "next": "finish_line"}, {"id": "leave", "label": "先去忙了", "next": "leave_without_completion"}])
        audit.check(key + ".minor_public_daytime_guard", visit.get("minor_daytime_public_required") is (visit.get("npc_id") in minor_ids))
        audit.check(key + ".candidate_no_forced_time", visit.get("duration_status") == "candidate_replaceable" and positive_int(visit.get("duration_candidate_game_minutes")) and visit.get("advance_time_automatically") is False)
        audit.check(key + ".reservation_and_retry", visit.get("reservation_status") == "offer_has_no_hold_accept_requires_atomic_schedule_reservation" and visit.get("repeat") == "one_completed_visit_per_save_reschedule_unlimited" and visit.get("deadline") is None)
        audit.check(key + ".runtime_disabled", visit.get("runtime_enabled") is False)
    for location in locations:
        key = location.get("id", "missing_location_id")
        audit.check(key + ".canonical_npc", location.get("npc_id") in indexes["npc"])
        audit.check(key + ".all_map_fields_explicitly_unbound", all(k in location and location[k] is None for k in MAP_FIELDS))
        audit.check(key + ".candidate_public_validated_later", location.get("status") == "candidate_replaceable_unbound" and location.get("is_public_required") is True and location.get("window_status") == "candidate_replaceable_not_final_schedule" and location.get("actual_schedule_and_path_validation_required") is True and location.get("forbid_festival_schedule_override") is True)
        window = location.get("candidate_window_minutes")
        valid_window = isinstance(window, list) and len(window) == 2 and all(type(x) is int for x in window) and 0 <= window[0] < window[1] <= 1440
        audit.check(key + ".window_order", valid_window)
        if location.get("npc_id") in minor_ids:
            audit.check(key + ".minor_daytime", valid_window and 600 <= window[0] < window[1] <= 960)
    for commission in commissions:
        key = commission.get("id", "missing_commission_id")
        npc_id = commission.get("npc_id")
        audit.check(key + ".canonical_npc_location", npc_id in indexes["npc"] and indexes["location"].get(commission.get("delivery_location_binding_id"), {}).get("npc_id") == npc_id)
        objective = commission.get("objective", {})
        audit.check(key + ".exact_normal_item_objective", objective.get("type") == "deliver_item" and objective.get("item_id") in indexes["item"] and positive_int(objective.get("quantity")) and objective.get("quality_policy") == "normal_only" and objective.get("consume") is True and objective.get("partial_delivery") is False and objective.get("substitutions") == [])
        reward = commission.get("reward", {})
        audit.check(key + ".single_gold_reward", positive_int(reward.get("gold")) and reward.get("friendship_points") == 0 and reward.get("items") == [] and reward.get("balance_status") == "candidate_requires_playtest")
        audit.check(key + ".separate_from_original_wish_events", commission.get("origin") == "new_ordinary_commission_not_odd_heart_wish" and "heart_gate_effect" in commission and commission["heart_gate_effect"] is None and "event_effect" in commission and commission["event_effect"] is None)
        audit.check(key + ".explicit_accept_cancel_retry", commission.get("accepted_source") == "explicit_button_only" and commission.get("allow_cancel") is True and commission.get("reaccept_same_id") is True and commission.get("repeat") == "once_per_save" and commission.get("deadline") is None)
        audit.check(key + ".atomic_settlement", commission.get("settlement") == "atomic_exact_item_consumption_plus_gold_plus_completed_receipt" and commission.get("reward_key") == "commission_reward/" + key)
        audit.check(key + ".busy_and_item_ownership", commission.get("delivery_while_sender_busy") == "disable_and_offer_reschedule_no_deadline" and commission.get("item_ownership") == "player_selected_inventory_only_no_auto_chest_withdrawal" and commission.get("max_active_policy") == "shared_ordinary_commission_cap_3_requires_host_adapter")
        audit.check(key + ".runtime_disabled", commission.get("runtime_enabled") is False)
        rows = condition_list(audit, commission.get("eligibility"), key, npc_id, indexes)
        audit.check(key + ".availability_guards", has_condition(rows, "npc_met", npc_id=npc_id) and has_condition(rows, "location_ready", binding_id=commission.get("delivery_location_binding_id")) and has_condition(rows, "normal_item_has_reachable_source", item_id=objective.get("item_id")) and has_condition(rows, "commission_not_completed", commission_id=key))

    expected_states = {
        "delivery_state": ["queued", "delivered", "suppressed"], "read_state": ["unread", "read"],
        "archive_state": ["in_inbox", "archived"], "attachment_state": ["pending", "claimed", "satisfied_elsewhere"],
        "invitation_state": ["offered", "scheduled", "needs_reschedule", "in_conversation", "completed", "declined"],
        "commission_state": ["available", "active", "completed", "cancelled"],
    }
    for field, expected in expected_states.items():
        audit.check("policy." + field, policy.get(field) == expected)
    audit.check("policy.read_has_no_gameplay_effect", policy.get("read_effects") == {"accept_task": False, "learn_recipe": False, "complete_story": False, "set_choice_flags": False, "friendship": 0, "consume_daily_chat": False, "auto_take_items": False})
    audit.check("policy.delivery_limits", policy.get("daily_delivery_limit") == 2 and policy.get("per_sender_per_day") == 1 and policy.get("sender_nonurgent_cooldown_days") == 7 and policy.get("max_outstanding_unresolved_social_invitations") == 3)
    audit.check("policy.priority_complete", policy.get("priority_order") == ["service_notice", "commission_thanks", "recipe", "commission_offer", "gift", "social", "invitation"])
    audit.check("policy.fail_closed", policy.get("unknown_condition") == "not_eligible_with_diagnostic_never_relax_hard_gate")
    audit.check("policy.claim_atomic_and_archive_retained", policy.get("atomic_claim") == "one_whole_attachment_per_transaction; inventory_delta_and_claim_receipt_commit_together" and policy.get("mail_deletion") == "archive_only; unclaimed_attachments_accessible_in_archive")
    audit.check("policy.recipe_learning_existing_action", policy.get("recipe_learning") == "claim_existing_recipe_item_then_existing_learn_recipe_action; cookware_does_not_gate_learning" and policy.get("recipe_source_preservation") == "all_existing_shop_and_basic_recipe_paths_preserved")
    audit.check("policy.channel_single_receipt", policy.get("channel_policy") == {"spouse": "home_note_if_adapter_ready_else_mailbox_same_neutral_text", "dedupe": "one_receipt_across_channels", "cohabitation": "married_same_day_on_farm"})
    old = policy.get("old_save", {})
    audit.check("policy.old_save_no_inferred_rewards", old.get("persist_baseline_day") is True and old.get("keep_existing_letter_read_log") is True and old.get("map_legacy_npc_display_names_automatically") is False and old.get("old_event_or_wish_thanks") == "never_infer_or_backfill_from_hearts" and old.get("newplayer_welcome") == "suppress_for_existing_saves" and old.get("unknown_reward_history") == "quarantine_reward_claim_until_explicit_mapping_no_assumed_completion")
    audit.check("policy.no_annual_receipt_reset", policy.get("repeat_policy") == "all_165_once_per_save; year_changes_do_not_reset_receipts; no_unwritten_year_variants")
    for trigger_id, trigger in triggers.items():
        audit.check("trigger." + trigger_id + ".once_sender_met", isinstance(trigger, dict) and trigger.get("once") is True and isinstance(trigger.get("all"), list) and "sender_met" in trigger["all"])
        audit.check("trigger." + trigger_id + ".one_letter", sum(x.get("service_trigger") == trigger_id for x in letters) == 1)
    audit.check("trigger.newgame_not_migration", "genuinely_new_game" in triggers.get("welcome", {}).get("all", []) and "existing_save_migrated" in triggers.get("migration_tip", {}).get("all", []))
    coverage = data.get("coverage", {})
    audit.check("coverage.matches_computed_catalog", coverage.get("letter_count") == len(letters) and coverage.get("npc_count") == len(people) and coverage.get("kinds") == dict(counts) and coverage.get("each_npc_social_and_invitation") is True)
    audit.check("coverage.unwritten_scope_explicit", all(coverage.get(k) == 0 for k in ("ordinary_romance_variants_written", "original_story_specific_daily_mails_written", "original_wish_specific_daily_mails_written")))

    transitions = data.get("state_transitions", {})
    audit.check("transitions.object", isinstance(transitions, dict))
    state_fields = {"delivery": "delivery_state", "reading": "read_state", "attachment": "attachment_state", "invitation": "invitation_state", "commission": "commission_state"}
    for group, field in state_fields.items():
        rows = audit.array(transitions, group, "transitions")
        states = set(policy.get(field, [])) | ({"absent"} if group == "delivery" else set())
        event_keys = []
        for i, row in enumerate(rows):
            key = f"transitions.{group}.{i}"
            audit.check(key + ".known_states", row.get("from") in states and row.get("to") in states)
            audit.check(key + ".explicit_trigger_effects", isinstance(row.get("on"), str) and bool(row["on"]) and isinstance(row.get("effects"), list) and all(isinstance(x, str) for x in row["effects"]))
            event_keys.append((row.get("from"), row.get("on")))
        audit.check("transitions." + group + ".unique_source_trigger", len(set(event_keys)) == len(event_keys))
    audit.check("transitions.read_only_timestamp", transitions.get("reading") == [{"from": "unread", "on": "open_letter", "to": "read", "effects": ["read_timestamp_only"]}, {"from": "read", "on": "open_letter", "to": "read", "effects": []}])
    audit.check("transitions.full_bag_stays_pending", any(x.get("from") == "pending" and x.get("on") == "claim_with_full_bag" and x.get("to") == "pending" and x.get("effects") == ["show_make_space_message"] for x in transitions.get("attachment", [])))
    audit.check("transitions.completed_commission_no_second_reward", any(x.get("from") == "completed" and x.get("on") == "repeat_deliver_or_read_thanks" and x.get("to") == "completed" and x.get("effects") == [] for x in transitions.get("commission", [])))
    ui = data.get("ui_text", {})
    audit.check("ui.nonempty_texts", isinstance(ui, dict) and bool(ui) and all(isinstance(v, str) and v.strip() for v in ui.values()))
    expected_ui_tokens = {"recipe_repurchase_confirm": {"recipe_name", "price_gold"}, "commission_deliver_confirm": {"item_name", "quantity", "gold"}}
    for key, value in ui.items():
        found = set(re.findall(r"\{([^{}]*)\}", value))
        audit.check("ui." + key + ".tokens", found == expected_ui_tokens.get(key, set()))

    engine_cases = audit.array(cases, "cases", "acceptance")
    index_unique(audit, engine_cases, "id", "acceptance")
    audit.check("acceptance.20_to_30_cases", 20 <= len(engine_cases) <= 30)
    for case in engine_cases:
        key = "acceptance." + str(case.get("id"))
        audit.check(key + ".unexecuted", case.get("status") == "needs_engine_execution" and case.get("engine_executed") is False)
        audit.check(key + ".actionable_case", all(isinstance(case.get(k), list) and case[k] and all(isinstance(s, str) and s.strip() for s in case[k]) for k in ("preconditions", "steps", "expected")) and isinstance(case.get("title"), str) and bool(case["title"].strip()))
    audit.counts.update({"letters": len(letters), "npc": len(people), "letter_kinds": dict(counts), "invitations": len(invitations), "commissions": len(commissions), "unbound_location_bindings": len(locations), "recipe_letters": counts.get("recipe", 0), "recipe_attachment_quantity": sum(a.get("quantity", 0) for x in letters if x.get("kind") == "recipe" for a in x.get("attachments", []) if type(a.get("quantity")) is int), "recipe_recovery_entries": len(recovery), "recipe_recovery_existing_prices": sum(x.get("price_status") == "existing_shop_price_snapshot" for x in recovery), "recipe_recovery_candidate_prices": sum(x.get("price_status") == "new_candidate_price_requires_balance_review" for x in recovery), "engine_acceptance_cases": len(engine_cases), "engine_cases_executed": 0})
    audit.warnings.append("Invitation props and staging, map bindings, path checks, and actual NPC schedules still need host-game implementation and review.")
    if policy.get("recipe_page_loss_policy") == "pending_final_audit_do_not_enable_recipe_delivery_until_resolved":
        audit.warnings.append("Recipe-page loss recovery is still explicitly unresolved; recipe delivery must remain disabled.")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("package_root", nargs="?", type=Path, default=Path(__file__).resolve().parent)
    parser.add_argument("--report", type=Path, help="Override report destination; default PACKAGE_ROOT/DAILY_MAIL_VALIDATION.json")
    parser.add_argument("--cases", type=Path, help="Override pending engine cases; default PACKAGE_ROOT/data/mail_acceptance_cases.json")
    args = parser.parse_args(argv)
    root = args.package_root.resolve()
    report_path = args.report or root / "DAILY_MAIL_VALIDATION.json"
    audit = Audit()
    try:
        validate(audit, root, args.cases or root / "data" / "mail_acceptance_cases.json")
    except (KeyError, TypeError, ValueError, AttributeError) as exc:
        audit.check("validation.invalid_schema_prevents_further_checks", False, f"{type(exc).__name__}: {exc}")
    report = audit.report()
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Static {report['static_result']}: {report['passed_checks']}/{report['check_count']} checks; engine executed: false")
    for failure in (x for x in audit.checks if x["result"] == "fail"):
        print("FAIL " + failure["id"] + (": " + str(failure["detail"]) if "detail" in failure else ""))
    print(str(report_path.resolve()))
    return 1 if report["failed_checks"] else 0


if __name__ == "__main__":
    sys.exit(main())
