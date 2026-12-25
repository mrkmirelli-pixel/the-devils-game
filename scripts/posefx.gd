extends SkeletonModifier3D
## Body language on top of the animation: lean, slump, shrug, head look with neck share, nods and head shakes.
## Rotations are applied in skeleton space, so they work whatever the bone axes are. The model faces +Z.
var lean := 0.0          # + forward, - back (radians, spread over the spine)
var side := 0.0
var shrug := 0.0
var look = null          # global Vector3 or null
var nod := 0.0           # additive head pitch
var shake := 0.0         # additive head yaw
var head_scale := Vector3.ONE   # personal head width, height and depth
var side_lean := 0.0     # lean into a turn while walking
var gait_w := 0.0        # 0..1 how much walking gait is applied
var gait_ph := 0.0       # walk cycle phase in radians
var cur_gait := 0.0
var cur_yaw := 0.0
var cur_pitch := 0.0
var cur_lean := 0.0
var cur_shrug := 0.0
var goal_yaw := 0.0
var goal_pitch := 0.0
var v_yaw := 0.0
var v_pitch := 0.0
var b := {}
var last_ms := 0

var fingers := []
var prox := []
var prox_k := []
var splay := Vector3(0.0, 0.0, 0.0)  # Euler z of the finger roots; seated hands set it to close the fan
var finger_curl := Vector3(0.28, 0.0, 0.0)
func setup(sk: Skeleton3D) -> void:
	# the stock idle clip closes the hands into fists: finger bones are blended back toward the open rest pose with a slight curl
	fingers.clear()
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if n.ends_with("_l") or n.ends_with("_r"):
			for f in ["index", "middle", "ring", "pinky", "thumb"]:
				if n.begins_with(f) and not n.contains("leaf"):
					if n.ends_with("_01" + n.substr(n.length() - 2)):
						if f != "thumb":
							prox.append(i); prox_k.append({"index": 1.0, "middle": 0.35, "ring": -0.3, "pinky": -1.0}[f] * (1.0 if n.ends_with("_l") else -1.0))
					else:
						fingers.append(i)
	for n in ["spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r"]:
		b[n] = sk.find_bone(n)

func _rot(sk: Skeleton3D, bone: int, q: Quaternion) -> void:
	if bone < 0:
		return
	var gp := sk.get_bone_global_pose(bone)
	var par := sk.get_bone_parent(bone)
	var pg := sk.get_bone_global_pose(par) if par >= 0 else Transform3D()
	var nb := Basis(q) * gp.basis.orthonormalized()
	var lb := pg.basis.orthonormalized().inverse() * nb
	sk.set_bone_pose_rotation(bone, lb.get_rotation_quaternion())

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or b.is_empty():
		return
	var now := Time.get_ticks_msec()
	var dt := clampf((now - last_ms) / 1000.0, 0.0, 0.1) if last_ms > 0 else 0.016
	last_ms = now
	var k := 1.0 - pow(0.02, dt)
	cur_lean = lerpf(cur_lean, lean, k)
	cur_shrug = lerpf(cur_shrug, shrug, k * 1.5)
	var ty := 0.0
	var tp := 0.0
	if look != null:
		var tl: Vector3 = sk.global_transform.affine_inverse() * (look as Vector3)
		var hp := sk.get_bone_global_pose(b["Head"]).origin
		var d := tl - hp
		ty = clampf(atan2(d.x, d.z), -1.25, 1.25)
		tp = clampf(-atan2(d.y, Vector2(d.x, d.z).length()), -0.6, 0.75)
	# heads turn only for a real change of target (no micro-jitter) and settle with a soft, damped ease
	if absf(ty - goal_yaw) > 0.12 or absf(tp - goal_pitch) > 0.1 or look == null:
		goal_yaw = ty
		goal_pitch = tp
	var kk := 1.0 - pow(0.06, dt)
	v_yaw = lerpf(v_yaw, (goal_yaw - cur_yaw), kk)
	v_pitch = lerpf(v_pitch, (goal_pitch - cur_pitch), kk)
	cur_yaw += v_yaw * kk
	cur_pitch += v_pitch * kk
	side = lerpf(side, side_lean, k)
	cur_gait = lerpf(cur_gait, gait_w, k)
	if cur_gait > 0.01:
		var sw := sin(gait_ph)
		_rot(sk, b["spine_02"], Quaternion(Vector3.UP, sw * 0.07 * cur_gait) * Quaternion(Vector3.BACK, sw * 0.025 * cur_gait))
		_rot(sk, b["spine_03"], Quaternion(Vector3.UP, sw * 0.05 * cur_gait))
		_rot(sk, b["Head"], Quaternion(Vector3.UP, -sw * 0.1 * cur_gait))
	if absf(cur_lean) > 0.001 or absf(side) > 0.001:
		for n in ["spine_01", "spine_02", "spine_03"]:
			_rot(sk, b[n], Quaternion(Vector3.RIGHT, cur_lean / 3.0) * Quaternion(Vector3.BACK, side / 3.0))
	if absf(cur_shrug) > 0.001:
		_rot(sk, b["clavicle_l"], Quaternion(Vector3.BACK, cur_shrug))
		_rot(sk, b["clavicle_r"], Quaternion(Vector3.BACK, -cur_shrug))
	var shares := [["spine_03", 0.2], ["neck_01", 0.3], ["Head", 0.5]]
	for s in shares:
		var w: float = s[1]
		var yaw := cur_yaw * w
		var pitch := cur_pitch * w
		if s[0] == "Head":
			yaw += shake
			pitch += nod
		_rot(sk, b[s[0]], Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, pitch))
	for j in prox.size():
		var pq := sk.get_bone_rest(prox[j]).basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(prox[j], pq * Quaternion.from_euler(Vector3(-finger_curl.x * 0.3, splay.z * prox_k[j], 0.0)))
	for fi in fingers:
		var rq := sk.get_bone_rest(fi).basis.get_rotation_quaternion()
		var cq := Quaternion.from_euler(finger_curl)
		sk.set_bone_pose_rotation(fi, rq * cq)
	if head_scale != Vector3.ONE and b["Head"] >= 0:
		sk.set_bone_pose_scale(b["Head"], head_scale)
