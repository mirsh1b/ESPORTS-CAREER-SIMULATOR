extends RefCounted
## Generate exactly the same full-resolution mip chain without monopolizing
## the frame that returns from the computer. Image is exclusively owned by
## the caller until the worker finishes, and the GPU upload stays on main.
static func prepare(tree:SceneTree,pixels:Image) -> void:
	if tree and OS.get_processor_count()>=4 and not OS.has_feature("web"):
		var task:=WorkerThreadPool.add_task(pixels.generate_mipmaps,false,"Apartment desktop mipmaps")
		while not WorkerThreadPool.is_task_completed(task):
			await tree.process_frame
		WorkerThreadPool.wait_for_task_completion(task)
	else:
		pixels.generate_mipmaps()
