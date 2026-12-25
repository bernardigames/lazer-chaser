extends Node
## Entry point of the game. Shows the project title as a placeholder until
## the first gameplay scene exists.

@onready var _title_label: Label = %TitleLabel


func _ready() -> void:
	_title_label.text = ProjectSettings.get_setting("application/config/name")
