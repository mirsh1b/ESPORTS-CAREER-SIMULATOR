extends Node

const State = preload("res://controllers/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func log_download(message: String) -> void:
	if OS.has_environment("NR_LAUNCHER_TEST"): print("LAUNCHER: ",message)
	var mode := FileAccess.READ_WRITE if FileAccess.file_exists(State.DOWNLOAD_LOG) else FileAccess.WRITE
	var f := FileAccess.open(State.DOWNLOAD_LOG,mode)
	if f==null: return
	if f.get_length()>131072:
		f.close()
		f = FileAccess.open(State.DOWNLOAD_LOG,FileAccess.WRITE)
		if f==null: return
	f.seek_end()
	f.store_line(Time.get_datetime_string_from_system() + " | " + message)
	f.close()

func dialog_theme() -> Theme:
	var skin := Theme.new()
	skin.default_font=State.Style.REG
	skin.default_font_size=17
	var surface: StyleBoxFlat = scene.style(Color("111b2b"),Color("354c66"),12)
	surface.content_margin_left=16
	surface.content_margin_right=16
	surface.content_margin_top=14
	surface.content_margin_bottom=14
	skin.set_stylebox("panel","AcceptDialog",surface)
	skin.set_color("font_color","Label",State.WHITE)
	skin.set_color("font_color","Button",State.WHITE)
	skin.set_constant("buttons_separation","AcceptDialog",10)
	for state in ["normal","hover","pressed","disabled"]:
		var button_skin: StyleBoxFlat = scene.style(Color("19273b") if state=="normal" else Color("113832"),Color("354c66") if state=="normal" else Color("47bda5"),8)
		button_skin.content_margin_left=14
		button_skin.content_margin_right=14
		button_skin.content_margin_top=8
		button_skin.content_margin_bottom=8
		skin.set_stylebox(state,"Button",button_skin)
	var focus: StyleBoxFlat = scene.style(Color.TRANSPARENT,Color("92baff"),8)
	focus.set_border_width_all(2)
	skin.set_stylebox("focus","Button",focus)
	return skin

func show_download_log() -> void:
	var all := FileAccess.get_file_as_string(State.DOWNLOAD_LOG) if FileAccess.file_exists(State.DOWNLOAD_LOG) else "Загрузок пока не было"
	if FileAccess.file_exists(State.GAME_LOG):
		all+="\n--- Лог запуска игры ---\n"+FileAccess.get_file_as_string(State.GAME_LOG).right(65536)
	var existing := scene.get_node_or_null("LaunchDiagnostics") as AcceptDialog
	if is_instance_valid(existing):
		var current := existing.get_node_or_null("DiagnosticLogText") as TextEdit
		if is_instance_valid(current):
			current.text=all
			current.set_caret_line(maxi(0,current.get_line_count()-1))
		existing.popup_centered()
		return
	var dialog := AcceptDialog.new()
	dialog.name = "LaunchDiagnostics"
	dialog.title = State.U.PRODUCT_NAME+" · Диагностика загрузки и запуска"
	dialog.theme=dialog_theme()
	dialog.ok_button_text="Закрыть"
	var viewer := TextEdit.new()
	viewer.name="DiagnosticLogText"
	viewer.editable = false
	viewer.custom_minimum_size = Vector2(780,350)
	viewer.add_theme_font_size_override("font_size",14)
	viewer.add_theme_color_override("font_color",Color("e8f2ff"))
	viewer.add_theme_color_override("font_readonly_color",Color("e8f2ff"))
	var log_skin: StyleBoxFlat = scene.style(Color("090e19"),Color("283a51"),8)
	log_skin.content_margin_left=12
	log_skin.content_margin_right=12
	log_skin.content_margin_top=10
	log_skin.content_margin_bottom=10
	viewer.add_theme_stylebox_override("read_only",log_skin)
	viewer.text = all
	dialog.add_child(viewer)
	dialog.add_button("Копировать все",true,"copy")
	dialog.add_button("Открыть папку логов",true,"folder")
	if scene.direct_launch_offered and not scene._use_opengl() and not scene._has_cuda_payload() and OS.get_name()=="Windows" and State.U.standalone(scene.local) and State.U.launch_present(scene.local) and not scene._game_running():
		dialog.add_button("Запустить EXE напрямую",true,"direct")
	dialog.custom_action.connect(func(action: StringName):
		if action==&"copy": DisplayServer.clipboard_set(viewer.text)
		elif action==&"folder": OS.shell_open(ProjectSettings.globalize_path("user://"))
		elif action==&"direct":
			dialog.hide()
			dialog.queue_free()
			scene.launch_installed(true))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	scene.add_child(dialog)
	dialog.popup_centered(Vector2i(850,460))
	viewer.set_caret_line(maxi(0,viewer.get_line_count()-1))

func transfer_error(result: int, code: int) -> String:
	if code>=400: return "HTTP %d" % code
	match result:
		HTTPRequest.RESULT_CANT_CONNECT: return "Нет соединения"
		HTTPRequest.RESULT_CANT_RESOLVE: return "Ошибка DNS"
		HTTPRequest.RESULT_CONNECTION_ERROR: return "Обрыв соединения"
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR: return "Ошибка TLS"
		HTTPRequest.RESULT_TIMEOUT: return "Тайм-аут"
		HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN: return "Не открыть файл"
		HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR: return "Ошибка записи на диск"
		HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED: return "Неверный размер ответа"
		_: return "Сбой HTTPRequest %d / HTTP %d" % [result,code]

func disk_bytes(path: String) -> int:
	var f := FileAccess.open(path,FileAccess.READ)
	if f==null: return 0
	var n := f.get_length()
	f.close()
	return n

func report_download_error(message: String) -> void:
	scene.last_download_error = message
	scene.details.text = message
	scene.details.tooltip_text = message + " · Подробности: Логи"
	log_download(message)

# Both release pointers must use the same safe fallback as assets.
func manifest_godot(url: String) -> Array:
	scene.http.download_file = ""
	scene.http.timeout = 20.0
	scene.http.body_size_limit = 1048576
	var err := scene.http.request(url,PackedStringArray(["Accept: application/json","Cache-Control: no-cache"]))
	if err!=OK: return [HTTPRequest.RESULT_CANT_CONNECT,0,PackedStringArray(),PackedByteArray()]
	return await scene.http.request_completed

func manifest_native(url: String) -> Array:
	var path := "user://manifest-native-%d.part" % OS.get_process_id()
	var response: Dictionary = await scene.native_http.fetch(url,path,1048576,"",30)
	var code := int(response["code"])
	var body := PackedByteArray()
	if response["ok"] and code==200: body=FileAccess.get_file_as_bytes(path)
	DirAccess.remove_absolute(path)
	log_download("Windows curl manifest: HTTP %d, exit %d" % [code,int(response["exit"])])
	return [HTTPRequest.RESULT_SUCCESS if response["ok"] else HTTPRequest.RESULT_CANT_CONNECT,code,response["headers"],body]

func request_manifest(url: String, label_text: String) -> Array:
	var tried_native := false
	if scene.prefer_native and scene.native_http.available():
		tried_native = true
		var native_response: Array = await scene.manifest_native(url)
		if native_response[0]==HTTPRequest.RESULT_SUCCESS or int(native_response[1])>=400: return native_response
	var response: Array = await scene.manifest_godot(url)
	log_download("%s: HTTP %d, result %d" % [label_text,response[1],response[0]])
	if not tried_native and scene.native_http.available() and int(response[1])==0 and response[0]!=HTTPRequest.RESULT_SUCCESS:
		log_download("Резервная проверка манифеста через Windows curl · TLS включён")
		var fallback: Array = await scene.manifest_native(url)
		if fallback[0]==HTTPRequest.RESULT_SUCCESS and fallback[1]==200:
			scene.prefer_native=true
			return fallback
		if int(fallback[1])>=400: return fallback
	return response

func curl_fallback(url: String, path: String, size: int, digest: String) -> bool:
	if not scene.native_http.available(): return false
	scene.curl_download_path=path
	log_download("Резервная загрузка Windows curl: "+path.get_file())
	var response: Dictionary = await scene.native_http.fetch(url,path,size)
	scene.curl_download_path=""
	var good: bool = bool(response["ok"]) and int(response["code"])==200 and scene.file_matches(path,size,digest)
	log_download("curl: HTTP %d, exit %d, %d/%d байт; SHA-256 %s" % [response["code"],response["exit"],disk_bytes(path),size,"OK" if good else "FAIL"])
	if good: scene.prefer_native=true
	return good

func native_patch_range(job: Dictionary, url: String, total: int) -> bool:
	var path := str(job["path"])
	var first := int(job["first"])
	var last := int(job["last"])
	scene.curl_download_path=path
	log_download("Резервный Range %d-%d · %d байт" % [first,last,job["size"]])
	var response: Dictionary = await scene.native_http.fetch(url,path,int(job["size"]),"%d-%d" % [first,last],45,12000,func(): return scene.patch_pause_requested)
	scene.curl_download_path=""
	var code := int(response["code"])
	var exact_range: bool = code==206 and scene.range_header_ok(response["headers"],first,last,total)
	var good: bool = bool(response["ok"]) and exact_range and disk_bytes(path)==int(job["size"])
	log_download("Windows curl range %d-%d: HTTP %d, exit %d, %d/%d байт, %s" % [first,last,response["code"],response["exit"],disk_bytes(path),job["size"],str(response.get("error",""))])
	# Both curl exit 28 and our idle watchdog can fire after valid headers.
	# A stalled partial body is retryable; an unverified range never is.
	job["range_timeout"]=not scene.patch_pause_requested and not bool(response["ok"]) and (code==0 or exact_range) and (int(response["exit"])==28 or bool(response.get("idle_timeout",false)))
	if not good: job["error"]="curl: HTTP %d / код %d · %s" % [response["code"],response["exit"],str(response.get("error","неполный или неверный ответ"))]
	return good
