extends Resource
class_name SnowmobileTuning
## Game tuning, not real vehicle specifications.
@export var mass_kg:=305.0
@export var spring_rest_m:=.53
@export var spring_strength:=7800.0
@export var spring_damping:=1250.0
@export var max_support_force:=4400.0
@export var drive_force:=1850.0
@export var max_speed:=12.5
@export var reverse_speed:=3.2
@export var ski_lateral_grip:=1900.0
@export var track_lateral_grip:=1550.0
@export var braking_force:=3600.0
@export var rolling_resistance:=85.0
@export var steering_limit:=.43
@export var balance_torque:=4200.0
@export var balance_damping:=900.0
