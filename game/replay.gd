extends RefCounted

const RUN_TIME := {"A": 13.0, "B": 18.0, "C": 18.0}
const INPUTS := {
	"A": [
		[0.85, "forward", true], [2.38, "interact", true], [2.45, "interact", false],
		[3.15, "forward", false], [3.36, "brake", true], [4.90, "brake", false],
		[5.18, "strafe_right", true], [6.62, "strafe_right", false],
		[7.12, "detail", true], [7.20, "detail", false],
		[7.56, "interact", true], [7.63, "interact", false],
		[8.65, "ascend", true], [9.48, "ascend", false],
		[10.05, "detail", true], [10.13, "detail", false],
		[10.62, "manual", true], [10.90, "screen_click", true], [11.83, "manual", false],
		[11.92, "inspect", true], [11.98, "inspect", false],
		[12.06, "yaw_right", true], [12.53, "yaw_right", false]
	],
	"B": [
		[0.50, "forward", true], [2.59, "mode", true], [2.66, "mode", false],
		[2.88, "forward", false], [3.86, "brake", true], [5.45, "brake", false],
		[5.56, "mode", true], [5.66, "mode", false],
		[5.91, "strafe_right", true], [6.85, "strafe_right", false],
		[7.48, "yaw_left", true], [8.29, "yaw_left", false],
		[8.55, "yaw_right", true], [9.42, "yaw_right", false],
		[9.70, "detail", true], [9.80, "detail", false],
		[10.20, "auto_aim", true], [10.22, "aim", true],
		[11.18, "fire", true], [11.32, "fire", false],
		[11.62, "detail", true], [11.70, "detail", false],
		[12.25, "fire", true], [12.38, "fire", false],
		[13.14, "aim", false], [13.15, "auto_aim", false],
		[15.05, "strafe_left", true], [16.51, "strafe_left", false]
	],
	"C": [
		[0.91, "forward", true], [2.81, "forward", false],
		[2.94, "brake", true], [4.59, "brake", false],
		[5.08, "interact", true], [5.17, "interact", false],
		[6.68, "detail", true], [6.78, "detail", false],
		[7.13, "forward", true], [8.88, "forward", false],
		[8.98, "brake", true], [10.33, "brake", false],
		[10.41, "auto_aim", true], [10.42, "aim", true],
		[11.56, "fire", true], [11.65, "fire", false],
		[12.55, "detail", true], [12.64, "detail", false],
		[13.50, "fire", true], [13.65, "fire", false],
		[14.30, "aim", false], [14.32, "auto_aim", false],
		[15.04, "strafe_left", true], [16.10, "strafe_left", false]
	]
}

var cursor := 0
var aim_at_target := false

func step(main: Node, name: String, time: float) -> void:
	var track: Array = INPUTS[name]
	while cursor < track.size() and track[cursor][0] <= time + 0.0001:
		var action: String = track[cursor][1]
		var down: bool = track[cursor][2]
		match action:
			"auto_aim":
				aim_at_target = down
			"screen_click":
				main.replay_screen_click()
			_:
				if down:
					Input.action_press(action)
				else:
					Input.action_release(action)
		cursor += 1
