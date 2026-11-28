class_name WeaponSpec extends Resource

@export var title: String
@export_range(1, 2) var hands := 1
@export var hp_damage := 36.0
@export var destruction := 50.0
@export var interval := 0.36
@export var magazine := 7
@export var reload_time := 1.45
@export var model: PackedScene
@export var sound: AudioStream
