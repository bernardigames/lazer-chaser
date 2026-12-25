extends Resource
## One laser sweep: a closed route the dot repeats until the sweep is ended.
##
## The dot spawns on the first waypoint and travels them in order, then loops
## from the last back to the first. Ticks are 1/60 s physics ticks.

## Route in logical pixels. The first waypoint is the spawn point.
@export var waypoints: PackedVector2Array
## Travel speed in px/s.
@export var speed: float
## Optional speed for each segment, in px/s. Entry i is the segment that leaves
## waypoint i, so the last entry is the loop back to the spawn. Leave empty to
## use `speed` everywhere.
@export var segment_speeds: PackedFloat64Array
## Pause at each waypoint, one entry per waypoint. The first entry applies when
## the dot loops back to the spawn, not when it first appears.
@export var dwell_ticks: PackedInt32Array
## How long the spawn diamond shows before the dot appears. With 0 the dot
## moves on the first tick.
@export var preview_ticks: int


## Speed on the segment that leaves waypoint `index`.
func get_segment_speed(index: int) -> float:
	return speed if segment_speeds.is_empty() else segment_speeds[index]


func get_next_index(index: int) -> int:
	return (index + 1) % waypoints.size()
