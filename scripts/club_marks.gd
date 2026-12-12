extends RefCounted

# Presentation only: canonical tags in saves, contracts and rosters stay untouched.
# Source pages, authors and per-file terms: res://assets/team_marks/CREDITS.txt
const Data = preload("res://scripts/game_data.gd")
const ROOT := "res://assets/team_marks/"
const MARKS := {
	"LBC":"9ine.png",
	"VRS042":"alliance.png",
	"VRS015":"astralis.svg",
	"VRS026":"betboom.png",
	"NTH":"big.jpg",
	"VRS031":"eyeballers.png",
	"VRS007":"faze.svg",
	"VRS032":"flyquest.png",
	"VRS027":"gentle-mates.jpg",
	"VNT":"heroic.png",
	"VRS025":"imperial.png",
	"VRS006":"mouz.png",
	"VRS005":"natus-vincere.svg",
	"VRS023":"nrg.svg",
	"CDF":"pain.svg",
	"VRS022":"saw.png",
	"NVP":"spirit.svg",
}
const ALIASES := {
	"NAVI":"VRS005", "NA'VI":"VRS005", "NA’VI":"VRS005", "NATUSVINCERE":"VRS005",
	"TEAM SPIRIT":"NVP", "MOUSESPORTS":"VRS006", "FAZE CLAN":"VRS007",
	"PAIN GAMING":"CDF", "NRG ESPORTS":"VRS023", "IMPERIAL ESPORTS":"VRS025",
	"BETBOOM TEAM":"VRS026", "GENTLEMATES":"VRS027", "BIG CLAN":"NTH",
	"TEAM VITALITY":"AUR", "TEAM FALCONS":"VRX", "TEAM LIQUID":"VRS013",
	"NIP":"VRS020", "G2 ESPORTS":"VRS012", "MONGOLZ":"VRS008",
	"FURIA ESPORTS":"VRS001", "FUT ESPORTS":"ZHR", "SINNERS ESPORTS":"VRS040",
	"LYNN VISION GAMING":"VRS045", "SHARKS ESPORTS":"VRS048",
}
const LIGHT_PLATE := ["NVP","VRS023","VRS022","VRS032","CDF","LBC"]
const SIDE := 160
static var _tags: Dictionary = {}

# Resolve only exact team labels at a club-art call site. A person's name is
# never used to infer membership; ProfessionalClubBadge owns that decision.
static func resolve(value: String) -> String:
	if value.is_empty(): return ""
	if _tags.is_empty():
		var known := {}
		for division in Data.SCENE_ROSTERS:
			for team in division["teams"]:
				var tag := str(team["tag"])
				known[tag] = tag
				known[str(team["name"]).to_upper()] = tag
		for alias in ALIASES:
			if not known.has(alias) and known.has(ALIASES[alias]):
				known[alias] = ALIASES[alias]
		_tags = known
	return str(_tags.get(value.strip_edges().to_upper(),""))

# Called only on a miss in the bounded VisualAssets texture cache. Square
# padding prevents distortion in fixed-size profile slots and banner artwork.
static func texture(tag: String) -> Texture2D:
	if not MARKS.has(tag): return null
	var path := ROOT + str(MARKS[tag])
	if not ResourceLoader.exists(path,"Texture2D"): return null
	var source := ResourceLoader.load(path,"Texture2D") as Texture2D
	if source == null: return null
	var mark := source.get_image()
	if mark == null or mark.is_empty(): return null
	if mark.is_compressed() and mark.decompress() != OK: return null
	# The original wide MOUZ lockup begins with a standalone square symbol.
	# Show that symbol, not an unreadable 4:1 wordmark, in the 20 px slots.
	if tag == "VRS006" and mark.get_width() > 3*mark.get_height():
		mark = mark.get_region(Rect2i(0,0,mark.get_height(),mark.get_height()))
	mark.convert(Image.FORMAT_RGBA8)
	var plate := tag in LIGHT_PLATE
	var available := SIDE-22 if plate else SIDE-4
	var ratio := float(available) / float(maxi(mark.get_width(),mark.get_height()))
	var size := Vector2i(maxi(1,roundi(mark.get_width()*ratio)),maxi(1,roundi(mark.get_height()*ratio)))
	mark.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
	var canvas := Image.create(SIDE,SIDE,false,Image.FORMAT_RGBA8)
	if plate:
		const RADIUS := 23
		for y in range(SIDE):
			var dy := maxi(0,RADIUS-mini(y,SIDE-1-y))
			var inset := RADIUS-roundi(sqrt(float(RADIUS*RADIUS-dy*dy)))
			canvas.fill_rect(Rect2i(inset,y,SIDE-inset*2,1),Color("#edf2f7"))
	var origin := Vector2i((SIDE-size.x)>>1,(SIDE-size.y)>>1)
	canvas.blend_rect(mark,Rect2i(Vector2i.ZERO,size),origin)
	canvas.fix_alpha_edges()
	canvas.generate_mipmaps()
	return ImageTexture.create_from_image(canvas)

