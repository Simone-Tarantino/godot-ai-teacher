extends GutTest
## TutorProviders: la tabella dei fornitori (valori verificati sulla documentazione, vedi docs/guide.it.md).

func test_ids_in_menu_order_and_anthropic_first():
	assert_eq(TutorProviders.ids(), ["anthropic", "openai", "deepseek", "gemini", "zai"])
	assert_eq(TutorProviders.DEFAULT, "anthropic")


func test_every_entry_is_complete_and_https():
	for id in TutorProviders.ids():
		var p := TutorProviders.entry(id)
		for k in ["label", "company", "to_company", "kind", "url", "key_placeholder", "models", "json_mode",
				"max_tokens_param", "max_tokens"]:
			assert_true(p.has(k), "%s.%s" % [id, k])
		assert_true(str(p.url).begins_with("https://"), id)
		assert_true(p.kind in ["anthropic", "openai_compat"], id)
		assert_true(p.json_mode in ["json_schema", "json_object"], id)
		assert_true(p.max_tokens_param in ["max_tokens", "max_completion_tokens"], id)
		assert_gt(int(p.max_tokens), 0, id)
		assert_gt((p.models as Array).size(), 1, id)
		assert_eq(TutorProviders.default_model(id), p.models[0], id)


func test_documented_values():
	assert_eq(TutorProviders.entry("openai").url, "https://api.openai.com/v1/chat/completions")
	assert_eq(TutorProviders.entry("openai").max_tokens_param, "max_completion_tokens")
	assert_eq(TutorProviders.entry("openai").json_mode, "json_schema")
	assert_eq(TutorProviders.entry("deepseek").url, "https://api.deepseek.com/chat/completions")
	assert_eq(TutorProviders.entry("deepseek").json_mode, "json_object")
	assert_eq(TutorProviders.entry("gemini").url, "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions")
	assert_eq(TutorProviders.entry("zai").url, "https://api.z.ai/api/paas/v4/chat/completions")
	assert_eq(TutorProviders.entry("zai").json_mode, "json_object")
	assert_eq(TutorProviders.entry("anthropic").kind, "anthropic")
	assert_eq(TutorProviders.entry("anthropic").url, ClaudeClient.URL)
	assert_eq(TutorProviders.entry("anthropic").models, TutorSettings.MODELS)


func test_unknown_id_falls_back_to_anthropic():
	assert_false(TutorProviders.has("boh"))
	assert_true(TutorProviders.has("zai"))
	assert_eq(TutorProviders.entry("boh"), TutorProviders.entry("anthropic"))
	assert_eq(TutorProviders.company("boh"), "Anthropic")
	assert_eq(TutorProviders.company("gemini"), "Google")


func test_entry_is_a_copy():
	var p := TutorProviders.entry("openai")
	p.url = "http://x"
	(p.models as Array).append("x")
	assert_eq(TutorProviders.entry("openai").url, "https://api.openai.com/v1/chat/completions")
	assert_false("x" in TutorProviders.entry("openai").models)


# --- Impostazioni per fornitore ---

func test_setting_names_keep_the_old_ones_for_anthropic():
	assert_eq(TutorSettings.setting_name("anthropic", "api_key"), "api_key")
	assert_eq(TutorSettings.setting_name("anthropic", "model"), "model")
	assert_eq(TutorSettings.setting_name("anthropic", "consent"), "consent")
	assert_eq(TutorSettings.setting_name("openai", "api_key"), "openai/api_key")
	assert_eq(TutorSettings.setting_name("zai", "consent"), "zai/consent")


func test_settings_defaults_outside_the_editor():
	assert_eq(TutorSettings.provider(), "anthropic")
	for id in TutorProviders.ids():
		assert_eq(TutorSettings.api_key_of(id), "", id)
		assert_eq(TutorSettings.model_of(id), TutorProviders.default_model(id), id)
		assert_false(TutorSettings.consent_of(id), id)
	TutorSettings.set_provider("openai")
	assert_eq(TutorSettings.provider(), "anthropic")


func test_effort_params():
	assert_eq(TutorProviders.EFFORTS, ["low", "medium", "high"])
	assert_eq(TutorProviders.effort_param("anthropic"), "output_config.effort")
	assert_eq(TutorProviders.effort_param("openai"), "reasoning_effort")
	assert_eq(TutorProviders.effort_param("gemini"), "reasoning_effort")
	assert_eq(TutorProviders.effort_param("deepseek"), "")
	assert_eq(TutorProviders.effort_param("zai"), "")
	assert_true(TutorProviders.supports_effort("openai")); assert_false(TutorProviders.supports_effort("zai"))
