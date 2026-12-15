class_name TrackPatterns
extends RefCounted
## Biblioteca de patrones ("chunks") estilo Subway Surfers.
## Cada patrón = 10 filas x 3 carriles (izq, centro, der). La PRIMERA fila es la
## que el jugador encuentra primero.
##   .  vacío     o  sushi     L  obstáculo bajo (saltar)
##   J  bajo + sushi arriba (premio por saltar)     H  obstáculo alto (agacharse)
##   B  bloque/tráiler/camión: SIEMPRE en pares verticales (2 filas = 1 bloque de ~8 m),
##      mirando hacia el frente (nunca atravesado: máximo 1 B por fila)
## Reglas (las revisa validate() al iniciar, solo en modo debug):
##   - filas 0 y 9 sin obstáculos (respiro entre tramos)
##   - nunca hay una fila totalmente bloqueada por bloques
##   - mínimo 2 filas entre obstáculos L/H del mismo carril
##   - se asume como máximo 1 cambio de carril cada 2 filas (alcanzabilidad)
##   - ningún cono (L/J) a menos de CONE_BOX_GAP_ROWS filas de una caja B: la caja los tapa
## Patrones densos ("fly": true): tramos casi imposibles de pasar a pie. Son los
## ÚNICOS donde aparece la camioneta voladora. Se saltan las reglas de carril libre
## y alcanzabilidad, pero exigen puntaje >= FLY_MIN_SCORE (L/J/H = 1, B = 2) y
## filas 0 a 2 libres (ahí se coloca la camioneta).

const ROWS := 10
const ROW_LENGTH := 4.0  # 10 filas x 4 m = 40 m (= segment_length del TrackManager)
const VALID := ".oLJHB"
const FLY_MIN_SCORE := 12   # puntaje mínimo de obstáculos de un patrón denso
const CONE_BOX_GAP_ROWS := 2   # filas mínimas entre un cono (L/J) y cualquier caja B
const FLY_FREE_ROWS := 3    # filas iniciales libres en un patrón denso
# Dificultad mínima (0..1) para que aparezca cada nivel de patrón (0..3)
const TIER_MIN_DIFFICULTY := [0.0, 0.12, 0.35, 0.6]

const PATTERNS := [
	# ---------- Nivel 0: descanso / aprendizaje ----------
	{"name": "recta", "tier": 0, "obstacles": false, "rows": [
		"...", ".o.", ".o.", ".o.", "...", ".o.", ".o.", ".o.", "...", "..."]},
	{"name": "zigzag", "tier": 0, "obstacles": false, "rows": [
		"...", "o..", "o..", ".o.", "..o", "..o", ".o.", "o..", "o..", "..."]},
	{"name": "serpiente_sushi", "tier": 0, "obstacles": false, "rows": [
		"...", "o..", ".o.", "..o", ".o.", "o..", ".o.", "..o", ".o.", "..."]},
	{"name": "cono_simple", "tier": 0, "obstacles": true, "rows": [
		"...", "...", "..o", "..o", "...", ".J.", "...", "o..", "o..", "..."]},
	{"name": "senal_baja", "tier": 0, "obstacles": true, "rows": [
		"...", "...", ".H.", ".o.", "...", "H..", "o..", "...", "...", "..."]},
	# ---------- Nivel 1 ----------
	{"name": "slalom", "tier": 1, "obstacles": true, "rows": [
		"...", "...", "L..", "..o", ".L.", ".o.", "..L", "o..", "...", "..."]},
	{"name": "vallas", "tier": 1, "obstacles": true, "rows": [
		"...", "...", "LJ.", "...", "...", ".o.", "...", "L.L", "...", "..."]},
	{"name": "tobogan", "tier": 1, "obstacles": true, "rows": [
		"...", "...", ".HH", "...", ".o.", "...", "H.H", ".o.", "...", "..."]},
	{"name": "doble_cono", "tier": 1, "obstacles": true, "rows": [
		"...", "...", "LL.", ".o.", "o..", ".LL", "...", "o..", "o..", "..."]},
	# ---------- Nivel 2 (sin bloques) ----------
	{"name": "escalera", "tier": 2, "obstacles": true, "rows": [
		"...", "...", "LL.", "..o", "...", "L.L", ".o.", "o..", ".LL", "..."]},
	{"name": "tobogan_cono", "tier": 2, "obstacles": true, "rows": [
		"...", "...", "H..", ".o.", "..L", "o..", ".H.", "o..", "...", "..."]},
	{"name": "alterno", "tier": 2, "obstacles": true, "rows": [
		"...", "...", ".L.", "o..", "...", ".H.", "..o", ".o.", "L.L", "..."]},
	# ---------- Nivel 3: combinados ----------
	{"name": "pared_con_hueco", "tier": 3, "obstacles": true, "rows": [
		"...", "L.L", "...", ".o.", ".H.", "...", "LL.", "..o", "...", "..."]},
	{"name": "cruce", "tier": 3, "obstacles": true, "rows": [
		"...", "L.L", "...", ".o.", "...", "H.H", "...", ".LL", "o..", "..."]},
	{"name": "doble_trampa", "tier": 3, "obstacles": true, "rows": [
		"...", "HL.", "...", ".o.", "...", ".LH", "...", "o..", "...", "..."]},
	# ---------- Camiones (B = camión/tráiler/caja, siempre en pares de filas) ----------
	{"name": "camion_solo", "tier": 0, "weight": 0.8, "obstacles": true, "rows": [
		"...", ".o.", "B..", "B.o", "..o", ".o.", "o..", "o..", "...", "..."]},
	{"name": "camion_cono", "tier": 1, "weight": 0.8, "obstacles": true, "rows": [
		"...", "...", ".o.", "..B", "..B", "...", "o..", ".o.", "L..", "..."]},
	{"name": "camion_central", "tier": 2, "weight": 0.8, "obstacles": true, "rows": [
		"...", "...", ".B.", "oB.", ".Bo", ".B.", "...", ".o.", "o.L", "..."]},
	{"name": "dos_camiones", "tier": 2, "weight": 0.8, "obstacles": true, "rows": [
		"...", ".o.", "B..", "B..", ".o.", "..B", "..B", "o..", ".o.", "..."]},
	{"name": "camion_slalom", "tier": 2, "weight": 0.8, "obstacles": true, "rows": [
		"...", "...", "B..", "B.o", ".o.", "..B", "..B", ".o.", "o..", "..."]},
	{"name": "camion_y_valla", "tier": 3, "weight": 0.8, "obstacles": true, "rows": [
		"...", "...", "..B", "H.B", "...", ".H.", "B..", "B.o", "...", "..."]},
	# ---------- Densos: aquí (y solo aquí) aparece la camioneta voladora ----------
	{"name": "atasco", "tier": 3, "weight": 0.7, "fly": true, "obstacles": true, "rows": [
		"...", "...", "...", "B.H", "B.o", "H.B", ".oB", "HB.", "oBH", "..."]},
	{"name": "obras_pesadas", "tier": 3, "weight": 0.7, "fly": true, "obstacles": true, "rows": [
		"...", "...", "...", "H.B", ".HB", "H.H", ".H.", "H.B", ".HB", "..."]},
	{"name": "convoy_doble", "tier": 3, "weight": 0.7, "fly": true, "obstacles": true, "rows": [
		"...", "...", "...", "BH.", "B.o", "B.H", "BH.", "H.H", ".H.", "..."]},
	{"name": "muro_escalonado", "tier": 3, "weight": 0.7, "fly": true, "obstacles": true, "rows": [
		"...", "...", "...", "B..", "B..", ".B.", ".B.", "..B", "..B", "..."]},
	{"name": "zigzag_pesado", "tier": 3, "weight": 0.7, "fly": true, "obstacles": true, "rows": [
		"...", "...", "...", "B..", "B..", "..B", "..B", ".B.", ".B.", "..."]},
	{"name": "senales_y_camion", "tier": 3, "weight": 0.7, "fly": true, "obstacles": true, "rows": [
		"...", "...", "...", "HB.", ".B.", "H.H", ".H.", "HB.", ".BH", "..."]},
	{"name": "carnaval", "tier": 3, "weight": 0.7, "fly": true, "obstacles": true, "rows": [
		"...", "...", "...", "HBH", ".B.", "HHH", ".o.", "LLL", "o..", "..."]},
	{"name": "convoy_central", "tier": 3, "weight": 0.7, "fly": true, "obstacles": true, "rows": [
		"...", "...", "...", "HB.", ".B.", ".BH", ".B.", "HB.", ".B.", "..."]},
]


## Elige un patrón según la dificultad (0..1). 'max_tier' limita el nivel (para
## forzar descansos), 'recent' evita repetir y 'allow_obstacles' sirve para
## los primeros tramos. 'allow_fly' permite los patrones densos (con camioneta).
static func pick(difficulty: float, max_tier: int, recent: Array, allow_obstacles: bool, allow_fly := true) -> Dictionary:
	for avoid_recent in [true, false]:
		var candidates: Array = []
		var weights: Array = []
		var total := 0.0
		for p in PATTERNS:
			var tier: int = p["tier"]
			if tier > max_tier or difficulty < TIER_MIN_DIFFICULTY[tier]:
				continue
			if not allow_obstacles and p["obstacles"]:
				continue
			if p.get("fly", false) and not allow_fly:
				continue
			if avoid_recent and recent.has(p["name"]):
				continue
			# Con más dificultad pesan más los patrones de nivel alto
			var w: float = float(p.get("weight", 1.0)) * lerpf(1.0, 1.0 + tier, difficulty)
			candidates.append(p)
			weights.append(w)
			total += w
		if candidates.is_empty():
			continue
		var roll := randf() * total
		for i in candidates.size():
			roll -= weights[i]
			if roll <= 0.0:
				return candidates[i]
		return candidates[candidates.size() - 1]
	return PATTERNS[0]


## Convierte un patrón en colocaciones: [{"kind", "lane", "z"}], con z local
## (negativa) dentro del tramo. 'mirrored' espeja izquierda/derecha.
static func build_placements(p: Dictionary, mirrored: bool) -> Array[Dictionary]:
	var rows: Array = p["rows"]
	var out: Array[Dictionary] = []
	var used := {}  # celdas B ya consumidas por un bloque de 2 filas
	for r in rows.size():
		var row: String = rows[r]
		var z := -(r + 0.5) * ROW_LENGTH
		for col in 3:
			var lane := 2 - col if mirrored else col
			match row[col]:
				"o":
					# 2 sushis por fila, a 2 m: línea continua de fila a fila
					out.append({"kind": "sushi", "lane": lane, "z": z - 1.0})
					out.append({"kind": "sushi", "lane": lane, "z": z + 1.0})
				"L":
					out.append({"kind": "low", "lane": lane, "z": z})
				"J":
					out.append({"kind": "low", "lane": lane, "z": z})
					out.append({"kind": "sushi_high", "lane": lane, "z": z})
				"H":
					out.append({"kind": "high", "lane": lane, "z": z})
				"B":
					if used.has(Vector2i(r, col)):
						continue
					used[Vector2i(r + 1, col)] = true
					# el bloque (7 m) queda centrado entre sus 2 filas
					out.append({"kind": "block", "lane": lane, "z": -(r + 1.0) * ROW_LENGTH})
	return out


## Devuelve la lista de errores de un patrón (vacía = válido).
static func validate(p: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	var rows: Array = p["rows"]
	if rows.size() != ROWS:
		errs.append("debe tener %d filas" % ROWS)
		return errs
	var fly: bool = p.get("fly", false)
	var has_obstacles := false
	var score := 0
	var reach := [true, true, true]  # carriles alcanzables
	var last_action := [-99, -99, -99]
	var prev_lanes := [false, false, false]  # carriles con obstáculo en la fila anterior
	for r in ROWS:
		var row: String = rows[r]
		if row.length() != 3:
			errs.append("fila %d: debe tener 3 carriles" % r)
			return errs
		if row.count("o") > 1:
			errs.append("fila %d: máximo 1 sushi por fila (para formar una ruta)" % r)			
		if row.count("B") > 1:
			errs.append("fila %d: máximo 1 B por fila (el camión no va atravesado)" % r)
		var free := 0
		var blocks := 0
		var kinds := {}
		var obstacle_lanes := [false, false, false]
		for lane in 3:
			var c := row[lane]
			if not VALID.contains(c):
				errs.append("fila %d: símbolo inválido '%s'" % [r, c])
				continue
			match c:
				".", "o":
					free += 1
				"B":
					blocks += 1
					score += 2
					obstacle_lanes[lane] = true
				_:  # L, J, H
					score += 1
					obstacle_lanes[lane] = true
					kinds["alto" if c == "H" else "bajo"] = true
					if r - int(last_action[lane]) < 2:
						errs.append("fila %d carril %d: L/H a menos de 2 filas del anterior" % [r, lane])
					last_action[lane] = r
		# Nuevo: nunca 3 obstáculos en la misma fila (los densos se vuelan, no aplica)
		if not fly and not obstacle_lanes.has(false):
			errs.append("fila %d: obstáculos en los 3 carriles (máximo 2 por fila)" % r)
		# Nuevo: ninguna ventana de 2 filas (8 m) cubre los 3 carriles
		var window_full := true
		for lane in 3:
			if not (obstacle_lanes[lane] or prev_lanes[lane]):
				window_full = false
		if window_full and not fly:
			errs.append("fila %d: con la fila anterior cubre los 3 carriles" % r)
		prev_lanes = obstacle_lanes
		if blocks > 0 or not kinds.is_empty():
			has_obstacles = true
		if (r == 0 or r == ROWS - 1) and (blocks > 0 or not kinds.is_empty()):
			errs.append("fila %d debe estar libre de obstáculos" % r)
		if free == 0 and kinds.size() > 1 and not fly:
			errs.append("fila %d mezcla L y H sin carril libre" % r)
		# Alcanzabilidad: 1 cambio de carril cada 2 filas
		if r % 2 == 0:
			var nxt := reach.duplicate()
			for lane in 3:
				if reach[lane]:
					if lane > 0:
						nxt[lane - 1] = true
					if lane < 2:
						nxt[lane + 1] = true
			reach = nxt
		for lane in 3:
			if row[lane] == "B":
				reach[lane] = false
		if not fly and not reach.has(true):
			errs.append("fila %d: no hay camino viable hasta aquí" % r)
	# Los bloques B deben venir en pares verticales
	for lane in 3:
		var run := 0
		for r in ROWS + 1:
			var is_b := false
			if r < ROWS:
				var s: String = rows[r]
				is_b = s[lane] == "B"
			if is_b:
				run += 1
			else:
				if run % 2 != 0:
					errs.append("carril %d: los bloques B van en pares de filas" % lane)
				run = 0
	# Los conos no pueden quedar junto a cajas/camiones: la caja grande los tapa
	for r in ROWS:
		var cone_row: String = rows[r]
		if not (cone_row.contains("L") or cone_row.contains("J")):
			continue
		for rr in range(maxi(0, r - CONE_BOX_GAP_ROWS), mini(ROWS - 1, r + CONE_BOX_GAP_ROWS) + 1):
			var near_row: String = rows[rr]
			if near_row.contains("B"):
				errs.append("fila %d: cono a menos de %d filas de una caja B" % [r, CONE_BOX_GAP_ROWS])
				break
	if fly:
		if score < FLY_MIN_SCORE:
			errs.append("patrón denso con puntaje %d (mínimo %d)" % [score, FLY_MIN_SCORE])
		for r in FLY_FREE_ROWS:
			if rows[r] != "...":
				errs.append("patrón denso: las filas 0 a %d deben estar libres" % (FLY_FREE_ROWS - 1))
				break
	if has_obstacles != bool(p["obstacles"]):
		errs.append("el campo 'obstacles' no coincide con las filas")
	return errs
