extends SceneTree

func _initialize() -> void:
	export_game.call_deferred()

func export_game() -> void:
	var exporter = preload("res://addons/godot_mini_game/exporter.gd").new()
	var result = await exporter.export_mini_game("wechat", "wxdb9f854ff6f737f4", "landscape", "Web", OS.get_cmdline_user_args()[0])
	quit(result)
