extends RefCounted

const ICONS := {
	"cross": "M21 12A9 9 0 1 1 3 12A9 9 0 1 1 21 12ZM12 1V7M12 17V23M1 12H7M17 12H23M12 11V13",
	"laurel": "M3 5L8 16L12 8L16 16L21 5M7 21H17",
	"trophy": "M6 3H18V9C18 17 6 17 6 9Z M6 5H2Q2 12 7 11 M18 5H22Q22 12 17 11 M12 15V20 M7 21H17",
	"star": "M12 2L15 9L22 9L16.5 14L18.5 21L12 17L5.5 21L7.5 14L2 9L9 9Z",
	"arrow": "M3 12H21M14 5L21 12L14 19",
	"diag": "M5 19L19 5M6 5H19V18",
	"arrowL": "M20 12H4M11 5L4 12L11 19",
	"refresh": "M20 10A8.5 8.5 0 1 0 19 17M20 4V10H14",
	"mail": "M2 5H22V19H2ZM2 6L12 14L22 6",
	"home": "M3 10L12 3L21 10V21H15V14H9V21H3Z",
	"check": "M4 13L9 18L20 6",
	"target": "M21 12A9 9 0 1 1 3 12A9 9 0 1 1 21 12ZM12 1V7M12 17V23M1 12H7M17 12H23M12 11V13",
	"shield": "M12 2L21 5V11Q21 18 12 22Q3 18 3 11V5ZM8 12L11 15L16 9",
	"chart": "M3 20V4M3 20H22M6 15L11 10L15 13L22 5M16 5H22V11",
	"clock": "M21 12A9 9 0 1 1 3 12A9 9 0 1 1 21 12ZM12 6V12L16 14",
	"team": "M15 8A4 4 0 1 1 7 8A4 4 0 1 1 15 8ZM3 21V19Q3 14 11 14Q19 14 19 19V21M18 5Q23 8 18 11M20 14Q23 15 23 19",
	"medal": "M18 15A6 6 0 1 1 6 15A6 6 0 1 1 18 15ZM8 10L3 3H9L13 9M12 7L15 3H21L16 10M12 13V17M10 15H14",
	"lock": "M5 10H19V21H5ZM8 10V7A4 4 0 0 1 16 7V10M12 14V17",
	"grid": "M3 3H10V10H3ZM14 3H21V10H14ZM3 14H10V21H3ZM14 14H21V21H14Z",
	"bolt": "M14 2L4 14H11L10 22L20 9H13Z",
	"up": "M3 17L12 9L21 17M3 10L12 2L21 10",
	"x": "M5 5L19 19M5 19L19 5",
	"flag": "M5 22V3Q9 0 13 3T21 3V14Q17 17 13 14T5 14",
	"book": "M4 3H20V21H4ZM8 3V21M12 8H17M12 12H16",
	"pin": "M7 3H17L16 11L20 15H4L8 11ZM12 15V22",
	"map": "M3 5L9 3L15 5L21 3V19L15 21L9 19L3 21ZM9 3V19M15 5V21",
	"plus": "M4 12H20M12 4V20",
	"crown": "M3 6L7 11L12 4L17 11L21 6L19 18H5ZM6 21H18"
}

var cache: Dictionary={}

func _render(key: String,body: String,extent: int,view: String) -> Texture2D:
	var im:=Image.new()
	var svg:="<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='%s'>%s</svg>"%[extent,extent,view,body]
	if im.load_svg_from_string(svg)!=OK: return null
	im.generate_mipmaps()
	cache[key]=ImageTexture.create_from_image(im)
	return cache[key]

func icon(k: String) -> Texture2D:
	if cache.has(k): return cache[k]
	var body:="<path d='%s' stroke='#ffffff' fill='none' stroke-linejoin='round' stroke-linecap='round' stroke-width='1.8'/>"%ICONS.get(k,"")
	return _render(k,body,96,"0 0 24 24")


func banner() -> Texture2D:
	if not cache.has("banner"):
		var im:=Image.new()
		var svg:='<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="1600" height="360" viewBox="0 0 800 180">'
		svg+='<defs><linearGradient id="gold"><stop stop-color="#ff5200"/><stop offset=".38" stop-color="#ffb053"/><stop offset=".42" stop-color="#ff7916"/><stop offset="1" stop-color="#b53000"/></linearGradient><g id="leaf" fill="#ff6a0a"><path d="M0 0Q-74 -19 -72 -101Q-68 -28 0 0"/><path id="l" d="M0 0Q-21 -10 -33 -4Q-19 4 0 0M0 0Q-14 -7 -16 -25Q-4 -20 0 0"/><use xlink:href="#l" transform="translate(-24 -12) rotate(22)"/><use xlink:href="#l" transform="translate(-44 -30) rotate(37)"/><use xlink:href="#l" transform="translate(-60 -53) rotate(52)"/><use xlink:href="#l" transform="translate(-69 -78) rotate(70)"/></g></defs>'
		for x in range(0,800,7):
			svg+='<path d="M%d 180l120 -180" stroke="#ff701d" opacity=".15"/>'%x
		svg+='<path d="M110 180L230 0H330L210 180ZM590 180L710 0H800L680 180" fill="#ff6000" opacity=".12"/><g transform="translate(480 0)"><use xlink:href="#leaf" x="-14" y="156"/><use xlink:href="#leaf" transform="translate(14 156) scale(-1 1)"/>\n<path d="M-39 44H-66Q-62 88 -21 88M39 44H66Q62 88 21 88" fill="none" stroke="url(#gold)" stroke-width="8"/><path fill="url(#gold)" d="M-12 94H12L9 120L28 133V140H-28V133L-9 120Z"/><path fill="url(#gold)" d="M-48 29H48L39 75L23 95L0 108L-23 95L-39 75Z"/><path fill="#ffcf83" d="M-48 29L-39 75L-23 95L-34 34Z"/><path fill="#cd3900" d="M39 75L23 95L0 108L22 76L34 34Z"/><path fill="#ff9e38" d="M-50 26H50V34H-50Z"/><path fill="#fff1bc" d="M-50 26H50V28H-50Z"/><path fill="#572000" d="M0 43L6 56L21 58L10 68L13 83L0 76L-13 83L-10 68L-21 58L-6 56Z"/><path fill="url(#gold)" d="M-33 139H33L37 153H-37Z"/><path stroke="#ffbf64" stroke-width="3" d="M-37 153H37"/></g></svg>'
		if im.load_svg_from_string(svg)!=OK: return null
		im.generate_mipmaps()
		cache["banner"]=ImageTexture.create_from_image(im)
	return cache["banner"]

func badge(k: String) -> Texture2D:
	var key:="badge_"+k
	if cache.has(key): return cache[key]
	var body:="<path fill='white' opacity='.14' d='M34 1L66 18V53L34 74L2 53V18Z'/>"
	body+="<path stroke='white' fill='none' stroke-width='2' d='M5 31V20L34 5L63 20V31M5 43V51L34 70L63 51V43'/>"
	body+="<path fill='white' d='M1 30L8 34V42L1 38ZM67 30L60 34V42L67 38ZM21 53L34 59L47 53L34 64Z'/>"
	body+="<path transform='translate(18 18) scale(1.33)' stroke='white' stroke-width='2' fill='none' d='%s'/>"%ICONS.get(k,ICONS.medal)
	return _render(key,body,256,"-4 0 76 76")
