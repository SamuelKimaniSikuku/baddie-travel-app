-- Launch fixes: preserve existing records, remove sample plans from live discovery,
-- close unused privileged RPCs, and save a profile + travel plan atomically.

-- Only a trip's creator may add members. Knowing an ID is not an invitation.
ALTER POLICY "Users add trip members" ON public.trip_members
  TO authenticated
  WITH CHECK (EXISTS (
    SELECT 1 FROM public.trips t
    WHERE t.id = trip_id AND t.created_by = (SELECT auth.uid())
  ));

-- Profiles belong to the signed-in community, not the anonymous API.
ALTER POLICY "Profiles are viewable by everyone" ON public.profiles
  TO authenticated USING (true);

CREATE OR REPLACE FUNCTION public.update_online_status(user_uuid uuid, is_online boolean)
RETURNS void LANGUAGE plpgsql SECURITY INVOKER SET search_path = '' AS $$
BEGIN
  IF auth.uid() IS NULL OR auth.uid() <> user_uuid THEN
    RAISE EXCEPTION 'Not authorized' USING ERRCODE = '42501';
  END IF;
  UPDATE public.profiles SET online = is_online, last_seen = now() WHERE id = auth.uid();
END;
$$;
REVOKE ALL ON FUNCTION public.update_online_status(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_online_status(uuid, boolean) TO authenticated;

-- These legacy RPCs are not used by this app and bypass table policies.
-- Keep administrative/maintenance access, but remove their public API access.
DO $$
DECLARE f record;
BEGIN
  FOR f IN SELECT p.oid::regprocedure AS signature, p.proname, p.prorettype
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.proname IN (
      'calc_compatibility','get_matches_with_profiles','get_trip_budget_summary',
      'get_expense_balances','reset_daily_super_likes','block_disposable_email',
      'check_mutual_match','handle_new_message','handle_new_swipe','handle_new_user',
      'handle_verification_status','protect_profile_reputation_fields',
      'update_conversation_timestamp','handle_profile_update','name_is_clean','enforce_clean_name',
      'is_admin','is_trip_member'
    )
  LOOP
    EXECUTE format('ALTER FUNCTION %s SET search_path = public, pg_temp', f.signature);
    IF f.proname NOT IN ('name_is_clean','enforce_clean_name','handle_profile_update') THEN
      EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon', f.signature);
    END IF;
    IF f.proname IN ('calc_compatibility','get_matches_with_profiles','get_trip_budget_summary','get_expense_balances','reset_daily_super_likes')
       OR f.prorettype = 'trigger'::regtype THEN
      EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM authenticated', f.signature);
      EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO service_role', f.signature);
    ELSIF f.proname IN ('is_admin','is_trip_member') THEN
      EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', f.signature);
    END IF;
  END LOOP;
END;
$$;

-- Do not advertise synthetic members as real travelers. This is reversible;
-- no accounts or profile content are deleted.
UPDATE public.destinations d SET is_active = false
FROM auth.users u WHERE u.id = d.user_id AND u.email LIKE '%@seed.baddie.app';

CREATE OR REPLACE FUNCTION public.save_travel_profile(
  profile_data jsonb, travel_destination text, travel_start date, travel_end date
) RETURNS void LANGUAGE plpgsql SECURITY INVOKER SET search_path = '' AS $$
DECLARE viewer uuid := auth.uid();
BEGIN
  IF viewer IS NULL THEN RAISE EXCEPTION 'Sign in to save your profile' USING ERRCODE = '42501'; END IF;
  IF length(trim(coalesce(profile_data->>'name',''))) < 1 THEN RAISE EXCEPTION 'Enter your name'; END IF;
  IF trim(coalesce(travel_destination,'')) <> '' THEN
    IF travel_start IS NULL OR travel_end IS NULL OR travel_end < travel_start OR travel_end < current_date THEN
      RAISE EXCEPTION 'Choose valid travel dates';
    END IF;
  ELSIF travel_start IS NOT NULL OR travel_end IS NOT NULL THEN
    RAISE EXCEPTION 'Add a destination for these dates';
  END IF;

  -- A profile row lock serializes simultaneous saves from multiple tabs.
  PERFORM 1 FROM public.profiles WHERE id = viewer FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Profile not found'; END IF;
  UPDATE public.profiles SET
    name = trim(profile_data->>'name'), bio = profile_data->>'bio', city = profile_data->>'city',
    avatar = profile_data->>'avatar', vibe = profile_data->>'vibe', budget = profile_data->>'budget',
    interests = ARRAY(SELECT jsonb_array_elements_text(profile_data->'interests')),
    updated_at = now()
  WHERE id = viewer;

  UPDATE public.destinations SET is_active = false WHERE user_id = viewer AND is_active;
  IF trim(coalesce(travel_destination,'')) <> '' THEN
    INSERT INTO public.destinations(user_id, destination, start_date, end_date, is_active)
    VALUES (viewer, trim(travel_destination), travel_start, travel_end, true);
  END IF;
END;
$$;
REVOKE ALL ON FUNCTION public.save_travel_profile(jsonb,text,date,date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.save_travel_profile(jsonb,text,date,date) TO authenticated;
