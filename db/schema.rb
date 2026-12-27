# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_27_100100) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_trgm"

  create_table "accounts_announcement_dismissals", force: :cascade do |t|
    t.bigint "announcement_id", null: false
    t.bigint "player_id", null: false
    t.datetime "created_at", null: false
    t.index ["announcement_id", "player_id"], name: "index_accounts_announcement_dismissals_uniqueness", unique: true
    t.index ["player_id"], name: "index_accounts_announcement_dismissals_on_player_id"
  end

  create_table "accounts_announcements", force: :cascade do |t|
    t.string "token", null: false
    t.text "message_fr", null: false
    t.text "message_en", null: false
    t.boolean "shown", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["shown"], name: "index_accounts_announcements_one_shown", unique: true, where: "shown"
    t.index ["token"], name: "index_accounts_announcements_on_token", unique: true
    t.check_constraint "char_length(message_fr) >= 1 AND char_length(message_fr) <= 280 AND char_length(message_en) >= 1 AND char_length(message_en) <= 280", name: "accounts_announcements_message_length_check"
  end

  create_table "accounts_credit_donors", force: :cascade do |t|
    t.string "token", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((name)::text)", name: "index_accounts_credit_donors_on_lower_name", unique: true
    t.index ["token"], name: "index_accounts_credit_donors_on_token", unique: true
    t.check_constraint "char_length(name::text) >= 1 AND char_length(name::text) <= 60", name: "accounts_credit_donors_name_length_check"
  end

  create_table "accounts_data_exports", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.text "file", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id"], name: "index_accounts_data_exports_on_player_id", unique: true
  end

  create_table "accounts_exceptional_communications", force: :cascade do |t|
    t.string "token", null: false
    t.text "text_fr", null: false
    t.text "text_en", null: false
    t.date "starts_on"
    t.date "ends_on"
    t.integer "repeat_every_days"
    t.integer "repeat_for_days"
    t.date "repeat_until"
    t.datetime "published_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "generated", default: false, null: false
    t.string "event"
    t.datetime "dismissed_at"
    t.index ["event"], name: "index_accounts_exceptional_communications_on_event", unique: true, where: "(event IS NOT NULL)"
    t.index ["token"], name: "index_accounts_exceptional_communications_on_token", unique: true
    t.check_constraint "(repeat_every_days IS NULL) = (repeat_for_days IS NULL)", name: "accounts_exceptional_communications_repeat_pair_check"
    t.check_constraint "char_length(text_fr) >= 1 AND char_length(text_fr) <= 280 AND char_length(text_en) >= 1 AND char_length(text_en) <= 280", name: "accounts_exceptional_communications_text_length_check"
    t.check_constraint "ends_on IS NULL OR starts_on IS NULL OR ends_on >= starts_on", name: "accounts_exceptional_communications_ends_after_start_check"
    t.check_constraint "repeat_every_days IS NULL OR starts_on IS NOT NULL AND ends_on IS NULL AND repeat_every_days <= 3650", name: "accounts_exceptional_communications_repeat_schedule_check"
    t.check_constraint "repeat_for_days IS NULL OR repeat_for_days >= 1 AND repeat_for_days <= repeat_every_days", name: "accounts_exceptional_communications_repeat_span_check"
  end

  create_table "accounts_feedbacks", force: :cascade do |t|
    t.string "token", null: false
    t.bigint "player_id", null: false
    t.string "feature", null: false
    t.text "message", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["feature", "created_at"], name: "index_accounts_feedbacks_on_feature_and_created_at"
    t.index ["player_id"], name: "index_accounts_feedbacks_on_player_id"
    t.index ["token"], name: "index_accounts_feedbacks_on_token", unique: true
    t.check_constraint "char_length(message) >= 1 AND char_length(message) <= 1000", name: "accounts_feedbacks_message_length_check"
  end

  create_table "accounts_identities", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "provider", null: false
    t.string "uid", null: false
    t.string "email_hash"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "clerk_user_id"
    t.index ["clerk_user_id"], name: "index_accounts_identities_on_clerk_user_id"
    t.index ["email_hash"], name: "index_accounts_identities_on_email_hash"
    t.index ["player_id"], name: "index_accounts_identities_on_player_id"
    t.index ["provider", "uid"], name: "index_accounts_identities_on_provider_and_uid", unique: true
    t.check_constraint "provider::text ~ '^(steam|apple|discord|google|email)$'::text", name: "accounts_identities_provider_check"
  end

  create_table "accounts_moderation_actions", force: :cascade do |t|
    t.string "kind", null: false
    t.bigint "player_id", null: false
    t.bigint "staff_id", null: false
    t.text "reason"
    t.datetime "created_at", null: false
    t.index ["created_at"], name: "index_accounts_moderation_actions_on_created_at"
    t.index ["player_id", "created_at"], name: "index_accounts_moderation_actions_on_player_id_and_created_at"
    t.index ["staff_id"], name: "index_accounts_moderation_actions_on_staff_id"
    t.check_constraint "kind::text = 'ban'::text OR kind::text = 'unban'::text OR kind::text = 'dismissal'::text OR kind::text = 'erasure'::text", name: "accounts_moderation_actions_kind_values_check"
    t.check_constraint "reason IS NULL OR char_length(reason) <= 500", name: "accounts_moderation_actions_reason_length_check"
    t.check_constraint "reason IS NULL OR kind::text = 'ban'::text", name: "accounts_moderation_actions_reason_kind_check"
  end

  create_table "accounts_players", force: :cascade do |t|
    t.string "steam_id"
    t.string "token", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "role", default: "player", null: false
    t.datetime "banned_at"
    t.string "persona_name"
    t.boolean "reduced_motion"
    t.string "visibility", default: "public", null: false
    t.datetime "last_seen_at"
    t.datetime "deleted_at"
    t.uuid "stream_key", default: -> { "gen_random_uuid()" }, null: false
    t.datetime "last_exported_at"
    t.boolean "welcome_pending", default: false, null: false
    t.boolean "steam_library_sync", default: true, null: false
    t.datetime "reachable_until"
    t.bigint "bot_of_id"
    t.boolean "rarity_aura", default: true, null: false
    t.string "menu_theme"
    t.string "folded_notes", default: [], null: false, array: true
    t.index ["bot_of_id"], name: "index_accounts_players_one_bot_per_player", unique: true, where: "(bot_of_id IS NOT NULL)"
    t.index ["steam_id"], name: "index_accounts_players_on_steam_id", unique: true
    t.index ["stream_key"], name: "index_accounts_players_on_stream_key", unique: true
    t.index ["token"], name: "index_accounts_players_on_token", unique: true
    t.check_constraint "deleted_at IS NULL OR steam_id IS NULL", name: "accounts_players_deleted_no_steam_id_check"
    t.check_constraint "persona_name IS NULL OR char_length(persona_name::text) <= 512", name: "accounts_players_persona_name_length_check"
    t.check_constraint "role::text = 'player'::text OR role::text = 'moderator'::text OR role::text = 'administrator'::text", name: "accounts_players_role_check"
    t.check_constraint "visibility::text = 'public'::text OR visibility::text = 'friends_only'::text OR visibility::text = 'private'::text", name: "accounts_players_visibility_check"
  end

  create_table "accounts_presences", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "token", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_accounts_presences_on_expires_at"
    t.index ["player_id", "expires_at"], name: "index_accounts_presences_on_player_id_and_expires_at"
    t.index ["token"], name: "index_accounts_presences_on_token", unique: true
  end

  create_table "accounts_push_devices", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "platform", null: false
    t.string "token", null: false
    t.string "locale", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id"], name: "index_accounts_push_devices_on_player_id"
    t.index ["token"], name: "index_accounts_push_devices_on_token", unique: true
    t.check_constraint "char_length(token::text) <= 4096", name: "accounts_push_devices_token_length_check"
    t.check_constraint "platform::text ~ '^(apple|google)$'::text", name: "accounts_push_devices_platform_check"
  end

  create_table "accounts_release_note_reads", force: :cascade do |t|
    t.bigint "release_note_id", null: false
    t.bigint "player_id", null: false
    t.datetime "created_at", null: false
    t.index ["player_id"], name: "index_accounts_release_note_reads_on_player_id"
    t.index ["release_note_id", "player_id"], name: "index_accounts_release_note_reads_uniqueness", unique: true
  end

  create_table "accounts_release_notes", force: :cascade do |t|
    t.string "token", null: false
    t.string "version", null: false
    t.string "state", default: "draft", null: false
    t.string "title_fr", default: "", null: false
    t.string "title_en", default: "", null: false
    t.text "body_fr", default: "", null: false
    t.text "body_en", default: "", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["token"], name: "index_accounts_release_notes_on_token", unique: true
    t.index ["version"], name: "index_accounts_release_notes_on_version", unique: true
    t.check_constraint "char_length(title_fr::text) <= 80 AND char_length(title_en::text) <= 80 AND char_length(body_fr) <= 1500 AND char_length(body_en) <= 1500", name: "accounts_release_notes_length_check"
    t.check_constraint "state::text = 'preparing'::text OR state::text = 'draft'::text OR state::text = 'ready'::text OR state::text = 'quiet'::text OR state::text = 'skipped'::text", name: "accounts_release_notes_state_check"
    t.check_constraint "version::text ~ '^v[0-9]+\\.[0-9]+\\.[0-9]+$'::text", name: "accounts_release_notes_version_check"
  end

  create_table "accounts_reports", force: :cascade do |t|
    t.bigint "reporter_id", null: false
    t.bigint "reported_id", null: false
    t.string "reason", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "handled_at"
    t.string "subject_kind", limit: 20, default: "profile", null: false
    t.string "subject_token", limit: 24
    t.string "subject_text", limit: 1000
    t.index ["reported_id"], name: "index_accounts_reports_on_reported_id"
    t.index ["reporter_id", "created_at"], name: "index_accounts_reports_on_reporter_id_and_created_at"
    t.index ["reporter_id", "reported_id"], name: "index_accounts_reports_on_reporter_and_reported_profile", unique: true, where: "((subject_kind)::text = 'profile'::text)"
    t.index ["reporter_id", "subject_kind", "subject_token"], name: "index_accounts_reports_on_reporter_and_subject", unique: true, where: "(subject_token IS NOT NULL)"
    t.check_constraint "reason::text = 'inappropriate_name'::text OR reason::text = 'cheating'::text OR reason::text = 'harassment'::text OR reason::text = 'other'::text", name: "accounts_reports_reason_check"
    t.check_constraint "subject_kind::text = 'profile'::text OR subject_kind::text = 'squad_name'::text OR subject_kind::text = 'trade_message'::text OR subject_kind::text = 'custom_set_name'::text", name: "accounts_reports_subject_kind_check"
  end

  create_table "accounts_spent_sign_in_tickets", force: :cascade do |t|
    t.string "nonce", null: false
    t.datetime "expires_at", null: false
    t.index ["expires_at"], name: "index_accounts_spent_sign_in_tickets_on_expires_at"
    t.index ["nonce"], name: "index_accounts_spent_sign_in_tickets_on_nonce", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "catalog_card_seasons", force: :cascade do |t|
    t.bigint "card_id", null: false
    t.bigint "season_id", null: false
    t.float "prestige_score", null: false
    t.decimal "rating", precision: 5, scale: 2, null: false
    t.integer "rarity", limit: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "number"
    t.integer "prestige_score_version", limit: 2
    t.integer "review_count"
    t.string "main_theme"
    t.integer "duel_attack"
    t.integer "duel_defence"
    t.index ["card_id", "season_id"], name: "index_catalog_card_seasons_on_card_id_and_season_id", unique: true
    t.index ["season_id", "number"], name: "index_catalog_card_seasons_on_season_id_and_number", unique: true
    t.index ["season_id"], name: "index_catalog_card_seasons_on_season_id"
    t.check_constraint "(duel_attack IS NULL) = (duel_defence IS NULL) AND (duel_attack IS NULL OR review_count IS NOT NULL)", name: "catalog_card_seasons_duel_values_with_review_count"
    t.check_constraint "duel_attack >= 1 AND duel_attack <= 10", name: "catalog_card_seasons_duel_attack_range"
    t.check_constraint "duel_defence >= 1 AND duel_defence <= 5", name: "catalog_card_seasons_duel_defence_range"
    t.check_constraint "number > 0", name: "catalog_card_seasons_number_check"
    t.check_constraint "rarity >= 1 AND rarity <= 5", name: "catalog_card_seasons_rarity_check"
    t.check_constraint "rarity IS NULL OR number IS NOT NULL", name: "catalog_card_seasons_rarity_requires_number_check"
    t.check_constraint "rating >= 0::numeric AND rating <= 100::numeric", name: "catalog_card_seasons_rating_check"
    t.check_constraint "review_count IS NULL OR review_count >= 1", name: "catalog_card_seasons_review_count_check"
  end

  create_table "catalog_card_texts", force: :cascade do |t|
    t.bigint "card_id", null: false
    t.string "locale", null: false
    t.string "title", null: false
    t.text "short_description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.virtual "title_key", type: :string, as: "btrim(regexp_replace(translate(lower((title)::text), 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ''’‘ʼ´`™®©.'::text, 'aaaaaaceeeeiiiinooooouuuuyy'::text), '[^[:alnum:]]+'::text, ' '::text, 'g'::text))", stored: true
    t.index ["card_id", "locale"], name: "index_catalog_card_texts_on_card_id_and_locale", unique: true
    t.check_constraint "locale::text = 'en'::text OR locale::text = 'fr'::text", name: "catalog_card_texts_locale_check"
  end

  create_table "catalog_cards", force: :cascade do |t|
    t.string "source_key", null: false
    t.string "slug", null: false
    t.date "release_date", null: false
    t.string "image_url", null: false
    t.string "store_url", null: false
    t.string "publisher"
    t.string "genres", default: [], null: false, array: true
    t.string "tags", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "developers", default: [], null: false, array: true
    t.string "franchises", default: [], null: false, array: true
    t.index ["slug"], name: "index_catalog_cards_on_slug", unique: true
    t.index ["source_key"], name: "index_catalog_cards_on_source_key", unique: true
  end

  create_table "catalog_pixel_steps", force: :cascade do |t|
    t.bigint "card_season_id", null: false
    t.integer "render_version", limit: 2, null: false
    t.integer "step", limit: 2, null: false
    t.string "token", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_season_id", "render_version", "step"], name: "idx_on_card_season_id_render_version_step_e8fc0dabbe", unique: true
    t.index ["token"], name: "index_catalog_pixel_steps_on_token", unique: true
    t.check_constraint "step >= 1 AND step <= 9", name: "catalog_pixel_steps_step_check"
  end

  create_table "catalog_roadmap_milestones", force: :cascade do |t|
    t.string "token", null: false
    t.string "wording_fr", null: false
    t.string "wording_en", null: false
    t.string "status", default: "to_come", null: false
    t.boolean "shown", default: false, null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["token"], name: "index_catalog_roadmap_milestones_on_token", unique: true
    t.check_constraint "status::text = 'done'::text OR status::text = 'in_progress'::text OR status::text = 'to_come'::text", name: "catalog_roadmap_milestones_status_check"
  end

  create_table "catalog_roadmap_stories", force: :cascade do |t|
    t.string "token", null: false
    t.bigint "milestone_id", null: false
    t.string "wording_fr", null: false
    t.string "wording_en", null: false
    t.string "status", default: "to_come", null: false
    t.boolean "shown", default: true, null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["milestone_id"], name: "index_catalog_roadmap_stories_on_milestone_id"
    t.index ["token"], name: "index_catalog_roadmap_stories_on_token", unique: true
    t.check_constraint "status::text = 'done'::text OR status::text = 'in_progress'::text OR status::text = 'to_come'::text", name: "catalog_roadmap_stories_status_check"
  end

  create_table "catalog_seasons", force: :cascade do |t|
    t.integer "number", null: false
    t.string "status", default: "draft", null: false
    t.datetime "published_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "name_en"
    t.string "name_fr"
    t.index "(true)", name: "index_catalog_seasons_one_draft", unique: true, where: "((status)::text = 'draft'::text)"
    t.index ["number"], name: "index_catalog_seasons_on_number", unique: true
    t.check_constraint "status::text = 'draft'::text OR status::text = 'published'::text", name: "catalog_seasons_status_check"
  end

  create_table "catalog_set_memberships", force: :cascade do |t|
    t.bigint "set_id", null: false
    t.bigint "card_season_id", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_season_id"], name: "index_catalog_set_memberships_on_card_season_id"
    t.index ["set_id", "card_season_id"], name: "index_catalog_set_memberships_on_set_id_and_card_season_id", unique: true
  end

  create_table "catalog_set_tiers", force: :cascade do |t|
    t.bigint "set_id", null: false
    t.string "tier", null: false
    t.integer "required", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["set_id", "tier"], name: "index_catalog_set_tiers_on_set_id_and_tier", unique: true
    t.check_constraint "required > 0", name: "catalog_set_tiers_required_check"
    t.check_constraint "tier::text = 'bronze'::text OR tier::text = 'silver'::text OR tier::text = 'gold'::text OR tier::text = 'novice'::text OR tier::text = 'apprentice'::text OR tier::text = 'adept'::text OR tier::text = 'expert'::text OR tier::text = 'master'::text OR tier::text = 'complete'::text", name: "catalog_set_tiers_tier_check"
  end

  create_table "catalog_sets", force: :cascade do |t|
    t.bigint "season_id", null: false
    t.string "kind", null: false
    t.string "key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "params", default: {}, null: false
    t.index ["season_id", "kind", "key"], name: "index_catalog_sets_on_season_id_and_kind_and_key", unique: true
    t.check_constraint "kind::text = 'theme'::text OR kind::text = 'franchise'::text OR kind::text = 'studio'::text OR kind::text = 'hall_of_fame'::text OR kind::text = 'ufo'::text", name: "catalog_sets_kind_check"
  end

  create_table "catalog_share_images", force: :cascade do |t|
    t.bigint "card_season_id", null: false
    t.string "locale", null: false
    t.string "token", null: false
    t.string "fingerprint", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_season_id", "locale"], name: "index_catalog_share_images_on_card_season_id_and_locale", unique: true
    t.index ["token"], name: "index_catalog_share_images_on_token", unique: true
    t.check_constraint "locale::text = 'en'::text OR locale::text = 'fr'::text", name: "catalog_share_images_locale_check"
  end

  create_table "catalog_staged_card_seasons", force: :cascade do |t|
    t.string "batch_token", null: false
    t.bigint "card_id", null: false
    t.float "prestige_score", null: false
    t.integer "prestige_score_version", limit: 2
    t.decimal "rating", precision: 5, scale: 2, null: false
    t.integer "review_count"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_token", "card_id"], name: "index_catalog_staged_card_seasons_on_batch_token_and_card_id", unique: true
    t.index ["card_id"], name: "index_catalog_staged_card_seasons_on_card_id"
    t.check_constraint "rating >= 0::numeric AND rating <= 100::numeric", name: "catalog_staged_card_seasons_rating_check"
    t.check_constraint "review_count IS NULL OR review_count >= 1", name: "catalog_staged_card_seasons_review_count_check"
  end

  create_table "catalog_tag_classifications", force: :cascade do |t|
    t.string "tag_key", null: false
    t.bigint "theme_id"
    t.boolean "not_a_theme", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tag_key"], name: "index_catalog_tag_classifications_on_tag_key", unique: true
    t.index ["theme_id"], name: "index_catalog_tag_classifications_on_theme_id"
    t.check_constraint "(theme_id IS NULL) = not_a_theme", name: "catalog_tag_classifications_one_state_check"
  end

  create_table "catalog_themes", force: :cascade do |t|
    t.string "token", null: false
    t.string "key", null: false
    t.string "name_en", null: false
    t.string "name_fr", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_catalog_themes_on_key", unique: true
    t.index ["token"], name: "index_catalog_themes_on_token", unique: true
  end

  create_table "catalog_unusable_pixel_covers", force: :cascade do |t|
    t.bigint "card_season_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_season_id"], name: "index_catalog_unusable_pixel_covers_on_card_season_id", unique: true
  end

  create_table "event_store_events", force: :cascade do |t|
    t.uuid "event_id", null: false
    t.string "event_type", null: false
    t.jsonb "metadata"
    t.jsonb "data", null: false
    t.datetime "created_at", null: false
    t.datetime "valid_at"
    t.index "COALESCE(valid_at, created_at)", name: "index_event_store_events_on_as_of"
    t.index ["created_at"], name: "index_event_store_events_on_created_at"
    t.index ["event_id"], name: "index_event_store_events_on_event_id", unique: true
    t.index ["event_type"], name: "index_event_store_events_on_event_type"
    t.index ["valid_at"], name: "index_event_store_events_on_valid_at"
  end

  create_table "event_store_events_in_streams", force: :cascade do |t|
    t.string "stream", null: false
    t.integer "position"
    t.uuid "event_id", null: false
    t.datetime "created_at", null: false
    t.index ["created_at"], name: "index_event_store_events_in_streams_on_created_at"
    t.index ["event_id"], name: "index_event_store_events_in_streams_on_event_id"
    t.index ["stream", "event_id"], name: "index_event_store_events_in_streams_on_stream_and_event_id", unique: true
    t.index ["stream", "id"], name: "index_event_store_events_in_streams_on_stream_and_id"
    t.index ["stream", "position"], name: "index_event_store_events_in_streams_on_stream_and_position", unique: true
  end

  create_table "game_achievement_unlocks", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "achievement", null: false
    t.datetime "unlocked_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "claimed_at"
    t.index ["player_id", "achievement"], name: "index_game_achievement_unlocks_on_player_id_and_achievement", unique: true
  end

  create_table "game_arena_decks", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "token", null: false
    t.string "name", null: false
    t.bigint "card_ids", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "player_id, lower((name)::text)", name: "index_game_arena_decks_on_player_id_and_lower_name", unique: true
    t.index ["token"], name: "index_game_arena_decks_on_token", unique: true
    t.check_constraint "cardinality(card_ids) <= 15 AND array_position(card_ids, NULL::bigint) IS NULL", name: "game_arena_decks_card_ids_check"
    t.check_constraint "char_length(name::text) >= 1 AND char_length(name::text) <= 24", name: "game_arena_decks_name_check"
  end

  create_table "game_arena_ratings", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.integer "season", limit: 2, null: false
    t.integer "rating", default: 1200, null: false
    t.integer "wins", default: 0, null: false
    t.integer "losses", default: 0, null: false
    t.integer "draws", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id", "season"], name: "index_game_arena_ratings_on_player_id_and_season", unique: true
    t.index ["season", "rating"], name: "index_game_arena_ratings_on_season_and_rating"
    t.check_constraint "season >= 1", name: "game_arena_ratings_season_check"
    t.check_constraint "wins >= 0 AND losses >= 0 AND draws >= 0", name: "game_arena_ratings_tally_check"
  end

  create_table "game_avatar_choices", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.uuid "event_id", null: false
    t.string "avatar"
    t.datetime "created_at", null: false
    t.index ["event_id"], name: "index_game_avatar_choices_on_event_id", unique: true
    t.index ["player_id"], name: "index_game_avatar_choices_on_player_id"
  end

  create_table "game_bell_reads", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "key", null: false
    t.datetime "read_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id", "key"], name: "index_game_bell_reads_on_player_id_and_key", unique: true
    t.index ["player_id", "read_at"], name: "index_game_bell_reads_on_player_id_and_read_at"
  end

  create_table "game_capacity_slots", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "kind", null: false
    t.integer "bought", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id", "kind"], name: "index_game_capacity_slots_on_player_id_and_kind", unique: true
    t.check_constraint "bought >= 1 AND bought <= 5 AND (kind::text <> 'deck'::text OR bought <= 2)", name: "game_capacity_slots_bought_check"
    t.check_constraint "kind::text ~ '^(goal|custom_set|deck|sale)$'::text", name: "game_capacity_slots_kind_v2_check"
  end

  create_table "game_card_back_unlocks", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "back", null: false
    t.datetime "unlocked_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id", "back"], name: "index_game_card_back_unlocks_on_player_id_and_back", unique: true
  end

  create_table "game_conversation_reads", force: :cascade do |t|
    t.bigint "conversation_id", null: false
    t.bigint "player_id", null: false
    t.bigint "last_read_message_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id", "player_id"], name: "index_game_conversation_reads_on_conversation_and_player", unique: true
    t.index ["player_id"], name: "index_game_conversation_reads_on_player_id"
  end

  create_table "game_conversations", force: :cascade do |t|
    t.string "token", limit: 24, null: false
    t.string "kind", limit: 10, null: false
    t.bigint "trade_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["token"], name: "index_game_conversations_on_token", unique: true
    t.index ["trade_id"], name: "index_game_conversations_on_trade_id", unique: true
    t.check_constraint "kind::text <> 'trade'::text OR trade_id IS NOT NULL", name: "game_conversations_trade_check"
    t.check_constraint "kind::text = 'trade'::text", name: "game_conversations_kind_check"
  end

  create_table "game_custom_set_follows", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "custom_set_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["custom_set_id"], name: "index_game_custom_set_follows_on_custom_set_id"
    t.index ["player_id", "custom_set_id"], name: "index_game_custom_set_follows_on_player_id_and_custom_set_id", unique: true
  end

  create_table "game_custom_set_games", force: :cascade do |t|
    t.bigint "custom_set_id", null: false
    t.bigint "card_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_id"], name: "index_game_custom_set_games_on_card_id"
    t.index ["custom_set_id", "card_id"], name: "index_game_custom_set_games_on_custom_set_id_and_card_id", unique: true
  end

  create_table "game_custom_sets", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "token", null: false
    t.string "kind", null: false
    t.string "name"
    t.datetime "synced_at"
    t.datetime "library_private_since"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "shared_at"
    t.string "refused_name"
    t.index "player_id, lower((name)::text)", name: "index_game_custom_sets_on_player_id_and_lower_name", unique: true, where: "((kind)::text = 'custom'::text)"
    t.index ["player_id"], name: "index_game_custom_sets_on_player_id"
    t.index ["player_id"], name: "index_game_custom_sets_one_library_per_player", unique: true, where: "((kind)::text = 'steam_library'::text)"
    t.index ["token"], name: "index_game_custom_sets_on_token", unique: true
    t.check_constraint "kind::text <> 'custom'::text OR name IS NOT NULL AND char_length(name::text) >= 1 AND char_length(name::text) <= 40", name: "game_custom_sets_name_check"
    t.check_constraint "kind::text <> 'custom'::text OR synced_at IS NULL AND library_private_since IS NULL", name: "game_custom_sets_sync_check"
    t.check_constraint "kind::text = 'custom'::text OR kind::text = 'steam_library'::text", name: "game_custom_sets_kind_check"
    t.check_constraint "kind::text = 'custom'::text OR shared_at IS NULL AND refused_name IS NULL", name: "game_custom_sets_sharing_check"
  end

  create_table "game_daily_bonus_claims", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.date "day", null: false
    t.bigint "pack_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["pack_id"], name: "index_game_daily_bonus_claims_on_pack_id"
    t.index ["player_id", "day"], name: "index_game_daily_bonus_claims_on_player_id_and_day", unique: true
  end

  create_table "game_daily_pixel_plays", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "puzzle_id", null: false
    t.bigint "card_season_ids", default: [], null: false, array: true
    t.datetime "found_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "capsule_pack_id"
    t.jsonb "capsule_odds"
    t.index ["capsule_pack_id"], name: "index_game_daily_pixel_plays_on_capsule_pack_id", unique: true, where: "(capsule_pack_id IS NOT NULL)"
    t.index ["player_id", "puzzle_id"], name: "index_game_daily_pixel_plays_on_player_id_and_puzzle_id", unique: true
    t.index ["puzzle_id"], name: "index_game_daily_pixel_plays_on_puzzle_id"
    t.check_constraint "cardinality(card_season_ids) <= 5", name: "game_daily_pixel_plays_attempts_check"
  end

  create_table "game_daily_pixels", force: :cascade do |t|
    t.date "puzzle_date", null: false
    t.bigint "season_id", null: false
    t.bigint "card_season_id", null: false
    t.integer "lap", null: false
    t.string "token", null: false
    t.datetime "drawn_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["puzzle_date"], name: "index_game_daily_pixels_on_puzzle_date", unique: true
    t.index ["season_id", "lap", "card_season_id"], name: "idx_on_season_id_lap_card_season_id_a53f4ad72b", unique: true
    t.index ["season_id"], name: "index_game_daily_pixels_on_season_id"
    t.index ["token"], name: "index_game_daily_pixels_on_token", unique: true
    t.check_constraint "lap >= 1", name: "game_daily_pixels_lap_check"
  end

  create_table "game_deck_cards", force: :cascade do |t|
    t.bigint "deck_id", null: false
    t.bigint "card_season_id", null: false
    t.bigint "card_id", null: false
    t.integer "slot", limit: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_season_id"], name: "index_game_deck_cards_on_card_season_id"
    t.index ["deck_id", "card_id"], name: "index_game_deck_cards_on_deck_id_and_card_id", unique: true
    t.index ["deck_id", "slot"], name: "index_game_deck_cards_on_deck_id_and_slot", unique: true
    t.check_constraint "slot >= 1 AND slot <= 12", name: "game_deck_cards_slot_check"
  end

  create_table "game_decks", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "token", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "recipe"
    t.datetime "edited_at"
    t.index "player_id, lower((name)::text)", name: "index_game_decks_on_player_id_and_lower_name", unique: true
    t.index ["token"], name: "index_game_decks_on_token", unique: true
    t.check_constraint "char_length(name::text) >= 1 AND char_length(name::text) <= 24", name: "game_decks_name_check"
    t.check_constraint "recipe IS NULL OR recipe::text = 'stars'::text OR recipe::text = 'cults'::text OR recipe::text = 'balanced'::text", name: "game_decks_recipe_check"
  end

  create_table "game_duel_notices", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "duel_id", null: false
    t.string "kind", null: false
    t.datetime "noticed_at", null: false
    t.index ["player_id", "duel_id"], name: "index_game_duel_notices_on_player_id_and_duel_id", unique: true
    t.check_constraint "kind::text ~ '^(received|your_turn|your_shot|reminder|to_launch|lapsed|finished)$'::text", name: "game_duel_notices_kind_v3_check"
  end

  create_table "game_duel_placements", force: :cascade do |t|
    t.bigint "duel_id", null: false
    t.integer "turn", limit: 2, null: false
    t.string "role", null: false
    t.integer "position", limit: 2, null: false
    t.integer "card_index", limit: 2
    t.integer "lane", limit: 2
    t.datetime "created_at", null: false
    t.index ["duel_id", "turn", "role", "position"], name: "idx_on_duel_id_turn_role_position_9e2259425d", unique: true
    t.check_constraint "(card_index IS NULL) = (lane IS NULL) AND (card_index IS NOT NULL OR \"position\" = 1)", name: "game_duel_placements_no_card_check"
    t.check_constraint "\"position\" >= 1 AND \"position\" <= 5", name: "game_duel_placements_position_check"
    t.check_constraint "card_index IS NULL OR card_index >= 0 AND card_index <= 14", name: "game_duel_placements_card_index_check"
    t.check_constraint "lane IS NULL OR lane >= 1 AND lane <= 5", name: "game_duel_placements_lane_check"
    t.check_constraint "role::text = 'challenger'::text OR role::text = 'opponent'::text", name: "game_duel_placements_role_check"
    t.check_constraint "turn >= 1 AND turn <= 200", name: "game_duel_placements_turn_check"
  end

  create_table "game_duel_rounds", force: :cascade do |t|
    t.bigint "duel_id", null: false
    t.integer "number", limit: 2, null: false
    t.string "caller", null: false
    t.bigint "caller_card_season_id", null: false
    t.bigint "answer_card_season_id"
    t.string "stat", null: false
    t.string "direction", null: false
    t.jsonb "caller_value"
    t.jsonb "answer_value"
    t.boolean "caller_automatic", default: false, null: false
    t.boolean "answer_automatic", default: false, null: false
    t.string "winner"
    t.boolean "decided_on_value", default: false, null: false
    t.datetime "called_at", null: false
    t.datetime "answered_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["duel_id", "number"], name: "index_game_duel_rounds_on_duel_id_and_number", unique: true
    t.check_constraint "(answered_at IS NULL) = (answer_card_season_id IS NULL)", name: "game_duel_rounds_answer_check"
    t.check_constraint "answered_at IS NOT NULL OR winner IS NULL", name: "game_duel_rounds_winner_answered_check"
    t.check_constraint "caller::text = 'challenger'::text OR caller::text = 'opponent'::text", name: "game_duel_rounds_caller_check"
    t.check_constraint "direction::text = 'high'::text OR direction::text = 'low'::text", name: "game_duel_rounds_direction_check"
    t.check_constraint "number >= 1 AND number <= 10", name: "game_duel_rounds_number_check"
    t.check_constraint "stat::text = 'popularity'::text OR stat::text = 'rating'::text OR stat::text = 'release'::text OR stat::text = 'discovery'::text OR stat::text = 'circulation'::text", name: "game_duel_rounds_stat_check"
    t.check_constraint "winner::text = 'challenger'::text OR winner::text = 'opponent'::text", name: "game_duel_rounds_winner_check"
  end

  create_table "game_duel_seats", force: :cascade do |t|
    t.bigint "duel_id", null: false
    t.string "role", null: false
    t.bigint "player_id"
    t.string "deck_token"
    t.uuid "stream_key", default: -> { "gen_random_uuid()" }, null: false
    t.datetime "present_until"
    t.string "status", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "mode", default: "live", null: false
    t.integer "seen_move_number", default: 0, null: false
    t.boolean "seum_ready", default: false, null: false
    t.boolean "away_noted", default: false, null: false
    t.integer "seen_turn", limit: 2, default: 0, null: false
    t.integer "clock_restarted_turn", limit: 2
    t.string "recipe"
    t.integer "rating_before"
    t.integer "rating_after"
    t.index ["duel_id", "role"], name: "index_game_duel_seats_on_duel_id_and_role", unique: true
    t.index ["player_id"], name: "index_game_duel_seats_on_player_id"
    t.index ["player_id"], name: "index_game_duel_seats_on_player_id_invited_live", unique: true, where: "(((status)::text = 'invited'::text) AND ((mode)::text = 'live'::text))"
    t.index ["player_id"], name: "index_game_duel_seats_on_player_id_seated_live", unique: true, where: "(((status)::text = 'seated'::text) AND ((mode)::text = 'live'::text))"
    t.index ["player_id"], name: "index_game_duel_seats_on_player_id_seated_practice", unique: true, where: "(((status)::text = 'seated'::text) AND ((mode)::text = 'practice'::text))"
    t.index ["stream_key"], name: "index_game_duel_seats_on_stream_key", unique: true
    t.check_constraint "clock_restarted_turn IS NULL OR clock_restarted_turn >= 1 AND clock_restarted_turn <= 200", name: "game_duel_seats_clock_restarted_turn_check"
    t.check_constraint "mode::text = 'live'::text OR mode::text = 'deferred'::text OR mode::text = 'practice'::text", name: "game_duel_seats_mode_check"
    t.check_constraint "player_id IS NOT NULL OR status::text = 'left'::text", name: "game_duel_seats_player_check"
    t.check_constraint "recipe IS NULL OR recipe::text = 'stars'::text OR recipe::text = 'cults'::text OR recipe::text = 'balanced'::text", name: "game_duel_seats_recipe_check"
    t.check_constraint "role::text = 'challenger'::text OR role::text = 'opponent'::text", name: "game_duel_seats_role_check"
    t.check_constraint "role::text = 'opponent'::text OR status::text <> 'invited'::text", name: "game_duel_seats_invited_check"
    t.check_constraint "seen_turn >= 0 AND seen_turn <= 200", name: "game_duel_seats_seen_turn_check"
    t.check_constraint "status::text = 'invited'::text OR status::text = 'seated'::text OR status::text = 'left'::text", name: "game_duel_seats_status_check"
  end

  create_table "game_duel_seum", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "opponent_id", null: false
    t.bigint "held_by_id"
    t.integer "notches", limit: 2, default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["held_by_id"], name: "index_game_duel_seum_on_held_by_id"
    t.index ["opponent_id"], name: "index_game_duel_seum_on_opponent_id"
    t.index ["player_id", "opponent_id"], name: "index_game_duel_seum_on_player_id_and_opponent_id", unique: true
    t.check_constraint "notches >= 0 AND notches <= 3", name: "game_duel_seum_notches_check"
    t.check_constraint "player_id <> opponent_id", name: "game_duel_seum_pair_check"
  end

  create_table "game_duel_shots", force: :cascade do |t|
    t.bigint "duel_id", null: false
    t.integer "number", limit: 2, null: false
    t.string "shooter", null: false
    t.integer "card_index", limit: 2
    t.integer "target_index", limit: 2
    t.integer "attack", limit: 2
    t.integer "defence", limit: 2
    t.boolean "seum", default: false, null: false
    t.integer "roll", limit: 2
    t.boolean "hit"
    t.integer "damage", limit: 2
    t.integer "riposte", limit: 2
    t.integer "challenger_life_after", limit: 2, null: false
    t.integer "opponent_life_after", limit: 2, null: false
    t.boolean "passed", default: false, null: false
    t.string "token"
    t.datetime "created_at", null: false
    t.index ["duel_id", "number"], name: "index_game_duel_shots_on_duel_id_and_number", unique: true
    t.index ["duel_id", "token"], name: "index_game_duel_shots_on_duel_id_and_token", unique: true, where: "(token IS NOT NULL)"
    t.check_constraint "(roll IS NULL) = (target_index IS NULL) AND (roll IS NULL) = (defence IS NULL)", name: "game_duel_shots_target_check"
    t.check_constraint "NOT passed OR card_index IS NULL AND target_index IS NULL AND attack IS NULL AND defence IS NULL AND NOT seum AND roll IS NULL AND hit IS NULL AND damage IS NULL AND riposte IS NULL", name: "game_duel_shots_pass_check"
    t.check_constraint "number >= 1 AND challenger_life_after >= 0 AND opponent_life_after >= 0", name: "game_duel_shots_counts_check"
    t.check_constraint "passed OR card_index IS NOT NULL AND attack IS NOT NULL AND hit IS NOT NULL AND damage IS NOT NULL AND riposte IS NOT NULL", name: "game_duel_shots_shot_check"
    t.check_constraint "shooter::text = 'challenger'::text OR shooter::text = 'opponent'::text", name: "game_duel_shots_shooter_check"
  end

  create_table "game_duel_stakes", force: :cascade do |t|
    t.bigint "duel_id", null: false
    t.string "side", null: false
    t.bigint "card_season_id", null: false
    t.integer "quantity", null: false
    t.datetime "reserved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_season_id"], name: "index_game_duel_stakes_on_card_season_id"
    t.index ["duel_id", "side", "card_season_id"], name: "index_game_duel_stakes_on_duel_id_and_side_and_card_season_id", unique: true
    t.check_constraint "quantity > 0", name: "game_duel_stakes_quantity_check"
    t.check_constraint "side::text = 'challenger'::text OR side::text = 'opponent'::text", name: "game_duel_stakes_side_check"
  end

  create_table "game_duels", force: :cascade do |t|
    t.string "token", null: false
    t.string "state", default: "challenged", null: false
    t.jsonb "challenger_cards"
    t.jsonb "opponent_cards"
    t.bigint "challenger_draw_order", array: true
    t.bigint "opponent_draw_order", array: true
    t.string "first_caller"
    t.integer "move_number", default: 0, null: false
    t.datetime "move_deadline_at"
    t.integer "challenger_score", limit: 2, default: 0, null: false
    t.integer "opponent_score", limit: 2, default: 0, null: false
    t.decimal "challenger_margin", precision: 5, scale: 1, default: "0.0", null: false
    t.decimal "opponent_margin", precision: 5, scale: 1, default: "0.0", null: false
    t.string "result"
    t.string "capsule"
    t.datetime "started_at"
    t.datetime "ended_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "practice", default: false, null: false
    t.string "forfeited_by"
    t.string "bot_archetype"
    t.integer "rules_version", default: 1, null: false
    t.string "mode", default: "live", null: false
    t.integer "shot_days", limit: 2
    t.integer "challenger_life", limit: 2
    t.integer "opponent_life", limit: 2
    t.string "shooter"
    t.string "ending"
    t.bigint "trade_id"
    t.string "trade_revision"
    t.integer "clock_restarted_move"
    t.integer "revealed_turns", limit: 2, default: 0, null: false
    t.integer "turn_days", limit: 2
    t.integer "challenger_cards_out", limit: 2, default: 0, null: false
    t.integer "opponent_cards_out", limit: 2, default: 0, null: false
    t.bigint "squad_war_id"
    t.datetime "rated_at"
    t.boolean "guided", default: false, null: false
    t.index ["move_deadline_at"], name: "index_game_duels_on_open_move_deadline_at", where: "(((state)::text = 'challenged'::text) OR ((state)::text = 'accepted'::text) OR ((state)::text = 'active'::text))"
    t.index ["squad_war_id"], name: "index_game_duels_on_squad_war_id", where: "(squad_war_id IS NOT NULL)"
    t.index ["token"], name: "index_game_duels_on_token", unique: true
    t.index ["trade_id"], name: "index_game_duels_on_trade_id", where: "(trade_id IS NOT NULL)"
    t.check_constraint "(rules_version = 4 OR challenger_score >= 0 AND opponent_score >= 0) AND (rules_version <> 1 OR challenger_score <= 10 AND opponent_score <= 10 AND (challenger_score + opponent_score) <= 10)", name: "game_duels_scores_by_rules_check"
    t.check_constraint "(state::text = 'challenged'::text OR state::text = 'accepted'::text OR state::text = 'active'::text) = (ended_at IS NULL)", name: "game_duels_ended_check"
    t.check_constraint "(state::text = 'finished'::text) = (result IS NOT NULL)", name: "game_duels_finished_check"
    t.check_constraint "NOT rules_version = 1 OR ending IS NULL", name: "game_duels_version_1_ending_check"
    t.check_constraint "NOT rules_version = 1 OR state::text = 'cancelled'::text OR (state::text = 'active'::text OR state::text = 'finished'::text) = (started_at IS NOT NULL AND first_caller IS NOT NULL AND challenger_cards IS NOT NULL AND opponent_cards IS NOT NULL AND challenger_draw_order IS NOT NULL AND opponent_draw_order IS NOT NULL)", name: "game_duels_started_v1_check"
    t.check_constraint "NOT rules_version = 2 OR state::text <> 'refused'::text AND (ending IS NOT NULL) = (state::text = 'finished'::text) AND (ending IS NULL OR ending::text = 'ko'::text OR ending::text = 'own_riposte_ko'::text OR ending::text = 'life'::text OR ending::text = 'absence'::text OR ending::text = 'removed'::text) AND forfeited_by IS NULL", name: "game_duels_version_2_row_check"
    t.check_constraint "NOT rules_version = 2 OR state::text = 'cancelled'::text OR (state::text = 'active'::text OR state::text = 'finished'::text) = (started_at IS NOT NULL AND first_caller IS NOT NULL)", name: "game_duels_started_v2_check"
    t.check_constraint "bot_archetype IS NULL OR bot_archetype::text = 'coverage'::text OR bot_archetype::text = 'popularity'::text OR bot_archetype::text = 'rating'::text OR bot_archetype::text = 'release'::text OR bot_archetype::text = 'discovery'::text OR bot_archetype::text = 'circulation'::text OR bot_archetype::text = 'two_stats'::text OR bot_archetype::text = 'trumps'::text OR bot_archetype::text = 'random'::text", name: "game_duels_bot_archetype_check"
    t.check_constraint "capsule IS NULL OR state::text = 'finished'::text", name: "game_duels_capsule_finished_check"
    t.check_constraint "capsule::text = 'granted'::text OR capsule::text = 'automatic_move'::text OR capsule::text = 'already_won_today'::text", name: "game_duels_capsule_check"
    t.check_constraint "challenger_margin >= 0::numeric AND opponent_margin >= 0::numeric", name: "game_duels_margins_check"
    t.check_constraint "first_caller::text = 'challenger'::text OR first_caller::text = 'opponent'::text", name: "game_duels_first_caller_check"
    t.check_constraint "forfeited_by IS NULL OR state::text = 'finished'::text AND (forfeited_by::text = 'challenger'::text OR forfeited_by::text = 'opponent'::text)", name: "game_duels_forfeited_by_check"
    t.check_constraint "mode::text = 'live'::text OR mode::text = 'deferred'::text OR mode::text = 'practice'::text", name: "game_duels_mode_check"
    t.check_constraint "move_number >= 0", name: "game_duels_move_number_check"
    t.check_constraint "result::text = 'challenger'::text OR result::text = 'opponent'::text OR result::text = 'draw'::text", name: "game_duels_result_check"
    t.check_constraint "rules_version <> 3 OR state::text <> 'accepted'::text AND state::text <> 'refused'::text AND (ending IS NOT NULL) = (state::text = 'finished'::text) AND (ending IS NULL OR ending::text = 'points'::text OR ending::text = 'absence'::text OR ending::text = 'removed'::text) AND revealed_turns >= 0 AND revealed_turns <= 4 AND (state::text <> 'active'::text OR revealed_turns < 4) AND (mode::text = 'deferred'::text) = (turn_days IS NOT NULL) AND (turn_days IS NULL OR turn_days >= 1 AND turn_days <= 3)", name: "game_duels_lanes_v3_check"
    t.check_constraint "rules_version <> 3 OR state::text <> 'active'::text AND state::text <> 'finished'::text OR started_at IS NOT NULL AND COALESCE(\nCASE\n    WHEN jsonb_typeof(challenger_cards) = 'array'::text THEN jsonb_array_length(challenger_cards)\n    ELSE NULL::integer\nEND, 0) >= 8 AND COALESCE(\nCASE\n    WHEN jsonb_typeof(challenger_cards) = 'array'::text THEN jsonb_array_length(challenger_cards)\n    ELSE NULL::integer\nEND, 0) <= 12 AND COALESCE(cardinality(challenger_draw_order), 0) = COALESCE(\nCASE\n    WHEN jsonb_typeof(challenger_cards) = 'array'::text THEN jsonb_array_length(challenger_cards)\n    ELSE NULL::integer\nEND, 0) AND COALESCE(\nCASE\n    WHEN jsonb_typeof(opponent_cards) = 'array'::text THEN jsonb_array_length(opponent_cards)\n    ELSE NULL::integer\nEND, 0) >= 8 AND COALESCE(\nCASE\n    WHEN jsonb_typeof(opponent_cards) = 'array'::text THEN jsonb_array_length(opponent_cards)\n    ELSE NULL::integer\nEND, 0) <= 12 AND COALESCE(cardinality(opponent_draw_order), 0) = COALESCE(\nCASE\n    WHEN jsonb_typeof(opponent_cards) = 'array'::text THEN jsonb_array_length(opponent_cards)\n    ELSE NULL::integer\nEND, 0)", name: "game_duels_started_lanes_v3_check"
    t.check_constraint "rules_version <> 4 OR state::text <> 'accepted'::text AND state::text <> 'refused'::text AND (ending IS NOT NULL) = (state::text = 'finished'::text) AND (ending IS NULL OR ending::text = 'points'::text OR ending::text = 'spent'::text OR ending::text = 'absence'::text OR ending::text = 'removed'::text) AND revealed_turns >= 0 AND revealed_turns <= 200 AND (state::text <> 'active'::text OR revealed_turns < 200) AND (mode::text = 'deferred'::text) = (turn_days IS NOT NULL) AND (turn_days IS NULL OR turn_days >= 1 AND turn_days <= 3)", name: "game_duels_season_check"
    t.check_constraint "rules_version <> 4 OR state::text <> 'active'::text AND state::text <> 'finished'::text OR started_at IS NOT NULL AND COALESCE(\nCASE\n    WHEN jsonb_typeof(challenger_cards) = 'array'::text THEN jsonb_array_length(challenger_cards)\n    ELSE NULL::integer\nEND, 0) >= 15 AND COALESCE(\nCASE\n    WHEN jsonb_typeof(challenger_cards) = 'array'::text THEN jsonb_array_length(challenger_cards)\n    ELSE NULL::integer\nEND, 0) <= 15 AND COALESCE(cardinality(challenger_draw_order), 0) = COALESCE(\nCASE\n    WHEN jsonb_typeof(challenger_cards) = 'array'::text THEN jsonb_array_length(challenger_cards)\n    ELSE NULL::integer\nEND, 0) AND COALESCE(\nCASE\n    WHEN jsonb_typeof(opponent_cards) = 'array'::text THEN jsonb_array_length(opponent_cards)\n    ELSE NULL::integer\nEND, 0) >= 15 AND COALESCE(\nCASE\n    WHEN jsonb_typeof(opponent_cards) = 'array'::text THEN jsonb_array_length(opponent_cards)\n    ELSE NULL::integer\nEND, 0) <= 15 AND COALESCE(cardinality(opponent_draw_order), 0) = COALESCE(\nCASE\n    WHEN jsonb_typeof(opponent_cards) = 'array'::text THEN jsonb_array_length(opponent_cards)\n    ELSE NULL::integer\nEND, 0)", name: "game_duels_started_season_check"
    t.check_constraint "state::text = 'challenged'::text OR state::text = 'accepted'::text OR state::text = 'cancelled'::text OR state::text = 'refused'::text OR state::text = 'lapsed'::text OR state::text = 'active'::text OR state::text = 'finished'::text", name: "game_duels_state_check"
  end

  create_table "game_feed_entries", force: :cascade do |t|
    t.bigint "player_id"
    t.bigint "pack_id"
    t.bigint "card_season_id"
    t.integer "position"
    t.integer "rarity"
    t.boolean "notable", default: true, null: false
    t.datetime "occurred_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "kind", default: "pull", null: false
    t.bigint "trade_id"
    t.bigint "partner_id"
    t.bigint "partner_card_season_id"
    t.bigint "set_id"
    t.string "tier"
    t.integer "set_count"
    t.uuid "token", default: -> { "gen_random_uuid()" }, null: false
    t.bigint "listing_id"
    t.jsonb "moves"
    t.bigint "order_id"
    t.string "service"
    t.integer "grade", limit: 2
    t.integer "season_number"
    t.index ["kind", "notable", "occurred_at"], name: "index_game_feed_entries_on_kind_and_notable_and_occurred_at"
    t.index ["kind"], name: "index_game_feed_entries_one_reorganisation", unique: true, where: "((kind)::text = 'reorganisation'::text)"
    t.index ["listing_id"], name: "index_game_feed_entries_one_sale_per_listing", unique: true, where: "((kind)::text = 'sale'::text)"
    t.index ["notable", "occurred_at", "id"], name: "index_game_feed_entries_on_notable_and_occurred_at_and_id"
    t.index ["occurred_at"], name: "index_game_feed_entries_one_verdict_per_week", unique: true, where: "((kind)::text = 'verdict'::text)"
    t.index ["order_id"], name: "index_game_feed_entries_one_sale_per_order", unique: true, where: "((kind)::text = 'sale'::text)"
    t.index ["pack_id", "position"], name: "index_game_feed_entries_on_pack_id_and_position", unique: true
    t.index ["partner_id"], name: "index_game_feed_entries_on_partner_id"
    t.index ["player_id", "occurred_at"], name: "index_game_feed_entries_one_set_per_operation", unique: true, where: "((kind)::text = 'set'::text)"
    t.index ["player_id"], name: "index_game_feed_entries_on_player_id"
    t.index ["token"], name: "index_game_feed_entries_on_token", unique: true
    t.index ["trade_id"], name: "index_game_feed_entries_on_trade_id", unique: true, where: "(trade_id IS NOT NULL)"
    t.check_constraint "(kind::text = 'nomination'::text) = (season_number IS NOT NULL)", name: "game_feed_entries_nomination_check"
    t.check_constraint "(kind::text = 'promotion'::text) = (service IS NOT NULL AND grade IS NOT NULL)", name: "game_feed_entries_promotion_check"
    t.check_constraint "(kind::text = 'pull'::text OR kind::text = 'discovery'::text) = (pack_id IS NOT NULL AND \"position\" IS NOT NULL)", name: "game_feed_entries_pack_check"
    t.check_constraint "(kind::text = 'reorganisation'::text OR kind::text = 'nomination'::text) = (player_id IS NULL)", name: "game_feed_entries_player_check"
    t.check_constraint "(kind::text = 'sale'::text) = (listing_id IS NOT NULL OR order_id IS NOT NULL) AND (listing_id IS NULL OR order_id IS NULL)", name: "game_feed_entries_sale_reference_check"
    t.check_constraint "(kind::text = 'set'::text) = (set_id IS NOT NULL AND tier IS NOT NULL AND set_count IS NOT NULL) AND (kind::text = 'set'::text OR kind::text = 'verdict'::text OR kind::text = 'promotion'::text OR kind::text = 'reorganisation'::text OR kind::text = 'nomination'::text) = (card_season_id IS NULL) AND (kind::text = 'set'::text OR kind::text = 'verdict'::text OR kind::text = 'promotion'::text OR kind::text = 'reorganisation'::text OR kind::text = 'nomination'::text) = (rarity IS NULL)", name: "game_feed_entries_set_v3_check"
    t.check_constraint "(kind::text = 'trade'::text) = (trade_id IS NOT NULL AND partner_id IS NOT NULL AND partner_card_season_id IS NOT NULL)", name: "game_feed_entries_trade_check"
    t.check_constraint "(tier IS NULL OR tier::text = 'bronze'::text OR tier::text = 'silver'::text OR tier::text = 'gold'::text OR tier::text = 'novice'::text OR tier::text = 'apprentice'::text OR tier::text = 'adept'::text OR tier::text = 'expert'::text OR tier::text = 'master'::text OR tier::text = 'complete'::text) AND (set_count IS NULL OR set_count > 0)", name: "game_feed_entries_tier_check"
    t.check_constraint "kind::text = 'pull'::text OR kind::text = 'discovery'::text OR kind::text = 'trade'::text OR kind::text = 'repost'::text OR kind::text = 'set'::text OR kind::text = 'verdict'::text OR kind::text = 'sale'::text OR kind::text = 'promotion'::text OR kind::text = 'reorganisation'::text OR kind::text = 'nomination'::text", name: "game_feed_entries_kind_v3_check"
    t.check_constraint "rarity >= 1 AND rarity <= 5", name: "game_feed_entries_rarity_check"
  end

  create_table "game_feed_reactions", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "feed_entry_id", null: false
    t.string "kind", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["feed_entry_id", "kind"], name: "index_game_feed_reactions_on_feed_entry_id_and_kind"
    t.index ["player_id", "feed_entry_id"], name: "index_game_feed_reactions_on_player_id_and_feed_entry_id", unique: true
    t.check_constraint "kind::text = 'thumb'::text OR kind::text = 'heart'::text OR kind::text = 'gg'::text OR kind::text = 'wow'::text OR kind::text = 'middle_finger'::text OR kind::text = 'poop'::text OR kind::text = 'want'::text", name: "game_feed_reactions_kind_check"
  end

  create_table "game_first_discoveries", force: :cascade do |t|
    t.bigint "card_season_id", null: false
    t.bigint "player_id", null: false
    t.bigint "pack_id"
    t.datetime "discovered_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_season_id"], name: "index_game_first_discoveries_on_card_season_id", unique: true
    t.index ["pack_id"], name: "index_game_first_discoveries_on_pack_id"
    t.index ["player_id"], name: "index_game_first_discoveries_on_player_id"
  end

  create_table "game_fortunes", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.date "week_start"
    t.integer "regular_packs", default: 0, null: false
    t.integer "bonus_packs", default: 0, null: false
    t.integer "reward_packs", default: 0, null: false
    t.integer "common_cards", default: 0, null: false
    t.integer "uncommon_cards", default: 0, null: false
    t.integer "rare_cards", default: 0, null: false
    t.integer "epic_cards", default: 0, null: false
    t.integer "legendary_cards", default: 0, null: false
    t.integer "actual_points", default: 0, null: false
    t.float "expected_points", default: 0.0, null: false
    t.float "variance", default: 0.0, null: false
    t.virtual "z_score", type: :float, as: "\nCASE\n    WHEN (variance > (0)::double precision) THEN (((actual_points)::double precision - expected_points) / sqrt(variance))\n    ELSE (0)::double precision\nEND", stored: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "duel_packs", default: 0, null: false
    t.integer "pixel_packs", default: 0, null: false
    t.integer "war_packs", default: 0, null: false
    t.integer "daily_mission_packs", default: 0, null: false
    t.integer "weekly_mission_packs", default: 0, null: false
    t.integer "referral_packs", default: 0, null: false
    t.index ["player_id", "week_start"], name: "index_game_fortunes_on_player_id_and_week_start", unique: true, nulls_not_distinct: true
    t.index ["week_start", "z_score", "player_id"], name: "index_game_fortunes_on_week_start_and_z_score_and_player_id", order: { z_score: :desc }
    t.check_constraint "regular_packs >= 0 AND bonus_packs >= 0 AND reward_packs >= 0 AND duel_packs >= 0 AND pixel_packs >= 0 AND war_packs >= 0 AND daily_mission_packs >= 0 AND weekly_mission_packs >= 0 AND referral_packs >= 0", name: "game_fortunes_packs_check"
    t.check_constraint "variance >= 0::double precision", name: "game_fortunes_variance_check"
    t.check_constraint "week_start IS NULL OR EXTRACT(isodow FROM week_start) = 1::numeric", name: "game_fortunes_week_start_monday_check"
  end

  create_table "game_friend_codes", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_game_friend_codes_on_code", unique: true
    t.index ["player_id"], name: "index_game_friend_codes_on_player_id", unique: true
    t.check_constraint "code::text ~ '^[2-9A-HJKMNP-Z]{4}-[2-9A-HJKMNP-Z]{4}$'::text", name: "game_friend_codes_code_check"
  end

  create_table "game_friendships", force: :cascade do |t|
    t.bigint "low_player_id", null: false
    t.bigint "high_player_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["high_player_id"], name: "index_game_friendships_on_high_player_id"
    t.index ["low_player_id", "high_player_id"], name: "index_game_friendships_on_low_player_id_and_high_player_id", unique: true
    t.check_constraint "low_player_id < high_player_id", name: "game_friendships_order_check"
  end

  create_table "game_goal_rewards", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.date "week_start", null: false
    t.bigint "pack_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["pack_id"], name: "index_game_goal_rewards_on_pack_id"
    t.index ["player_id", "week_start"], name: "index_game_goal_rewards_on_player_id_and_week_start", unique: true
    t.index ["week_start"], name: "index_game_goal_rewards_on_week_start"
  end

  create_table "game_goals", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.integer "position", null: false
    t.string "set_kind"
    t.string "set_key"
    t.bigint "custom_set_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["custom_set_id"], name: "index_game_goals_by_custom_set", where: "(custom_set_id IS NOT NULL)"
    t.index ["player_id", "custom_set_id"], name: "index_game_goals_on_player_id_and_custom_set_id", unique: true, where: "(custom_set_id IS NOT NULL)"
    t.index ["player_id", "position"], name: "index_game_goals_on_player_id_and_position", unique: true
    t.index ["player_id", "set_kind", "set_key"], name: "index_game_goals_on_player_id_and_game_set", unique: true, where: "(set_kind IS NOT NULL)"
    t.check_constraint "(custom_set_id IS NULL) = (set_kind IS NOT NULL) AND (set_kind IS NULL) = (set_key IS NULL)", name: "game_goals_target_check"
    t.check_constraint "\"position\" >= 1 AND \"position\" <= 10", name: "game_goals_position_check"
    t.check_constraint "set_kind IS NULL OR set_kind::text = 'theme'::text OR set_kind::text = 'franchise'::text OR set_kind::text = 'studio'::text OR set_kind::text = 'hall_of_fame'::text OR set_kind::text = 'ufo'::text", name: "game_goals_set_kind_check"
  end

  create_table "game_holdings", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "card_season_id", null: false
    t.integer "quantity", default: 0, null: false
    t.integer "reserved", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "last_gained_at"
    t.index ["card_season_id"], name: "index_game_holdings_on_card_season_id"
    t.index ["player_id", "card_season_id"], name: "index_game_holdings_on_player_id_and_card_season_id", unique: true
    t.check_constraint "quantity >= reserved AND reserved >= 0", name: "game_holdings_quantity_check"
  end

  create_table "game_invitations", force: :cascade do |t|
    t.string "token", null: false
    t.bigint "sender_id", null: false
    t.bigint "recipient_id", null: false
    t.string "status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["recipient_id"], name: "index_game_invitations_on_recipient_id"
    t.index ["sender_id", "recipient_id"], name: "index_game_invitations_one_pending_per_pair", unique: true, where: "((status)::text = 'pending'::text)"
    t.index ["sender_id"], name: "index_game_invitations_on_sender_id"
    t.index ["token"], name: "index_game_invitations_on_token", unique: true
    t.check_constraint "sender_id <> recipient_id", name: "game_invitations_distinct_check"
    t.check_constraint "status::text = 'pending'::text OR status::text = 'accepted'::text OR status::text = 'ignored'::text", name: "game_invitations_status_check"
  end

  create_table "game_market_alt_signals", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "signal", null: false
    t.bigint "other_account_id"
    t.jsonb "facts", default: {}, null: false
    t.datetime "refreshed_at", null: false
    t.index ["account_id"], name: "index_game_market_alt_signals_on_account_id"
    t.index ["other_account_id"], name: "index_game_market_alt_signals_on_other_account_id"
  end

  create_table "game_market_archive_deposits", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "card_season_id", null: false
    t.integer "quantity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_season_id"], name: "index_game_market_archive_deposits_on_card_season_id"
    t.index ["player_id", "card_season_id"], name: "index_game_market_archive_deposits_uniqueness", unique: true
    t.check_constraint "quantity > 0", name: "game_market_archive_deposits_quantity_check"
  end

  create_table "game_market_archive_stocks", force: :cascade do |t|
    t.bigint "card_season_id", null: false
    t.integer "quantity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_season_id"], name: "index_game_market_archive_stocks_uniqueness", unique: true
    t.check_constraint "quantity > 0", name: "game_market_archive_stocks_quantity_check"
  end

  create_table "game_market_archive_withdrawals", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "card_season_id", null: false
    t.bigint "settings_id", null: false
    t.string "purchase_token", null: false
    t.bigint "price", null: false
    t.datetime "created_at", null: false
    t.index ["card_season_id"], name: "index_game_market_archive_withdrawals_on_card_season_id"
    t.index ["player_id", "created_at"], name: "index_game_market_archive_withdrawals_on_player_and_time"
    t.index ["player_id", "purchase_token"], name: "index_game_market_archive_withdrawals_uniqueness", unique: true
    t.check_constraint "price > 0", name: "game_market_archive_withdrawals_price_check"
  end

  create_table "game_market_bids", force: :cascade do |t|
    t.bigint "listing_id", null: false
    t.bigint "player_id", null: false
    t.bigint "maximum", null: false
    t.bigint "price_after", null: false
    t.string "outcome", null: false
    t.datetime "extended_until"
    t.datetime "created_at", null: false
    t.index ["listing_id", "id"], name: "index_game_market_bids_on_listing_and_id"
    t.index ["player_id", "listing_id"], name: "index_game_market_bids_on_player_and_listing"
    t.check_constraint "maximum > 0", name: "game_market_bids_maximum_check"
    t.check_constraint "outcome::text ~ '^(leading|outbid|beaten|raise|won|lost|voided)$'::text", name: "game_market_bids_outcome_check"
    t.check_constraint "price_after > 0", name: "game_market_bids_price_after_check"
  end

  create_table "game_market_chart_publications", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "published_at"
    t.datetime "unpublished_at"
    t.bigint "changed_by_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["changed_by_id"], name: "index_game_market_chart_publications_on_changed_by_id"
    t.index ["kind"], name: "index_game_market_chart_publications_on_kind", unique: true
    t.check_constraint "kind::text ~ '^(reactor|rarity_prices|edition_sales)$'::text", name: "game_market_chart_publications_kind_check"
  end

  create_table "game_market_daily_snapshots", force: :cascade do |t|
    t.date "day", null: false
    t.bigint "created", null: false
    t.bigint "destroyed_total", null: false
    t.bigint "forfeited", null: false
    t.bigint "circulation", null: false
    t.bigint "picoins_per_active_player"
    t.bigint "median_daily_earnings"
    t.bigint "average_price_common"
    t.bigint "average_price_uncommon"
    t.bigint "average_price_rare"
    t.bigint "average_price_epic"
    t.bigint "average_price_legendary"
    t.integer "top_share_basis_points"
    t.boolean "reconciliation_balanced", null: false
    t.integer "wallet_differences", default: 0, null: false
    t.bigint "circulation_difference", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["day"], name: "index_game_market_daily_snapshots_on_day", unique: true
    t.check_constraint "created >= 0 AND destroyed_total >= 0 AND forfeited >= 0 AND forfeited <= destroyed_total", name: "game_market_daily_snapshots_flows_check"
    t.check_constraint "top_share_basis_points IS NULL OR top_share_basis_points >= 0 AND top_share_basis_points <= 10000", name: "game_market_daily_snapshots_top_share_check"
  end

  create_table "game_market_edition_prices", force: :cascade do |t|
    t.bigint "card_season_id", null: false
    t.bigint "average"
    t.integer "sales_used", default: 0, null: false
    t.datetime "refreshed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_season_id"], name: "index_game_market_edition_prices_on_card_season_id", unique: true
    t.check_constraint "(average IS NULL) = (sales_used = 0)", name: "game_market_edition_prices_average_sales_check"
    t.check_constraint "average IS NULL OR average >= 0", name: "game_market_edition_prices_average_check"
    t.check_constraint "sales_used >= 0", name: "game_market_edition_prices_sales_used_check"
  end

  create_table "game_market_ledger_entries", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "kind", null: false
    t.bigint "available_delta", default: 0, null: false
    t.bigint "committed_delta", default: 0, null: false
    t.bigint "listing_id"
    t.bigint "settings_id", null: false
    t.datetime "created_at", null: false
    t.bigint "order_id"
    t.integer "copies"
    t.index ["listing_id", "player_id", "kind"], name: "index_game_market_ledger_entries_one_settlement", unique: true, where: "(((kind)::text = 'stamp'::text) OR ((kind)::text = 'purchase'::text) OR ((kind)::text = 'sale'::text) OR ((kind)::text = 'commission'::text))"
    t.index ["order_id", "player_id", "kind"], name: "index_game_market_ledger_entries_one_order_entry", unique: true, where: "(order_id IS NOT NULL)"
    t.index ["player_id", "created_at"], name: "index_game_market_ledger_entries_sales", where: "((kind)::text = 'sale'::text)"
    t.index ["player_id"], name: "index_game_market_ledger_entries_on_player_id"
    t.index ["settings_id"], name: "index_game_market_ledger_entries_on_settings_id"
    t.check_constraint "copies IS NULL OR kind::text = 'mint'::text AND copies > 0", name: "game_market_ledger_entries_copies_check"
    t.check_constraint "kind::text ~ '^(mint|stamp|hold|release|purchase|sale|commission|forfeit|archive_purchase|slot_purchase)$'::text", name: "game_market_ledger_entries_kind_check"
    t.check_constraint "listing_id IS NULL OR order_id IS NULL", name: "game_market_ledger_entries_one_subject_check"
  end

  create_table "game_market_listings", force: :cascade do |t|
    t.string "token", null: false
    t.bigint "seller_id"
    t.bigint "card_season_id", null: false
    t.bigint "settings_id", null: false
    t.bigint "starting_price", null: false
    t.integer "duration_hours", null: false
    t.datetime "ends_at", null: false
    t.bigint "current_price", null: false
    t.bigint "leader_id"
    t.bigint "leader_maximum"
    t.datetime "sold_at"
    t.bigint "final_price"
    t.string "status", default: "open", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "average_after_sale"
    t.index ["card_season_id", "ends_at"], name: "index_game_market_listings_open_card_season", where: "((status)::text = 'open'::text)"
    t.index ["card_season_id", "sold_at"], name: "index_game_market_listings_sold_card_season", where: "((status)::text = 'sold'::text)"
    t.index ["current_price", "id"], name: "index_game_market_listings_open_current_price", where: "((status)::text = 'open'::text)"
    t.index ["ends_at"], name: "index_game_market_listings_open_ends_at", where: "((status)::text = 'open'::text)"
    t.index ["seller_id", "status"], name: "index_game_market_listings_on_seller_id_and_status"
    t.index ["token"], name: "index_game_market_listings_on_token", unique: true
    t.check_constraint "(leader_id IS NULL) = (leader_maximum IS NULL)", name: "game_market_listings_leader_check"
    t.check_constraint "(sold_at IS NULL) = (final_price IS NULL)", name: "game_market_listings_sold_check"
    t.check_constraint "current_price >= starting_price", name: "game_market_listings_current_price_check"
    t.check_constraint "duration_hours > 0", name: "game_market_listings_duration_check"
    t.check_constraint "starting_price > 0", name: "game_market_listings_starting_price_check"
    t.check_constraint "status::text ~ '^(open|sold|unsold|cancelled|withdrawn)$'::text", name: "game_market_listings_status_check"
  end

  create_table "game_market_notices", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "listing_id"
    t.string "kind", null: false
    t.bigint "other_player_id"
    t.bigint "amount"
    t.datetime "noticed_at", null: false
    t.bigint "order_id"
    t.index ["listing_id"], name: "index_game_market_notices_on_listing_id"
    t.index ["order_id"], name: "index_game_market_notices_on_order_id"
    t.index ["player_id", "listing_id"], name: "index_game_market_notices_on_player_and_listing_alone", unique: true, where: "(order_id IS NULL)"
    t.index ["player_id", "order_id"], name: "index_game_market_notices_listed_above_order", unique: true, where: "((kind)::text = 'listed_above_order'::text)"
    t.index ["player_id", "order_id"], name: "index_game_market_notices_order_end", unique: true, where: "((kind)::text = ANY (ARRAY[('order_served'::character varying)::text, ('order_expired'::character varying)::text, ('order_leads'::character varying)::text, ('order_beaten'::character varying)::text]))"
    t.check_constraint "amount IS NULL OR amount >= 0", name: "game_market_notices_amount_check"
    t.check_constraint "kind::text ~ '^(outbid|won|sold|unsold|lead_voided|withdrawn|wanted|order_served|order_expired|listed_above_order|order_leads|order_beaten)$'::text", name: "game_market_notices_kind_check"
    t.check_constraint "listing_id IS NOT NULL OR order_id IS NOT NULL", name: "game_market_notices_subject_check"
  end

  create_table "game_market_orders", force: :cascade do |t|
    t.string "token", null: false
    t.bigint "player_id", null: false
    t.bigint "card_id", null: false
    t.bigint "settings_id", null: false
    t.bigint "price", null: false
    t.string "status", default: "open", null: false
    t.datetime "expires_at", null: false
    t.bigint "seller_id"
    t.bigint "served_card_season_id"
    t.datetime "served_at"
    t.bigint "average_after_sale"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "listing_id"
    t.index ["card_id", "price", "created_at", "id"], name: "index_game_market_orders_open_best_price", order: { price: :desc }, where: "((status)::text = 'open'::text)"
    t.index ["expires_at"], name: "index_game_market_orders_open_expires_at", where: "((status)::text = 'open'::text)"
    t.index ["listing_id"], name: "index_game_market_orders_on_listing_id"
    t.index ["player_id", "card_id"], name: "index_game_market_orders_one_open_per_card", unique: true, where: "((status)::text = 'open'::text)"
    t.index ["player_id"], name: "index_game_market_orders_on_player_id"
    t.index ["served_card_season_id", "served_at"], name: "index_game_market_orders_served", where: "((status)::text = 'served'::text)"
    t.index ["token"], name: "index_game_market_orders_on_token", unique: true
    t.check_constraint "(seller_id IS NOT NULL) = (status::text = 'served'::text) AND (served_card_season_id IS NOT NULL) = (status::text = 'served'::text) AND (served_at IS NOT NULL) = (status::text = 'served'::text) AND (average_after_sale IS NOT NULL) = (status::text = 'served'::text)", name: "game_market_orders_served_check"
    t.check_constraint "price > 0", name: "game_market_orders_price_check"
    t.check_constraint "status::text ~ '^(open|served|expired|cancelled|withdrawn|bid|beaten)$'::text", name: "game_market_orders_status_check"
  end

  create_table "game_market_pending_wanted_refreshes", id: false, force: :cascade do |t|
    t.bigint "player_id", null: false
    t.index ["player_id"], name: "index_game_market_pending_wanted_refreshes_on_player_id", unique: true
  end

  create_table "game_market_settings", force: :cascade do |t|
    t.string "token", null: false
    t.bigint "entrustment_common", null: false
    t.bigint "entrustment_uncommon", null: false
    t.bigint "entrustment_rare", null: false
    t.bigint "entrustment_epic", null: false
    t.bigint "entrustment_legendary", null: false
    t.bigint "stamp_common", null: false
    t.bigint "stamp_uncommon", null: false
    t.bigint "stamp_rare", null: false
    t.bigint "stamp_epic", null: false
    t.bigint "stamp_legendary", null: false
    t.bigint "minimum_price_common", null: false
    t.bigint "minimum_price_uncommon", null: false
    t.bigint "minimum_price_rare", null: false
    t.bigint "minimum_price_epic", null: false
    t.bigint "minimum_price_legendary", null: false
    t.integer "commission_basis_points", null: false
    t.bigint "daily_cap", null: false
    t.integer "duration_short_hours", null: false
    t.integer "duration_medium_hours", null: false
    t.integer "duration_long_hours", null: false
    t.integer "preselected_duration_hours", null: false
    t.integer "increment_basis_points", null: false
    t.integer "soft_close_seconds", null: false
    t.integer "average_sale_count", null: false
    t.integer "average_window_days", null: false
    t.integer "feed_threshold_multiple", null: false
    t.integer "unusual_maximum_multiple", null: false
    t.integer "alert_destroyed_share_basis_points"
    t.bigint "alert_picoins_per_player"
    t.integer "alert_top_share_basis_points"
    t.decimal "income_days_target_common", precision: 10, scale: 3
    t.decimal "income_days_target_uncommon", precision: 10, scale: 3
    t.decimal "income_days_target_rare", precision: 10, scale: 3
    t.decimal "income_days_target_epic", precision: 10, scale: 3
    t.decimal "income_days_target_legendary", precision: 10, scale: 3
    t.boolean "open", default: false, null: false
    t.datetime "terms_confirmed_at"
    t.datetime "odds_confirmed_at"
    t.datetime "first_opened_at"
    t.bigint "author_id"
    t.bigint "replaces_id"
    t.datetime "created_at", null: false
    t.integer "order_duration_days", default: 7, null: false
    t.bigint "archive_price_common"
    t.bigint "archive_price_uncommon"
    t.bigint "archive_price_rare"
    t.bigint "archive_price_epic"
    t.bigint "archive_price_legendary"
    t.bigint "slot_price_goal_6", default: 500, null: false
    t.bigint "slot_price_goal_7", default: 1000, null: false
    t.bigint "slot_price_goal_8", default: 2000, null: false
    t.bigint "slot_price_goal_9", default: 3000, null: false
    t.bigint "slot_price_goal_10", default: 5000, null: false
    t.bigint "slot_price_custom_set_6", default: 500, null: false
    t.bigint "slot_price_custom_set_7", default: 1000, null: false
    t.bigint "slot_price_custom_set_8", default: 2000, null: false
    t.bigint "slot_price_custom_set_9", default: 3000, null: false
    t.bigint "slot_price_custom_set_10", default: 5000, null: false
    t.bigint "slot_price_deck_4", default: 1000, null: false
    t.bigint "slot_price_deck_5", default: 2000, null: false
    t.integer "archive_list_size", default: 20, null: false
    t.bigint "slot_price_sale_6", default: 500, null: false
    t.bigint "slot_price_sale_7", default: 1000, null: false
    t.bigint "slot_price_sale_8", default: 2000, null: false
    t.bigint "slot_price_sale_9", default: 3000, null: false
    t.bigint "slot_price_sale_10", default: 5000, null: false
    t.index ["author_id"], name: "index_game_market_settings_on_author_id"
    t.index ["replaces_id"], name: "index_game_market_settings_on_replaces_id", unique: true
    t.index ["token"], name: "index_game_market_settings_on_token", unique: true
    t.check_constraint "commission_basis_points >= 0 AND commission_basis_points <= 2500", name: "game_market_settings_commission_check"
    t.check_constraint "daily_cap > 0 AND increment_basis_points > 0 AND soft_close_seconds > 0", name: "game_market_settings_positive_check"
    t.check_constraint "preselected_duration_hours = duration_short_hours OR preselected_duration_hours = duration_medium_hours OR preselected_duration_hours = duration_long_hours", name: "game_market_settings_preselected_check"
  end

  create_table "game_market_tie_reviews", force: :cascade do |t|
    t.bigint "low_account_id", null: false
    t.bigint "high_account_id", null: false
    t.bigint "reviewer_id", null: false
    t.string "decision", null: false
    t.datetime "reviewed_at", null: false
    t.index ["high_account_id"], name: "index_game_market_tie_reviews_on_high_account_id"
    t.index ["low_account_id", "high_account_id"], name: "index_game_market_tie_reviews_uniqueness", unique: true
    t.index ["reviewer_id"], name: "index_game_market_tie_reviews_on_reviewer_id"
    t.check_constraint "decision::text = 'linked'::text OR decision::text = 'unlinked'::text", name: "game_market_tie_reviews_decision_check"
    t.check_constraint "low_account_id < high_account_id", name: "game_market_tie_reviews_order_check"
  end

  create_table "game_market_tied_accounts", force: :cascade do |t|
    t.bigint "low_account_id", null: false
    t.bigint "high_account_id", null: false
    t.string "signal", null: false
    t.jsonb "facts", default: {}, null: false
    t.datetime "refreshed_at", null: false
    t.index ["high_account_id"], name: "index_game_market_tied_accounts_on_high_account_id"
    t.index ["low_account_id", "high_account_id", "signal"], name: "index_game_market_tied_accounts_uniqueness", unique: true
    t.check_constraint "low_account_id < high_account_id", name: "game_market_tied_accounts_order_check"
  end

  create_table "game_market_wallets", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "available", default: 0, null: false
    t.bigint "committed", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id"], name: "index_game_market_wallets_on_player_id", unique: true
    t.check_constraint "available >= 0 AND committed >= 0", name: "game_market_wallets_balance_check"
  end

  create_table "game_market_wanted", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "card_id", null: false
    t.string "reason", null: false
    t.integer "rarities", limit: 2, array: true
    t.index ["card_id"], name: "index_game_market_wanted_on_card_id"
    t.index ["player_id", "card_id", "reason"], name: "index_game_market_wanted_uniqueness", unique: true
    t.check_constraint "(reason::text = 'goal'::text) = (rarities IS NULL)", name: "game_market_wanted_rarities_check"
    t.check_constraint "reason::text ~ '^(goal|order)$'::text", name: "game_market_wanted_reason_check"
  end

  create_table "game_messages", force: :cascade do |t|
    t.string "token", limit: 24, null: false
    t.bigint "conversation_id", null: false
    t.bigint "author_id", null: false
    t.text "body", null: false
    t.datetime "hidden_at"
    t.string "hidden_by", limit: 5
    t.datetime "created_at", null: false
    t.index ["author_id"], name: "index_game_messages_on_author_id"
    t.index ["conversation_id", "id"], name: "index_game_messages_on_conversation_id_and_id"
    t.index ["token"], name: "index_game_messages_on_token", unique: true
    t.check_constraint "(hidden_at IS NULL) = (hidden_by IS NULL)", name: "game_messages_hidden_check"
    t.check_constraint "char_length(body) >= 1 AND char_length(body) <= 1000", name: "game_messages_body_check"
    t.check_constraint "hidden_by IS NULL OR hidden_by::text = 'ban'::text OR hidden_by::text = 'staff'::text", name: "game_messages_hidden_by_check"
  end

  create_table "game_mission_completions", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "mission", null: false
    t.date "period_start", null: false
    t.datetime "completed_at", null: false
    t.bigint "pack_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["pack_id"], name: "index_game_mission_completions_on_pack_id", unique: true, where: "(pack_id IS NOT NULL)"
    t.index ["player_id", "mission", "period_start"], name: "index_game_mission_completions_uniqueness", unique: true
  end

  create_table "game_packs", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "token", null: false
    t.string "kind", null: false
    t.bigint "season_id", null: false
    t.bigint "card_season_ids", null: false, array: true
    t.datetime "available_at", null: false
    t.datetime "opened_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "idempotency_key"
    t.string "card_back"
    t.integer "card_back_season"
    t.string "reveal_mode"
    t.integer "opened_local_hour", limit: 2
    t.date "duel_day"
    t.index ["opened_at"], name: "index_game_packs_on_opened_at", where: "(opened_at IS NOT NULL)"
    t.index ["player_id", "available_at", "id"], name: "index_game_packs_unopened", where: "(opened_at IS NULL)"
    t.index ["player_id", "duel_day"], name: "index_game_packs_one_duel_pack_per_day", unique: true, where: "(duel_day IS NOT NULL)"
    t.index ["player_id", "idempotency_key"], name: "index_game_packs_on_player_id_and_idempotency_key", unique: true, where: "(idempotency_key IS NOT NULL)"
    t.index ["player_id", "opened_at"], name: "index_game_packs_regular_opened", where: "(((kind)::text = 'regular'::text) AND (opened_at IS NOT NULL))"
    t.index ["player_id", "season_id", "opened_at"], name: "index_game_packs_opened", order: { opened_at: :desc }, where: "(opened_at IS NOT NULL)"
    t.index ["player_id"], name: "index_game_packs_on_player_id"
    t.index ["season_id"], name: "index_game_packs_on_season_id"
    t.index ["token"], name: "index_game_packs_on_token", unique: true
    t.check_constraint "(kind::text = 'duel'::text) = (duel_day IS NOT NULL)", name: "game_packs_duel_day_check"
    t.check_constraint "array_ndims(card_season_ids) = 1 AND cardinality(card_season_ids) >= 1 AND array_position(card_season_ids, NULL::bigint) IS NULL AND (kind::text <> 'regular'::text OR cardinality(card_season_ids) = 5) AND (kind::text <> 'bonus'::text OR cardinality(card_season_ids) = 3) AND (kind::text <> 'duel'::text OR cardinality(card_season_ids) = 3) AND (kind::text <> 'pixel'::text OR cardinality(card_season_ids) = 3) AND (kind::text <> 'war'::text OR cardinality(card_season_ids) = 3) AND (kind::text <> 'daily_mission'::text OR cardinality(card_season_ids) = 3) AND (kind::text <> 'weekly_mission'::text OR cardinality(card_season_ids) = 3) AND (kind::text <> 'referral'::text OR cardinality(card_season_ids) = 5)", name: "game_packs_card_season_ids_check"
    t.check_constraint "kind::text = 'regular'::text OR kind::text = 'bonus'::text OR kind::text = 'reward'::text OR kind::text = 'duel'::text OR kind::text = 'pixel'::text OR kind::text = 'war'::text OR kind::text = 'daily_mission'::text OR kind::text = 'weekly_mission'::text OR kind::text = 'referral'::text", name: "game_packs_kind_check"
    t.check_constraint "reveal_mode IS NULL OR reveal_mode::text = 'all'::text OR reveal_mode::text = 'one_by_one'::text", name: "game_packs_reveal_mode_values_check"
  end

  create_table "game_personal_message_views", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "situation", null: false
    t.string "register", null: false
    t.string "mechanism", null: false
    t.datetime "seen_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id", "seen_at"], name: "index_game_personal_message_views_on_player_id_and_seen_at"
    t.index ["seen_at"], name: "index_game_personal_message_views_on_seen_at"
  end

  create_table "game_player_states", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "collection_seen_up_to"
    t.string "last_activity"
    t.datetime "last_activity_at"
    t.string "active_card_back"
    t.integer "allocation_received_season"
    t.integer "allocation_seen_season"
    t.integer "active_card_back_season"
    t.string "active_avatar"
    t.string "exchanges_tab"
    t.integer "goals_completed", default: 0, null: false
    t.datetime "source_code_opened_at"
    t.datetime "support_opened_at"
    t.datetime "code_contribution_at"
    t.datetime "discord_member_at"
    t.datetime "discord_checked_at"
    t.datetime "supporter_at"
    t.datetime "game_decks_created_at"
    t.boolean "avatar_animated", default: false, null: false
    t.string "worn_service"
    t.string "title_display", default: "post", null: false
    t.datetime "services_rebalanced_at"
    t.index ["player_id"], name: "index_game_player_states_on_player_id", unique: true
    t.check_constraint "exchanges_tab::text = 'friends'::text OR exchanges_tab::text = 'market'::text", name: "game_player_states_exchanges_tab_check"
    t.check_constraint "title_display::text = 'post'::text OR title_display::text = 'none'::text OR title_display::text = 'staff'::text", name: "game_player_states_title_display_check"
    t.check_constraint "worn_service::text = 'archives'::text OR worn_service::text = 'bourse'::text OR worn_service::text = 'exchanges'::text OR worn_service::text = 'exploration'::text OR worn_service::text = 'strategy'::text", name: "game_player_states_worn_service_check"
  end

  create_table "game_profile_visits", force: :cascade do |t|
    t.bigint "viewer_id", null: false
    t.bigint "visited_id", null: false
    t.datetime "created_at", null: false
    t.index ["viewer_id", "visited_id", "created_at"], name: "idx_on_viewer_id_visited_id_created_at_542adb1202"
    t.index ["visited_id"], name: "index_game_profile_visits_on_visited_id"
  end

  create_table "game_promotion_notices", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "service", null: false
    t.integer "grade", limit: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id", "service", "grade"], name: "index_game_promotion_notices_one_per_grade", unique: true
    t.check_constraint "grade >= 2 AND grade <= 5", name: "game_promotion_notices_grade_check"
    t.check_constraint "service::text = 'archives'::text OR service::text = 'bourse'::text OR service::text = 'exchanges'::text OR service::text = 'exploration'::text OR service::text = 'strategy'::text", name: "game_promotion_notices_service_check"
  end

  create_table "game_reaction_notices", force: :cascade do |t|
    t.bigint "feed_entry_id", null: false
    t.bigint "reactor_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["feed_entry_id", "reactor_id"], name: "index_game_reaction_notices_on_feed_entry_id_and_reactor_id", unique: true
    t.index ["reactor_id"], name: "index_game_reaction_notices_on_reactor_id"
  end

  create_table "game_referrals", force: :cascade do |t|
    t.bigint "referrer_id", null: false
    t.bigint "referee_id"
    t.bigint "pack_id"
    t.datetime "settled_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "earned_at"
    t.index ["pack_id"], name: "index_game_referrals_on_pack_id"
    t.index ["referee_id"], name: "index_game_referrals_on_referee_id", unique: true
    t.index ["referrer_id"], name: "index_game_referrals_on_referrer_id"
  end

  create_table "game_seat_notices", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.integer "season_number", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id", "season_number"], name: "index_game_seat_notices_on_player_id_and_season_number", unique: true
    t.check_constraint "season_number > 0", name: "game_seat_notices_season_number_check"
  end

  create_table "game_service_grades", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "service", null: false
    t.integer "grade", limit: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id", "service"], name: "index_game_service_grades_on_player_id_and_service", unique: true
    t.check_constraint "grade >= 2 AND grade <= 5", name: "game_service_grades_grade_check"
    t.check_constraint "service::text = 'archives'::text OR service::text = 'bourse'::text OR service::text = 'exchanges'::text OR service::text = 'exploration'::text OR service::text = 'strategy'::text", name: "game_service_grades_service_check"
  end

  create_table "game_service_seats", force: :cascade do |t|
    t.string "service", null: false
    t.integer "season_number", null: false
    t.bigint "player_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id"], name: "index_game_service_seats_on_player_id"
    t.index ["service", "season_number"], name: "index_game_service_seats_on_service_and_season_number", unique: true
    t.check_constraint "season_number > 0", name: "game_service_seats_season_number_check"
    t.check_constraint "service::text = 'archives'::text OR service::text = 'bourse'::text OR service::text = 'exchanges'::text OR service::text = 'exploration'::text OR service::text = 'strategy'::text", name: "game_service_seats_service_check"
  end

  create_table "game_service_snapshots", force: :cascade do |t|
    t.date "week_start", null: false
    t.bigint "player_id", null: false
    t.string "service", null: false
    t.bigint "figure", null: false
    t.integer "percentile", limit: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id", "week_start", "service"], name: "idx_on_player_id_week_start_service_ba821dc4bb", unique: true
    t.index ["week_start"], name: "index_game_service_snapshots_on_week_start"
    t.check_constraint "figure >= 0", name: "game_service_snapshots_figure_check"
    t.check_constraint "percentile >= 0 AND percentile <= 99", name: "game_service_snapshots_percentile_check"
    t.check_constraint "service::text = 'archives'::text OR service::text = 'bourse'::text OR service::text = 'exchanges'::text OR service::text = 'exploration'::text OR service::text = 'strategy'::text", name: "game_service_snapshots_service_check"
  end

  create_table "game_service_standings", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "service", null: false
    t.bigint "figure", null: false
    t.integer "percentile", limit: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id", "service"], name: "index_game_service_standings_on_player_id_and_service", unique: true
    t.check_constraint "figure >= 0", name: "game_service_standings_figure_check"
    t.check_constraint "percentile >= 0 AND percentile <= 99", name: "game_service_standings_percentile_check"
    t.check_constraint "service::text = 'archives'::text OR service::text = 'bourse'::text OR service::text = 'exchanges'::text OR service::text = 'exploration'::text OR service::text = 'strategy'::text", name: "game_service_standings_service_check"
  end

  create_table "game_service_threshold_snapshots", force: :cascade do |t|
    t.date "week_start", null: false
    t.string "service", null: false
    t.integer "grade", limit: 2, null: false
    t.bigint "value", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["week_start", "service", "grade"], name: "idx_on_week_start_service_grade_52821bf10f", unique: true
    t.check_constraint "grade >= 2 AND grade <= 5", name: "game_service_threshold_snapshots_grade_check"
    t.check_constraint "service::text = 'archives'::text OR service::text = 'bourse'::text OR service::text = 'exchanges'::text OR service::text = 'exploration'::text OR service::text = 'strategy'::text", name: "game_service_threshold_snapshots_service_check"
    t.check_constraint "value >= 1", name: "game_service_threshold_snapshots_value_check"
  end

  create_table "game_service_thresholds", force: :cascade do |t|
    t.string "service", null: false
    t.integer "grade", limit: 2, null: false
    t.bigint "value", null: false
    t.date "computed_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["service", "grade"], name: "index_game_service_thresholds_on_service_and_grade", unique: true
    t.check_constraint "grade >= 2 AND grade <= 5", name: "game_service_thresholds_grade_check"
    t.check_constraint "service::text = 'archives'::text OR service::text = 'bourse'::text OR service::text = 'exchanges'::text OR service::text = 'exploration'::text OR service::text = 'strategy'::text", name: "game_service_thresholds_service_check"
    t.check_constraint "value >= 1", name: "game_service_thresholds_value_check"
  end

  create_table "game_set_tiers", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "set_id", null: false
    t.string "tier", null: false
    t.string "reached_by", null: false
    t.bigint "pack_id"
    t.datetime "reached_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "held"
    t.index ["pack_id"], name: "index_game_set_tiers_on_pack_id"
    t.index ["player_id", "set_id", "tier"], name: "index_game_set_tiers_on_player_id_and_set_id_and_tier", unique: true
    t.check_constraint "(reached_by::text = 'pack'::text) = (pack_id IS NOT NULL)", name: "game_set_tiers_pack_check"
    t.check_constraint "reached_by::text = 'pack'::text OR reached_by::text = 'trade'::text OR reached_by::text = 'allocation'::text", name: "game_set_tiers_reached_by_values_check"
    t.check_constraint "tier::text = 'bronze'::text OR tier::text = 'silver'::text OR tier::text = 'gold'::text OR tier::text = 'novice'::text OR tier::text = 'apprentice'::text OR tier::text = 'adept'::text OR tier::text = 'expert'::text OR tier::text = 'master'::text OR tier::text = 'complete'::text", name: "game_set_tiers_tier_check"
  end

  create_table "game_showcase_entries", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "card_season_id", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_season_id"], name: "index_game_showcase_entries_on_card_season_id"
    t.index ["player_id", "card_season_id"], name: "index_game_showcase_entries_on_player_id_and_card_season_id", unique: true
    t.check_constraint "\"position\" >= 0", name: "game_showcase_entries_position_check"
  end

  create_table "game_squad_exclusions", force: :cascade do |t|
    t.bigint "squad_id", null: false
    t.bigint "player_id", null: false
    t.datetime "created_at", null: false
    t.index ["player_id"], name: "index_game_squad_exclusions_on_player_id"
    t.index ["squad_id", "player_id"], name: "index_game_squad_exclusions_on_squad_id_and_player_id", unique: true
    t.index ["squad_id"], name: "index_game_squad_exclusions_on_squad_id"
  end

  create_table "game_squad_invitations", force: :cascade do |t|
    t.string "token", limit: 24, null: false
    t.bigint "squad_id", null: false
    t.bigint "inviter_id", null: false
    t.bigint "invitee_id", null: false
    t.string "status", limit: 10, default: "pending", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["invitee_id"], name: "index_game_squad_invitations_on_invitee_id"
    t.index ["inviter_id"], name: "index_game_squad_invitations_on_inviter_id"
    t.index ["squad_id", "invitee_id"], name: "index_game_squad_invitations_on_pending_pair", unique: true, where: "((status)::text = 'pending'::text)"
    t.index ["squad_id"], name: "index_game_squad_invitations_on_squad_id"
    t.index ["token"], name: "index_game_squad_invitations_on_token", unique: true
    t.check_constraint "status::text = 'pending'::text OR status::text = 'accepted'::text OR status::text = 'ignored'::text OR status::text = 'expired'::text OR status::text = 'void'::text", name: "game_squad_invitations_status_check"
  end

  create_table "game_squad_members", force: :cascade do |t|
    t.bigint "squad_id", null: false
    t.bigint "player_id", null: false
    t.datetime "joined_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id"], name: "index_game_squad_members_on_player_id", unique: true
    t.index ["squad_id"], name: "index_game_squad_members_on_squad_id"
  end

  create_table "game_squad_notices", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.string "kind", limit: 20, null: false
    t.string "subject_token", limit: 24, null: false
    t.datetime "created_at", null: false
    t.index ["player_id", "kind", "subject_token"], name: "index_game_squad_notices_on_player_kind_subject", unique: true
    t.index ["player_id"], name: "index_game_squad_notices_on_player_id"
    t.check_constraint "kind::text = 'war_started'::text OR kind::text = 'war_result'::text OR kind::text = 'removed'::text OR kind::text = 'invitation'::text OR kind::text = 'name_hidden'::text", name: "game_squad_notices_kind_check"
  end

  create_table "game_squad_sit_outs", force: :cascade do |t|
    t.bigint "squad_id", null: false
    t.datetime "starts_at", null: false
    t.string "reason", limit: 10, null: false
    t.datetime "created_at", null: false
    t.index ["squad_id", "starts_at"], name: "index_game_squad_sit_outs_on_squad_id_and_starts_at", unique: true
    t.index ["starts_at"], name: "index_game_squad_sit_outs_on_starts_at"
    t.check_constraint "reason::text = 'ineligible'::text OR reason::text = 'odd'::text", name: "game_squad_sit_outs_reason_check"
  end

  create_table "game_squad_war_members", force: :cascade do |t|
    t.bigint "side_id", null: false
    t.datetime "starts_at", null: false
    t.bigint "player_id", null: false
    t.datetime "left_at"
    t.bigint "capsule_pack_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["capsule_pack_id"], name: "index_game_squad_war_members_on_capsule_pack_id", unique: true
    t.index ["player_id", "starts_at"], name: "index_game_squad_war_members_on_player_id_and_starts_at", unique: true
    t.index ["side_id", "starts_at"], name: "index_game_squad_war_members_on_side_id_and_starts_at"
  end

  create_table "game_squad_war_rounds", force: :cascade do |t|
    t.datetime "starts_at", null: false
    t.datetime "created_at", null: false
    t.index ["starts_at"], name: "index_game_squad_war_rounds_on_starts_at", unique: true
    t.check_constraint "EXTRACT(isodow FROM starts_at) = 1::numeric", name: "game_squad_war_rounds_monday_check"
  end

  create_table "game_squad_war_sides", force: :cascade do |t|
    t.bigint "war_id", null: false
    t.datetime "starts_at", null: false
    t.bigint "squad_id", null: false
    t.integer "duels"
    t.integer "capsules"
    t.bigint "sales"
    t.integer "fronts_won"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "share"
    t.index ["id", "starts_at"], name: "index_game_squad_war_sides_on_id_and_starts_at", unique: true
    t.index ["squad_id", "starts_at"], name: "index_game_squad_war_sides_on_squad_id_and_starts_at", unique: true
    t.index ["war_id", "squad_id"], name: "index_game_squad_war_sides_on_war_id_and_squad_id", unique: true
  end

  create_table "game_squad_wars", force: :cascade do |t|
    t.string "token", limit: 24, null: false
    t.datetime "starts_at", null: false
    t.datetime "ends_at", null: false
    t.string "status", limit: 10, default: "running", null: false
    t.bigint "winner_side_id"
    t.string "decided_by", limit: 10
    t.datetime "settled_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["id", "starts_at"], name: "index_game_squad_wars_on_id_and_starts_at", unique: true
    t.index ["starts_at"], name: "index_game_squad_wars_on_starts_at"
    t.index ["status"], name: "index_game_squad_wars_running", where: "((status)::text = 'running'::text)"
    t.index ["token"], name: "index_game_squad_wars_on_token", unique: true
    t.check_constraint "EXTRACT(isodow FROM starts_at) = 1::numeric", name: "game_squad_wars_monday_check"
    t.check_constraint "decided_by IS NULL OR decided_by::text = 'average'::text OR decided_by::text = 'fronts'::text OR decided_by::text = 'capsules'::text OR decided_by::text = 'sales'::text OR decided_by::text = 'age'::text", name: "game_squad_wars_decided_by_check"
    t.check_constraint "ends_at = (starts_at + 'P7D'::interval)", name: "game_squad_wars_window_check"
    t.check_constraint "status::text = 'running'::text OR status::text = 'settled'::text", name: "game_squad_wars_status_check"
  end

  create_table "game_squads", force: :cascade do |t|
    t.string "token", limit: 24, null: false
    t.bigserial "serial", null: false
    t.string "name", limit: 24, null: false
    t.string "name_key", limit: 100, null: false
    t.string "visibility", limit: 10, default: "public", null: false
    t.bigint "leader_id", null: false
    t.string "crest_shape", limit: 20, null: false
    t.string "crest_pattern", limit: 20, null: false
    t.string "crest_color_1", limit: 20, null: false
    t.string "crest_color_2", limit: 20, null: false
    t.string "crest_icon", limit: 20, null: false
    t.string "name_review", limit: 10, default: "pending", null: false
    t.datetime "name_review_at"
    t.date "renamed_on"
    t.integer "renames_today", default: 0, null: false
    t.datetime "dissolved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "crest_icon_color", limit: 20, default: "white", null: false
    t.index ["leader_id"], name: "index_game_squads_on_leader_id"
    t.index ["name_key"], name: "index_game_squads_on_live_name_key", unique: true, where: "(dissolved_at IS NULL)"
    t.index ["token"], name: "index_game_squads_on_token", unique: true
    t.check_constraint "char_length(name::text) >= 3 AND char_length(name::text) <= 24", name: "game_squads_name_length_check"
    t.check_constraint "name_review::text = 'pending'::text OR name_review::text = 'clear'::text OR name_review::text = 'flagged'::text OR name_review::text = 'unchecked'::text OR name_review::text = 'confirmed'::text", name: "game_squads_name_review_check"
    t.check_constraint "visibility::text = 'public'::text OR visibility::text = 'private'::text", name: "game_squads_visibility_check"
  end

  create_table "game_trade_items", force: :cascade do |t|
    t.bigint "trade_id", null: false
    t.string "side", null: false
    t.bigint "card_season_id", null: false
    t.integer "quantity", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_season_id"], name: "index_game_trade_items_on_card_season_id"
    t.index ["trade_id", "side", "card_season_id"], name: "index_game_trade_items_on_trade_id_and_side_and_card_season_id", unique: true
    t.check_constraint "quantity > 0", name: "game_trade_items_quantity_check"
    t.check_constraint "side::text = 'offer'::text OR side::text = 'request'::text", name: "game_trade_items_side_check"
  end

  create_table "game_trade_views", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.bigint "trade_id", null: false
    t.datetime "seen_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id", "trade_id"], name: "index_game_trade_views_on_player_id_and_trade_id", unique: true
  end

  create_table "game_trades", force: :cascade do |t|
    t.bigint "low_player_id", null: false
    t.bigint "high_player_id", null: false
    t.bigint "proposer_id", null: false
    t.bigint "recipient_id", null: false
    t.string "status", default: "open", null: false
    t.datetime "proposed_at", null: false
    t.datetime "expires_at", null: false
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "token", null: false
    t.index ["proposer_id", "status"], name: "index_game_trades_on_proposer_id_and_status"
    t.index ["recipient_id", "status"], name: "index_game_trades_on_recipient_id_and_status"
    t.index ["token"], name: "index_game_trades_on_token", unique: true
    t.check_constraint "low_player_id < high_player_id", name: "game_trades_order_check"
    t.check_constraint "proposer_id = low_player_id AND recipient_id = high_player_id OR proposer_id = high_player_id AND recipient_id = low_player_id", name: "game_trades_parties_check"
    t.check_constraint "status::text = 'open'::text OR status::text = 'cancelled'::text OR status::text = 'declined'::text OR status::text = 'accepted'::text OR status::text = 'expired'::text OR status::text = 'duelled'::text", name: "game_trades_status_check"
  end

  create_table "game_weekly_contributions", force: :cascade do |t|
    t.bigint "player_id", null: false
    t.date "week_start", null: false
    t.integer "openings", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "trades", default: 0, null: false
    t.index ["player_id", "week_start"], name: "index_game_weekly_contributions_on_player_id_and_week_start", unique: true
    t.index ["week_start"], name: "index_game_weekly_contributions_on_week_start"
    t.check_constraint "openings >= 0", name: "game_weekly_contributions_openings_check"
    t.check_constraint "trades >= 0", name: "game_weekly_contributions_trades_check"
  end

  create_table "game_weekly_goals", force: :cascade do |t|
    t.date "week_start", null: false
    t.integer "target", null: false
    t.integer "total", default: 0, null: false
    t.datetime "summed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["week_start"], name: "index_game_weekly_goals_on_week_start", unique: true
    t.check_constraint "target > 0 AND total >= 0", name: "game_weekly_goals_figures_check"
  end

  create_table "game_weekly_pioneers", force: :cascade do |t|
    t.date "week_start", null: false
    t.bigint "player_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id"], name: "index_game_weekly_pioneers_on_player_id"
    t.index ["week_start"], name: "index_game_weekly_pioneers_on_week_start", unique: true
  end

  create_table "steam_apps", force: :cascade do |t|
    t.bigint "appid", null: false
    t.string "name", null: false
    t.datetime "last_modified"
    t.bigint "price_change_number"
    t.bigint "import_run_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "review_count"
    t.integer "review_percent_positive"
    t.jsonb "reviews"
    t.bigint "reviewed_run_id"
    t.string "review_exclusion"
    t.string "name_en"
    t.string "name_fr"
    t.text "short_description_en"
    t.text "short_description_fr"
    t.string "publishers", array: true
    t.date "release_on"
    t.integer "tag_ids", array: true
    t.string "store_url_path"
    t.string "image_url"
    t.jsonb "details"
    t.bigint "details_run_id"
    t.string "details_exclusion"
    t.index ["appid"], name: "index_steam_apps_on_appid", unique: true
    t.index ["details_run_id", "appid"], name: "index_steam_apps_detailed_by_run", where: "(details_exclusion IS NULL)"
    t.index ["import_run_id"], name: "index_steam_apps_on_import_run_id"
    t.index ["reviewed_run_id", "appid"], name: "index_steam_apps_kept_by_run", where: "(review_exclusion IS NULL)"
    t.check_constraint "details_exclusion IS NULL OR details_exclusion::text = 'unavailable'::text OR details_exclusion::text = 'not_a_game'::text OR details_exclusion::text = 'no_title'::text OR details_exclusion::text = 'no_vertical_image'::text OR details_exclusion::text = 'no_release_date'::text", name: "steam_apps_details_exclusion_check"
    t.check_constraint "review_exclusion IS NULL OR review_exclusion::text = 'too_few_reviews'::text OR review_exclusion::text = 'unavailable'::text OR review_exclusion::text = 'malformed_reviews'::text", name: "steam_apps_review_exclusion_check"
  end

  create_table "steam_import_runs", force: :cascade do |t|
    t.string "token", null: false
    t.string "status", default: "pending", null: false
    t.string "step"
    t.jsonb "cursor", default: {}, null: false
    t.jsonb "counts", default: {}, null: false
    t.jsonb "error_messages", default: [], null: false
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "(true)", name: "index_steam_import_runs_one_active", unique: true, where: "(((status)::text = 'pending'::text) OR ((status)::text = 'running'::text))"
    t.index "(true)", name: "index_steam_import_runs_one_ready", unique: true, where: "((status)::text = 'ready'::text)"
    t.index ["created_at"], name: "index_steam_import_runs_on_created_at"
    t.index ["token"], name: "index_steam_import_runs_on_token", unique: true
    t.check_constraint "status::text = 'pending'::text OR status::text = 'running'::text OR status::text = 'completed'::text OR status::text = 'failed'::text OR status::text = 'abandoned'::text OR status::text = 'ready'::text OR status::text = 'promoted'::text", name: "steam_import_runs_status_check"
  end

  create_table "steam_tags", force: :cascade do |t|
    t.bigint "tagid", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tagid"], name: "index_steam_tags_on_tagid", unique: true
  end

  add_foreign_key "accounts_announcement_dismissals", "accounts_announcements", column: "announcement_id", on_delete: :cascade
  add_foreign_key "accounts_announcement_dismissals", "accounts_players", column: "player_id"
  add_foreign_key "accounts_data_exports", "accounts_players", column: "player_id"
  add_foreign_key "accounts_feedbacks", "accounts_players", column: "player_id"
  add_foreign_key "accounts_identities", "accounts_players", column: "player_id"
  add_foreign_key "accounts_moderation_actions", "accounts_players", column: "player_id"
  add_foreign_key "accounts_moderation_actions", "accounts_players", column: "staff_id"
  add_foreign_key "accounts_presences", "accounts_players", column: "player_id"
  add_foreign_key "accounts_push_devices", "accounts_players", column: "player_id"
  add_foreign_key "accounts_release_note_reads", "accounts_players", column: "player_id"
  add_foreign_key "accounts_release_note_reads", "accounts_release_notes", column: "release_note_id", on_delete: :cascade
  add_foreign_key "accounts_reports", "accounts_players", column: "reported_id"
  add_foreign_key "accounts_reports", "accounts_players", column: "reporter_id"
  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "catalog_card_seasons", "catalog_cards", column: "card_id"
  add_foreign_key "catalog_card_seasons", "catalog_seasons", column: "season_id"
  add_foreign_key "catalog_card_texts", "catalog_cards", column: "card_id"
  add_foreign_key "catalog_pixel_steps", "catalog_card_seasons", column: "card_season_id"
  add_foreign_key "catalog_roadmap_stories", "catalog_roadmap_milestones", column: "milestone_id"
  add_foreign_key "catalog_set_memberships", "catalog_card_seasons", column: "card_season_id"
  add_foreign_key "catalog_set_memberships", "catalog_sets", column: "set_id"
  add_foreign_key "catalog_set_tiers", "catalog_sets", column: "set_id"
  add_foreign_key "catalog_sets", "catalog_seasons", column: "season_id"
  add_foreign_key "catalog_share_images", "catalog_card_seasons", column: "card_season_id"
  add_foreign_key "catalog_staged_card_seasons", "catalog_cards", column: "card_id"
  add_foreign_key "catalog_tag_classifications", "catalog_themes", column: "theme_id"
  add_foreign_key "catalog_unusable_pixel_covers", "catalog_card_seasons", column: "card_season_id"
  add_foreign_key "event_store_events_in_streams", "event_store_events", column: "event_id", primary_key: "event_id"
  add_foreign_key "game_achievement_unlocks", "accounts_players", column: "player_id"
  add_foreign_key "game_arena_decks", "accounts_players", column: "player_id"
  add_foreign_key "game_arena_ratings", "accounts_players", column: "player_id"
  add_foreign_key "game_avatar_choices", "accounts_players", column: "player_id"
  add_foreign_key "game_bell_reads", "accounts_players", column: "player_id"
  add_foreign_key "game_capacity_slots", "accounts_players", column: "player_id"
  add_foreign_key "game_conversation_reads", "accounts_players", column: "player_id"
  add_foreign_key "game_conversation_reads", "game_conversations", column: "conversation_id"
  add_foreign_key "game_conversations", "game_trades", column: "trade_id"
  add_foreign_key "game_custom_set_follows", "accounts_players", column: "player_id"
  add_foreign_key "game_custom_set_follows", "game_custom_sets", column: "custom_set_id", on_delete: :cascade
  add_foreign_key "game_custom_set_games", "catalog_cards", column: "card_id"
  add_foreign_key "game_custom_set_games", "game_custom_sets", column: "custom_set_id", on_delete: :cascade
  add_foreign_key "game_custom_sets", "accounts_players", column: "player_id"
  add_foreign_key "game_daily_bonus_claims", "accounts_players", column: "player_id"
  add_foreign_key "game_daily_bonus_claims", "game_packs", column: "pack_id"
  add_foreign_key "game_daily_pixel_plays", "accounts_players", column: "player_id"
  add_foreign_key "game_daily_pixel_plays", "game_daily_pixels", column: "puzzle_id"
  add_foreign_key "game_daily_pixel_plays", "game_packs", column: "capsule_pack_id"
  add_foreign_key "game_daily_pixels", "catalog_card_seasons", column: "card_season_id"
  add_foreign_key "game_daily_pixels", "catalog_seasons", column: "season_id"
  add_foreign_key "game_deck_cards", "catalog_card_seasons", column: "card_season_id"
  add_foreign_key "game_deck_cards", "catalog_cards", column: "card_id"
  add_foreign_key "game_deck_cards", "game_decks", column: "deck_id", on_delete: :cascade
  add_foreign_key "game_decks", "accounts_players", column: "player_id"
  add_foreign_key "game_duel_notices", "accounts_players", column: "player_id"
  add_foreign_key "game_duel_notices", "game_duels", column: "duel_id"
  add_foreign_key "game_duel_placements", "game_duels", column: "duel_id"
  add_foreign_key "game_duel_rounds", "catalog_card_seasons", column: "answer_card_season_id"
  add_foreign_key "game_duel_rounds", "catalog_card_seasons", column: "caller_card_season_id"
  add_foreign_key "game_duel_rounds", "game_duels", column: "duel_id"
  add_foreign_key "game_duel_seats", "accounts_players", column: "player_id"
  add_foreign_key "game_duel_seats", "game_duels", column: "duel_id"
  add_foreign_key "game_duel_seum", "accounts_players", column: "opponent_id"
  add_foreign_key "game_duel_seum", "accounts_players", column: "player_id"
  add_foreign_key "game_duel_seum", "game_duels", column: "held_by_id"
  add_foreign_key "game_duel_shots", "game_duels", column: "duel_id"
  add_foreign_key "game_duel_stakes", "catalog_card_seasons", column: "card_season_id"
  add_foreign_key "game_duel_stakes", "game_duels", column: "duel_id"
  add_foreign_key "game_duels", "game_trades", column: "trade_id"
  add_foreign_key "game_feed_entries", "accounts_players", column: "partner_id"
  add_foreign_key "game_feed_entries", "accounts_players", column: "player_id"
  add_foreign_key "game_feed_entries", "catalog_card_seasons", column: "partner_card_season_id"
  add_foreign_key "game_feed_entries", "game_market_orders", column: "order_id"
  add_foreign_key "game_feed_entries", "game_packs", column: "pack_id"
  add_foreign_key "game_feed_entries", "game_trades", column: "trade_id"
  add_foreign_key "game_feed_reactions", "accounts_players", column: "player_id"
  add_foreign_key "game_feed_reactions", "game_feed_entries", column: "feed_entry_id", on_delete: :cascade
  add_foreign_key "game_first_discoveries", "accounts_players", column: "player_id"
  add_foreign_key "game_first_discoveries", "game_packs", column: "pack_id"
  add_foreign_key "game_fortunes", "accounts_players", column: "player_id"
  add_foreign_key "game_friend_codes", "accounts_players", column: "player_id"
  add_foreign_key "game_friendships", "accounts_players", column: "high_player_id"
  add_foreign_key "game_friendships", "accounts_players", column: "low_player_id"
  add_foreign_key "game_goal_rewards", "accounts_players", column: "player_id"
  add_foreign_key "game_goal_rewards", "game_packs", column: "pack_id"
  add_foreign_key "game_goals", "accounts_players", column: "player_id"
  add_foreign_key "game_goals", "game_custom_sets", column: "custom_set_id", on_delete: :cascade
  add_foreign_key "game_holdings", "accounts_players", column: "player_id"
  add_foreign_key "game_holdings", "catalog_card_seasons", column: "card_season_id"
  add_foreign_key "game_invitations", "accounts_players", column: "recipient_id"
  add_foreign_key "game_invitations", "accounts_players", column: "sender_id"
  add_foreign_key "game_market_alt_signals", "accounts_players", column: "account_id"
  add_foreign_key "game_market_alt_signals", "accounts_players", column: "other_account_id"
  add_foreign_key "game_market_archive_deposits", "accounts_players", column: "player_id"
  add_foreign_key "game_market_archive_deposits", "catalog_card_seasons", column: "card_season_id"
  add_foreign_key "game_market_archive_stocks", "catalog_card_seasons", column: "card_season_id"
  add_foreign_key "game_market_archive_withdrawals", "accounts_players", column: "player_id"
  add_foreign_key "game_market_archive_withdrawals", "catalog_card_seasons", column: "card_season_id"
  add_foreign_key "game_market_archive_withdrawals", "game_market_settings", column: "settings_id"
  add_foreign_key "game_market_bids", "accounts_players", column: "player_id"
  add_foreign_key "game_market_bids", "game_market_listings", column: "listing_id"
  add_foreign_key "game_market_chart_publications", "accounts_players", column: "changed_by_id"
  add_foreign_key "game_market_edition_prices", "catalog_card_seasons", column: "card_season_id"
  add_foreign_key "game_market_ledger_entries", "accounts_players", column: "player_id"
  add_foreign_key "game_market_ledger_entries", "game_market_listings", column: "listing_id"
  add_foreign_key "game_market_ledger_entries", "game_market_orders", column: "order_id"
  add_foreign_key "game_market_ledger_entries", "game_market_settings", column: "settings_id"
  add_foreign_key "game_market_listings", "accounts_players", column: "leader_id"
  add_foreign_key "game_market_listings", "accounts_players", column: "seller_id"
  add_foreign_key "game_market_listings", "catalog_card_seasons", column: "card_season_id"
  add_foreign_key "game_market_listings", "game_market_settings", column: "settings_id"
  add_foreign_key "game_market_notices", "accounts_players", column: "other_player_id"
  add_foreign_key "game_market_notices", "accounts_players", column: "player_id"
  add_foreign_key "game_market_notices", "game_market_listings", column: "listing_id"
  add_foreign_key "game_market_notices", "game_market_orders", column: "order_id"
  add_foreign_key "game_market_orders", "accounts_players", column: "player_id"
  add_foreign_key "game_market_orders", "accounts_players", column: "seller_id"
  add_foreign_key "game_market_orders", "catalog_card_seasons", column: "served_card_season_id"
  add_foreign_key "game_market_orders", "catalog_cards", column: "card_id"
  add_foreign_key "game_market_orders", "game_market_listings", column: "listing_id"
  add_foreign_key "game_market_orders", "game_market_settings", column: "settings_id"
  add_foreign_key "game_market_pending_wanted_refreshes", "accounts_players", column: "player_id"
  add_foreign_key "game_market_settings", "accounts_players", column: "author_id"
  add_foreign_key "game_market_settings", "game_market_settings", column: "replaces_id"
  add_foreign_key "game_market_tie_reviews", "accounts_players", column: "high_account_id"
  add_foreign_key "game_market_tie_reviews", "accounts_players", column: "low_account_id"
  add_foreign_key "game_market_tie_reviews", "accounts_players", column: "reviewer_id"
  add_foreign_key "game_market_tied_accounts", "accounts_players", column: "high_account_id"
  add_foreign_key "game_market_tied_accounts", "accounts_players", column: "low_account_id"
  add_foreign_key "game_market_wallets", "accounts_players", column: "player_id"
  add_foreign_key "game_market_wanted", "accounts_players", column: "player_id"
  add_foreign_key "game_market_wanted", "catalog_cards", column: "card_id"
  add_foreign_key "game_messages", "accounts_players", column: "author_id"
  add_foreign_key "game_messages", "game_conversations", column: "conversation_id"
  add_foreign_key "game_mission_completions", "accounts_players", column: "player_id"
  add_foreign_key "game_mission_completions", "game_packs", column: "pack_id"
  add_foreign_key "game_packs", "accounts_players", column: "player_id"
  add_foreign_key "game_packs", "catalog_seasons", column: "season_id"
  add_foreign_key "game_personal_message_views", "accounts_players", column: "player_id"
  add_foreign_key "game_player_states", "accounts_players", column: "player_id"
  add_foreign_key "game_profile_visits", "accounts_players", column: "viewer_id"
  add_foreign_key "game_profile_visits", "accounts_players", column: "visited_id"
  add_foreign_key "game_promotion_notices", "accounts_players", column: "player_id"
  add_foreign_key "game_reaction_notices", "accounts_players", column: "reactor_id"
  add_foreign_key "game_reaction_notices", "game_feed_entries", column: "feed_entry_id", on_delete: :cascade
  add_foreign_key "game_referrals", "accounts_players", column: "referee_id"
  add_foreign_key "game_referrals", "accounts_players", column: "referrer_id"
  add_foreign_key "game_referrals", "game_packs", column: "pack_id"
  add_foreign_key "game_seat_notices", "accounts_players", column: "player_id"
  add_foreign_key "game_service_grades", "accounts_players", column: "player_id"
  add_foreign_key "game_service_seats", "accounts_players", column: "player_id"
  add_foreign_key "game_service_snapshots", "accounts_players", column: "player_id"
  add_foreign_key "game_service_standings", "accounts_players", column: "player_id"
  add_foreign_key "game_set_tiers", "accounts_players", column: "player_id"
  add_foreign_key "game_set_tiers", "game_packs", column: "pack_id", on_delete: :cascade
  add_foreign_key "game_showcase_entries", "accounts_players", column: "player_id"
  add_foreign_key "game_showcase_entries", "catalog_card_seasons", column: "card_season_id"
  add_foreign_key "game_squad_exclusions", "accounts_players", column: "player_id"
  add_foreign_key "game_squad_exclusions", "game_squads", column: "squad_id"
  add_foreign_key "game_squad_invitations", "accounts_players", column: "invitee_id"
  add_foreign_key "game_squad_invitations", "accounts_players", column: "inviter_id"
  add_foreign_key "game_squad_invitations", "game_squads", column: "squad_id"
  add_foreign_key "game_squad_members", "accounts_players", column: "player_id"
  add_foreign_key "game_squad_members", "game_squads", column: "squad_id"
  add_foreign_key "game_squad_notices", "accounts_players", column: "player_id"
  add_foreign_key "game_squad_sit_outs", "game_squads", column: "squad_id"
  add_foreign_key "game_squad_war_members", "accounts_players", column: "player_id"
  add_foreign_key "game_squad_war_members", "game_packs", column: "capsule_pack_id"
  add_foreign_key "game_squad_war_members", "game_squad_war_sides", column: ["side_id", "starts_at"], primary_key: ["id", "starts_at"]
  add_foreign_key "game_squad_war_sides", "game_squad_wars", column: ["war_id", "starts_at"], primary_key: ["id", "starts_at"]
  add_foreign_key "game_squad_war_sides", "game_squads", column: "squad_id"
  add_foreign_key "game_squad_wars", "game_squad_war_rounds", column: "starts_at", primary_key: "starts_at"
  add_foreign_key "game_squad_wars", "game_squad_war_sides", column: "winner_side_id"
  add_foreign_key "game_squads", "accounts_players", column: "leader_id"
  add_foreign_key "game_trade_items", "catalog_card_seasons", column: "card_season_id"
  add_foreign_key "game_trade_items", "game_trades", column: "trade_id"
  add_foreign_key "game_trade_views", "accounts_players", column: "player_id"
  add_foreign_key "game_trade_views", "game_trades", column: "trade_id", on_delete: :cascade
  add_foreign_key "game_trades", "accounts_players", column: "high_player_id"
  add_foreign_key "game_trades", "accounts_players", column: "low_player_id"
  add_foreign_key "game_trades", "accounts_players", column: "proposer_id"
  add_foreign_key "game_trades", "accounts_players", column: "recipient_id"
  add_foreign_key "game_weekly_contributions", "accounts_players", column: "player_id"
  add_foreign_key "game_weekly_pioneers", "accounts_players", column: "player_id"
  add_foreign_key "steam_apps", "steam_import_runs", column: "details_run_id"
  add_foreign_key "steam_apps", "steam_import_runs", column: "import_run_id"
  add_foreign_key "steam_apps", "steam_import_runs", column: "reviewed_run_id"
end
