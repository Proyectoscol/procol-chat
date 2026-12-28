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

ActiveRecord::Schema[7.2].define(version: 2026_12_28_120000) do
  # These extensions should be enabled to support this database
  enable_extension "btree_gist"
  enable_extension "pg_stat_statements"
  enable_extension "pg_trgm"
  enable_extension "pgcrypto"
  enable_extension "plpgsql"
  enable_extension "vector"

  create_table "access_tokens", force: :cascade do |t|
    t.string "owner_type"
    t.bigint "owner_id"
    t.string "token"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["owner_type", "owner_id"], name: "index_access_tokens_on_owner_type_and_owner_id"
    t.index ["token"], name: "index_access_tokens_on_token", unique: true
  end

  create_table "account_saml_settings", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "sso_url"
    t.text "certificate"
    t.string "sp_entity_id"
    t.string "idp_entity_id"
    t.json "role_mappings", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_account_saml_settings_on_account_id"
  end

  create_table "account_users", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "user_id"
    t.integer "role", default: 0
    t.bigint "inviter_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.datetime "active_at", precision: nil
    t.integer "availability", default: 0, null: false
    t.boolean "auto_offline", default: true, null: false
    t.bigint "custom_role_id"
    t.bigint "agent_capacity_policy_id"
    t.integer "restricted_inbox_ids", default: [], null: false, array: true
    t.jsonb "report_filter_scope", default: {}, null: false
    t.index ["account_id", "user_id"], name: "uniq_user_id_per_account_id", unique: true
    t.index ["account_id"], name: "index_account_users_on_account_id"
    t.index ["agent_capacity_policy_id"], name: "index_account_users_on_agent_capacity_policy_id"
    t.index ["custom_role_id"], name: "index_account_users_on_custom_role_id"
    t.index ["restricted_inbox_ids"], name: "index_account_users_on_restricted_inbox_ids", using: :gin
    t.index ["user_id"], name: "index_account_users_on_user_id"
  end

  create_table "accounts", id: :serial, force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "locale", default: 0
    t.string "domain", limit: 100
    t.string "support_email", limit: 100
    t.bigint "feature_flags", default: 0, null: false
    t.integer "auto_resolve_duration"
    t.jsonb "limits", default: {}
    t.jsonb "custom_attributes", default: {}
    t.integer "status", default: 0
    t.jsonb "internal_attributes", default: {}, null: false
    t.jsonb "settings", default: {}
    t.bigint "feature_flags_ext_1", default: 0, null: false
    t.index ["status"], name: "index_accounts_on_status"
  end

  create_table "action_mailbox_inbound_emails", force: :cascade do |t|
    t.integer "status", default: 0, null: false
    t.string "message_id", null: false
    t.string "message_checksum", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["message_id", "message_checksum"], name: "index_action_mailbox_inbound_emails_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", precision: nil, null: false
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "agent_availability_schedules", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.bigint "created_by_id"
    t.date "starts_on", null: false
    t.date "ends_on", null: false
    t.time "start_time", null: false
    t.time "end_time", null: false
    t.integer "weekdays", default: [1, 2, 3, 4, 5], null: false, array: true
    t.boolean "active", default: true, null: false
    t.boolean "currently_locked", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_agent_availability_schedules_on_account_id"
    t.index ["created_by_id"], name: "index_agent_availability_schedules_on_created_by_id"
    t.index ["user_id", "active"], name: "index_agent_availability_schedules_on_user_id_and_active"
    t.index ["user_id"], name: "index_agent_availability_schedules_on_user_id"
  end

  create_table "agent_bot_inboxes", force: :cascade do |t|
    t.integer "inbox_id"
    t.integer "agent_bot_id"
    t.integer "status", default: 0
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "account_id"
  end

  create_table "agent_bots", force: :cascade do |t|
    t.string "name"
    t.string "description"
    t.string "outgoing_url"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "account_id"
    t.integer "bot_type", default: 0
    t.jsonb "bot_config", default: {}
    t.string "secret"
    t.index ["account_id"], name: "index_agent_bots_on_account_id"
  end

  create_table "agent_capacity_policies", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", limit: 255, null: false
    t.text "description"
    t.jsonb "exclusion_rules", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_agent_capacity_policies_on_account_id"
  end

  create_table "agent_sessions", force: :cascade do |t|
    t.integer "session_type", null: false
    t.string "subject_type", null: false
    t.bigint "subject_id", null: false
    t.string "result_type"
    t.bigint "result_id"
    t.bigint "account_id", null: false
    t.bigint "assistant_id", null: false
    t.bigint "user_id"
    t.string "llm_model"
    t.float "credits_consumed"
    t.jsonb "faq_ids", default: []
    t.jsonb "document_ids", default: []
    t.jsonb "scenario_ids", default: []
    t.jsonb "run_context", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "cited_document_ids", default: [], null: false
    t.jsonb "used_faq_ids", default: [], null: false
    t.index ["account_id", "result_type", "result_id"], name: "idx_on_account_id_result_type_result_id_ca66c00cd7"
    t.index ["account_id", "session_type", "created_at"], name: "idx_on_account_id_session_type_created_at_c20a14bd4e"
    t.index ["account_id", "subject_type", "subject_id"], name: "idx_on_account_id_subject_type_subject_id_6d60963b3d"
    t.index ["account_id"], name: "index_agent_sessions_on_account_id"
    t.index ["assistant_id"], name: "index_agent_sessions_on_assistant_id"
    t.index ["cited_document_ids"], name: "index_agent_sessions_on_cited_document_ids", using: :gin
    t.index ["document_ids"], name: "index_agent_sessions_on_document_ids", using: :gin
    t.index ["used_faq_ids"], name: "index_agent_sessions_on_used_faq_ids", using: :gin
    t.index ["user_id"], name: "index_agent_sessions_on_user_id"
  end

  create_table "agent_substitutes", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.bigint "substitute_user_id", null: false
    t.bigint "created_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "user_id"], name: "index_agent_substitutes_on_account_id_and_user_id", unique: true
    t.index ["account_id"], name: "index_agent_substitutes_on_account_id"
    t.index ["created_by_id"], name: "index_agent_substitutes_on_created_by_id"
    t.index ["substitute_user_id"], name: "index_agent_substitutes_on_substitute_user_id"
    t.index ["user_id"], name: "index_agent_substitutes_on_user_id"
  end

  create_table "applied_slas", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "sla_policy_id", null: false
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "sla_status", default: 0
    t.datetime "completed_at"
    t.index ["account_id", "sla_policy_id", "conversation_id"], name: "index_applied_slas_on_account_sla_policy_conversation", unique: true
    t.index ["account_id"], name: "index_applied_slas_on_account_id"
    t.index ["conversation_id"], name: "index_applied_slas_on_conversation_id"
    t.index ["sla_policy_id"], name: "index_applied_slas_on_sla_policy_id"
  end

  create_table "article_embeddings", force: :cascade do |t|
    t.bigint "article_id", null: false
    t.text "term", null: false
    t.vector "embedding", limit: 1536
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["embedding"], name: "index_article_embeddings_on_embedding", using: :ivfflat
  end

  create_table "articles", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "portal_id", null: false
    t.integer "category_id"
    t.integer "folder_id"
    t.string "title"
    t.text "description"
    t.text "content"
    t.integer "status"
    t.integer "views"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "author_id"
    t.bigint "associated_article_id"
    t.jsonb "meta", default: {}
    t.string "slug", null: false
    t.integer "position"
    t.string "locale", default: "en", null: false
    t.string "draft_title"
    t.text "draft_content"
    t.index ["account_id"], name: "index_articles_on_account_id"
    t.index ["associated_article_id"], name: "index_articles_on_associated_article_id"
    t.index ["author_id"], name: "index_articles_on_author_id"
    t.index ["portal_id"], name: "index_articles_on_portal_id"
    t.index ["slug"], name: "index_articles_on_slug", unique: true
    t.index ["status"], name: "index_articles_on_status"
    t.index ["views"], name: "index_articles_on_views"
  end

  create_table "assignment_policies", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", limit: 255, null: false
    t.text "description"
    t.integer "assignment_order", default: 0, null: false
    t.integer "conversation_priority", default: 0, null: false
    t.integer "fair_distribution_limit", default: 100, null: false
    t.integer "fair_distribution_window", default: 3600, null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "exclude_older_than_hours", default: 168
    t.index ["account_id", "name"], name: "index_assignment_policies_on_account_id_and_name", unique: true
    t.index ["account_id"], name: "index_assignment_policies_on_account_id"
    t.index ["enabled"], name: "index_assignment_policies_on_enabled"
  end

  create_table "attachments", id: :serial, force: :cascade do |t|
    t.integer "file_type", default: 0
    t.string "external_url"
    t.float "coordinates_lat", default: 0.0
    t.float "coordinates_long", default: 0.0
    t.integer "message_id", null: false
    t.integer "account_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "fallback_title"
    t.string "extension"
    t.jsonb "meta", default: {}
    t.index ["account_id"], name: "index_attachments_on_account_id"
    t.index ["message_id"], name: "index_attachments_on_message_id"
  end

  create_table "auditoria_advisor_daily_summaries", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.date "summary_date", null: false
    t.integer "conversations_count", default: 0, null: false
    t.jsonb "category_counts", default: {}, null: false
    t.jsonb "results", default: {}, null: false
    t.datetime "generated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "feedback_tags_negative", default: [], null: false, array: true
    t.string "feedback_tags_positive", default: [], null: false, array: true
    t.jsonb "feedback_tags_negative_detail", default: [], null: false
    t.index ["account_id", "user_id", "summary_date"], name: "idx_auditoria_advisor_summary_unique", unique: true
    t.index ["account_id"], name: "index_auditoria_advisor_daily_summaries_on_account_id"
    t.index ["feedback_tags_negative"], name: "idx_on_feedback_tags_negative_6716c21a14", using: :gin
    t.index ["feedback_tags_positive"], name: "idx_auditoria_advisor_daily_summaries_on_feedback_tags_pos", using: :gin
    t.index ["user_id"], name: "index_auditoria_advisor_daily_summaries_on_user_id"
  end

  create_table "auditoria_ai_field_configs", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.integer "field_order", null: false
    t.string "title", null: false
    t.text "subtitle"
    t.boolean "is_active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "field_order"], name: "index_auditoria_ai_field_configs_on_account_and_order", unique: true
    t.index ["account_id"], name: "index_auditoria_ai_field_configs_on_account_id"
  end

  create_table "auditoria_ai_usage_logs", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "conversation_id"
    t.bigint "message_id"
    t.integer "feature", null: false
    t.string "model", null: false
    t.integer "prompt_tokens"
    t.integer "completion_tokens"
    t.integer "total_tokens"
    t.decimal "cost_usd", precision: 10, scale: 6
    t.integer "triggered_by", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "feature", "created_at"], name: "index_auditoria_ai_usage_logs_on_account_feature_created"
    t.index ["account_id"], name: "index_auditoria_ai_usage_logs_on_account_id"
    t.index ["conversation_id"], name: "index_auditoria_ai_usage_logs_on_conversation_id"
    t.index ["message_id"], name: "index_auditoria_ai_usage_logs_on_message_id"
  end

  create_table "auditoria_categories", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "title", null: false
    t.integer "match_type", default: 0, null: false
    t.boolean "is_active", default: true, null: false
    t.text "search_terms"
    t.text "instructions"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "parent_id"
    t.integer "inbox_ids", default: [], null: false, array: true
    t.index ["account_id", "title"], name: "index_auditoria_categories_on_account_and_title", unique: true
    t.index ["account_id"], name: "index_auditoria_categories_on_account_id"
    t.index ["inbox_ids"], name: "index_auditoria_categories_on_inbox_ids", using: :gin
    t.index ["parent_id"], name: "index_auditoria_categories_on_parent_id"
  end

  create_table "auditoria_category_mentions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "category_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "message_id"
    t.date "occurred_on", null: false
    t.datetime "created_at", null: false
    t.string "reason"
    t.index ["account_id", "category_id", "occurred_on"], name: "index_auditoria_mentions_on_account_category_day"
    t.index ["account_id"], name: "index_auditoria_category_mentions_on_account_id"
    t.index ["category_id"], name: "index_auditoria_category_mentions_on_category_id"
    t.index ["conversation_id", "category_id", "occurred_on"], name: "index_auditoria_mentions_on_conv_category_day", unique: true, where: "(message_id IS NULL)"
    t.index ["conversation_id"], name: "index_auditoria_category_mentions_on_conversation_id"
    t.index ["message_id", "category_id"], name: "index_auditoria_mentions_on_message_and_category", unique: true, where: "(message_id IS NOT NULL)"
    t.index ["message_id"], name: "index_auditoria_category_mentions_on_message_id"
  end

  create_table "auditoria_conversation_analyses", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "conversation_id", null: false
    t.jsonb "results", default: {}, null: false
    t.datetime "analyzed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "sentiment"
    t.text "sentiment_reason"
    t.index ["account_id"], name: "index_auditoria_conversation_analyses_on_account_id"
    t.index ["conversation_id"], name: "index_auditoria_conversation_analyses_on_conversation_id", unique: true
    t.index ["sentiment"], name: "index_auditoria_conversation_analyses_on_sentiment"
  end

  create_table "audits", force: :cascade do |t|
    t.bigint "auditable_id"
    t.string "auditable_type"
    t.bigint "associated_id"
    t.string "associated_type"
    t.bigint "user_id"
    t.string "user_type"
    t.string "username"
    t.string "action"
    t.jsonb "audited_changes"
    t.integer "version", default: 0
    t.string "comment"
    t.string "remote_address"
    t.string "request_uuid"
    t.datetime "created_at", precision: nil
    t.index ["associated_type", "associated_id", "created_at"], name: "index_audits_on_associated_and_created_at"
    t.index ["associated_type", "associated_id"], name: "associated_index"
    t.index ["auditable_type", "auditable_id", "version"], name: "auditable_index"
    t.index ["created_at"], name: "index_audits_on_created_at"
    t.index ["request_uuid"], name: "index_audits_on_request_uuid"
    t.index ["user_id", "user_type"], name: "user_index"
  end

  create_table "automation_rule_pending_executions", force: :cascade do |t|
    t.bigint "automation_rule_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "account_id", null: false
    t.bigint "message_id"
    t.datetime "due_at", null: false
    t.string "episode_key", null: false
    t.integer "status", default: 0, null: false
    t.string "skip_reason"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_automation_rule_pending_executions_on_account_id"
    t.index ["automation_rule_id", "conversation_id", "episode_key"], name: "uniq_automation_pending_execution_episode", unique: true
    t.index ["automation_rule_id"], name: "index_automation_rule_pending_executions_on_automation_rule_id"
    t.index ["conversation_id"], name: "index_automation_rule_pending_executions_on_conversation_id"
    t.index ["status", "due_at"], name: "index_automation_rule_pending_executions_on_status_and_due_at"
    t.index ["status", "updated_at"], name: "index_automation_pending_executions_on_status_and_updated_at"
  end

  create_table "automation_rules", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.text "description"
    t.string "event_name", null: false
    t.jsonb "conditions", default: "{}", null: false
    t.jsonb "actions", default: "{}", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "active", default: true, null: false
    t.integer "execution_delay"
    t.index ["account_id"], name: "index_automation_rules_on_account_id"
  end

  create_table "calendario_account_data_exports", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "created_by_id"
    t.integer "status", default: 0, null: false
    t.text "error_message"
    t.jsonb "manifest", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_calendario_account_data_exports_on_account_id"
    t.index ["created_by_id"], name: "index_calendario_account_data_exports_on_created_by_id"
  end

  create_table "calendario_account_data_imports", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "created_by_id"
    t.bigint "inbox_id"
    t.integer "status", default: 0, null: false
    t.text "error_message"
    t.jsonb "stats", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_calendario_account_data_imports_on_account_id"
    t.index ["created_by_id"], name: "index_calendario_account_data_imports_on_created_by_id"
    t.index ["inbox_id"], name: "index_calendario_account_data_imports_on_inbox_id"
  end

  create_table "calendario_appointment_audit_logs", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "appointment_id", null: false
    t.bigint "user_id"
    t.integer "event_type", null: false
    t.datetime "from_starts_at"
    t.datetime "to_starts_at"
    t.integer "from_status"
    t.integer "to_status"
    t.datetime "created_at", null: false
    t.index ["account_id"], name: "index_calendario_appointment_audit_logs_on_account_id"
    t.index ["appointment_id", "event_type"], name: "index_calendario_audit_logs_on_appointment_and_event"
    t.index ["appointment_id"], name: "index_calendario_appointment_audit_logs_on_appointment_id"
    t.index ["user_id"], name: "index_calendario_appointment_audit_logs_on_user_id"
  end

  create_table "calendario_appointment_event_triggers", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.string "trigger_kind", null: false
    t.string "target_status"
    t.integer "offset_minutes"
    t.boolean "active", default: true, null: false
    t.jsonb "template_params", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "test_mode", default: false, null: false
    t.bigint "service_ids", default: [], null: false, array: true
    t.string "payer_kinds", default: [], null: false, array: true
    t.string "message_template_key"
    t.index ["account_id", "trigger_kind"], name: "index_calendario_triggers_on_account_and_kind"
    t.index ["account_id"], name: "index_calendario_appointment_event_triggers_on_account_id"
    t.index ["inbox_id"], name: "index_calendario_appointment_event_triggers_on_inbox_id"
    t.index ["service_ids"], name: "index_calendario_appointment_event_triggers_on_service_ids", using: :gin
  end

  create_table "calendario_appointment_trigger_firings", force: :cascade do |t|
    t.bigint "trigger_id", null: false
    t.bigint "appointment_id", null: false
    t.datetime "fired_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "occurrence_token", default: "", null: false
    t.index ["appointment_id"], name: "index_calendario_appointment_trigger_firings_on_appointment_id"
    t.index ["trigger_id", "appointment_id", "occurrence_token"], name: "index_calendario_trigger_firings_on_trigger_appt_occurrence", unique: true
    t.index ["trigger_id"], name: "index_calendario_appointment_trigger_firings_on_trigger_id"
  end

  create_table "calendario_appointments", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "professional_id", null: false
    t.bigint "service_id", null: false
    t.bigint "contact_id", null: false
    t.bigint "conversation_id"
    t.bigint "created_by_id"
    t.datetime "starts_at", null: false
    t.datetime "ends_at", null: false
    t.integer "status", default: 0, null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "reschedules_count", default: 0, null: false
    t.integer "amount_to_collect"
    t.bigint "payer_id"
    t.bigint "patient_id"
    t.index ["account_id", "starts_at"], name: "index_calendario_appointments_on_account_id_and_starts_at"
    t.index ["account_id"], name: "index_calendario_appointments_on_account_id"
    t.index ["contact_id"], name: "index_calendario_appointments_on_contact_id"
    t.index ["conversation_id"], name: "index_calendario_appointments_on_conversation_id"
    t.index ["created_by_id"], name: "index_calendario_appointments_on_created_by_id"
    t.index ["patient_id"], name: "index_calendario_appointments_on_patient_id"
    t.index ["payer_id"], name: "index_calendario_appointments_on_payer_id"
    t.index ["professional_id"], name: "index_calendario_appointments_on_professional_id"
    t.index ["service_id"], name: "index_calendario_appointments_on_service_id"
  end

  create_table "calendario_bot_sessions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "welcome_bot_flow_id", null: false
    t.integer "current_step", default: 0, null: false
    t.jsonb "answers", default: {}, null: false
    t.integer "reminder_count", default: 0, null: false
    t.datetime "last_prompted_at"
    t.string "status", default: "active", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "source_message_sid"
    t.bigint "patient_id"
    t.string "resolution_phase"
    t.index ["account_id"], name: "index_calendario_bot_sessions_on_account_id"
    t.index ["conversation_id"], name: "index_calendario_bot_sessions_on_conversation_id"
    t.index ["conversation_id"], name: "index_one_active_bot_session_per_conversation", unique: true, where: "((status)::text = 'active'::text)"
    t.index ["patient_id"], name: "index_calendario_bot_sessions_on_patient_id"
    t.index ["welcome_bot_flow_id"], name: "index_calendario_bot_sessions_on_welcome_bot_flow_id"
  end

  create_table "calendario_contact_patient_authorizations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "contact_id", null: false
    t.bigint "patient_id", null: false
    t.boolean "is_primary", default: false, null: false
    t.string "authorized_via", default: "self", null: false
    t.datetime "authorized_at", null: false
    t.datetime "last_used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_calendario_contact_patient_authorizations_on_account_id"
    t.index ["contact_id", "patient_id"], name: "index_calendario_cpa_on_contact_and_patient", unique: true
    t.index ["contact_id"], name: "index_calendario_contact_patient_authorizations_on_contact_id"
    t.index ["patient_id"], name: "index_calendario_contact_patient_authorizations_on_patient_id"
    t.index ["patient_id"], name: "index_calendario_cpa_on_primary_per_patient", unique: true, where: "is_primary"
  end

  create_table "calendario_contact_session_credits", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "contact_id", null: false
    t.bigint "granted_by_appointment_id", null: false
    t.bigint "consumed_by_appointment_id"
    t.datetime "consumed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "patient_id"
    t.index ["account_id"], name: "index_calendario_contact_session_credits_on_account_id"
    t.index ["consumed_by_appointment_id"], name: "idx_on_consumed_by_appointment_id_bcc8214905"
    t.index ["contact_id", "consumed_at"], name: "index_calendario_session_credits_on_contact_and_consumed"
    t.index ["contact_id"], name: "index_calendario_contact_session_credits_on_contact_id"
    t.index ["granted_by_appointment_id"], name: "idx_on_granted_by_appointment_id_78ca1bf0dc"
    t.index ["patient_id"], name: "index_calendario_contact_session_credits_on_patient_id"
  end

  create_table "calendario_message_templates", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "key", null: false
    t.string "label", null: false
    t.integer "version", default: 1, null: false
    t.text "body", null: false
    t.jsonb "quick_replies", default: [], null: false
    t.string "status", default: "draft", null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "key", "version"], name: "index_calendario_message_templates_on_account_key_version", unique: true
    t.index ["account_id", "key"], name: "index_one_active_message_template_per_key", unique: true, where: "((status)::text = 'active'::text)"
    t.index ["account_id"], name: "index_calendario_message_templates_on_account_id"
  end

  create_table "calendario_open_days", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "professional_id", null: false
    t.bigint "opened_by_id"
    t.date "date", null: false
    t.integer "time_window", default: 0, null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.time "start_time"
    t.bigint "service_ids", default: [], null: false, array: true
    t.string "payer_kinds", default: [], null: false, array: true
    t.index ["account_id"], name: "index_calendario_open_days_on_account_id"
    t.index ["opened_by_id"], name: "index_calendario_open_days_on_opened_by_id"
    t.index ["professional_id", "date", "time_window"], name: "index_calendario_open_days_on_professional_date_window"
    t.index ["professional_id"], name: "index_calendario_open_days_on_professional_id"
    t.index ["service_ids"], name: "index_calendario_open_days_on_service_ids", using: :gin
  end

  create_table "calendario_patients", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.integer "document_type"
    t.string "document_number"
    t.bigint "eps_affiliation_payer_id"
    t.date "date_of_birth"
    t.string "address"
    t.string "city"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "document_type", "document_number"], name: "index_calendario_patients_on_account_document", unique: true, where: "(document_number IS NOT NULL)"
    t.index ["account_id"], name: "index_calendario_patients_on_account_id"
    t.index ["eps_affiliation_payer_id"], name: "index_calendario_patients_on_eps_affiliation_payer_id"
  end

  create_table "calendario_payers", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.integer "kind", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "name"], name: "index_calendario_payers_on_account_and_name", unique: true
    t.index ["account_id"], name: "index_calendario_payers_on_account_id"
  end

  create_table "calendario_professional_availabilities", force: :cascade do |t|
    t.bigint "professional_id", null: false
    t.integer "weekdays", default: [1, 2, 3, 4, 5], null: false, array: true
    t.time "start_time", null: false
    t.time "end_time", null: false
    t.date "starts_on", null: false
    t.date "ends_on", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["professional_id"], name: "idx_on_professional_id_d68050c101"
  end

  create_table "calendario_professionals", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id"
    t.string "name", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "specialty_id"
    t.index ["account_id", "user_id"], name: "index_calendario_professionals_on_account_and_user", unique: true
    t.index ["account_id"], name: "index_calendario_professionals_on_account_id"
    t.index ["specialty_id"], name: "index_calendario_professionals_on_specialty_id"
    t.index ["user_id"], name: "index_calendario_professionals_on_user_id"
  end

  create_table "calendario_service_prices", force: :cascade do |t|
    t.bigint "service_id", null: false
    t.bigint "payer_id"
    t.integer "price", null: false
    t.integer "copago"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["payer_id"], name: "index_calendario_service_prices_on_payer_id"
    t.index ["service_id", "payer_id"], name: "index_calendario_service_prices_on_service_and_payer", unique: true
    t.index ["service_id"], name: "index_calendario_service_prices_on_service_default", unique: true, where: "(payer_id IS NULL)"
    t.index ["service_id"], name: "index_calendario_service_prices_on_service_id"
  end

  create_table "calendario_service_professionals", force: :cascade do |t|
    t.bigint "service_id", null: false
    t.bigint "professional_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "eps_duration_minutes"
    t.integer "private_duration_minutes"
    t.index ["professional_id"], name: "index_calendario_service_professionals_on_professional_id"
    t.index ["service_id", "professional_id"], name: "index_calendario_svc_profs_on_service_and_professional", unique: true
    t.index ["service_id"], name: "index_calendario_service_professionals_on_service_id"
  end

  create_table "calendario_services", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.integer "duration_minutes", null: false
    t.string "color"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "kind", default: 0, null: false
    t.integer "included_sessions", default: 0, null: false
    t.integer "base_price"
    t.index ["account_id", "name"], name: "index_calendario_services_on_account_and_name", unique: true
    t.index ["account_id"], name: "index_calendario_services_on_account_id"
  end

  create_table "calendario_specialties", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "name"], name: "index_calendario_specialties_on_account_and_name", unique: true
    t.index ["account_id"], name: "index_calendario_specialties_on_account_id"
  end

  create_table "calendario_waitlist_entries", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "contact_id", null: false
    t.bigint "professional_id"
    t.bigint "service_id", null: false
    t.bigint "fulfilled_by_appointment_id"
    t.integer "status", default: 0, null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "origin", default: 0, null: false
    t.bigint "specialty_id"
    t.bigint "patient_id"
    t.index ["account_id"], name: "index_calendario_waitlist_entries_on_account_id"
    t.index ["contact_id"], name: "index_calendario_waitlist_entries_on_contact_id"
    t.index ["fulfilled_by_appointment_id"], name: "idx_on_fulfilled_by_appointment_id_b9a15a3357"
    t.index ["patient_id"], name: "index_calendario_waitlist_entries_on_patient_id"
    t.index ["professional_id", "status"], name: "index_calendario_waitlist_entries_on_professional_status"
    t.index ["professional_id"], name: "index_calendario_waitlist_entries_on_professional_id"
    t.index ["service_id"], name: "index_calendario_waitlist_entries_on_service_id"
    t.index ["specialty_id", "status"], name: "index_calendario_waitlist_entries_on_specialty_status"
    t.index ["specialty_id"], name: "index_calendario_waitlist_entries_on_specialty_id"
  end

  create_table "calendario_waitlist_notes", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_calendario_waitlist_notes_on_account_id"
  end

  create_table "calendario_welcome_bot_flows", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.string "name", null: false
    t.string "match_type", default: "default", null: false
    t.string "match_value"
    t.integer "priority", default: 0, null: false
    t.jsonb "steps", default: [], null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "escalation_message"
    t.jsonb "reminder_schedule", default: [], null: false
    t.boolean "requires_patient_resolution", default: false, null: false
    t.index ["account_id"], name: "index_calendario_welcome_bot_flows_on_account_id"
    t.index ["inbox_id", "match_type"], name: "index_one_active_default_flow_per_inbox", unique: true, where: "(((match_type)::text = 'default'::text) AND (active = true))"
    t.index ["inbox_id"], name: "index_calendario_welcome_bot_flows_on_inbox_id"
  end

  create_table "calendario_working_day_overrides", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.date "date", null: false
    t.boolean "open", default: true, null: false
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_calendario_working_day_overrides_on_account_id"
    t.index ["inbox_id", "date"], name: "index_calendario_working_day_overrides_on_inbox_id_and_date", unique: true
    t.index ["inbox_id"], name: "index_calendario_working_day_overrides_on_inbox_id"
  end

  create_table "calls", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "contact_id", null: false
    t.bigint "message_id"
    t.bigint "accepted_by_agent_id"
    t.string "provider_call_id", null: false
    t.integer "provider", default: 0, null: false
    t.integer "direction", null: false
    t.string "status", default: "ringing", null: false
    t.datetime "started_at"
    t.integer "duration_seconds"
    t.string "end_reason"
    t.jsonb "meta", default: {}
    t.text "transcript"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "contact_id"], name: "index_calls_on_account_id_and_contact_id"
    t.index ["account_id", "conversation_id"], name: "index_calls_on_account_id_and_conversation_id"
    t.index ["account_id", "created_at"], name: "index_calls_on_account_id_and_created_at"
    t.index ["message_id"], name: "index_calls_on_message_id"
    t.index ["provider", "provider_call_id"], name: "index_calls_on_provider_and_provider_call_id", unique: true
  end

  create_table "campaign_recipients", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "campaign_id", null: false
    t.bigint "contact_id", null: false
    t.bigint "inbox_id", null: false
    t.string "source_id"
    t.integer "status", default: 0, null: false
    t.string "error_code"
    t.string "error_title"
    t.text "error_message"
    t.text "message_content"
    t.datetime "sent_at"
    t.datetime "delivered_at"
    t.datetime "read_at"
    t.datetime "failed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "campaign_id"], name: "index_campaign_recipients_on_account_id_and_campaign_id"
    t.index ["account_id"], name: "index_campaign_recipients_on_account_id"
    t.index ["campaign_id", "contact_id"], name: "index_campaign_recipients_on_campaign_id_and_contact_id", unique: true
    t.index ["campaign_id", "status"], name: "index_campaign_recipients_on_campaign_id_and_status"
    t.index ["campaign_id"], name: "index_campaign_recipients_on_campaign_id"
    t.index ["contact_id"], name: "index_campaign_recipients_on_contact_id"
    t.index ["inbox_id"], name: "index_campaign_recipients_on_inbox_id"
    t.index ["source_id"], name: "index_campaign_recipients_on_source_id", unique: true, where: "(source_id IS NOT NULL)"
  end

  create_table "campaigns", force: :cascade do |t|
    t.integer "display_id", null: false
    t.string "title", null: false
    t.text "description"
    t.text "message", null: false
    t.integer "sender_id"
    t.boolean "enabled", default: true
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.jsonb "trigger_rules", default: {}
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "campaign_type", default: 0, null: false
    t.integer "campaign_status", default: 0, null: false
    t.jsonb "audience", default: []
    t.datetime "scheduled_at", precision: nil
    t.boolean "trigger_only_during_business_hours", default: false
    t.jsonb "template_params"
    t.datetime "started_at"
    t.datetime "completed_at"
    t.index ["account_id"], name: "index_campaigns_on_account_id"
    t.index ["campaign_status"], name: "index_campaigns_on_campaign_status"
    t.index ["campaign_type"], name: "index_campaigns_on_campaign_type"
    t.index ["inbox_id"], name: "index_campaigns_on_inbox_id"
    t.index ["scheduled_at"], name: "index_campaigns_on_scheduled_at"
  end

  create_table "canned_responses", id: :serial, force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "short_code"
    t.text "content"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "captain_assistant_responses", force: :cascade do |t|
    t.string "question", null: false
    t.text "answer", null: false
    t.vector "embedding", limit: 1536
    t.bigint "assistant_id", null: false
    t.bigint "documentable_id"
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "status", default: 1, null: false
    t.string "documentable_type"
    t.boolean "edited", default: false, null: false
    t.index ["account_id"], name: "index_captain_assistant_responses_on_account_id"
    t.index ["assistant_id"], name: "index_captain_assistant_responses_on_assistant_id"
    t.index ["documentable_id", "documentable_type"], name: "idx_cap_asst_resp_on_documentable"
    t.index ["embedding"], name: "vector_idx_knowledge_entries_embedding", using: :ivfflat
    t.index ["status"], name: "index_captain_assistant_responses_on_status"
  end

  create_table "captain_assistants", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "account_id", null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "config", default: {}, null: false
    t.jsonb "response_guidelines", default: []
    t.jsonb "guardrails", default: []
    t.index ["account_id"], name: "index_captain_assistants_on_account_id"
  end

  create_table "captain_custom_tools", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "slug", null: false
    t.string "title", null: false
    t.text "description"
    t.string "http_method", default: "GET", null: false
    t.text "endpoint_url", null: false
    t.text "request_template"
    t.text "response_template"
    t.string "auth_type", default: "none"
    t.jsonb "auth_config", default: {}
    t.jsonb "param_schema", default: []
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "slug"], name: "index_captain_custom_tools_on_account_id_and_slug", unique: true
    t.index ["account_id"], name: "index_captain_custom_tools_on_account_id"
  end

  create_table "captain_documents", force: :cascade do |t|
    t.string "name"
    t.text "external_link", null: false
    t.text "content"
    t.bigint "assistant_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "status", default: 0, null: false
    t.jsonb "metadata", default: {}
    t.integer "sync_status"
    t.datetime "last_synced_at"
    t.datetime "last_sync_attempted_at"
    t.index "assistant_id, md5(external_link)", name: "idx_captain_documents_on_assistant_id_and_external_link_md5", unique: true
    t.index ["account_id", "assistant_id", "sync_status", "last_synced_at"], name: "idx_captain_documents_on_account_assistant_sync_stats"
    t.index ["account_id", "sync_status"], name: "index_captain_documents_on_account_id_and_sync_status"
    t.index ["account_id"], name: "index_captain_documents_on_account_id"
    t.index ["assistant_id"], name: "index_captain_documents_on_assistant_id"
    t.index ["status"], name: "index_captain_documents_on_status"
  end

  create_table "captain_faq_observations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "faq_suggestion_id"
    t.string "generated_question", null: false
    t.text "generated_answer", null: false
    t.string "language", default: "en", null: false
    t.integer "status", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_captain_faq_observations_on_account_id"
    t.index ["conversation_id", "faq_suggestion_id"], name: "idx_captain_faq_observations_on_conversation_and_suggestion", unique: true, where: "(faq_suggestion_id IS NOT NULL)"
    t.index ["conversation_id"], name: "index_captain_faq_observations_on_conversation_id"
    t.index ["faq_suggestion_id"], name: "index_captain_faq_observations_on_faq_suggestion_id"
  end

  create_table "captain_faq_suggestions", force: :cascade do |t|
    t.string "question", null: false
    t.text "answer", null: false
    t.vector "embedding", limit: 1536
    t.bigint "assistant_id", null: false
    t.bigint "account_id", null: false
    t.string "language", default: "en", null: false
    t.integer "source_count", default: 0, null: false
    t.integer "status", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "assistant_id", "status", "language"], name: "idx_cap_faq_suggestions_on_account_assistant_status_language"
    t.index ["account_id"], name: "index_captain_faq_suggestions_on_account_id"
    t.index ["assistant_id"], name: "index_captain_faq_suggestions_on_assistant_id"
    t.index ["embedding"], name: "vector_idx_captain_faq_suggestions_embedding", opclass: :vector_cosine_ops, using: :ivfflat
  end

  create_table "captain_inboxes", force: :cascade do |t|
    t.bigint "captain_assistant_id", null: false
    t.bigint "inbox_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["captain_assistant_id", "inbox_id"], name: "index_captain_inboxes_on_captain_assistant_id_and_inbox_id", unique: true
    t.index ["captain_assistant_id"], name: "index_captain_inboxes_on_captain_assistant_id"
    t.index ["inbox_id"], name: "index_captain_inboxes_on_inbox_id"
  end

  create_table "captain_message_reports", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "message_id", null: false
    t.bigint "user_id", null: false
    t.string "report_reason", null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_captain_message_reports_on_account_id"
    t.index ["conversation_id"], name: "index_captain_message_reports_on_conversation_id"
    t.index ["message_id"], name: "index_captain_message_reports_on_message_id"
    t.index ["user_id"], name: "index_captain_message_reports_on_user_id"
  end

  create_table "captain_scenarios", force: :cascade do |t|
    t.string "title"
    t.text "description"
    t.text "instruction"
    t.jsonb "tools", default: []
    t.boolean "enabled", default: true, null: false
    t.bigint "assistant_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_captain_scenarios_on_account_id"
    t.index ["assistant_id", "enabled"], name: "index_captain_scenarios_on_assistant_id_and_enabled"
    t.index ["assistant_id"], name: "index_captain_scenarios_on_assistant_id"
    t.index ["enabled"], name: "index_captain_scenarios_on_enabled"
  end

  create_table "cartera_alertas", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "tipo", null: false
    t.bigint "cliente_id"
    t.bigint "factura_id"
    t.decimal "valor_en_riesgo", precision: 18, scale: 2
    t.datetime "fecha_limite"
    t.text "mensaje", null: false
    t.boolean "leida", default: false, null: false
    t.boolean "util"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "tipo", "factura_id"], name: "index_cartera_alertas_on_account_id_and_tipo_and_factura_id", unique: true
    t.index ["account_id"], name: "index_cartera_alertas_on_account_id"
    t.index ["cliente_id"], name: "index_cartera_alertas_on_cliente_id"
    t.index ["factura_id"], name: "index_cartera_alertas_on_factura_id"
  end

  create_table "cartera_aplicaciones_pago", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "pago_id", null: false
    t.bigint "factura_id", null: false
    t.decimal "valor_aplicado", precision: 18, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_cartera_aplicaciones_pago_on_account_id"
    t.index ["factura_id"], name: "index_cartera_aplicaciones_pago_on_factura_id"
    t.index ["pago_id"], name: "index_cartera_aplicaciones_pago_on_pago_id"
  end

  create_table "cartera_campana_reglas", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "campana_id", null: false
    t.integer "orden", null: false
    t.string "accion", default: "enviar", null: false
    t.jsonb "condiciones", default: {}, null: false
    t.string "plantilla_whatsapp_content_sid"
    t.bigint "plantilla_email_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_cartera_campana_reglas_on_account_id"
    t.index ["campana_id", "orden"], name: "index_cartera_campana_reglas_on_campana_id_and_orden", unique: true
    t.index ["campana_id"], name: "index_cartera_campana_reglas_on_campana_id"
    t.index ["plantilla_email_id"], name: "index_cartera_campana_reglas_on_plantilla_email_id"
  end

  create_table "cartera_campanas", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "nombre", null: false
    t.string "estado", default: "borrador", null: false
    t.bigint "inbox_whatsapp_id"
    t.bigint "inbox_email_id"
    t.bigint "captain_assistant_id"
    t.integer "dias_envio", default: [], null: false, array: true
    t.string "autorizacion_fuente"
    t.text "autorizacion_detalle"
    t.bigint "autorizacion_confirmada_por_user_id"
    t.datetime "autorizacion_confirmada_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "activada_en"
    t.jsonb "horas_envio", default: {}, null: false
    t.index ["account_id"], name: "idx_cartera_campanas_una_activa_por_cuenta", unique: true, where: "((estado)::text = 'activa'::text)"
    t.index ["account_id"], name: "index_cartera_campanas_on_account_id"
    t.index ["captain_assistant_id"], name: "index_cartera_campanas_on_captain_assistant_id"
    t.index ["inbox_email_id"], name: "index_cartera_campanas_on_inbox_email_id"
    t.index ["inbox_whatsapp_id"], name: "index_cartera_campanas_on_inbox_whatsapp_id"
  end

  create_table "cartera_canales_bloqueados", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "cliente_id", null: false
    t.string "canal", null: false
    t.string "razon", null: false
    t.string "codigo_error"
    t.text "detalle"
    t.datetime "bloqueado_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "cliente_id", "canal"], name: "idx_on_account_id_cliente_id_canal_356d270b46", unique: true
    t.index ["account_id"], name: "index_cartera_canales_bloqueados_on_account_id"
    t.index ["cliente_id"], name: "index_cartera_canales_bloqueados_on_cliente_id"
  end

  create_table "cartera_casos", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "cliente_id", null: false
    t.string "estado", default: "abierto", null: false
    t.jsonb "factores_score"
    t.string "nivel_escalamiento", default: "persuasivo", null: false
    t.boolean "no_cobrar", default: false, null: false
    t.string "razon_no_cobrar"
    t.boolean "revisado", default: false, null: false
    t.boolean "descartado", default: false, null: false
    t.decimal "saldo_abierto", precision: 18, scale: 2
    t.integer "puntaje_riesgo"
    t.integer "score_credito"
    t.decimal "total_facturado_historico", precision: 18, scale: 2
    t.integer "facturas_abiertas_cantidad"
    t.datetime "fecha_primera_factura"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "tramo"
    t.integer "dias_vencido_max"
    t.datetime "excluido_hasta"
    t.string "excluido_motivo"
    t.bigint "excluido_por_user_id"
    t.index ["account_id", "cliente_id"], name: "index_cartera_casos_on_account_id_and_cliente_id", unique: true
    t.index ["account_id"], name: "index_cartera_casos_on_account_id"
    t.index ["cliente_id"], name: "index_cartera_casos_on_cliente_id"
    t.index ["excluido_por_user_id"], name: "index_cartera_casos_on_excluido_por_user_id"
    t.index ["puntaje_riesgo"], name: "index_cartera_casos_on_puntaje_riesgo"
    t.index ["saldo_abierto"], name: "index_cartera_casos_on_saldo_abierto"
    t.index ["tramo"], name: "index_cartera_casos_on_tramo"
  end

  create_table "cartera_clientes", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "contact_id"
    t.string "external_id", null: false
    t.integer "tipo_deudor", null: false
    t.string "identificacion", null: false
    t.string "nombre", null: false
    t.string "email"
    t.string "telefono"
    t.string "sucursal"
    t.decimal "cupo_asignado", precision: 18, scale: 2
    t.boolean "es_estrategico", default: false, null: false
    t.integer "grupo_control"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "external_id"], name: "index_cartera_clientes_on_account_id_and_external_id", unique: true
    t.index ["account_id"], name: "index_cartera_clientes_on_account_id"
    t.index ["contact_id"], name: "index_cartera_clientes_on_contact_id"
  end

  create_table "cartera_corridas_sync", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "conector", null: false
    t.datetime "inicio", null: false
    t.datetime "fin"
    t.string "estado", default: "en_progreso", null: false
    t.integer "registros_procesados", default: 0, null: false
    t.jsonb "errores"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_cartera_corridas_sync_on_account_id"
  end

  create_table "cartera_envios", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "campana_id", null: false
    t.bigint "campana_regla_id"
    t.bigint "cliente_id", null: false
    t.bigint "factura_ids", default: [], null: false, array: true
    t.decimal "saldo_al_enviar", precision: 18, scale: 2
    t.string "tramo_al_enviar"
    t.integer "dias_vencido_max_al_enviar"
    t.string "canal"
    t.bigint "message_id"
    t.string "estado", default: "programado", null: false
    t.text "razon_omision"
    t.string "resultado"
    t.string "categoria_plantilla"
    t.decimal "costo_estimado", precision: 10, scale: 4
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "modo_prueba", default: false, null: false
    t.index ["account_id", "cliente_id", "created_at"], name: "idx_on_account_id_cliente_id_created_at_4dba3b5ef9"
    t.index ["account_id"], name: "index_cartera_envios_on_account_id"
    t.index ["campana_id"], name: "index_cartera_envios_on_campana_id"
    t.index ["campana_regla_id"], name: "index_cartera_envios_on_campana_regla_id"
    t.index ["cliente_id"], name: "index_cartera_envios_on_cliente_id"
    t.index ["factura_ids"], name: "index_cartera_envios_on_factura_ids", using: :gin
    t.index ["message_id"], name: "index_cartera_envios_on_message_id"
  end

  create_table "cartera_eventos_radian", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "factura_id", null: false
    t.integer "tipo_evento", null: false
    t.datetime "fecha", null: false
    t.string "fuente", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "factura_id", "tipo_evento"], name: "idx_cartera_eventos_radian_account_factura_tipo", unique: true
    t.index ["account_id"], name: "index_cartera_eventos_radian_on_account_id"
    t.index ["factura_id"], name: "index_cartera_eventos_radian_on_factura_id"
  end

  create_table "cartera_facturas", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "cliente_id", null: false
    t.string "external_id", null: false
    t.string "numero", null: false
    t.string "cufe"
    t.datetime "fecha_emision", null: false
    t.datetime "fecha_vencimiento", null: false
    t.decimal "valor_total", precision: 18, scale: 2, null: false
    t.decimal "saldo_pendiente", precision: 18, scale: 2, null: false
    t.integer "ultimo_tramo_notificado"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "cliente_id"], name: "index_cartera_facturas_on_account_id_and_cliente_id"
    t.index ["account_id", "external_id"], name: "index_cartera_facturas_on_account_id_and_external_id", unique: true
    t.index ["account_id", "fecha_vencimiento"], name: "index_cartera_facturas_on_account_id_and_fecha_vencimiento"
    t.index ["account_id"], name: "index_cartera_facturas_on_account_id"
    t.index ["cliente_id"], name: "index_cartera_facturas_on_cliente_id"
  end

  create_table "cartera_notas_credito", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "factura_id", null: false
    t.string "external_id", null: false
    t.decimal "valor", precision: 18, scale: 2, null: false
    t.datetime "fecha", null: false
    t.string "motivo"
    t.datetime "created_at", null: false
    t.index ["account_id", "external_id"], name: "index_cartera_notas_credito_on_account_id_and_external_id", unique: true
    t.index ["account_id"], name: "index_cartera_notas_credito_on_account_id"
    t.index ["factura_id"], name: "index_cartera_notas_credito_on_factura_id"
  end

  create_table "cartera_pagos", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "cliente_id", null: false
    t.string "external_id", null: false
    t.datetime "fecha", null: false
    t.decimal "valor", precision: 18, scale: 2, null: false
    t.string "medio_pago"
    t.datetime "created_at", null: false
    t.index ["account_id", "external_id"], name: "index_cartera_pagos_on_account_id_and_external_id", unique: true
    t.index ["account_id"], name: "index_cartera_pagos_on_account_id"
    t.index ["cliente_id"], name: "index_cartera_pagos_on_cliente_id"
  end

  create_table "cartera_pesos_riesgo", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.decimal "mora_actual", precision: 5, scale: 4, default: "0.2", null: false
    t.decimal "pagos_tardios", precision: 5, scale: 4, default: "0.25", null: false
    t.decimal "saldo_abierto", precision: 5, scale: 4, default: "0.2", null: false
    t.decimal "cupo_utilizado", precision: 5, scale: 4, default: "0.1", null: false
    t.decimal "antiguedad_relacion", precision: 5, scale: 4, default: "0.1", null: false
    t.decimal "cartera_vencida_pct", precision: 5, scale: 4, default: "0.1", null: false
    t.decimal "total_facturado", precision: 5, scale: 4, default: "0.05", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_cartera_pesos_riesgo_on_account_id", unique: true
  end

  create_table "cartera_plantillas_email", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "nombre", null: false
    t.string "asunto", null: false
    t.text "cuerpo_html", null: false
    t.jsonb "variables", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "nombre"], name: "index_cartera_plantillas_email_on_account_id_and_nombre", unique: true
    t.index ["account_id"], name: "index_cartera_plantillas_email_on_account_id"
  end

  create_table "cartera_plantillas_whatsapp", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "nombre", null: false
    t.string "categoria", null: false
    t.string "tipo", default: "text", null: false
    t.string "idioma", default: "es", null: false
    t.text "cuerpo", null: false
    t.jsonb "variables", default: {}
    t.string "content_sid"
    t.string "estado", default: "borrador", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "nombre"], name: "index_cartera_plantillas_whatsapp_on_account_id_and_nombre", unique: true
    t.index ["account_id"], name: "index_cartera_plantillas_whatsapp_on_account_id"
    t.index ["content_sid"], name: "index_cartera_plantillas_whatsapp_on_content_sid"
  end

  create_table "cartera_snapshots_cliente", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "cliente_id", null: false
    t.datetime "fecha_snapshot", null: false
    t.decimal "saldo_abierto", precision: 18, scale: 2
    t.string "tramo"
    t.integer "dias_vencido_max"
    t.integer "puntaje_riesgo"
    t.integer "score_credito"
    t.integer "facturas_abiertas_cantidad"
    t.decimal "total_facturado_historico", precision: 18, scale: 2
    t.boolean "no_cobrar", default: false, null: false
    t.string "nivel_escalamiento"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "cliente_id", "fecha_snapshot"], name: "idx_snapshots_cliente_unico_por_fecha", unique: true
    t.index ["account_id"], name: "index_cartera_snapshots_cliente_on_account_id"
    t.index ["cliente_id"], name: "index_cartera_snapshots_cliente_on_cliente_id"
  end

  create_table "cartera_tarifas_mensajeria", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "categoria", null: false
    t.decimal "costo", precision: 10, scale: 4, null: false
    t.datetime "actualizado_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "categoria"], name: "index_cartera_tarifas_mensajeria_on_account_id_and_categoria", unique: true
    t.index ["account_id"], name: "index_cartera_tarifas_mensajeria_on_account_id"
  end

  create_table "categories", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "portal_id", null: false
    t.string "name"
    t.text "description"
    t.integer "position"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "locale", default: "en"
    t.string "slug", null: false
    t.bigint "parent_category_id"
    t.bigint "associated_category_id"
    t.string "icon", default: ""
    t.string "icon_color", default: ""
    t.index ["associated_category_id"], name: "index_categories_on_associated_category_id"
    t.index ["locale", "account_id"], name: "index_categories_on_locale_and_account_id"
    t.index ["locale"], name: "index_categories_on_locale"
    t.index ["parent_category_id"], name: "index_categories_on_parent_category_id"
    t.index ["slug", "locale", "portal_id"], name: "index_categories_on_slug_and_locale_and_portal_id", unique: true
  end

  create_table "channel_api", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "webhook_url"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "identifier"
    t.string "hmac_token"
    t.boolean "hmac_mandatory", default: false
    t.jsonb "additional_attributes", default: {}
    t.string "secret"
    t.index ["hmac_token"], name: "index_channel_api_on_hmac_token", unique: true
    t.index ["identifier"], name: "index_channel_api_on_identifier", unique: true
  end

  create_table "channel_email", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "email", null: false
    t.string "forward_to_email", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "imap_enabled", default: false
    t.string "imap_address", default: ""
    t.integer "imap_port", default: 0
    t.string "imap_login", default: ""
    t.string "imap_password", default: ""
    t.boolean "imap_enable_ssl", default: true
    t.boolean "smtp_enabled", default: false
    t.string "smtp_address", default: ""
    t.integer "smtp_port", default: 0
    t.string "smtp_login", default: ""
    t.string "smtp_password", default: ""
    t.string "smtp_domain", default: ""
    t.boolean "smtp_enable_starttls_auto", default: true
    t.string "smtp_authentication", default: "login"
    t.string "smtp_openssl_verify_mode", default: "none"
    t.boolean "smtp_enable_ssl_tls", default: false
    t.jsonb "provider_config", default: {}
    t.string "provider"
    t.boolean "verified_for_sending", default: false, null: false
    t.string "imap_authentication", default: "plain"
    t.index ["email"], name: "index_channel_email_on_email", unique: true
    t.index ["forward_to_email"], name: "index_channel_email_on_forward_to_email", unique: true
  end

  create_table "channel_facebook_pages", id: :serial, force: :cascade do |t|
    t.string "page_id", null: false
    t.string "user_access_token", null: false
    t.string "page_access_token", null: false
    t.integer "account_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "instagram_id"
    t.index ["page_id", "account_id"], name: "index_channel_facebook_pages_on_page_id_and_account_id", unique: true
    t.index ["page_id"], name: "index_channel_facebook_pages_on_page_id"
  end

  create_table "channel_instagram", force: :cascade do |t|
    t.string "access_token", null: false
    t.datetime "expires_at", null: false
    t.integer "account_id", null: false
    t.string "instagram_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["instagram_id"], name: "index_channel_instagram_on_instagram_id", unique: true
  end

  create_table "channel_line", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "line_channel_id", null: false
    t.string "line_channel_secret", null: false
    t.string "line_channel_token", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["line_channel_id"], name: "index_channel_line_on_line_channel_id", unique: true
  end

  create_table "channel_sms", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "phone_number", null: false
    t.string "provider", default: "default"
    t.jsonb "provider_config", default: {}
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["phone_number"], name: "index_channel_sms_on_phone_number", unique: true
  end

  create_table "channel_telegram", force: :cascade do |t|
    t.string "bot_name"
    t.integer "account_id", null: false
    t.string "bot_token", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["bot_token"], name: "index_channel_telegram_on_bot_token", unique: true
  end

  create_table "channel_tiktok", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "business_id", null: false
    t.string "access_token", null: false
    t.datetime "expires_at", null: false
    t.string "refresh_token", null: false
    t.datetime "refresh_token_expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["business_id"], name: "index_channel_tiktok_on_business_id", unique: true
  end

  create_table "channel_twilio_sms", force: :cascade do |t|
    t.string "phone_number"
    t.string "auth_token", null: false
    t.string "account_sid", null: false
    t.integer "account_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "medium", default: 0
    t.string "messaging_service_sid"
    t.string "api_key_sid"
    t.jsonb "content_templates", default: {}
    t.datetime "content_templates_last_updated"
    t.boolean "voice_enabled", default: false, null: false
    t.string "twiml_app_sid"
    t.string "api_key_secret"
    t.jsonb "provider_config", default: {}
    t.index ["account_sid", "phone_number"], name: "index_channel_twilio_sms_on_account_sid_and_phone_number", unique: true
    t.index ["messaging_service_sid"], name: "index_channel_twilio_sms_on_messaging_service_sid", unique: true
    t.index ["phone_number"], name: "index_channel_twilio_sms_on_phone_number", unique: true
  end

  create_table "channel_twitter_profiles", force: :cascade do |t|
    t.string "profile_id", null: false
    t.string "twitter_access_token", null: false
    t.string "twitter_access_token_secret", null: false
    t.integer "account_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "tweets_enabled", default: true
    t.index ["account_id", "profile_id"], name: "index_channel_twitter_profiles_on_account_id_and_profile_id", unique: true
  end

  create_table "channel_voice", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "phone_number", null: false
    t.jsonb "provider_config", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "phone_number"], name: "index_channel_voice_on_account_id_and_phone_number", unique: true
    t.index ["account_id"], name: "index_channel_voice_on_account_id"
  end

  create_table "channel_web_widgets", id: :serial, force: :cascade do |t|
    t.string "website_url"
    t.integer "account_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "website_token"
    t.string "widget_color", default: "#1f93ff"
    t.string "welcome_title"
    t.string "welcome_tagline"
    t.integer "feature_flags", default: 7, null: false
    t.integer "reply_time", default: 0
    t.string "hmac_token"
    t.boolean "pre_chat_form_enabled", default: false
    t.jsonb "pre_chat_form_options", default: {}
    t.boolean "hmac_mandatory", default: false
    t.boolean "continuity_via_email", default: true, null: false
    t.text "allowed_domains", default: ""
    t.index ["hmac_token"], name: "index_channel_web_widgets_on_hmac_token", unique: true
    t.index ["website_token"], name: "index_channel_web_widgets_on_website_token", unique: true
  end

  create_table "channel_whatsapp", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "phone_number", null: false
    t.string "provider", default: "default"
    t.jsonb "provider_config", default: {}
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.jsonb "message_templates", default: {}
    t.datetime "message_templates_last_updated", precision: nil
    t.jsonb "phone_number_health", default: {}, null: false
    t.datetime "phone_number_health_checked_at"
    t.string "phone_number_health_error", limit: 500
    t.text "business_management_token"
    t.index ["phone_number"], name: "index_channel_whatsapp_on_phone_number", unique: true
    t.index ["phone_number_health_checked_at"], name: "index_channel_whatsapp_on_phone_number_health_checked_at"
  end

  create_table "companies", force: :cascade do |t|
    t.string "name", null: false
    t.string "domain"
    t.text "description"
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "contacts_count", default: 0, null: false
    t.jsonb "additional_attributes", default: {}
    t.jsonb "custom_attributes", default: {}
    t.datetime "last_activity_at", precision: nil
    t.index ["account_id", "domain"], name: "index_companies_on_account_and_domain", unique: true, where: "(domain IS NOT NULL)"
    t.index ["account_id"], name: "index_companies_on_account_id"
    t.index ["name", "account_id"], name: "index_companies_on_name_and_account_id"
  end

  create_table "contact_inboxes", force: :cascade do |t|
    t.bigint "contact_id"
    t.bigint "inbox_id"
    t.text "source_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "hmac_verified", default: false
    t.string "pubsub_token"
    t.index ["contact_id"], name: "index_contact_inboxes_on_contact_id"
    t.index ["inbox_id", "source_id"], name: "index_contact_inboxes_on_inbox_id_and_source_id", unique: true
    t.index ["inbox_id"], name: "index_contact_inboxes_on_inbox_id"
    t.index ["pubsub_token"], name: "index_contact_inboxes_on_pubsub_token", unique: true
    t.index ["source_id"], name: "index_contact_inboxes_on_source_id"
  end

  create_table "contacts", id: :serial, force: :cascade do |t|
    t.string "name", default: ""
    t.string "email"
    t.string "phone_number"
    t.integer "account_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.jsonb "additional_attributes", default: {}
    t.string "identifier"
    t.jsonb "custom_attributes", default: {}
    t.datetime "last_activity_at", precision: nil
    t.integer "contact_type", default: 0
    t.string "middle_name", default: ""
    t.string "last_name", default: ""
    t.string "location", default: ""
    t.string "country_code", default: ""
    t.boolean "blocked", default: false, null: false
    t.bigint "company_id"
    t.boolean "internal", default: false, null: false
    t.integer "document_type"
    t.string "secondary_phone_number"
    t.bigint "payer_id"
    t.index "lower((email)::text), account_id", name: "index_contacts_on_lower_email_account_id"
    t.index ["account_id", "contact_type"], name: "index_contacts_on_account_id_and_contact_type"
    t.index ["account_id", "email", "phone_number", "identifier"], name: "index_contacts_on_nonempty_fields", where: "(((email)::text <> ''::text) OR ((phone_number)::text <> ''::text) OR ((identifier)::text <> ''::text))"
    t.index ["account_id", "last_activity_at"], name: "index_contacts_on_account_id_and_last_activity_at", order: { last_activity_at: "DESC NULLS LAST" }
    t.index ["account_id"], name: "index_contacts_on_account_id"
    t.index ["account_id"], name: "index_resolved_contact_account_id", where: "(((email)::text <> ''::text) OR ((phone_number)::text <> ''::text) OR ((identifier)::text <> ''::text))"
    t.index ["blocked"], name: "index_contacts_on_blocked"
    t.index ["company_id"], name: "index_contacts_on_company_id"
    t.index ["email", "account_id"], name: "uniq_email_per_account_contact", unique: true
    t.index ["identifier", "account_id"], name: "uniq_identifier_per_account_contact", unique: true
    t.index ["internal"], name: "index_contacts_on_internal"
    t.index ["name", "email", "phone_number", "identifier"], name: "index_contacts_on_name_email_phone_number_identifier", opclass: :gin_trgm_ops, using: :gin
    t.index ["payer_id"], name: "index_contacts_on_payer_id"
    t.index ["phone_number", "account_id"], name: "index_contacts_on_phone_number_and_account_id"
  end

  create_table "conversation_outcomes", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "assistant_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "inbox_id", null: false
    t.datetime "first_captain_reply_at"
    t.datetime "last_captain_reply_at"
    t.integer "captain_reply_count", default: 0, null: false
    t.datetime "first_human_reply_at"
    t.datetime "handoff_at"
    t.string "handoff_reason_category"
    t.datetime "resolved_at"
    t.integer "csat_rating"
    t.datetime "csat_received_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "episode_trigger", default: "initial", null: false
    t.datetime "started_at", null: false
    t.datetime "ended_at"
    t.index ["account_id", "assistant_id", "handoff_at"], name: "idx_conversation_outcomes_on_assistant_handoff_at"
    t.index ["account_id", "assistant_id", "resolved_at"], name: "idx_conversation_outcomes_on_assistant_resolved_at"
    t.index ["account_id", "assistant_id", "started_at"], name: "idx_conversation_outcomes_on_assistant_started_at"
    t.index ["account_id", "conversation_id", "started_at"], name: "idx_conversation_outcomes_unique_boundary", unique: true
    t.index ["account_id", "conversation_id"], name: "idx_conversation_outcomes_initial_episode", unique: true, where: "((episode_trigger)::text = 'initial'::text)"
    t.index ["account_id", "conversation_id"], name: "idx_conversation_outcomes_open_episode", unique: true, where: "(ended_at IS NULL)"
    t.index ["account_id"], name: "index_conversation_outcomes_on_account_id"
    t.index ["assistant_id"], name: "index_conversation_outcomes_on_assistant_id"
    t.index ["conversation_id"], name: "index_conversation_outcomes_on_conversation_id"
    t.index ["inbox_id"], name: "index_conversation_outcomes_on_inbox_id"
  end

  create_table "conversation_participants", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.bigint "conversation_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["account_id"], name: "index_conversation_participants_on_account_id"
    t.index ["conversation_id"], name: "index_conversation_participants_on_conversation_id"
    t.index ["user_id", "conversation_id"], name: "index_conversation_participants_on_user_id_and_conversation_id", unique: true
    t.index ["user_id"], name: "index_conversation_participants_on_user_id"
  end

  create_table "conversations", id: :serial, force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "inbox_id", null: false
    t.integer "status", default: 0, null: false
    t.integer "assignee_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "contact_id"
    t.integer "display_id", null: false
    t.datetime "contact_last_seen_at", precision: nil
    t.datetime "agent_last_seen_at", precision: nil
    t.jsonb "additional_attributes", default: {}
    t.bigint "contact_inbox_id"
    t.uuid "uuid", default: -> { "gen_random_uuid()" }, null: false
    t.string "identifier"
    t.datetime "last_activity_at", precision: nil, default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.bigint "team_id"
    t.bigint "campaign_id"
    t.datetime "snoozed_until", precision: nil
    t.jsonb "custom_attributes", default: {}
    t.datetime "assignee_last_seen_at", precision: nil
    t.datetime "first_reply_created_at", precision: nil
    t.integer "priority"
    t.bigint "sla_policy_id"
    t.datetime "waiting_since"
    t.bigint "assignee_agent_bot_id"
    t.string "cached_label_list"
    t.datetime "status_changed_at"
    t.string "ai_assignee_type"
    t.index ["account_id", "display_id"], name: "index_conversations_on_account_id_and_display_id", unique: true
    t.index ["account_id", "id"], name: "index_conversations_on_id_and_account_id"
    t.index ["account_id", "inbox_id", "status", "assignee_id"], name: "conv_acid_inbid_stat_asgnid_idx"
    t.index ["account_id", "status", "created_at"], name: "index_conversations_on_account_id_status_created_at"
    t.index ["account_id"], name: "index_conversations_on_account_id"
    t.index ["assignee_id", "account_id"], name: "index_conversations_on_assignee_id_and_account_id"
    t.index ["campaign_id"], name: "index_conversations_on_campaign_id"
    t.index ["contact_id"], name: "index_conversations_on_contact_id"
    t.index ["contact_inbox_id"], name: "index_conversations_on_contact_inbox_id"
    t.index ["created_at"], name: "index_conversations_on_created_at"
    t.index ["first_reply_created_at"], name: "index_conversations_on_first_reply_created_at"
    t.index ["identifier", "account_id"], name: "index_conversations_on_identifier_and_account_id"
    t.index ["inbox_id"], name: "index_conversations_on_inbox_id"
    t.index ["priority"], name: "index_conversations_on_priority"
    t.index ["status", "account_id"], name: "index_conversations_on_status_and_account_id"
    t.index ["status", "priority"], name: "index_conversations_on_status_and_priority"
    t.index ["team_id"], name: "index_conversations_on_team_id"
    t.index ["uuid"], name: "index_conversations_on_uuid", unique: true
    t.index ["waiting_since"], name: "index_conversations_on_waiting_since"
  end

  create_table "copilot_messages", force: :cascade do |t|
    t.bigint "copilot_thread_id", null: false
    t.bigint "account_id", null: false
    t.jsonb "message", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "message_type", default: 0
    t.index ["account_id"], name: "index_copilot_messages_on_account_id"
    t.index ["copilot_thread_id"], name: "index_copilot_messages_on_copilot_thread_id"
  end

  create_table "copilot_threads", force: :cascade do |t|
    t.string "title", null: false
    t.bigint "user_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "assistant_id"
    t.index ["account_id"], name: "index_copilot_threads_on_account_id"
    t.index ["assistant_id"], name: "index_copilot_threads_on_assistant_id"
    t.index ["user_id"], name: "index_copilot_threads_on_user_id"
  end

  create_table "csat_survey_responses", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "message_id", null: false
    t.integer "rating", null: false
    t.text "feedback_message"
    t.bigint "contact_id", null: false
    t.bigint "assigned_agent_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.text "csat_review_notes"
    t.datetime "review_notes_updated_at"
    t.bigint "review_notes_updated_by_id"
    t.index ["account_id"], name: "index_csat_survey_responses_on_account_id"
    t.index ["assigned_agent_id"], name: "index_csat_survey_responses_on_assigned_agent_id"
    t.index ["contact_id"], name: "index_csat_survey_responses_on_contact_id"
    t.index ["conversation_id"], name: "index_csat_survey_responses_on_conversation_id"
    t.index ["message_id"], name: "index_csat_survey_responses_on_message_id", unique: true
    t.index ["review_notes_updated_by_id"], name: "index_csat_survey_responses_on_review_notes_updated_by_id"
  end

  create_table "custom_attribute_definitions", force: :cascade do |t|
    t.string "attribute_display_name"
    t.string "attribute_key"
    t.integer "attribute_display_type", default: 0
    t.integer "default_value"
    t.integer "attribute_model", default: 0
    t.bigint "account_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.text "attribute_description"
    t.jsonb "attribute_values", default: []
    t.string "regex_pattern"
    t.string "regex_cue"
    t.index ["account_id"], name: "index_custom_attribute_definitions_on_account_id"
    t.index ["attribute_key", "attribute_model", "account_id"], name: "attribute_key_model_index", unique: true
  end

  create_table "custom_filters", force: :cascade do |t|
    t.string "name", null: false
    t.integer "filter_type", default: 0, null: false
    t.jsonb "query", default: "{}", null: false
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["account_id"], name: "index_custom_filters_on_account_id"
    t.index ["user_id"], name: "index_custom_filters_on_user_id"
  end

  create_table "custom_roles", force: :cascade do |t|
    t.string "name"
    t.string "description"
    t.bigint "account_id", null: false
    t.text "permissions", default: [], array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_custom_roles_on_account_id"
  end

  create_table "dashboard_apps", force: :cascade do |t|
    t.string "title", null: false
    t.jsonb "content", default: []
    t.bigint "account_id", null: false
    t.bigint "user_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["account_id"], name: "index_dashboard_apps_on_account_id"
    t.index ["user_id"], name: "index_dashboard_apps_on_user_id"
  end

  create_table "data_import_errors", force: :cascade do |t|
    t.bigint "data_import_id", null: false
    t.bigint "data_import_item_id"
    t.string "source_object_type"
    t.string "source_object_id"
    t.string "error_code", null: false
    t.text "message"
    t.jsonb "details", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["data_import_id"], name: "index_data_import_errors_on_data_import_id"
    t.index ["data_import_item_id"], name: "index_data_import_errors_on_data_import_item_id"
    t.index ["source_object_type", "source_object_id"], name: "idx_data_import_errors_on_source"
  end

  create_table "data_import_items", force: :cascade do |t|
    t.bigint "data_import_id", null: false
    t.string "source_provider", null: false
    t.string "source_object_type", null: false
    t.string "source_object_id", null: false
    t.integer "status", default: 0, null: false
    t.string "chatwoot_record_type"
    t.bigint "chatwoot_record_id"
    t.integer "attempt_count", default: 0, null: false
    t.string "last_error_code"
    t.text "last_error_message"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["chatwoot_record_type", "chatwoot_record_id"], name: "idx_data_import_items_on_record"
    t.index ["data_import_id", "source_object_type", "source_object_id"], name: "idx_data_import_items_on_import_and_source", unique: true
    t.index ["data_import_id"], name: "index_data_import_items_on_data_import_id"
    t.index ["source_provider", "source_object_type", "source_object_id"], name: "idx_data_import_items_on_source"
  end

  create_table "data_import_mappings", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "data_import_id", null: false
    t.string "source_provider", null: false
    t.string "source_object_type", null: false
    t.string "source_object_id", null: false
    t.string "chatwoot_record_type", null: false
    t.bigint "chatwoot_record_id", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "source_provider", "source_object_type", "source_object_id"], name: "idx_data_import_mappings_on_account_and_source", unique: true
    t.index ["chatwoot_record_type", "chatwoot_record_id"], name: "idx_data_import_mappings_on_record"
    t.index ["data_import_id"], name: "index_data_import_mappings_on_data_import_id"
  end

  create_table "data_imports", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "data_type", null: false
    t.integer "status", default: 0, null: false
    t.text "processing_errors"
    t.integer "total_records"
    t.integer "processed_records"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "name"
    t.string "source_type"
    t.string "source_provider"
    t.jsonb "import_types", default: [], null: false
    t.integer "initiated_by_id"
    t.text "access_token"
    t.jsonb "source_metadata", default: {}, null: false
    t.jsonb "stats", default: {}, null: false
    t.jsonb "cursor", default: {}, null: false
    t.datetime "started_at"
    t.datetime "completed_at"
    t.datetime "abandoned_at"
    t.datetime "last_error_at"
    t.index ["account_id"], name: "index_data_imports_on_account_id"
    t.index ["initiated_by_id"], name: "index_data_imports_on_initiated_by_id"
    t.index ["source_provider"], name: "index_data_imports_on_source_provider"
  end

  create_table "email_templates", force: :cascade do |t|
    t.string "name", null: false
    t.text "body", null: false
    t.integer "account_id"
    t.integer "template_type", default: 1
    t.integer "locale", default: 0, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "inbox_id"
    t.index ["account_id", "name", "template_type", "locale"], name: "index_email_templates_on_account_scope", unique: true, where: "((account_id IS NOT NULL) AND (inbox_id IS NULL))"
    t.index ["inbox_id", "name", "template_type", "locale"], name: "index_email_templates_on_inbox_scope", unique: true, where: "(inbox_id IS NOT NULL)"
    t.index ["inbox_id"], name: "index_email_templates_on_inbox_id"
    t.index ["name", "template_type", "locale"], name: "index_email_templates_on_installation_scope", unique: true, where: "((account_id IS NULL) AND (inbox_id IS NULL))"
  end

  create_table "folders", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "category_id", null: false
    t.string "name"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "import_whatsapp_chat_batches", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "contact_id"
    t.bigint "created_by_id"
    t.string "us_sender_name", null: false
    t.string "phone_number", null: false
    t.string "original_filename"
    t.integer "status", default: 0, null: false
    t.text "error_message"
    t.jsonb "stats", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_import_whatsapp_chat_batches_on_account_id"
    t.index ["contact_id"], name: "index_import_whatsapp_chat_batches_on_contact_id"
    t.index ["created_by_id"], name: "index_import_whatsapp_chat_batches_on_created_by_id"
    t.index ["inbox_id"], name: "index_import_whatsapp_chat_batches_on_inbox_id"
  end

  create_table "inbox_assignment_policies", force: :cascade do |t|
    t.bigint "inbox_id", null: false
    t.bigint "assignment_policy_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assignment_policy_id"], name: "index_inbox_assignment_policies_on_assignment_policy_id"
    t.index ["inbox_id"], name: "index_inbox_assignment_policies_on_inbox_id", unique: true
  end

  create_table "inbox_capacity_limits", force: :cascade do |t|
    t.bigint "agent_capacity_policy_id", null: false
    t.bigint "inbox_id", null: false
    t.integer "conversation_limit", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["agent_capacity_policy_id", "inbox_id"], name: "idx_on_agent_capacity_policy_id_inbox_id_71c7ec4caf", unique: true
    t.index ["agent_capacity_policy_id"], name: "index_inbox_capacity_limits_on_agent_capacity_policy_id"
    t.index ["inbox_id"], name: "index_inbox_capacity_limits_on_inbox_id"
  end

  create_table "inbox_members", id: :serial, force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "inbox_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["inbox_id", "user_id"], name: "index_inbox_members_on_inbox_id_and_user_id", unique: true
    t.index ["inbox_id"], name: "index_inbox_members_on_inbox_id"
  end

  create_table "inboxes", id: :serial, force: :cascade do |t|
    t.integer "channel_id", null: false
    t.integer "account_id", null: false
    t.string "name", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "channel_type"
    t.boolean "enable_auto_assignment", default: true
    t.boolean "greeting_enabled", default: false
    t.string "greeting_message"
    t.string "email_address"
    t.boolean "working_hours_enabled", default: false
    t.string "out_of_office_message"
    t.string "timezone", default: "UTC"
    t.boolean "enable_email_collect", default: true
    t.boolean "csat_survey_enabled", default: false
    t.boolean "allow_messages_after_resolved", default: true
    t.jsonb "auto_assignment_config", default: {}
    t.boolean "lock_to_single_conversation", default: false, null: false
    t.bigint "portal_id"
    t.integer "sender_name_type", default: 0, null: false
    t.string "business_name"
    t.jsonb "csat_config", default: {}, null: false
    t.index ["account_id"], name: "index_inboxes_on_account_id"
    t.index ["channel_id", "channel_type"], name: "index_inboxes_on_channel_id_and_channel_type"
    t.index ["portal_id"], name: "index_inboxes_on_portal_id"
  end

  create_table "installation_configs", force: :cascade do |t|
    t.string "name", null: false
    t.jsonb "serialized_value", default: {}, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "locked", default: true, null: false
    t.index ["name", "created_at"], name: "index_installation_configs_on_name_and_created_at", unique: true
    t.index ["name"], name: "index_installation_configs_on_name", unique: true
  end

  create_table "integrations_hooks", force: :cascade do |t|
    t.integer "status", default: 1
    t.integer "inbox_id"
    t.integer "account_id"
    t.string "app_id"
    t.integer "hook_type", default: 0
    t.string "reference_id"
    t.string "access_token"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.jsonb "settings", default: {}
  end

  create_table "labels", force: :cascade do |t|
    t.string "title"
    t.text "description"
    t.string "color", default: "#1f93ff", null: false
    t.boolean "show_on_sidebar"
    t.bigint "account_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["account_id"], name: "index_labels_on_account_id"
    t.index ["title", "account_id"], name: "index_labels_on_title_and_account_id", unique: true
  end

  create_table "leaves", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.date "start_date", null: false
    t.date "end_date", null: false
    t.integer "leave_type", default: 0, null: false
    t.integer "status", default: 0, null: false
    t.text "reason"
    t.bigint "approved_by_id"
    t.datetime "approved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "status"], name: "index_leaves_on_account_id_and_status"
    t.index ["account_id"], name: "index_leaves_on_account_id"
    t.index ["approved_by_id"], name: "index_leaves_on_approved_by_id"
    t.index ["user_id"], name: "index_leaves_on_user_id"
  end

  create_table "macros", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.integer "visibility", default: 0
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.jsonb "actions", default: {}, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["account_id"], name: "index_macros_on_account_id"
  end

  create_table "mazda_advisor_notes", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "author_id", null: false
    t.bigint "parent_note_id"
    t.string "advisor_name_normalized", null: false
    t.string "advisor_name", null: false
    t.string "city"
    t.text "body", null: false
    t.jsonb "filters", default: {}, null: false
    t.jsonb "snapshot", default: {}, null: false
    t.date "review_on", null: false
    t.string "status", default: "pending", null: false
    t.string "outcome"
    t.datetime "reviewed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "advisor_name_normalized"], name: "idx_mazda_notes_on_account_and_advisor"
    t.index ["account_id", "status", "review_on"], name: "idx_mazda_notes_on_account_status_review"
    t.index ["account_id"], name: "index_mazda_advisor_notes_on_account_id"
    t.index ["parent_note_id"], name: "index_mazda_advisor_notes_on_parent_note_id"
  end

  create_table "mazda_app_builds", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "platform", null: false
    t.string "version", null: false
    t.bigint "uploaded_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "platform", "created_at"], name: "idx_on_account_id_platform_created_at_0b190b57e2"
    t.index ["account_id"], name: "index_mazda_app_builds_on_account_id"
    t.index ["uploaded_by_id"], name: "index_mazda_app_builds_on_uploaded_by_id"
  end

  create_table "mazda_client_logs", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "source"
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "created_at"], name: "index_mazda_client_logs_on_account_id_and_created_at"
    t.index ["account_id"], name: "index_mazda_client_logs_on_account_id"
  end

  create_table "mazda_data_quality_flags", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "import_batch_id"
    t.bigint "reviewed_by_id"
    t.string "flag_type", null: false
    t.string "severity", default: "warning", null: false
    t.string "subject"
    t.text "description"
    t.string "source_table"
    t.string "source_id"
    t.string "status", default: "pending", null: false
    t.text "resolution_note"
    t.datetime "reviewed_at"
    t.datetime "detected_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "status"], name: "index_mazda_data_quality_flags_on_account_id_and_status"
    t.index ["account_id"], name: "index_mazda_data_quality_flags_on_account_id"
    t.index ["flag_type", "subject"], name: "index_mazda_data_quality_flags_on_flag_type_and_subject"
    t.index ["import_batch_id"], name: "index_mazda_data_quality_flags_on_import_batch_id"
    t.index ["reviewed_by_id"], name: "index_mazda_data_quality_flags_on_reviewed_by_id"
  end

  create_table "mazda_import_batches", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "uploaded_by_id"
    t.string "file_type", null: false
    t.string "original_filename", null: false
    t.datetime "uploaded_at", null: false
    t.integer "row_count", default: 0, null: false
    t.integer "rows_inserted", default: 0, null: false
    t.integer "rows_updated", default: 0, null: false
    t.integer "rows_skipped", default: 0, null: false
    t.string "status", default: "processing", null: false
    t.text "error_detail"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "file_type"], name: "index_mazda_import_batches_on_account_id_and_file_type"
    t.index ["account_id"], name: "index_mazda_import_batches_on_account_id"
    t.index ["uploaded_by_id"], name: "index_mazda_import_batches_on_uploaded_by_id"
  end

  create_table "mazda_invoices", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "import_batch_id"
    t.string "salesforce_id", null: false
    t.string "invoice_reference"
    t.string "dealer"
    t.string "branch"
    t.string "billed_to_name"
    t.string "billed_to_document_type"
    t.string "billed_to_document"
    t.string "asset_name"
    t.string "vin"
    t.string "engine"
    t.string "version_code"
    t.string "manufacture_vis"
    t.string "option"
    t.integer "model_year"
    t.string "color"
    t.date "purchase_date_mcol"
    t.decimal "turn_over", precision: 14, scale: 2
    t.string "offer_reference"
    t.decimal "subtotal", precision: 14, scale: 2
    t.decimal "total_invoiced", precision: 14, scale: 2
    t.string "replaces_invoice_name"
    t.integer "public_sale_count", null: false
    t.string "order_identifier"
    t.string "advisor_name"
    t.string "advisor_name_normalized"
    t.string "agreement_name"
    t.string "line"
    t.datetime "purchase_date"
    t.jsonb "raw_payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "salesforce_id"], name: "index_mazda_invoices_on_account_id_and_salesforce_id", unique: true
    t.index ["account_id"], name: "index_mazda_invoices_on_account_id"
    t.index ["advisor_name_normalized"], name: "index_mazda_invoices_on_advisor_name_normalized"
    t.index ["import_batch_id"], name: "index_mazda_invoices_on_import_batch_id"
    t.index ["order_identifier"], name: "index_mazda_invoices_on_order_identifier"
    t.index ["purchase_date"], name: "index_mazda_invoices_on_purchase_date"
  end

  create_table "mazda_leads", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "import_batch_id"
    t.string "salesforce_id", null: false
    t.datetime "created_at_sf"
    t.string "branch"
    t.string "account_name"
    t.string "source"
    t.string "origin"
    t.string "sub_origin"
    t.string "models_of_interest"
    t.string "temperature"
    t.string "status"
    t.datetime "last_followup_at"
    t.string "brand_relationship"
    t.string "has_vehicle"
    t.string "who_uses_vehicle"
    t.text "loss_reason"
    t.string "dealer"
    t.string "authorizes_data_use"
    t.string "campaign"
    t.decimal "time_to_first_contact_min", precision: 10, scale: 2
    t.boolean "effective_sale", default: false, null: false
    t.integer "won_leads_count"
    t.string "proactive_contact_campaign"
    t.string "managed_directly_by_dealer"
    t.decimal "model_fill_pct", precision: 7, scale: 3
    t.string "advisor_name"
    t.string "advisor_name_normalized"
    t.date "creation_month"
    t.string "dealer_time_management"
    t.jsonb "raw_payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "salesforce_id"], name: "index_mazda_leads_on_account_id_and_salesforce_id", unique: true
    t.index ["account_id"], name: "index_mazda_leads_on_account_id"
    t.index ["advisor_name_normalized"], name: "index_mazda_leads_on_advisor_name_normalized"
    t.index ["creation_month"], name: "index_mazda_leads_on_creation_month"
    t.index ["import_batch_id"], name: "index_mazda_leads_on_import_batch_id"
  end

  create_table "mazda_opportunities", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "import_batch_id"
    t.string "salesforce_id", null: false
    t.string "account_name"
    t.string "opportunity_name"
    t.string "product_line"
    t.string "opportunity_type"
    t.string "stage"
    t.string "source"
    t.date "close_date"
    t.date "account_created_at"
    t.integer "account_completeness_pct"
    t.decimal "opportunity_completeness_pct", precision: 7, scale: 3
    t.string "temperature"
    t.string "dealer_code"
    t.string "branch"
    t.string "city"
    t.date "created_at_sf"
    t.string "advisor_name"
    t.string "advisor_name_normalized"
    t.string "quoting_other_brand"
    t.string "vehicle_use"
    t.string "who_uses_vehicle"
    t.string "marital_status"
    t.string "occupation"
    t.string "monthly_income"
    t.jsonb "raw_payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "salesforce_id"], name: "index_mazda_opportunities_on_account_id_and_salesforce_id", unique: true
    t.index ["account_id"], name: "index_mazda_opportunities_on_account_id"
    t.index ["advisor_name_normalized"], name: "index_mazda_opportunities_on_advisor_name_normalized"
    t.index ["city"], name: "index_mazda_opportunities_on_city"
    t.index ["import_batch_id"], name: "index_mazda_opportunities_on_import_batch_id"
  end

  create_table "mazda_orders", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "import_batch_id"
    t.string "salesforce_id", null: false
    t.string "opportunity_salesforce_id"
    t.string "dealer"
    t.string "branch"
    t.string "city"
    t.string "advisor_name"
    t.string "advisor_name_normalized"
    t.string "order_number"
    t.string "account_name"
    t.date "order_date"
    t.string "status"
    t.string "line"
    t.string "version_code"
    t.string "product_name"
    t.string "option"
    t.integer "model_year"
    t.string "color"
    t.decimal "list_price", precision: 14, scale: 2
    t.decimal "unit_price", precision: 14, scale: 2
    t.decimal "discount_pct", precision: 7, scale: 3
    t.decimal "total_price", precision: 14, scale: 2
    t.string "credit_approved"
    t.string "bank"
    t.string "trade_in"
    t.date "delivery_date"
    t.datetime "closing_date"
    t.string "commercial_actions"
    t.string "campaign_origin"
    t.string "soat_insurer"
    t.string "policy_insurer"
    t.string "delivery_duration"
    t.jsonb "raw_payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "delivery_video_sent"
    t.boolean "policy_registered"
    t.string "registration_status"
    t.index ["account_id", "delivery_video_sent"], name: "index_mazda_orders_on_account_id_and_delivery_video_sent"
    t.index ["account_id", "policy_registered"], name: "index_mazda_orders_on_account_id_and_policy_registered"
    t.index ["account_id", "registration_status"], name: "index_mazda_orders_on_account_id_and_registration_status"
    t.index ["account_id", "salesforce_id"], name: "index_mazda_orders_on_account_id_and_salesforce_id", unique: true
    t.index ["account_id"], name: "index_mazda_orders_on_account_id"
    t.index ["advisor_name_normalized"], name: "index_mazda_orders_on_advisor_name_normalized"
    t.index ["city"], name: "index_mazda_orders_on_city"
    t.index ["import_batch_id"], name: "index_mazda_orders_on_import_batch_id"
    t.index ["opportunity_salesforce_id"], name: "index_mazda_orders_on_opportunity_salesforce_id"
    t.index ["order_date"], name: "index_mazda_orders_on_order_date"
  end

  create_table "mazda_report_snapshots", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "import_batch_id"
    t.string "report_key", null: false
    t.datetime "run_at", null: false
    t.date "range_start"
    t.date "range_end"
    t.jsonb "dimensions", default: {}, null: false
    t.string "metric", null: false
    t.decimal "value", precision: 14, scale: 3, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "report_key", "run_at"], name: "idx_on_account_id_report_key_run_at_9be47e238f"
    t.index ["account_id"], name: "index_mazda_report_snapshots_on_account_id"
    t.index ["dimensions"], name: "index_mazda_report_snapshots_on_dimensions", using: :gin
    t.index ["import_batch_id"], name: "index_mazda_report_snapshots_on_import_batch_id"
  end

  create_table "mentions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "account_id", null: false
    t.datetime "mentioned_at", precision: nil, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["account_id"], name: "index_mentions_on_account_id"
    t.index ["conversation_id"], name: "index_mentions_on_conversation_id"
    t.index ["user_id", "conversation_id"], name: "index_mentions_on_user_id_and_conversation_id", unique: true
    t.index ["user_id"], name: "index_mentions_on_user_id"
  end

  create_table "messages", id: :serial, force: :cascade do |t|
    t.text "content"
    t.integer "account_id", null: false
    t.integer "inbox_id", null: false
    t.integer "conversation_id", null: false
    t.integer "message_type", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "private", default: false, null: false
    t.integer "status", default: 0
    t.text "source_id"
    t.integer "content_type", default: 0, null: false
    t.json "content_attributes", default: {}
    t.string "sender_type"
    t.bigint "sender_id"
    t.jsonb "external_source_ids", default: {}
    t.jsonb "additional_attributes", default: {}
    t.text "processed_message_content"
    t.jsonb "sentiment", default: {}
    t.index "((additional_attributes -> 'campaign_id'::text))", name: "index_messages_on_additional_attributes_campaign_id", using: :gin
    t.index ["account_id", "content_type", "created_at"], name: "idx_messages_account_content_created"
    t.index ["account_id", "created_at", "message_type"], name: "index_messages_on_account_created_type"
    t.index ["account_id", "inbox_id"], name: "index_messages_on_account_id_and_inbox_id"
    t.index ["account_id"], name: "index_messages_on_account_id"
    t.index ["content"], name: "index_messages_on_content", opclass: :gin_trgm_ops, using: :gin
    t.index ["conversation_id", "account_id", "message_type", "created_at"], name: "index_messages_on_conversation_account_type_created"
    t.index ["conversation_id"], name: "index_messages_on_conversation_id"
    t.index ["created_at"], name: "index_messages_on_created_at"
    t.index ["inbox_id"], name: "index_messages_on_inbox_id"
    t.index ["sender_type", "sender_id", "created_at"], name: "index_messages_on_sender_and_created"
    t.index ["sender_type", "sender_id"], name: "index_messages_on_sender_type_and_sender_id"
    t.index ["source_id"], name: "index_messages_on_source_id"
  end

  create_table "notes", force: :cascade do |t|
    t.text "content", null: false
    t.bigint "account_id", null: false
    t.bigint "contact_id", null: false
    t.bigint "user_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["account_id"], name: "index_notes_on_account_id"
    t.index ["contact_id"], name: "index_notes_on_contact_id"
    t.index ["user_id"], name: "index_notes_on_user_id"
  end

  create_table "notification_settings", force: :cascade do |t|
    t.integer "account_id"
    t.integer "user_id"
    t.integer "email_flags", default: 0, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "push_flags", default: 0, null: false
    t.index ["account_id", "user_id"], name: "by_account_user", unique: true
  end

  create_table "notification_subscriptions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.integer "subscription_type", null: false
    t.jsonb "subscription_attributes", default: {}, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.text "identifier"
    t.index ["identifier"], name: "index_notification_subscriptions_on_identifier", unique: true
    t.index ["user_id"], name: "index_notification_subscriptions_on_user_id"
  end

  create_table "notifications", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.integer "notification_type", null: false
    t.string "primary_actor_type", null: false
    t.bigint "primary_actor_id", null: false
    t.string "secondary_actor_type"
    t.bigint "secondary_actor_id"
    t.datetime "read_at", precision: nil
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.datetime "snoozed_until"
    t.datetime "last_activity_at", default: -> { "CURRENT_TIMESTAMP" }
    t.jsonb "meta", default: {}
    t.index ["account_id"], name: "index_notifications_on_account_id"
    t.index ["last_activity_at"], name: "index_notifications_on_last_activity_at"
    t.index ["primary_actor_type", "primary_actor_id"], name: "uniq_primary_actor_per_account_notifications"
    t.index ["secondary_actor_type", "secondary_actor_id"], name: "uniq_secondary_actor_per_account_notifications"
    t.index ["user_id", "account_id", "snoozed_until", "read_at"], name: "idx_notifications_performance"
    t.index ["user_id"], name: "index_notifications_on_user_id"
  end

  create_table "platform_app_permissibles", force: :cascade do |t|
    t.bigint "platform_app_id", null: false
    t.string "permissible_type", null: false
    t.bigint "permissible_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["permissible_type", "permissible_id"], name: "index_platform_app_permissibles_on_permissibles"
    t.index ["platform_app_id", "permissible_id", "permissible_type"], name: "unique_permissibles_index", unique: true
    t.index ["platform_app_id"], name: "index_platform_app_permissibles_on_platform_app_id"
  end

  create_table "platform_apps", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "platform_banners", force: :cascade do |t|
    t.text "banner_message", null: false
    t.integer "banner_type", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "portal_members", force: :cascade do |t|
    t.bigint "portal_id"
    t.bigint "user_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["portal_id", "user_id"], name: "index_portal_members_on_portal_id_and_user_id", unique: true
    t.index ["user_id", "portal_id"], name: "index_portal_members_on_user_id_and_portal_id", unique: true
  end

  create_table "portals", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "name", null: false
    t.string "slug", null: false
    t.string "custom_domain"
    t.string "color"
    t.string "homepage_link"
    t.string "page_title"
    t.text "header_text"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.jsonb "config", default: {"allowed_locales" => ["en"]}
    t.boolean "archived", default: false
    t.bigint "channel_web_widget_id"
    t.jsonb "ssl_settings", default: {}, null: false
    t.index ["channel_web_widget_id"], name: "index_portals_on_channel_web_widget_id"
    t.index ["custom_domain"], name: "index_portals_on_custom_domain", unique: true
    t.index ["slug"], name: "index_portals_on_slug", unique: true
  end

  create_table "portals_members", id: false, force: :cascade do |t|
    t.bigint "portal_id", null: false
    t.bigint "user_id", null: false
    t.index ["portal_id", "user_id"], name: "index_portals_members_on_portal_id_and_user_id", unique: true
    t.index ["portal_id"], name: "index_portals_members_on_portal_id"
    t.index ["user_id"], name: "index_portals_members_on_user_id"
  end

  create_table "related_categories", force: :cascade do |t|
    t.bigint "category_id"
    t.bigint "related_category_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["category_id", "related_category_id"], name: "index_related_categories_on_category_id_and_related_category_id", unique: true
    t.index ["related_category_id", "category_id"], name: "index_related_categories_on_related_category_id_and_category_id", unique: true
  end

  create_table "reporting_events", force: :cascade do |t|
    t.string "name"
    t.float "value"
    t.integer "account_id"
    t.integer "inbox_id"
    t.integer "user_id"
    t.integer "conversation_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.float "value_in_business_hours"
    t.datetime "event_start_time", precision: nil
    t.datetime "event_end_time", precision: nil
    t.index ["account_id", "name", "created_at"], name: "reporting_events__account_id__name__created_at"
    t.index ["account_id", "name", "inbox_id", "created_at"], name: "index_reporting_events_for_response_distribution"
    t.index ["account_id"], name: "index_reporting_events_on_account_id"
    t.index ["conversation_id"], name: "index_reporting_events_on_conversation_id"
    t.index ["created_at"], name: "index_reporting_events_on_created_at"
    t.index ["inbox_id"], name: "index_reporting_events_on_inbox_id"
    t.index ["name"], name: "index_reporting_events_on_name"
    t.index ["user_id"], name: "index_reporting_events_on_user_id"
  end

  create_table "reporting_events_rollups", force: :cascade do |t|
    t.integer "account_id", null: false
    t.date "date", null: false
    t.string "dimension_type", null: false
    t.bigint "dimension_id", null: false
    t.string "metric", null: false
    t.bigint "count", default: 0, null: false
    t.float "sum_value", default: 0.0, null: false
    t.float "sum_value_business_hours", default: 0.0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "date", "dimension_type", "dimension_id", "metric"], name: "index_rollup_unique_key", unique: true
    t.index ["account_id", "dimension_type", "date"], name: "index_rollup_summary"
    t.index ["account_id", "metric", "date"], name: "index_rollup_timeseries"
  end

  create_table "sip_identities", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.string "sip_extension", null: false
    t.string "sip_password"
    t.integer "sip_active_contacts", default: 0, null: false
    t.datetime "sip_last_registered_at"
    t.datetime "sip_absence_alerted_at"
    t.boolean "sip_absence_mode", default: false, null: false
    t.string "sip_fcm_token"
    t.string "sip_apns_voip_token"
    t.datetime "sip_push_token_updated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "last_rung_at"
    t.index ["account_id", "sip_extension"], name: "index_sip_identities_on_account_id_and_sip_extension", unique: true
    t.index ["account_id", "user_id"], name: "index_sip_identities_on_account_id_and_user_id", unique: true
    t.index ["account_id"], name: "index_sip_identities_on_account_id"
    t.index ["user_id"], name: "index_sip_identities_on_user_id"
  end

  create_table "sla_events", force: :cascade do |t|
    t.bigint "applied_sla_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "account_id", null: false
    t.bigint "sla_policy_id", null: false
    t.bigint "inbox_id", null: false
    t.integer "event_type"
    t.jsonb "meta", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_sla_events_on_account_id"
    t.index ["applied_sla_id"], name: "index_sla_events_on_applied_sla_id"
    t.index ["conversation_id"], name: "index_sla_events_on_conversation_id"
    t.index ["inbox_id"], name: "index_sla_events_on_inbox_id"
    t.index ["sla_policy_id"], name: "index_sla_events_on_sla_policy_id"
  end

  create_table "sla_policies", force: :cascade do |t|
    t.string "name", null: false
    t.float "first_response_time_threshold"
    t.float "next_response_time_threshold"
    t.boolean "only_during_business_hours", default: false
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "description"
    t.float "resolution_time_threshold"
    t.index ["account_id"], name: "index_sla_policies_on_account_id"
  end

  create_table "taggings", id: :serial, force: :cascade do |t|
    t.integer "tag_id"
    t.string "taggable_type"
    t.integer "taggable_id"
    t.string "tagger_type"
    t.integer "tagger_id"
    t.string "context", limit: 128
    t.datetime "created_at", precision: nil
    t.index ["context"], name: "index_taggings_on_context"
    t.index ["tag_id", "taggable_id", "taggable_type", "context", "tagger_id", "tagger_type"], name: "taggings_idx", unique: true
    t.index ["tag_id"], name: "index_taggings_on_tag_id"
    t.index ["taggable_id", "taggable_type", "context"], name: "index_taggings_on_taggable_id_and_taggable_type_and_context"
    t.index ["taggable_id", "taggable_type", "tagger_id", "context"], name: "taggings_idy"
    t.index ["taggable_id"], name: "index_taggings_on_taggable_id"
    t.index ["taggable_type"], name: "index_taggings_on_taggable_type"
    t.index ["tagger_id", "tagger_type"], name: "index_taggings_on_tagger_id_and_tagger_type"
    t.index ["tagger_id"], name: "index_taggings_on_tagger_id"
  end

  create_table "tags", id: :serial, force: :cascade do |t|
    t.string "name"
    t.integer "taggings_count", default: 0
    t.index "lower((name)::text) gin_trgm_ops", name: "tags_name_trgm_idx", using: :gin
    t.index ["name"], name: "index_tags_on_name", unique: true
  end

  create_table "team_members", force: :cascade do |t|
    t.bigint "team_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["team_id", "user_id"], name: "index_team_members_on_team_id_and_user_id", unique: true
    t.index ["team_id"], name: "index_team_members_on_team_id"
    t.index ["user_id"], name: "index_team_members_on_user_id"
  end

  create_table "teams", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.boolean "allow_auto_assign", default: true
    t.bigint "account_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "icon", default: ""
    t.string "icon_color", default: ""
    t.bigint "inbox_id"
    t.index ["account_id"], name: "index_teams_on_account_id"
    t.index ["inbox_id"], name: "index_teams_on_inbox_id", unique: true
    t.index ["name", "account_id"], name: "index_teams_on_name_and_account_id", unique: true
  end

  create_table "telegram_bots", id: :serial, force: :cascade do |t|
    t.string "name"
    t.string "auth_key"
    t.integer "account_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "user_sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "client_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.string "browser_name"
    t.string "browser_version"
    t.string "device_name"
    t.string "platform_name"
    t.string "platform_version"
    t.string "city"
    t.string "country"
    t.string "country_code"
    t.datetime "last_activity_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "client_id"], name: "index_user_sessions_on_user_id_and_client_id", unique: true
    t.index ["user_id"], name: "index_user_sessions_on_user_id"
  end

  create_table "users", id: :serial, force: :cascade do |t|
    t.string "provider", default: "email", null: false
    t.string "uid", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at", precision: nil
    t.datetime "remember_created_at", precision: nil
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "current_sign_in_at", precision: nil
    t.datetime "last_sign_in_at", precision: nil
    t.string "current_sign_in_ip"
    t.string "last_sign_in_ip"
    t.string "confirmation_token"
    t.datetime "confirmed_at", precision: nil
    t.datetime "confirmation_sent_at", precision: nil
    t.string "unconfirmed_email"
    t.string "name", null: false
    t.string "display_name"
    t.string "email"
    t.json "tokens"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "pubsub_token"
    t.integer "availability", default: 0
    t.jsonb "ui_settings", default: {}
    t.jsonb "custom_attributes", default: {}
    t.string "type"
    t.text "message_signature"
    t.string "otp_secret"
    t.integer "consumed_timestep"
    t.boolean "otp_required_for_login", default: false, null: false
    t.text "otp_backup_codes"
    t.index ["email"], name: "index_users_on_email"
    t.index ["otp_required_for_login"], name: "index_users_on_otp_required_for_login"
    t.index ["otp_secret"], name: "index_users_on_otp_secret", unique: true
    t.index ["pubsub_token"], name: "index_users_on_pubsub_token", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["uid", "provider"], name: "index_users_on_uid_and_provider", unique: true
  end

  create_table "webhooks", force: :cascade do |t|
    t.integer "account_id"
    t.integer "inbox_id"
    t.text "url"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "webhook_type", default: 0
    t.jsonb "subscriptions", default: ["conversation_status_changed", "conversation_updated", "conversation_created", "contact_created", "contact_updated", "message_created", "message_updated", "webwidget_triggered"]
    t.string "name"
    t.string "secret"
    t.index ["account_id", "url"], name: "index_webhooks_on_account_id_and_url", unique: true
  end

  create_table "working_hours", force: :cascade do |t|
    t.bigint "inbox_id"
    t.bigint "account_id"
    t.integer "day_of_week", null: false
    t.boolean "closed_all_day", default: false
    t.integer "open_hour"
    t.integer "open_minutes"
    t.integer "close_hour"
    t.integer "close_minutes"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "open_all_day", default: false
    t.index ["account_id"], name: "index_working_hours_on_account_id"
    t.index ["inbox_id"], name: "index_working_hours_on_inbox_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "agent_availability_schedules", "accounts", on_delete: :cascade
  add_foreign_key "agent_availability_schedules", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "agent_availability_schedules", "users", on_delete: :cascade
  add_foreign_key "agent_substitutes", "accounts", on_delete: :cascade
  add_foreign_key "agent_substitutes", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "agent_substitutes", "users", column: "substitute_user_id", on_delete: :cascade
  add_foreign_key "agent_substitutes", "users", on_delete: :cascade
  add_foreign_key "auditoria_advisor_daily_summaries", "accounts"
  add_foreign_key "auditoria_advisor_daily_summaries", "users"
  add_foreign_key "auditoria_ai_field_configs", "accounts", on_delete: :cascade
  add_foreign_key "auditoria_ai_usage_logs", "accounts", on_delete: :cascade
  add_foreign_key "auditoria_ai_usage_logs", "conversations", on_delete: :nullify
  add_foreign_key "auditoria_ai_usage_logs", "messages", on_delete: :nullify
  add_foreign_key "auditoria_categories", "accounts", on_delete: :cascade
  add_foreign_key "auditoria_categories", "auditoria_categories", column: "parent_id", on_delete: :nullify
  add_foreign_key "auditoria_category_mentions", "accounts", on_delete: :cascade
  add_foreign_key "auditoria_category_mentions", "auditoria_categories", column: "category_id", on_delete: :cascade
  add_foreign_key "auditoria_category_mentions", "conversations", on_delete: :cascade
  add_foreign_key "auditoria_category_mentions", "messages", on_delete: :cascade
  add_foreign_key "auditoria_conversation_analyses", "accounts", on_delete: :cascade
  add_foreign_key "auditoria_conversation_analyses", "conversations", on_delete: :cascade
  add_foreign_key "calendario_account_data_exports", "accounts", on_delete: :cascade
  add_foreign_key "calendario_account_data_exports", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "calendario_account_data_imports", "accounts", on_delete: :cascade
  add_foreign_key "calendario_account_data_imports", "inboxes", on_delete: :nullify
  add_foreign_key "calendario_account_data_imports", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "calendario_appointment_audit_logs", "accounts", on_delete: :cascade
  add_foreign_key "calendario_appointment_audit_logs", "calendario_appointments", column: "appointment_id", on_delete: :cascade
  add_foreign_key "calendario_appointment_audit_logs", "users", on_delete: :nullify
  add_foreign_key "calendario_appointment_event_triggers", "accounts", on_delete: :cascade
  add_foreign_key "calendario_appointment_event_triggers", "inboxes", on_delete: :cascade
  add_foreign_key "calendario_appointment_trigger_firings", "calendario_appointment_event_triggers", column: "trigger_id", on_delete: :cascade
  add_foreign_key "calendario_appointment_trigger_firings", "calendario_appointments", column: "appointment_id", on_delete: :cascade
  add_foreign_key "calendario_appointments", "accounts", on_delete: :cascade
  add_foreign_key "calendario_appointments", "calendario_patients", column: "patient_id", on_delete: :restrict
  add_foreign_key "calendario_appointments", "calendario_payers", column: "payer_id"
  add_foreign_key "calendario_appointments", "calendario_professionals", column: "professional_id", on_delete: :cascade
  add_foreign_key "calendario_appointments", "calendario_services", column: "service_id", on_delete: :cascade
  add_foreign_key "calendario_appointments", "contacts", on_delete: :cascade
  add_foreign_key "calendario_appointments", "conversations", on_delete: :nullify
  add_foreign_key "calendario_appointments", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "calendario_bot_sessions", "accounts", on_delete: :cascade
  add_foreign_key "calendario_bot_sessions", "calendario_patients", column: "patient_id"
  add_foreign_key "calendario_bot_sessions", "calendario_welcome_bot_flows", column: "welcome_bot_flow_id", on_delete: :cascade
  add_foreign_key "calendario_bot_sessions", "conversations", on_delete: :cascade
  add_foreign_key "calendario_contact_patient_authorizations", "accounts", on_delete: :cascade
  add_foreign_key "calendario_contact_patient_authorizations", "calendario_patients", column: "patient_id", on_delete: :cascade
  add_foreign_key "calendario_contact_patient_authorizations", "contacts", on_delete: :cascade
  add_foreign_key "calendario_contact_session_credits", "accounts", on_delete: :cascade
  add_foreign_key "calendario_contact_session_credits", "calendario_appointments", column: "consumed_by_appointment_id", on_delete: :nullify
  add_foreign_key "calendario_contact_session_credits", "calendario_appointments", column: "granted_by_appointment_id", on_delete: :cascade
  add_foreign_key "calendario_contact_session_credits", "calendario_patients", column: "patient_id", on_delete: :restrict
  add_foreign_key "calendario_contact_session_credits", "contacts", on_delete: :cascade
  add_foreign_key "calendario_message_templates", "accounts", on_delete: :cascade
  add_foreign_key "calendario_open_days", "accounts", on_delete: :cascade
  add_foreign_key "calendario_open_days", "calendario_professionals", column: "professional_id", on_delete: :cascade
  add_foreign_key "calendario_open_days", "users", column: "opened_by_id", on_delete: :nullify
  add_foreign_key "calendario_patients", "accounts", on_delete: :cascade
  add_foreign_key "calendario_patients", "calendario_payers", column: "eps_affiliation_payer_id"
  add_foreign_key "calendario_payers", "accounts", on_delete: :cascade
  add_foreign_key "calendario_professional_availabilities", "calendario_professionals", column: "professional_id", on_delete: :cascade
  add_foreign_key "calendario_professionals", "accounts", on_delete: :cascade
  add_foreign_key "calendario_professionals", "calendario_specialties", column: "specialty_id", on_delete: :nullify
  add_foreign_key "calendario_professionals", "users", on_delete: :nullify
  add_foreign_key "calendario_service_prices", "calendario_payers", column: "payer_id", on_delete: :cascade
  add_foreign_key "calendario_service_prices", "calendario_services", column: "service_id", on_delete: :cascade
  add_foreign_key "calendario_service_professionals", "calendario_professionals", column: "professional_id", on_delete: :cascade
  add_foreign_key "calendario_service_professionals", "calendario_services", column: "service_id", on_delete: :cascade
  add_foreign_key "calendario_services", "accounts", on_delete: :cascade
  add_foreign_key "calendario_specialties", "accounts", on_delete: :cascade
  add_foreign_key "calendario_waitlist_entries", "accounts", on_delete: :cascade
  add_foreign_key "calendario_waitlist_entries", "calendario_appointments", column: "fulfilled_by_appointment_id", on_delete: :nullify
  add_foreign_key "calendario_waitlist_entries", "calendario_patients", column: "patient_id", on_delete: :restrict
  add_foreign_key "calendario_waitlist_entries", "calendario_professionals", column: "professional_id", on_delete: :cascade
  add_foreign_key "calendario_waitlist_entries", "calendario_services", column: "service_id", on_delete: :cascade
  add_foreign_key "calendario_waitlist_entries", "calendario_specialties", column: "specialty_id", on_delete: :cascade
  add_foreign_key "calendario_waitlist_entries", "contacts", on_delete: :cascade
  add_foreign_key "calendario_waitlist_notes", "accounts", on_delete: :cascade
  add_foreign_key "calendario_welcome_bot_flows", "accounts", on_delete: :cascade
  add_foreign_key "calendario_welcome_bot_flows", "inboxes", on_delete: :cascade
  add_foreign_key "calendario_working_day_overrides", "accounts"
  add_foreign_key "calendario_working_day_overrides", "inboxes"
  add_foreign_key "campaign_recipients", "accounts", on_delete: :cascade
  add_foreign_key "campaign_recipients", "campaigns", on_delete: :cascade
  add_foreign_key "campaign_recipients", "contacts", on_delete: :cascade
  add_foreign_key "campaign_recipients", "inboxes", on_delete: :cascade
  add_foreign_key "cartera_alertas", "accounts", on_delete: :cascade
  add_foreign_key "cartera_alertas", "cartera_clientes", column: "cliente_id", on_delete: :cascade
  add_foreign_key "cartera_alertas", "cartera_facturas", column: "factura_id", on_delete: :cascade
  add_foreign_key "cartera_aplicaciones_pago", "accounts", on_delete: :cascade
  add_foreign_key "cartera_aplicaciones_pago", "cartera_facturas", column: "factura_id", on_delete: :cascade
  add_foreign_key "cartera_aplicaciones_pago", "cartera_pagos", column: "pago_id", on_delete: :cascade
  add_foreign_key "cartera_campana_reglas", "accounts", on_delete: :cascade
  add_foreign_key "cartera_campana_reglas", "cartera_campanas", column: "campana_id", on_delete: :cascade
  add_foreign_key "cartera_campana_reglas", "cartera_plantillas_email", column: "plantilla_email_id", on_delete: :nullify
  add_foreign_key "cartera_campanas", "accounts", on_delete: :cascade
  add_foreign_key "cartera_campanas", "captain_assistants", on_delete: :nullify
  add_foreign_key "cartera_campanas", "inboxes", column: "inbox_email_id", on_delete: :nullify
  add_foreign_key "cartera_campanas", "inboxes", column: "inbox_whatsapp_id", on_delete: :nullify
  add_foreign_key "cartera_canales_bloqueados", "accounts", on_delete: :cascade
  add_foreign_key "cartera_canales_bloqueados", "cartera_clientes", column: "cliente_id", on_delete: :cascade
  add_foreign_key "cartera_casos", "accounts", on_delete: :cascade
  add_foreign_key "cartera_casos", "cartera_clientes", column: "cliente_id", on_delete: :cascade
  add_foreign_key "cartera_casos", "users", column: "excluido_por_user_id", on_delete: :nullify
  add_foreign_key "cartera_clientes", "accounts", on_delete: :cascade
  add_foreign_key "cartera_clientes", "contacts", on_delete: :nullify
  add_foreign_key "cartera_corridas_sync", "accounts", on_delete: :cascade
  add_foreign_key "cartera_envios", "accounts", on_delete: :cascade
  add_foreign_key "cartera_envios", "cartera_campana_reglas", column: "campana_regla_id", on_delete: :nullify
  add_foreign_key "cartera_envios", "cartera_campanas", column: "campana_id", on_delete: :cascade
  add_foreign_key "cartera_envios", "cartera_clientes", column: "cliente_id", on_delete: :cascade
  add_foreign_key "cartera_eventos_radian", "accounts", on_delete: :cascade
  add_foreign_key "cartera_eventos_radian", "cartera_facturas", column: "factura_id", on_delete: :cascade
  add_foreign_key "cartera_facturas", "accounts", on_delete: :cascade
  add_foreign_key "cartera_facturas", "cartera_clientes", column: "cliente_id", on_delete: :cascade
  add_foreign_key "cartera_notas_credito", "accounts", on_delete: :cascade
  add_foreign_key "cartera_notas_credito", "cartera_facturas", column: "factura_id", on_delete: :cascade
  add_foreign_key "cartera_pagos", "accounts", on_delete: :cascade
  add_foreign_key "cartera_pagos", "cartera_clientes", column: "cliente_id", on_delete: :cascade
  add_foreign_key "cartera_pesos_riesgo", "accounts", on_delete: :cascade
  add_foreign_key "cartera_plantillas_email", "accounts", on_delete: :cascade
  add_foreign_key "cartera_plantillas_whatsapp", "accounts", on_delete: :cascade
  add_foreign_key "cartera_snapshots_cliente", "accounts", on_delete: :cascade
  add_foreign_key "cartera_snapshots_cliente", "cartera_clientes", column: "cliente_id", on_delete: :cascade
  add_foreign_key "cartera_tarifas_mensajeria", "accounts", on_delete: :cascade
  add_foreign_key "contacts", "calendario_payers", column: "payer_id", on_delete: :nullify
  add_foreign_key "import_whatsapp_chat_batches", "accounts", on_delete: :cascade
  add_foreign_key "import_whatsapp_chat_batches", "contacts", on_delete: :nullify
  add_foreign_key "import_whatsapp_chat_batches", "inboxes", on_delete: :cascade
  add_foreign_key "import_whatsapp_chat_batches", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "inboxes", "portals"
  add_foreign_key "mazda_advisor_notes", "accounts", on_delete: :cascade
  add_foreign_key "mazda_app_builds", "accounts", on_delete: :cascade
  add_foreign_key "mazda_app_builds", "users", column: "uploaded_by_id", on_delete: :nullify
  add_foreign_key "mazda_client_logs", "accounts", on_delete: :cascade
  add_foreign_key "mazda_data_quality_flags", "accounts", on_delete: :cascade
  add_foreign_key "mazda_data_quality_flags", "mazda_import_batches", column: "import_batch_id", on_delete: :nullify
  add_foreign_key "mazda_data_quality_flags", "users", column: "reviewed_by_id", on_delete: :nullify
  add_foreign_key "mazda_import_batches", "accounts", on_delete: :cascade
  add_foreign_key "mazda_import_batches", "users", column: "uploaded_by_id", on_delete: :nullify
  add_foreign_key "mazda_invoices", "accounts", on_delete: :cascade
  add_foreign_key "mazda_invoices", "mazda_import_batches", column: "import_batch_id", on_delete: :nullify
  add_foreign_key "mazda_leads", "accounts", on_delete: :cascade
  add_foreign_key "mazda_leads", "mazda_import_batches", column: "import_batch_id", on_delete: :nullify
  add_foreign_key "mazda_opportunities", "accounts", on_delete: :cascade
  add_foreign_key "mazda_opportunities", "mazda_import_batches", column: "import_batch_id", on_delete: :nullify
  add_foreign_key "mazda_orders", "accounts", on_delete: :cascade
  add_foreign_key "mazda_orders", "mazda_import_batches", column: "import_batch_id", on_delete: :nullify
  add_foreign_key "mazda_report_snapshots", "accounts", on_delete: :cascade
  add_foreign_key "mazda_report_snapshots", "mazda_import_batches", column: "import_batch_id", on_delete: :nullify
  add_foreign_key "teams", "inboxes", on_delete: :cascade
  add_foreign_key "user_sessions", "users"
  create_trigger("accounts_after_insert_row_tr", :generated => true, :compatibility => 1).
      on("accounts").
      after(:insert).
      for_each(:row) do
    "execute format('create sequence IF NOT EXISTS conv_dpid_seq_%s', NEW.id);"
  end

  create_trigger("conversations_before_insert_row_tr", :generated => true, :compatibility => 1).
      on("conversations").
      before(:insert).
      for_each(:row) do
    "NEW.display_id := nextval('conv_dpid_seq_' || NEW.account_id);"
  end

  create_trigger("camp_dpid_before_insert", :generated => true, :compatibility => 1).
      on("accounts").
      name("camp_dpid_before_insert").
      after(:insert).
      for_each(:row) do
    "execute format('create sequence IF NOT EXISTS camp_dpid_seq_%s', NEW.id);"
  end

  create_trigger("campaigns_before_insert_row_tr", :generated => true, :compatibility => 1).
      on("campaigns").
      before(:insert).
      for_each(:row) do
    "NEW.display_id := nextval('camp_dpid_seq_' || NEW.account_id);"
  end

end
