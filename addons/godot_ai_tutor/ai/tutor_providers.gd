@tool
class_name TutorProviders
extends RefCounted
## The model providers the tutor can call. Anthropic keeps its native client (ClaudeClient);
## the others share one OpenAI-compatible adapter (OpenAICompat). A new provider is one entry here.
## Values checked against each provider's official documentation on 2026-12-11 (see README,
## "Fornitori"); the unverified ones are flagged there.
##
## Entry fields: label (menu), company (who receives the project), to_company (the same with its
## Italian preposition, for the consent texts), kind ("anthropic" | "openai_compat"), url (HTTPS
## only), key_placeholder, models (suggested; the first is the default), json_mode ("json_schema"
## where the provider enforces a schema, else "json_object" with the schema in the prompt),
## max_tokens_param and max_tokens (the output cap).

const DEFAULT := "anthropic"
const ANTHROPIC_MODELS := ["claude-opus-5-5", "claude-sonnet-5-5", "claude-haiku-5-5"]
const ORDER := ["anthropic", "openai", "deepseek", "gemini", "zai"]
const TABLE := {
	"anthropic": {
		"label": "Anthropic (Claude)", "company": "Anthropic", "to_company": "ad Anthropic",
		"kind": "anthropic", "url": "https://api.anthropic.com/v1/messages", "key_placeholder": "sk-ant-…",
		"models": ANTHROPIC_MODELS, "json_mode": "json_schema",
		"max_tokens_param": "max_tokens", "max_tokens": 16000,
	},
	"openai": {
		"label": "OpenAI (GPT)", "company": "OpenAI", "to_company": "a OpenAI",
		"kind": "openai_compat", "url": "https://api.openai.com/v1/chat/completions", "key_placeholder": "sk-…",
		"models": ["gpt-6.2-sol", "gpt-6.2-astra", "gpt-6.1-terra"], "json_mode": "json_schema",
		# max_tokens is deprecated and refused by reasoning models; reasoning tokens count here too.
		"max_tokens_param": "max_completion_tokens", "max_tokens": 32000,
	},
	"deepseek": {
		"label": "DeepSeek", "company": "DeepSeek", "to_company": "a DeepSeek",
		"kind": "openai_compat", "url": "https://api.deepseek.com/chat/completions", "key_placeholder": "sk-…",
		"models": ["deepseek-v4-pro", "deepseek-flash"], "json_mode": "json_object",
		"max_tokens_param": "max_tokens", "max_tokens": 32000,
	},
	"gemini": {
		"label": "Google (Gemini)", "company": "Google", "to_company": "a Google",
		"kind": "openai_compat", "url": "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions",
		"key_placeholder": "AIza…",
		"models": ["gemini-3.8-flash", "gemini-4-hydrogen", "gemini-3.1-pro-preview"], "json_mode": "json_schema",
		# Thinking cannot be turned off on Gemini 3 and 4 and counts against the cap.
		"max_tokens_param": "max_tokens", "max_tokens": 32000,
	},
	"zai": {
		"label": "Z.ai (GLM)", "company": "Z.ai", "to_company": "a Z.ai",
		"kind": "openai_compat", "url": "https://api.z.ai/api/paas/v4/chat/completions", "key_placeholder": "",
		# response_format is accepted only by the GLM-5.4, GLM-5.3 and GLM-5.3-Flash series.
		"models": ["glm-5.4", "glm-5.3", "glm-5.3-flash"], "json_mode": "json_object",
		"max_tokens_param": "max_tokens", "max_tokens": 32000,
	},
}


static func ids() -> Array:
	return ORDER.duplicate()


static func has(id: String) -> bool:
	return TABLE.has(id)


## A copy of the entry for `id`; Anthropic's for an unknown id.
static func entry(id: String) -> Dictionary:
	return (TABLE.get(id, TABLE[DEFAULT]) as Dictionary).duplicate(true)


static func company(id: String) -> String:
	return str(entry(id).company)


static func default_model(id: String) -> String:
	return str(entry(id).models[0])
