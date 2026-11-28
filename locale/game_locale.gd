extends Node

signal changed

const GAME_VI = preload("res://locale/game_vi.gd")
const UI_VI = preload("res://locale/ui_vi.gd")
const TRAVERSAL_VI = preload("res://locale/traversal_vi.gd")
const WORKSHOPS_VI = preload("res://locale/workshops_vi.gd")
const REGIONS_VI = preload("res://locale/regions_vi.gd")
const SETTINGS_PATH := "user://language.cfg"

var language := "en"


func _ready() -> void:
	var vietnamese := Translation.new()
	vietnamese.locale = "vi"
	for messages: Dictionary in [GAME_VI.MESSAGES, UI_VI.MESSAGES, REGIONS_VI.MESSAGES, TRAVERSAL_VI.MESSAGES, WORKSHOPS_VI.MESSAGES]:
		for message: String in messages:
			vietnamese.add_message(message, messages[message])
	TranslationServer.add_translation(vietnamese)

	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) == OK and settings.get_value("game", "language", "en") == "vi":
		language = "vi"
	TranslationServer.set_locale(language)


func text(source: String) -> String:
	return TranslationServer.translate(source)


func set_language(next_language: String) -> void:
	if next_language == language or next_language not in ["en", "vi"]:
		return
	language = next_language
	TranslationServer.set_locale(language)

	var settings := ConfigFile.new()
	settings.set_value("game", "language", language)
	var error := settings.save(SETTINGS_PATH)
	if error != OK:
		push_warning("Could not save language preference: %s" % error_string(error))
	changed.emit()
