extends SceneTree

# Keep the -s entry independent of project classes. Compile the suite in a
# normal scene after autoload registration, and inspect the entire child run.
func _init() -> void:
	var output: Array = []
	var args := PackedStringArray([
		"--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", ProjectSettings.globalize_path("user://unit_worker_%d.log" % OS.get_process_id()),
		"--quit-after", "600", "res://tests/unit_suite.tscn"
	])
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	var log_text := "".join(output)
	print(log_text)
	var complete := RegEx.create_from_string("(?m)^UNIT TESTS SUMMARY: [1-9][0-9]* PASSED, 0 FAILED\\s*$")
	var errors := RegEx.create_from_string("(?i)\\bERROR:|Compilation failed|\\[FAIL\\]")
	if code != 0 or complete.search(log_text) == null or errors.search(log_text) != null:
		printerr("[FAIL] Unit worker exit=%d. Require a complete passing summary and no engine/script errors." % code)
		quit(1)
		return
	quit(0)
