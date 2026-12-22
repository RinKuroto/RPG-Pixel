class_name SkillFx
extends RefCounted
## Hoạt ảnh kỹ năng bằng sprite sheet do bạn vẽ. Mỗi kỹ năng có tối đa 8 "giai đoạn" (stage), mỗi giai đoạn là một file ảnh:
##   assets/effects/skills/<id kỹ năng>/<giai đoạn>.png        ví dụ assets/effects/skills/fire_sword/slash.png
## Ảnh là dải khung xếp ngang (hoặc lưới), mặc định mỗi khung VUÔNG cạnh = chiều cao ảnh, nên ảnh 384x64 = 6 khung 64x64, không cần khai gì thêm.
## Muốn chỉnh (số khung, tốc độ, kích thước, vị trí, cộng sáng...) thì khai khối "anim" của kỹ năng trong data/skills.json.
## Giai đoạn nào có ảnh thì thay hình tạm vẽ bằng code của giai đoạn đó; giai đoạn nào chưa có ảnh vẫn dùng hình tạm.
## Hướng dẫn đầy đủ: README, mục "Hoạt ảnh kỹ năng".
##
## Cùng cơ chế này dùng cho chiêu của quái, Boss, thú cưng, đồng hành NPC và đòn đánh thường, mỗi loại một thư mục gốc (không gian tên "ns"):
##   assets/effects/skills/<id>/            kỹ năng người chơi (data/skills.json)
##   assets/effects/monster_skills/<id>/    chiêu quái / Boss / Tinh Anh (data/monster_skills.json)
##   assets/effects/pet_skills/<id>/        chiêu thú cưng (khối "skills" trong data/pets.json)
##   assets/effects/npc_skills/<id>/        chiêu NPC đồng hành (bond.recruit.skills trong data/npcs.json)
##   assets/effects/attacks/<id quái / thú / NPC>/   đòn đánh thường: slash, hit, beam
##   assets/effects/status/<id>/cast.png             hồi phục / hồi sinh (HealFx): potion_hp, potion_mp, heal, mana, revive (config.json -> status_fx)
##
## Giai đoạn: cast (quanh người lúc tung), slash (nhát chém lên mục tiêu), projectile (đạn đang bay), hit (lên mỗi kẻ địch trúng đòn),
##            beam (tia / vệt lướt, kéo dài theo chiều dài), warn (cảnh báo vùng trước khi rơi), area (vùng nổ / vùng phép), tick (hiệu ứng mỗi nhịp của kỹ năng vùng),
##            body (thân của vật thể kỹ năng tạo ra và đứng lại: trụ / cổ thụ, tinh cầu, hố hút, bumerang; lặp liên tục; trụ neo ở chân, các loại còn lại neo giữa;
##            hố hút tự vừa đường kính vùng hút). Kỹ năng "shockwave": giai đoạn area tự giãn các khung cho vừa thời gian vòng sóng lan ra.

const STAGES := ["cast", "slash", "projectile", "hit", "beam", "warn", "warn_line", "area", "tick", "body"]
const DIR := "effects/skills/"
const NS_DIRS := {
	"skills": "effects/skills/", "monster_skills": "effects/monster_skills/", "pet_skills": "effects/pet_skills/",
	"npc_skills": "effects/npc_skills/", "attacks": "effects/attacks/", "status": "effects/status/",
}
const LOOP_STAGES := ["projectile", "body"]
const ROTATE_STAGES := ["slash", "projectile", "beam", "warn_line"]  # xoay theo hướng đánh / bay: vẽ hình quay sang PHẢI
const STRETCH_STAGES := ["beam", "warn_line"]  # kéo dài theo chiều dài (anchor "left")

static var _cache: Dictionary = {}
static var _add_mat: CanvasItemMaterial = null
static var _defs: Dictionary = {}  ## ns -> {id: định nghĩa}, dựng một lần cho các không gian tên nằm rải trong nhiều file dữ liệu


static func add_material() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat


static func _vec(v: Variant, fallback: Vector2) -> Vector2:
	if v is Array and (v as Array).size() == 2:
		var a: Array = v
		return Vector2(float(a[0]), float(a[1]))
	return fallback


## Cấu hình đã xử lý của một giai đoạn (có ảnh trong assets/effects/skills/<id>/ hoặc khối "anim" trỏ tới ảnh); {} nếu chưa có ảnh.
static func stage(sid: String, stage_name: String, ns: String = "skills") -> Dictionary:
	var key := ns + "|" + sid + "/" + stage_name
	if _cache.has(key):
		return _cache[key]
	var out: Dictionary = {}
	var sk: Dictionary = def_of(sid, ns)
	var kind := str(sk.get("kind", ""))
	var c: Dictionary = {}
	var anim: Variant = sk.get("anim", {})
	if anim is Dictionary and (anim as Dictionary).get(stage_name) is Dictionary:
		c = (anim as Dictionary)[stage_name]
	var t := Assets.tex(str(c.get("sheet", str(NS_DIRS.get(ns, DIR)) + sid + "/" + stage_name)))
	if t != null:
		var fh := maxi(1, int(c.get("frame_h", t.get_height())))
		var fw := maxi(1, int(c.get("frame_w", fh)))  # mặc định khung vuông cạnh = chiều cao ảnh
		var cols := maxi(1, int(float(t.get_width()) / float(fw)))
		var rows := maxi(1, int(float(t.get_height()) / float(fh)))
		out = {
			"tex": t, "fw": fw, "fh": fh, "cols": cols,
			"frames": clampi(int(c.get("frames", cols * rows)), 1, cols * rows),
			"fps": maxf(1.0, float(c.get("fps", 14.0))),
			"loop": bool(c.get("loop", stage_name in LOOP_STAGES)),
			"scale": maxf(0.05, float(c.get("scale", 1.0))),
			"offset": _vec(c.get("offset"), Vector2.ZERO),
			"rotate": bool(c.get("rotate", stage_name in ROTATE_STAGES)),
			"mirror": bool(c.get("mirror", false)),
			"tint": bool(c.get("tint", false)),
			"add": str(c.get("blend", "mix")) == "add",
			"floor": str(c.get("layer", "floor" if stage_name in ["warn", "warn_line"] else "above")) == "floor",
			"fit": bool(c.get("fit", stage_name in ["area", "warn", "warn_line"] or (stage_name == "body" and kind == "vortex"))),
			"anchor": str(c.get("anchor", "left" if stage_name in STRETCH_STAGES else ("bottom" if (stage_name == "body" and kind == "turret") else "center"))),
			"stretch": bool(c.get("stretch", stage_name in ["warn", "warn_line"] or (stage_name == "area" and kind == "shockwave"))),  # có thời gian cho trước (life) thì giãn các khung ra vừa khít thời gian đó
			"zone": str(c.get("zone", "edge")),  # cảnh báo của quái: vùng đỏ vẽ bằng code còn lại "edge" (chỉ viền), "full" (đầy đủ) hay "hide" (ẩn hẳn)
			"duration": maxf(0.0, float(c.get("duration", 0.0))),
			"follow": bool(c.get("follow", stage_name == "cast")),
			"where": str(c.get("where", "random")),
			"count": maxi(1, int(c.get("count", 3))),
			"color": Color.from_string(str(sk.get("color", "#ffffff")), Color.WHITE),
		}
	_cache[key] = out
	return out


static func has(sid: String, stage_name: String, ns: String = "skills") -> bool:
	return sid != "" and not stage(sid, stage_name, ns).is_empty()


## Định nghĩa (khối có "color" / "anim") của kỹ năng id trong không gian tên ns. Rỗng nếu không có.
static func def_of(sid: String, ns: String) -> Dictionary:
	match ns:
		"skills":
			return DB.skills.get(sid, {})
		"monster_skills":
			return DB.monster_skills.get(sid, {})
	if not _defs.has(ns):
		_defs[ns] = _build_defs(ns)
	return (_defs[ns] as Dictionary).get(sid, {})


static func _build_defs(ns: String) -> Dictionary:
	var out: Dictionary = {}
	match ns:
		"status":  # hiệu ứng hồi phục / hồi sinh: khối config.status_fx, mỗi id có thể khai "color" và "anim"
			var sf: Variant = DB.cfg("status_fx", {})
			if sf is Dictionary:
				for k in (sf as Dictionary).keys():
					if (sf as Dictionary)[k] is Dictionary:
						out[str(k)] = (sf as Dictionary)[k]
		"pet_skills":
			for pid in DB.pets:
				for raw in (DB.pets[pid] as Dictionary).get("skills", []):
					out[str((raw as Dictionary).get("id", ""))] = raw
		"npc_skills":
			for nid in DB.npcs:
				var r: Dictionary = Bonds.recruit_def(str(nid))
				for raw in r.get("skills", []):
					out[str((raw as Dictionary).get("id", ""))] = raw
		"attacks":  # đòn đánh thường: id chủ (quái, thú cưng hoặc NPC đồng hành) -> khối có "color" / "anim"
			for nid in DB.npcs:
				var a: Variant = Bonds.recruit_def(str(nid)).get("attack", null)
				if a is Dictionary:
					out[str(nid)] = a
			for pid in DB.pets:
				var a2: Variant = (DB.pets[pid] as Dictionary).get("attack", null)
				if a2 is Dictionary:
					out[str(pid)] = a2
			for mid in DB.monsters:
				out[str(mid)] = DB.monsters[mid]
	return out


## Phát một giai đoạn tại pos. Trả về false nếu kỹ năng chưa có ảnh cho giai đoạn đó (khi đó dùng hình tạm bằng code).
## dir: hướng đánh / bay (ảnh xoay theo nếu "rotate"); fit_w: bề rộng đích (px) khi "fit" bật (vùng = đường kính, tia = độ dày);
## follow: node để bám theo (mặc định chỉ giai đoạn cast); length: chiều dài tia (giai đoạn beam).
## ns: không gian tên (skills, monster_skills, pet_skills, npc_skills, attacks); life: ép thời gian sống (giây), các giai đoạn "stretch" (warn) giãn khung cho vừa.
static func play(sid: String, stage_name: String, pos: Vector2, dir: Vector2 = Vector2.RIGHT, fit_w: float = 0.0,
		follow: Node2D = null, length: float = 0.0, ns: String = "skills", life: float = 0.0) -> bool:
	if sid == "" or Game.world == null:
		return false
	var d := stage(sid, stage_name, ns)
	if d.is_empty():
		return false
	var fx := AnimFx.new()
	fx.setup(d, pos, dir, fit_w, length, follow if bool(d["follow"]) else null, life)
	var w := Game.world
	if bool(d["floor"]) and w.fx_floor != null:
		w.fx_floor.add_child(fx)
	else:
		w.add_child(fx)
	return true


## Vẽ khung hiện tại của một giai đoạn lên ci. Dùng chung cho AnimFx và đạn (Projectile). t = số giây đã phát.
static func draw_frame(ci: CanvasItem, d: Dictionary, t: float, angle: float, flip: bool, fit_w: float, length: float, tint: Color,
		at: Vector2 = Vector2.ZERO) -> void:
	var fw := int(d["fw"])
	var fh := int(d["fh"])
	var cols := int(d["cols"])
	var n := int(d["frames"])
	var fi := int(t * float(d["fps"]))
	fi = fi % n if bool(d["loop"]) else mini(fi, n - 1)
	var src := Rect2(float((fi % cols) * fw), floorf(float(fi) / float(cols)) * float(fh), float(fw), float(fh))
	var sc := float(d["scale"])
	var anchor := str(d["anchor"])
	var dest := Vector2(fw, fh) * sc
	if anchor == "left" and length > 0.0:  # tia: kéo dài theo chiều dài, độ dày theo fit hoặc kích thước ảnh
		dest = Vector2(length, (fit_w if (bool(d["fit"]) and fit_w > 0.0) else float(fh)) * sc)
	elif bool(d["fit"]) and fit_w > 0.0:  # vùng: vừa đường kính, giữ tỉ lệ ảnh
		dest = Vector2(fw, fh) * (fit_w / float(fw)) * sc
	var top_left := -dest * 0.5
	match anchor:
		"left":
			top_left = Vector2(0.0, -dest.y * 0.5)
		"bottom":
			top_left = Vector2(-dest.x * 0.5, -dest.y)
	ci.draw_set_transform(at + Vector2(d["offset"]), angle, Vector2(-1.0 if flip else 1.0, 1.0))
	ci.draw_texture_rect_region(d["tex"], Rect2(top_left, dest), src, tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
