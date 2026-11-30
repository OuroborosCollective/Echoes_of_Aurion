extends SceneTree

const Preferences = preload("res://app/preferences.gd")

var failures: Array[String] = []

func require(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _init() -> void:
	call_deferred("verify")

func verify() -> void:
	var directory := "user://preferences-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(directory) != OK:
		push_error("could not create isolated preferences test directory")
		quit(1)
		return
	var path := directory.path_join("preferences.cfg")
	var preferences = Preferences.new(path)
	preferences.master_volume = 0.78
	preferences.ui_scale = 1.0
	require(preferences.set_master_volume(0.5), "master volume did not persist locally")
	require(preferences.set_ui_scale(1.1), "UI scale did not persist locally")
	var reloaded = Preferences.new(path)
	reloaded.load_preferences()
	require(is_equal_approx(reloaded.master_volume, 0.5), "master volume did not survive reload")
	require(is_equal_approx(reloaded.ui_scale, 1.1), "UI scale did not survive reload")
	require(reloaded.set_master_volume(9.0), "out-of-range volume was rejected instead of clamped")
	require(is_equal_approx(reloaded.master_volume, 1.0), "volume was not clamped to device-safe range")
	require(not reloaded.set_ui_scale(NAN), "non-finite UI scale was accepted")
	var config := ConfigFile.new()
	require(config.load(path) == OK, "preferences file was not readable")
	require(not config.has_section_key("gameplay", "autoLoot"), "server gameplay preference leaked into local file")
	config.set_value("audio", "master_volume", INF)
	config.set_value("display", "ui_scale", NAN)
	require(config.save(path) == OK, "could not write non-finite fixture")
	reloaded.load_preferences()
	require(is_equal_approx(reloaded.master_volume, Preferences.DEFAULT_MASTER_VOLUME), "non-finite volume did not restore default")
	require(is_equal_approx(reloaded.ui_scale, Preferences.DEFAULT_UI_SCALE), "non-finite UI scale did not restore default")
	require(DirAccess.remove_absolute(path) == OK, "could not remove test preferences file")
	require(DirAccess.remove_absolute(directory) == OK, "could not remove test preferences directory")
	if failures.is_empty():
		print("G30 local audio/UI preferences persistence and domain separation verified")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)
