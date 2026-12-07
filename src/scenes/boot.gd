extends Node
## First scene. Autoloads (settings, theme, input) are ready by now, so hand
## straight over to the title screen. Platform checks can go here later.


func _ready() -> void:
	Router.go.call_deferred("title", {}, false, true)
