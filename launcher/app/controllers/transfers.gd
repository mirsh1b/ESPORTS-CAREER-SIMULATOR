extends Node

const State = preload("res://controllers/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func file_matches(path: String, size: int, digest: String) -> bool:
	var f := FileAccess.open(path,FileAccess.READ)
	if f == null or f.get_length()!=size: return false
	f.close()
	return FileAccess.get_sha256(path)==digest

func range_header_ok(headers: PackedStringArray, first: int, last: int, size: int) -> bool:
	var expected := "bytes %d-%d/%d" % [first,last,size]
	for header in headers:
		if header.to_lower().begins_with("content-range:"):
			return header.get_slice(":",1).strip_edges().to_lower()==expected
	return false

# Inactivity timeout, distinct from the total HTTP request timeout.
func stall_limit_ms() -> int:
	return 25000

func start_range(job: Dictionary, url: String, size: int) -> void:
	var first := int(job["first"])
	var last := int(job["last"])
	var request := HTTPRequest.new()
	request.use_threads = true
	request.download_chunk_size = 65536
	request.accept_gzip = false
	request.timeout = 600.0
	request.body_size_limit = int(job["size"])
	request.download_file = str(job["path"])
	scene.add_child(request)
	job["request"] = request
	job["done"] = false
	job["ok"] = false
	job["last_bytes"] = 0
	job["last_progress"] = Time.get_ticks_msec()
	job["error"] = ""
	DirAccess.remove_absolute(str(job["path"]))
	request.request_completed.connect(func(result: int, code: int, headers: PackedStringArray, _body: PackedByteArray):
		job["ok"] = result==HTTPRequest.RESULT_SUCCESS and code==206 and range_header_ok(headers,first,last,size) and scene.disk_bytes(str(job["path"]))==int(job["size"])
		job["done"] = true
		if not job["ok"]:
			job["error"] = "HTTP %d / result %d" % [code,result]
			scene.log_download("Range %d-%d: %s" % [first,last,job["error"]]),CONNECT_ONE_SHOT)
	var error := request.request(url,PackedStringArray(["Range: bytes=%d-%d" % [first,last],"Accept-Encoding: identity","Cache-Control: no-cache"]))
	if error!=OK:
		job["error"] = "Не удалось начать запрос: %d" % error
		scene.log_download("Range %d-%d: %s" % [first,last,job["error"]])
		job["done"] = true

func download_ranges(url: String, path: String, size: int) -> bool:
	# Probe before opening multiple connections. A normal GET is the fallback.
	scene.http.download_file = ""
	scene.http.timeout = 10.0
	scene.http.body_size_limit = 1
	if scene.http.request(url,PackedStringArray(["Range: bytes=0-0","Accept-Encoding: identity"]))!=OK: return false
	var probe: Array = await scene.http.request_completed
	if probe[0]!=HTTPRequest.RESULT_SUCCESS or probe[1]!=206 or not range_header_ok(probe[2],0,0,size):
		scene.log_download("Range недоступен: HTTP %d, result %d; обычная загрузка" % [probe[1],probe[0]])
		return false
	var count := clampi(int(ceil(float(size)/8388608.0)),4,8)
	scene.log_download("Параллельная загрузка: %d потоков" % count)
	for i in range(count):
		var first := int(float(size)*i/count)
		var last := int(float(size)*(i+1)/count)-1
		var job := {"first":first,"last":last,"size":last-first+1,"path":path+".range%d" % i,"request":null,"done":false,"ok":false}
		scene.range_jobs.append(job)
		start_range(job,url,size)
	# Retry only failed chunks, keeping the successful parts on disk.
	for attempt in range(2):
		while true:
			var pending := false
			for job in scene.range_jobs:
				if job["done"]: continue
				var request: HTTPRequest = job["request"]
				var received := request.get_downloaded_bytes()
				if received>int(job["last_bytes"]):
					job["last_bytes"] = received
					job["last_progress"] = Time.get_ticks_msec()
				elif Time.get_ticks_msec()-int(job["last_progress"])>=scene.stall_limit_ms():
					request.cancel_request()
					job["done"] = true
					job["ok"] = false
					scene.log_download("Range завис без прогресса: %d-%d; повтор части" % [job["first"],job["last"]])
					continue
				pending = true
			if not pending: break
			await scene.get_tree().process_frame
		var failed := false
		for job in scene.range_jobs:
			var request: HTTPRequest = job["request"]
			if is_instance_valid(request): request.queue_free()
			job["request"] = null
			if not job["ok"]: failed = true
		if not failed or attempt==1: break
		scene.log_download("Повтор только незагруженных частей")
		await scene.get_tree().create_timer(0.5).timeout
		for job in scene.range_jobs:
			if not job["ok"]: start_range(job,url,size)
	var good := true
	for job in scene.range_jobs:
		if not job["ok"]: good = false
	scene.downloading = false
	if good:
		scene.status.text = "Сборка загруженных частей…"
		scene.details.text = "Проверка и запись на диск"
		await scene.get_tree().process_frame
		var output := FileAccess.open(path,FileAccess.WRITE)
		good = output!=null
		if good:
			for job in scene.range_jobs:
				var input := FileAccess.open(str(job["path"]),FileAccess.READ)
				if input==null or input.get_length()!=int(job["size"]):
					good = false
					break
				while input.get_position()<input.get_length():
					var data := input.get_buffer(mini(4194304,input.get_length()-input.get_position()))
					if data.is_empty():
						good = false
						break
					output.store_buffer(data)
					if output.get_error()!=OK:
						good = false
						break
					await scene.get_tree().process_frame
				input.close()
				if not good: break
			output.close()
	for job in scene.range_jobs: DirAccess.remove_absolute(str(job["path"]))
	scene.range_jobs.clear()
	return good

func await_transfer(url: String) -> Array:
	var state := {"response":[]}
	var finished := func(result: int, code: int, headers: PackedStringArray, body: PackedByteArray):
		state["response"] = [result,code,headers,body]
	scene.http.request_completed.connect(finished,CONNECT_ONE_SHOT)
	var err := scene.http.request(url,PackedStringArray(["Accept-Encoding: identity"]))
	if err!=OK:
		scene.http.request_completed.disconnect(finished)
		return [HTTPRequest.RESULT_CANT_CONNECT,0,PackedStringArray(),PackedByteArray()]
	var last_bytes := 0
	var last_progress := Time.get_ticks_msec()
	while state["response"].is_empty():
		var received := scene.http.get_downloaded_bytes()
		if received>last_bytes:
			last_bytes = received
			last_progress = Time.get_ticks_msec()
		elif Time.get_ticks_msec()-last_progress>=scene.stall_limit_ms():
			scene.http.cancel_request()
			if scene.http.request_completed.is_connected(finished): scene.http.request_completed.disconnect(finished)
			scene.log_download("HTTP завис без прогресса: %d байт; отмена запроса" % last_bytes)
			return [HTTPRequest.RESULT_TIMEOUT,0,PackedStringArray(),PackedByteArray()]
		await scene.get_tree().process_frame
	return state["response"]

func download_self_asset(url: String, path: String, size: int, digest: String) -> bool:
	scene.last_download_error = ""
	scene.details.tooltip_text = ""
	scene.log_download("Начало: %s (%d байт)" % [path.get_file(),size])
	var folder := DirAccess.open(path.get_base_dir())
	var free := folder.get_space_left() if folder!=null else 0
	if free>0 and free<size:
		scene.report_download_error("Недостаточно места на диске")
		return false
	scene.downloading = true
	var tried_native := scene.prefer_native and scene.native_http.available()
	if tried_native:
		if await scene.curl_fallback(url,path,size,digest): return true
		DirAccess.remove_absolute(path)
	if size>=8388608 and not tried_native and (free==0 or free>=size*2):
		if await download_ranges(url,path,size):
			if file_matches(path,size,digest):
				scene.range_successes += 1
				scene.log_download("Range: SHA-256 OK")
				return true
		scene.log_download("Range не завершён или не прошёл проверку; обычная загрузка")
		DirAccess.remove_absolute(path)
		scene.downloading = true
	# Retry temporary failures. Missing assets and bad checksums remain failures.
	var allow_fallback := true
	for attempt in range(2):
		DirAccess.remove_absolute(path)
		scene.http.download_file = path
		scene.http.timeout = 1800.0
		scene.http.body_size_limit = size
		var response: Array = await await_transfer(url)
		var result := int(response[0])
		var code := int(response[1])
		var received: int = scene.disk_bytes(path)
		scene.log_download("Попытка %d: HTTP %d, result %d, %d/%d байт" % [attempt+1,code,result,received,size])
		if result==HTTPRequest.RESULT_SUCCESS and code==200:
			if file_matches(path,size,digest):
				scene.log_download("SHA-256 OK: "+path.get_file())
				return true
			scene.report_download_error("Размер файла неверный" if received!=size else "Ошибка SHA-256")
		else:
			scene.report_download_error(scene.transfer_error(result,code))
		if code==404 or result==HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN or result==HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR:
			allow_fallback = false
			break
		var transient := code==0 or code==408 or code==429 or (code>=500 and code<=599) or code==200
		if not transient or attempt==1: break
		scene.downloading = false
		scene.details.text = "Сбой загрузки · повторная попытка"
		await scene.get_tree().create_timer(1.0).timeout
		scene.downloading = true
	if allow_fallback and not tried_native and await scene.curl_fallback(url,path,size,digest):
		scene.last_download_error = ""
		scene.details.tooltip_text = ""
		return true
	return false
