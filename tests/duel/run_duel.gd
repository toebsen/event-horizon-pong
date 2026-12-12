extends SceneTree
## Plays one headless AI-vs-AI match and prints the result as one JSON line.
## Driven by `just duel` (tools/dev.py runs many of these in parallel and aggregates).
## Arguments (after `--`): --seat0=<profile> --seat1=<profile> --seed=N --points=N
## Profiles are names in config/ai/ (easy, normal, hard).


func _initialize() -> void:
	var args := {"seat0": "hard", "seat1": "normal", "seed": "1", "points": "7"}
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]

	var seat0 := load("res://config/ai/%s.tres" % args["seat0"]) as AIProfile
	var seat1 := load("res://config/ai/%s.tres" % args["seat1"]) as AIProfile
	if seat0 == null or seat1 == null:
		printerr("Unknown profile; use names from config/ai/")
		quit(2)
		return
	var cfg := (load("res://config/default_sim_config.tres") as SimConfig).duplicate() as SimConfig
	cfg.points_to_win = int(args["points"])

	var r := AIDuel.play(seat0, seat1, int(args["seed"]), cfg)
	r["score"] = Array(r["score"])
	print("DUEL " + JSON.stringify(r))
	quit(0)
