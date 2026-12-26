class_name XRStart
extends Node3D
## Starts OpenXR on the headset. Without a headset it stays a normal window,
## which is how progress pictures are taken.

const TARGET_REFRESH := 90.0

var xr: OpenXRInterface


func _ready() -> void:
	xr = XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr == null or not xr.is_initialized():
		print("OpenXR not running, using a normal window")
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_viewport().use_xr = true
	get_viewport().vrs_mode = Viewport.VRS_XR
	xr.session_begun.connect(_on_session_begun)
	xr.pose_recentered.connect(_on_recentered)


func _on_session_begun() -> void:
	var rate := xr.get_display_refresh_rate()
	for r: float in xr.get_available_display_refresh_rates():
		if r > rate and r <= TARGET_REFRESH:
			rate = r
	if rate > 0.0:
		xr.set_display_refresh_rate(rate)
		Engine.physics_ticks_per_second = roundi(rate)
	print("OpenXR session started at %s Hz" % rate)


func _on_recentered() -> void:
	XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, true)
