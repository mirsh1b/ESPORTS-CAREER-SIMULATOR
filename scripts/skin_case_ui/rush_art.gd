extends RefCounted

# All cases share one rasterized mask. The weapon is a separate catalogue image.
const CRATE := """<svg xmlns="http://www.w3.org/2000/svg" width="600" height="424" viewBox="0 0 300 212">
<defs>
<linearGradient id="frame" x2="0.35" y2="1">
 <stop stop-color="#fff"/><stop offset=".08" stop-color="@light"/><stop offset=".16" stop-color="@dark"/><stop offset=".4" stop-color="@color"/><stop offset=".55" stop-color="#fff"/><stop offset=".78" stop-color="@color"/><stop offset="1" stop-color="@dark"/>
</linearGradient>
<linearGradient id="side" x2=".95" y2=".22">
 <stop stop-color="@dark"/><stop offset=".27" stop-color="@color"/><stop offset=".65" stop-color="@mid"/><stop offset="1" stop-color="@dark"/>
</linearGradient>
<radialGradient id="halo">
 <stop stop-color="#fff"/><stop offset=".23" stop-color="@light"/><stop offset=".56" stop-color="@color" stop-opacity=".68"/><stop offset="1" stop-color="@color" stop-opacity="0"/>
</radialGradient>
<radialGradient id="liner">
 <stop stop-color="@light"/><stop offset=".45" stop-color="@mid"/><stop offset="1" stop-color="#090a16"/>
</radialGradient>
</defs>
<ellipse cx="153" cy="106" rx="146" ry="106" fill="url(#halo)" opacity=".55"/>
<ellipse cx="148" cy="186" rx="108" ry="11" fill="#060815" opacity=".6"/>
<g transform="rotate(-5 150 100)" stroke-linejoin="round">
<path d="M56 133 36 42 45 26H223L235 36 246 123Z" fill="@dark" stroke="@light" stroke-width="2"/>
<path d="M57 132 42 38 51 30H220L229 39 240 130Z" fill="url(#liner)" stroke="url(#frame)" stroke-width="5"/>
<path d="M63 127 49 44 55 38H215L222 43 232 125Z" fill="none" stroke="@color" stroke-width="2"/>
<path d="M55 47 143 119 93 41 156 110 181 40 170 113 219 50 177 126H92Z" fill="@color" opacity=".55"/>
<path d="M60 86 138 119 88 60 146 99 125 46 165 100 205 44 174 114 225 91" fill="none" stroke="@light" opacity=".8"/>
<path d="M61 29H91M171 29H201M50 71 57 112M230 71 235 111" stroke="#fff" stroke-width="3"/>
<path d="M55 126 237 119 270 148 262 179 82 191 46 156Z" fill="url(#side)" stroke="#090916" stroke-width="4"/>
<path d="M49 128 233 118 271 148 84 162Z" fill="url(#liner)" stroke="url(#frame)" stroke-width="5"/>
<path d="M59 130 226 123 257 145 87 156Z" fill="@color" stroke="@light" stroke-width="2"/>
<ellipse cx="149" cy="135" rx="118" ry="32" fill="url(#halo)"/>
<path d="M70 135 229 131 103 145 212 144" fill="none" stroke="white" stroke-width="2"/>
<path d="M84 163 269 149 264 180 83 192Z" fill="url(#side)" stroke="url(#frame)" stroke-width="3"/>
<path d="M85 170 264 157 262 175 85 187Z" fill="#090a14" opacity=".65"/>
<path d="M49 133 81 163 81 189 48 155Z" fill="@dark" stroke="url(#frame)" stroke-width="3"/>
<path d="M51 148 78 173M86 165 264 152" stroke="@light" stroke-width="2"/>
<path d="M87 161 107 160 105 190 86 192ZM237 151 257 149 253 181 234 182Z" fill="#181625" stroke="url(#frame)" stroke-width="3"/>
<path d="M90 164 104 163 102 172 89 173ZM240 154 253 153 251 162 239 163Z" fill="url(#frame)"/>
<path d="M116 174 119 169H125L117 182H111ZM127 174 130 169H136L128 182H122ZM210 167 213 162H219L211 175H205ZM221 167 224 162H230L222 175H216Z" fill="@light"/>
<path d="M81 119 49 76 96 114 82 85 120 117 155 18 174 104 197 80 192 114 257 64 211 125Z" fill="url(#halo)" opacity=".75"/>
@sparks
</g></svg>"""

const CRATE_PATH := "res://assets/cases/rush_case.png"
static var texture: Texture2D

static func crate() -> Texture2D:
	if texture==null:
		# Keep the original vector illustration as a fallback for incomplete installs.
		if ResourceLoader.exists(CRATE_PATH):
			texture=load(CRATE_PATH) as Texture2D
		elif FileAccess.file_exists(CRATE_PATH):
			var source := Image.load_from_file(CRATE_PATH)
			if source and not source.is_empty():
				source.generate_mipmaps()
				texture=ImageTexture.create_from_image(source)
		if texture: return texture
		var tint := Color.RED
		var sparks := ""
		for i in 45:
			var x := 22+(i*79)%246
			var y := 12+(i*47)%126
			sparks+="<path d='M%d %dl%d -%d' stroke='%s' stroke-width='1.5'/>"%[x,y,(x-150)/30,i%6+1,"white" if i%3==0 else "@color"]
		var svg := CRATE.replace("@sparks",sparks).replace("@color","#"+tint.to_html(false)).replace("@light","#"+tint.lightened(.58).to_html(false)).replace("@mid","#"+tint.darkened(.42).to_html(false)).replace("@dark","#"+tint.darkened(.78).to_html(false))
		var img := Image.new()
		if img.load_svg_from_string(svg)!=OK: return null
		img.generate_mipmaps()
		texture=ImageTexture.create_from_image(img)
	return texture
