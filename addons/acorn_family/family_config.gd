## Where the family backend is, and the add-on's file names. One setting
## picks the server, so a build can point at staging or production:
## Debug builds use the following order. Release builds use only the
## dedicated production setting and stay offline if it is empty.
##   1. the ACORN_FAMILY_URL environment variable (desktop runs, the e2e script),
##   2. the project setting acorn_family/base_url (project.godot),
##   3. DEFAULT_BASE_URL (staging until the domain exists).
## Every path the add-on calls is relative to it (docs/contract/api-v1.md).
extends RefCounted

const DEFAULT_BASE_URL := "https://maphrtpqbqmjfmhgqonq.supabase.co/functions/v1/api/v1"
const SETTING := "acorn_family/base_url"
const PRODUCTION := "acorn_family/production_url"
const ENV := "ACORN_FAMILY_URL"

## The device token (never backed up; it is also tied to the device id, so a
## copied file is ignored on another tablet).
const TOKEN_FILE := "device_token.json"
## Upload position, consent, the profile-to-child map, cached settings,
## minutes played today.
const STATE_FILE := "family_state.json"


static func release_url(value: String) -> String:
	var url := value.strip_edges().rstrip("/")
	if not url.begins_with("https://") or not url.ends_with("/v1"):
		return ""
	var host := url.trim_prefix("https://").get_slice("/", 0).to_lower()
	var staging := DEFAULT_BASE_URL.trim_prefix("https://").get_slice("/", 0)
	if host.get_slice(":", 0).trim_suffix(".") == staging or not host.contains("."):
		return ""
	for c in ["@", "?", "#", " ", "\\"]:
		if url.contains(c):
			return ""
	return url


static func base_url() -> String:
	if not OS.is_debug_build():
		return release_url(str(ProjectSettings.get_setting(PRODUCTION, "")))
	var env := OS.get_environment(ENV).strip_edges()
	if env != "":
		return env.rstrip("/")
	if ProjectSettings.has_setting(SETTING):
		var s := str(ProjectSettings.get_setting(SETTING, "")).strip_edges()
		if s != "":
			return s.rstrip("/")
	return DEFAULT_BASE_URL


## The public key belongs only to the configured production project.
## Staging, local servers and custom transports never receive it.
static func realtime_url(base: String) -> String:
	var api := release_url(str(ProjectSettings.get_setting(PRODUCTION, "")))
	var key := str(ProjectSettings.get_setting("acorn_family/publishable_key", ""))
	if base != api or not api.ends_with(".supabase.co/functions/v1/api/v1") or not key.begins_with("sb_publishable_"):
		return ""
	var host := api.trim_prefix("https://").get_slice("/", 0)
	return "wss://" + host + "/realtime/v1/websocket?vsn=1.0.0&apikey=" + key.uri_encode()
