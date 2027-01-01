# ELYNDRA Boot Scene

## Boot Scene (res://scenes/main/boot.tscn)

### Scene Structure
- /root (Node2D or Node3D)
  - fade_player (CanvasModulate - for fade transitions)
  - title_label (Label - "ELYNDRA")
  - subtitle_label (Label - "Echoes of the Forgotten Realm")
  - start_button (Button - "New Game")
  - continue_button (Button - "Continue") *[disabled until save data exists]*
  - options_button (Button - "Options")
  - quit_button (Button - "Quit")

### Script (boot.gd)
```gdscript
# Boot scene script - handles initial startup and scene transitions

extends Control

func _ready():
    # Set up input actions for buttons
    pass

func _on_start_button_pressed():
    get_tree().change_scene_to("res://scenes/main/test_test.tscn")

func _on_continue_button_pressed():
    # Check for save data, load if exists
    pass

func _on_options_button_pressed():
    # Open options menu
    pass

func _on_quit_button_pressed():
    get_tree().quit()
```

### Godot 4.8 Setup Steps
1. Create `res://scenes/main/boot.tscn`
2. Add Control node as root
3. Add UI elements (Label, Button) via the scene dock
4. Script the button callbacks
5. Set as the main boot scene in project settings
