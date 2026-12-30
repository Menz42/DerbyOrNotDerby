class_name Matieres
const DEFAUT := [3, 3.2, 0.55]
const TOLE := [4, 3.0, 0.5]
const NATURE := {
	speedway = [["00d_7cbc", 22.0]], crossover = [["01b_75be", 18.0]], ocean = [["009_763e", 16.0], ["01b_7cbc", 15.0], ["01c_7cfc", 15.0]],
	cactus = [["006_717d", 11.0], ["009_73bd", 15.0], ["00a_777c", 11.0], ["00b_743d", 15.0], ["01b_76fc", 13.0], ["01c_713d", 11.0], ["01e_773c", 13.0]],
	bowl = [["01b_71fd", 13.0], ["01b_727d", 13.0], ["01b_72bd", 13.0], ["01b_72fd", 13.0], ["01b_76bc", 13.0], ["01b_76fc", 13.0], ["01c_717d", 13.0], ["01c_71bd", 13.0], ["01c_773c", 13.0], ["01c_777c", 13.0], ["01d_733d", 13.0], ["01d_737d", 13.0], ["01e_73bd", 11.0], ["01e_73fd", 11.0], ["01f_743d", 13.0]]}
const PAR := {
	speedway = {"00a_72bd": TOLE, "01c_753e": TOLE, "00b_72fd": TOLE},
	crossover = {"005_73bd": [0, 5.0, 0.7], "00c_73fd": [0, 5.0, 0.7], "00f_72fd": [0, 5.0, 0.7], "00f_737d": [0, 5.0, 0.7], "00f_7afc": [0, 5.0, 0.7], "01f_7abc": [0, 4.0, 0.7], "01f_7b3c": [0, 5.0, 0.7], "01e_72bd": [0, 4.0, 0.5], "00e_7b7c": [5, 2.0, 0.9], "007_743e": TOLE, "00d_7bbc": TOLE, "01c_753e": TOLE},
	ocean = {"005_76bc": TOLE, "008_753e": TOLE, "01d_713d": TOLE, "01d_7e7c": TOLE, "00a_78bc": TOLE, "00a_783c": [5, 2.0, 0.8], "006_747e": TOLE},
	cactus = {"005_71fe": TOLE, "008_727d": TOLE, "008_72bd": TOLE, "008_72fd": TOLE, "008_733e": TOLE, "00b_71fd": TOLE},
	city = {"009_79bc": [2, 2.6, 0.8], "00a_76bc": [2, 2.6, 0.8], "00c_76fc": [2, 2.6, 0.8], "01b_7b3c": [2, 2.6, 0.9], "01b_7b7c": [2, 2.6, 0.9], "01b_7bbc": [2, 2.6, 0.9], "01b_7bfc": [2, 2.6, 0.9], "01b_78fc": [2, 2.6, 0.5], "01d_733d": [2, 2.6, 0.5], "00b_717d": [2, 2.6, 0.5], "005_773f": TOLE, "006_74be": TOLE, "00a_763e": TOLE, "00b_773e": TOLE, "00d_76bf": TOLE},
	bowl = {"01d_753d": TOLE}}

const LISSE := ["006_713e", "006_717e", "006_71be", "006_71fe", "006_757d", "007_767f", "008_727d", "008_733d", "008_75fd", "008_76bf", "008_777c", "009_747d", "009_74fd", "009_76ff", "009_773c", "009_773f", "009_777f", "00c_737d", "01f_7cfc", "01f_7d3c", "01d_71fa", "01b_73fd", "01c_773e", "01e_733a", "00c_71bd", "00c_71fd", "007_747e", "006_76bd", "00d_7a3c", "00d_7a7c", "01e_7abc", "01d_78bc", "01d_78fc", "01d_793c", "01d_723e", "01d_727e", "00e_75fd", "00e_777d", "00c_713e", "00c_717e", "01c_71be"]
static func de(lieu: String, nom: String) -> Array:
	var c := nom.right(8)
	for n in NATURE.get(lieu, []): if n[0] == c: return [-1, n[1], 1.0]
	var p: Dictionary = PAR.get(lieu, {})
	if p.has(c): return p[c]
	return [4, 3.0, 0.22] if c in LISSE else DEFAUT

const ARBRES := {
	speedway = {"006_75be": 3, "006_75fe": 4, "006_783c": -2, "00a_733e": 1, "01b_78fc": 0}, crossover = {"005_7c3c": 0, "006_7bfc": 0, "007_7c7c": 1, "008_713a": 5, "009_717a": 5, "009_7cbc": 2},
	ocean = {"008_763f": 3, "008_777e": 4, "009_76fe": 3, "009_773e": 4, "008_73be": -2, "01e_7c7c": -2}}
static func arbre(lieu: String, nom: String) -> float: return float(ARBRES.get(lieu, {}).get(nom.right(8), -1))
