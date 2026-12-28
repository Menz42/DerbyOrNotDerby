// Interieur de la voiture, calcule a travers la vitre : aucune piece a dessiner en plus.
// Repere au repos, en metres : avant = -Y, haut = -Z, gauche = -X.
global uniform vec3 soleil_dir;      // vers le soleil
global uniform vec3 soleil_col;
global uniform vec3 amb_col;
global uniform vec3 loin_col;        // ce qu'on voit au travers, a hauteur d'horizon
float seg(vec2 p, vec2 a, vec2 b) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)); }
float boite(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
float coupe(vec2 p, vec2 a, vec2 b) { vec2 d = normalize(b - a); return dot(p - a, vec2(d.y, -d.x)); }
float dvitre(vec2 p) {      // (y, z) : vitre de porte et vitre arriere, coins arrondis
	float a = max(max(max(coupe(p, vec2(-0.430, -0.915), vec2(-0.055, -1.155)), -1.155 - p.y), p.x - 0.545), max(p.y + 0.868, -0.43 - p.x));
	float b = max(max(max(0.635 - p.x, -1.150 - p.y), p.y + 0.868), coupe(p, vec2(0.80, -1.150), vec2(1.26, -0.885)));
	return min(a, b);
}
float dbrise(vec3 r) {      // pare-brise et lunette : trapezes
	bool av = r.y < 0.4; float t = av ? (-0.073 - r.y) / 0.686 : (r.y - 0.877) / 0.763; float hw = mix(0.57, 0.762, t) - 0.045;
	return max(abs(r.x) - hw, max(0.045 - t, t - 0.955) * 0.8);
}
bool ouverte(vec3 p, int k) { return k >= 5 || (k == 3 || k == 4) && dvitre(p.yz) < 0.0; }
float sortie(vec3 o, vec3 d, out int k, out vec3 n) {      // ou le rayon quitte l'habitacle
	const vec4 P[10] = {vec4(0, 0, -1, 1.185), vec4(0, 0, 1, -0.22), vec4(0, -1, 0, 0.78), vec4(0.873, 0, -0.488, 1.087), vec4(-0.873, 0, -0.488, 1.087), vec4(0, -0.536, -0.845, 1.049), vec4(0, 0.401, -0.916, 1.423), vec4(1, 0, 0, 0.73), vec4(-1, 0, 0, 0.73), vec4(0, 1, 0, 1.62)};
	float t = 9.0; k = 0; n = vec3(0, 0, 1);
	for (int i = 0; i < 10; i++) { float e = dot(P[i].xyz, d); if (e > 1e-4) { float u = (P[i].w - dot(P[i].xyz, o)) / e; if (u < t && u > 0.004) { t = u; k = i; n = -P[i].xyz; } } }
	if (k >= 7) k = 2;
	return t;
}
void tube(vec3 o, vec3 d, vec3 a, vec3 b, float r, vec3 col, inout float t, inout vec3 n, inout vec3 c) {
	vec3 ba = b - a, oa = o - a; float bb = dot(ba, ba), bd = dot(ba, d), bo = dot(ba, oa), A = bb - bd * bd, B = bb * dot(oa, d) - bo * bd, C = bb * dot(oa, oa) - bo * bo - r * r * bb, h = B * B - A * C;
	if (h < 0.0) return;
	float u = (-B - sqrt(h)) / A, y = bo + u * bd;
	if (u > 0.0 && u < t && y > 0.0 && y < bb) { t = u; n = (oa + u * d - ba * y / bb) / r; c = col; }
}
void bloc(vec3 o, vec3 d, vec3 m, vec3 h, vec3 col, inout float t, inout vec3 n, inout vec3 c) {
	vec3 i = 1.0 / d, q = (o - m) * i, k = abs(i) * h, a = -q - k, b = -q + k; float u = max(max(a.x, a.y), a.z), v = min(min(b.x, b.y), b.z);
	if (u < v && u > 0.0 && u < t) { t = u; n = -sign(d) * step(a.yzx, a.xyz) * step(a.zxy, a.xyz); vec3 p = (o + u * d - m) / h; n = normalize(n + p * p * p * p * p * 0.7); c = col; }
}
bool boule(vec3 o, vec3 d, vec3 m, vec3 r, vec3 col, inout float t, inout vec3 n, inout vec3 c) {
	vec3 p = (o - m) / r, q = d / r; float a = dot(q, q), b = dot(p, q), h = b * b - a * (dot(p, p) - 1.0);
	if (h < 0.0) return false;
	float u = (-b - sqrt(h)) / a; if (u < 0.0 || u > t) return false;
	t = u; n = normalize((p + u * q) / r); c = col; return true;
}
vec3 habitacle(vec3 o, vec3 d, vec3 sol, vec3 ha) {
	int k; vec3 n; float t = sortie(o, d, k, n), t0 = t; vec3 c = k == 0 ? vec3(0.16) : k == 1 ? vec3(0.035) : vec3(0.075);
	const vec3 G = vec3(0.42, 0.43, 0.45);
	// siege, pilote, volant, planche de bord
	const float X = -0.33;
	bloc(o, d, vec3(0.0, -0.64, -0.68), vec3(0.70, 0.14, 0.13), vec3(0.022), t, n, c);
	bloc(o, d, vec3(X, 0.10, -0.40), vec3(0.25, 0.27, 0.09), vec3(0.03), t, n, c);
	bloc(o, d, vec3(X, 0.42, -0.70), vec3(0.25, 0.055, 0.36), vec3(0.035), t, n, c);
	boule(o, d, vec3(X, 0.25, -0.66), vec3(0.21, 0.14, 0.28), ha, t, n, c);
	if (boule(o, d, vec3(X, 0.19, -1.01), vec3(0.122, 0.145, 0.135), vec3(0.78), t, n, c)) { vec3 q = o + t * d - vec3(X, 0.19, -1.01); if (q.y < -0.045 && abs(q.z + 0.012) < 0.042) c = vec3(0.012, 0.014, 0.02); else if (abs(q.x) < 0.022) c = ha; }
	for (float s = -1.0; s < 2.0; s += 2.0) {
		tube(o, d, vec3(X + s * 0.19, 0.22, -0.80), vec3(X + s * 0.15, -0.26, -0.82), 0.045, ha, t, n, c);
		tube(o, d, vec3(s * 0.64, 0.56, -0.24), vec3(s * 0.50, 0.56, -1.13), 0.022, G, t, n, c);
		tube(o, d, vec3(s * 0.50, 0.56, -1.13), vec3(s * 0.50, -0.06, -1.13), 0.022, G, t, n, c);
		tube(o, d, vec3(s * 0.50, -0.06, -1.13), vec3(s * 0.67, -0.68, -0.76), 0.022, G, t, n, c);
		tube(o, d, vec3(s * 0.50, 0.56, -1.13), vec3(s * 0.52, 1.50, -0.55), 0.022, G, t, n, c);
	}
	tube(o, d, vec3(-0.50, 0.56, -1.13), vec3(0.50, 0.56, -1.13), 0.022, G, t, n, c);
	tube(o, d, vec3(0.50, 0.56, -1.10), vec3(-0.64, 0.56, -0.26), 0.022, G, t, n, c);
	{ const vec3 V = vec3(0.0, 0.90, -0.436); vec3 m = vec3(X, -0.31, -0.82); float u = dot(m - o, V) / dot(d, V); vec3 q = o + u * d - m; float r = length(q);
	  if (u > 0.0 && u < t && (abs(r - 0.165) < 0.016 || r < 0.165 && (abs(q.x) < 0.014 && q.z > 0.0 || abs(q.z) < 0.012 || r < 0.04))) { t = u; n = V * -sign(dot(d, V)); c = vec3(0.018); } }
	vec3 p = o + t * d;
	if (t == t0 && ouverte(p, k)) {      // au travers : ciel, horizon, sol
		vec3 h = d * mat3(vec3(1, 0, 0), vec3(0, 1, 0), vec3(0, 0, 1)); float z = -h.z; return mix(loin_col * 0.42, mix(loin_col, amb_col, 0.4), smoothstep(-0.05, 0.10, z)) * 0.55;
	}
	int k2; vec3 n2; vec3 q = p + n * 0.006; float u = sortie(q, sol, k2, n2); float so = max(dot(n, sol), 0.0) * (ouverte(q + sol * u, k2) ? 1.0 : 0.0);
	return c * (amb_col * (0.22 + 0.16 * max(-n.z, 0.0) + 0.10 * smoothstep(-0.4, -1.0, p.z)) + soleil_col * so * 0.8);
}

// Sous le capot (avant) ou dans le coffre (arriere) quand la tole est partie.
vec3 soute(vec3 o, vec3 d, vec3 sol, bool av) {
	vec3 m = av ? vec3(0.0, -1.38, -0.44) : vec3(0.0, 1.97, -0.52), h = av ? vec3(0.62, 0.60, 0.26) : vec3(0.62, 0.32, 0.26);
	vec3 i = 1.0 / d, q = (m - o) * i + abs(i) * h; float t = min(min(q.x, q.y), q.z); if (q.z <= t && d.z < 0.0) t = 9.0; vec3 p0 = o + t * d, n = -sign(d) * step(q.xyz, vec3(t + 1e-5)), c = vec3(0.045, 0.045, 0.05); float lim = t;
	if (av) {
		const vec3 F = vec3(0.13, 0.13, 0.135), A = vec3(0.34, 0.34, 0.33);
		bloc(o, d, vec3(0.0, -1.36, -0.42), vec3(0.20, 0.34, 0.15), F, t, n, c);
		for (float s = -1.0; s < 2.0; s += 2.0) {
			bloc(o, d, vec3(s * 0.20, -1.36, -0.55), vec3(0.075, 0.30, 0.045), vec3(0.42, 0.035, 0.02), t, n, c);      // cache-culbuteurs
			tube(o, d, vec3(s * 0.33, -1.08, -0.42), vec3(s * 0.33, -1.64, -0.40), 0.035, A * 0.8, t, n, c);      // collecteurs
			for (float k = 0.0; k < 4.0; k++) tube(o, d, vec3(s * 0.26, -1.15 - k * 0.14, -0.50), vec3(s * 0.34, -1.15 - k * 0.14, -0.41), 0.022, A, t, n, c);
			tube(o, d, vec3(s * 0.50, -1.38, -0.30), vec3(s * 0.48, -1.38, -0.66), 0.045, F, t, n, c);
		}
		boule(o, d, vec3(0.0, -1.34, -0.625), vec3(0.17, 0.17, 0.052), A * 1.3, t, n, c);      // filtre a air
		bloc(o, d, vec3(0.0, -1.86, -0.44), vec3(0.42, 0.035, 0.17), vec3(0.06), t, n, c);      // radiateur
		bloc(o, d, vec3(0.47, -1.72, -0.42), vec3(0.09, 0.12, 0.09), vec3(0.03, 0.04, 0.10), t, n, c);      // batterie
		tube(o, d, vec3(0.05, -1.68, -0.56), vec3(0.24, -1.85, -0.54), 0.026, vec3(0.02), t, n, c);
	} else {
		bloc(o, d, vec3(-0.22, 1.98, -0.36), vec3(0.26, 0.20, 0.12), vec3(0.32, 0.03, 0.02), t, n, c);      // reservoir
		tube(o, d, vec3(0.32, 1.98, -0.30), vec3(0.32, 1.98, -0.46), 0.20, vec3(0.025), t, n, c); boule(o, d, vec3(0.32, 1.98, -0.45), vec3(0.20, 0.20, 0.035), vec3(0.03), t, n, c);
	}
	vec3 p = o + t * d; float so = max(dot(n, sol), 0.0) * step(0.02, -sol.z) * smoothstep(-0.30, -0.50, p.z);
	return c * (amb_col * (0.18 + 0.30 * smoothstep(-0.22, -0.62, p.z)) + soleil_col * so * 0.9);
}
