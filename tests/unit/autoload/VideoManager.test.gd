extends VestTest

const Video := preload("res://addons/nodot/autoload/VideoManager.gd")

func test_auto_follows_current_display():
	expect_equal(Video._resolve_fps_limit(Video.FPS_AUTO, 59.9997, true, 0), 60)
	expect_equal(Video._resolve_fps_limit(Video.FPS_AUTO, 59.94, true, 0), 59)
	expect_equal(Video._resolve_fps_limit(Video.FPS_AUTO, 144.0, true, 0), 144)

func test_unknown_refresh_rate():
	for hz in [-1.0, 0.0, NAN, INF]:
		expect_equal(Video._resolve_fps_limit(Video.FPS_AUTO, hz, true, 0), 60)
		expect_equal(Video._resolve_fps_limit(45, hz, true, 0), 45)

func test_lowest_limit_wins():
	expect_equal(Video._resolve_fps_limit(144, 60.0, true, 0), 60)
	expect_equal(Video._resolve_fps_limit(45, 144.0, true, 0), 45)
	expect_equal(Video._resolve_fps_limit(90, 144.0, true, 50), 50)
	expect_equal(Video._resolve_fps_limit(Video.FPS_AUTO, 144.0, true, 50), 50)

func test_background_never_raises_a_lower_limit():
	expect_equal(Video._resolve_fps_limit(120, 144.0, false, 0), 30)
	expect_equal(Video._resolve_fps_limit(25, 144.0, false, 0), 25)
	expect_equal(Video._resolve_fps_limit(Video.FPS_AUTO, 24.0, false, 0), 24)
	expect_equal(Video._resolve_fps_limit(120, 144.0, false, 20), 20)
