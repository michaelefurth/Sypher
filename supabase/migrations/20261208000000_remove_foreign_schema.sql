-- Repair: take out another application's schema, which was run against this project by
-- mistake on 2026-11-24 (from the SQL editor, outside the migrations), and put back Sypher's
-- admin check, which that script replaced.
--
-- What the script did, found by comparing the live database with these migrations:
--   * replaced public.is_admin() with a version that reads its own app_admins table, which
--     holds only a placeholder address; every Sypher admin check has failed since;
--   * added 70 tables and 133 functions in public (all 70 tables empty), a BEFORE DELETE
--     trigger on auth.users, and two broadcast policies on realtime.messages.
-- Nothing else of Sypher's was changed. Re-running Sypher's own migrations from the editor
-- left the other functions with Windows line endings only, which changes nothing.
--
-- Drops use "if exists" and never "cascade": on a database without these objects (local
-- tests, a fresh project) this only re-creates is_admin(); and if anything unexpected depended
-- on them, the migration would stop, and roll back, rather than take Sypher objects with it.

-- 1. Sypher's admin check: an admin profile, signed in with the second step
--    (as defined in 20261105000000_security_hardening.sql).
create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(auth.jwt() ->> 'aal', '') = 'aal2'
     and exists (select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;
revoke execute on function public.is_admin() from public, anon;
grant execute on function public.is_admin() to authenticated;

-- 2. The other application's trigger on sign-in accounts.
drop trigger if exists retain_anonymous_ai_spend on auth.users;

-- 3. Its realtime broadcast policies (Sypher does not use broadcast).
do $$
begin
  if to_regclass('realtime.messages') is not null then
    drop policy if exists broadcast_topic_receive on realtime.messages;
    drop policy if exists broadcast_topic_send on realtime.messages;
  end if;
end;
$$;

-- 4. Its one function that returns rows of one of its tables, which blocks dropping that table.
drop function if exists public.claim_app_events(text[], integer);

-- 5. Its tables, with their policies, triggers, indexes and realtime entries.
drop table if exists
  public.admin_audit,
  public.ai_spend_reservations,
  public.ai_usage,
  public.announce_channels,
  public.app_admins,
  public.app_events,
  public.bug_reports,
  public.calendar_event_player_state,
  public.calendar_events,
  public.campaign_members,
  public.campaign_player_state,
  public.campaign_removed_members,
  public.campaign_retired_join_codes,
  public.campaigns,
  public.character_player_state,
  public.characters,
  public.community_bans,
  public.creation_reports,
  public.creations,
  public.date_night_floors,
  public.date_night_host_picks,
  public.date_night_private_picks,
  public.date_night_xcards,
  public.discord_connections,
  public.dispatch_runs,
  public.dm_state,
  public.dungeon_player_state,
  public.dungeons,
  public.encounter_area_entry_claims,
  public.encounter_player_state,
  public.encounters,
  public.faction_player_state,
  public.factions,
  public.group_board_bans,
  public.group_host_blocks,
  public.group_listing_integrations,
  public.group_listing_private,
  public.group_listing_reports,
  public.group_listing_seats,
  public.group_listings,
  public.handout_player_state,
  public.handouts,
  public.join_rate_limits,
  public.location_player_state,
  public.locations,
  public.map_template_versions,
  public.map_templates,
  public.notification_log,
  public.notification_prefs,
  public.npc_player_state,
  public.npcs,
  public.player_profiles,
  public.player_requests,
  public.properties,
  public.property_player_state,
  public.public_profiles,
  public.quest_player_state,
  public.quests,
  public.rate_limits,
  public.record_versions,
  public.scene_player_state,
  public.scenes,
  public.session_log_player_state,
  public.session_logs,
  public.shared_campaigns,
  public.shared_characters,
  public.shared_creations,
  public.shared_tale_sealed_cards,
  public.table_xcards,
  public.user_ai_budgets;

-- 6. Its other functions.
drop function if exists
  public.admin_audit_append(text, jsonb),
  public.admin_find_users(text, integer),
  public.admin_search_community(text, uuid, boolean, integer, integer),
  public.admin_user_labels(uuid[]),
  public.admin_user_overview(uuid),
  public.app_admins_normalize_email(),
  public.authz_functions_marker(),
  public.bump_creation_report_count(),
  public.bump_group_listing_report_count(),
  public.bump_listing(uuid),
  public.campaign_members_removal_record(),
  public.campaign_members_storyteller_guard(),
  public.campaign_removed_members_lift(),
  public.campaigns_co_storyteller_guard(),
  public.campaigns_join_code_follows_shown(),
  public.campaigns_retire_join_code(),
  public.campaigns_retired_code_guard(),
  public.campaigns_shared_deck_off_row(),
  public.campaigns_shared_deck_seal(),
  public.campaigns_shared_tale_mode_kept(),
  public.can_access_record(text, uuid, uuid),
  public.can_write_record(text, uuid, uuid, jsonb),
  public.capture_map_template_version(),
  public.character_player_shape(),
  public.characters_campaign_attach_guard(),
  public.characters_player_shape_guard(),
  public.check_username_available(text),
  public.claim_area_entry(uuid, text),
  public.claim_character(uuid, uuid, uuid),
  public.claim_date_night_xcards(uuid),
  public.claim_seat(uuid, text),
  public.claim_seat_for_user(uuid, uuid, text),
  public.clip_display_name(),
  public.consume_join_rate_limit(text, integer, integer),
  public.creation_reports_rate_guard(),
  public.date_night_pick_touch(),
  public.date_night_romance_floor(uuid),
  public.delete_my_account(),
  public.discord_connection_refresh_badge(),
  public.display_account_read_only(),
  public.draw_shared_sealed_card(uuid),
  public.drop_seat(uuid),
  public.emit_app_event(text, uuid, uuid, uuid, jsonb),
  public.emit_listing_event(),
  public.emit_seat_event(),
  public.encounter_player_state_version_guard(),
  public.encounters_member_shape_guard(),
  public.encounters_replica_identity(),
  public.encounters_walk_record_owner_guard(),
  public.gen_join_code(),
  public.get_activation_timeline(timestamp with time zone),
  public.get_listing_join_code(uuid),
  public.get_public_profiles(uuid[]),
  public.get_shared_campaign(text),
  public.get_shared_character(text),
  public.group_board_ban_guard(),
  public.group_listing_bump_active(),
  public.group_listing_recount(),
  public.group_listing_reports_rate_guard(),
  public.group_listing_seat_touch(),
  public.group_listing_seats_rate_guard(),
  public.group_listings_active_cap_guard(),
  public.group_listings_moderation_col_guard(),
  public.group_listings_rate_guard(),
  public.is_campaign_co_storyteller(uuid),
  public.is_campaign_display(uuid, uuid),
  public.is_campaign_dm(uuid),
  public.is_campaign_member(uuid),
  public.is_campaign_owner(uuid),
  public.is_community_banned(uuid),
  public.is_confirmed_seat_holder(uuid),
  public.is_group_board_banned(uuid),
  public.is_group_listing_host(uuid),
  public.is_private_session_zero(uuid, text),
  public.is_shared_tale_storyteller(uuid),
  public.is_super_admin(),
  public.join_campaign(text, text, text),
  public.merge_profile_saved_searches(uuid, jsonb),
  public.migration_markers(),
  public.owns_record(text, uuid, uuid),
  public.player_requests_identity_guard(),
  public.player_state_parent_campaign(),
  public.rate_limit_hit(text, integer, integer),
  public.realtime_authz_ready(),
  public.realtime_topic_allowed(text, boolean),
  public.record_dispatch_run(text, boolean, jsonb),
  public.record_versions_stamp_author(),
  public.refresh_host_discord_verified(uuid),
  public.reserve_ai_spend(uuid, text, numeric, numeric, numeric),
  public.restore_record_version(text, uuid, integer, text),
  public.retain_anonymous_ai_spend(),
  public.rls_policies_with_bare_auth_calls(),
  public.rotate_campaign_join_code(uuid),
  public.save_calendar_event(uuid, uuid, jsonb, integer),
  public.save_creation(uuid, uuid, jsonb, integer),
  public.save_date_night_host_picks(uuid, jsonb),
  public.save_dm_state(uuid, text, text, jsonb, integer, boolean),
  public.save_dungeon(uuid, uuid, jsonb, integer),
  public.save_faction(uuid, uuid, jsonb, integer),
  public.save_group_listing(uuid, jsonb, integer),
  public.save_handout(uuid, uuid, jsonb, integer),
  public.save_location(uuid, uuid, jsonb, integer),
  public.save_map_template(uuid, uuid, jsonb, integer),
  public.save_npc(uuid, uuid, jsonb, integer),
  public.save_property(uuid, uuid, jsonb, integer),
  public.save_quest(uuid, uuid, jsonb, integer),
  public.save_record(text, uuid, uuid, jsonb, integer, text),
  public.save_scene(uuid, uuid, jsonb, integer),
  public.save_session_log(uuid, uuid, jsonb, integer),
  public.seal_shared_deck_cards(uuid, jsonb),
  public.send_date_night_xcard(uuid),
  public.send_table_xcard(uuid),
  public.set_app_admin(text, boolean),
  public.set_community_ban(uuid, boolean, text),
  public.set_creation_hidden(uuid, boolean, text),
  public.set_group_board_ban(uuid, boolean, text),
  public.set_host_block(uuid, boolean),
  public.set_listing_hidden(uuid, boolean, text),
  public.set_seat_reply(uuid, text),
  public.set_seat_status(uuid, text),
  public.set_updated_at(),
  public.set_username(text, text),
  public.shared_creation_content_hash(jsonb),
  public.shared_creations_admin_col_guard(),
  public.shared_creations_publish_guard(),
  public.shared_sealed_card_count(uuid),
  public.shared_tale_sealed_cards_cap(),
  public.shared_tale_session_zero(uuid),
  public.stamp_host_discord_verified(),
  public.sum_user_ai_cost(uuid, timestamp with time zone, timestamp with time zone),
  public.super_admin_email(),
  public.trim_record_versions();
