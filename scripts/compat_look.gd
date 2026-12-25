extends RefCounted
## Everything that differs under the Compatibility renderer, which browsers use.
##
## Forward+ is the reference look. Compatibility adds the shadowed sun on top of
## the finished image instead of mixing it in linear light, so the same energies
## come out washed out. These values were fitted against Forward+ captures from
## five fixed cameras. Desktop never reads them.

const SUN_COLOR: Color = Color(1.0, 0.73, 0.54)
const SUN_ENERGY: float = 0.365
const FILL_ENERGY: float = 0.25
const OZZIE_KEY_ENERGY: float = 0.55
const EXPOSURE: float = 1.08
const CONTRAST: float = 1.0
const SATURATION: float = 0.93

const DOT_LIGHT_COLOR: Color = Color(1.0, 0.11, 0.15)
const DOT_LIGHT_ENERGY: float = 1.04
## Stands in for the bloom around the dot. Shader parameters of laser_dot.
const DOT_LOOK: Dictionary[StringName, Variant] = {
	&"halo_color": Color(1.0, 0.09, 0.09),
	&"glow_amount": 0.70,
	&"glow_falloff": 2.2,
}

## Rows of 3D picture on a browser canvas. The HUD always stays full resolution.
const WEB_MAX_ROWS: float = 1440.0


static func active() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


## Rebalances an instance of sunlight.tscn.
static func light_room(sunlight: Node3D) -> void:
	var sun: DirectionalLight3D = sunlight.get_node("Sun")
	sun.light_color = SUN_COLOR
	sun.light_energy = SUN_ENERGY
	(sunlight.get_node("Fill") as DirectionalLight3D).light_energy = FILL_ENERGY
	(sunlight.get_node("OzzieKey") as DirectionalLight3D).light_energy = OZZIE_KEY_ENERGY
	var world: WorldEnvironment = sunlight.get_node("WorldEnvironment")
	# The scene's environment is shared, so change a copy.
	var air: Environment = world.environment.duplicate()
	air.tonemap_exposure = EXPOSURE
	air.adjustment_contrast = CONTRAST
	air.adjustment_saturation = SATURATION
	# Here SSAO draws dark ragged outlines around the furniture.
	air.ssao_enabled = false
	world.environment = air


## Keeps very dense screens smooth by drawing the 3D view a little smaller.
static func web_scale_3d(rows: float) -> float:
	return clampf(WEB_MAX_ROWS / maxf(rows, 1.0), 0.5, 1.0)
