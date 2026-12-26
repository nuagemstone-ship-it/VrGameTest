extends RefCounted
## Test helper. Tests run faster than real time, but cuts on worker threads do not. So a test never counts
## frames until a cut is there: it asks for finish().


## Until every cut that was started is shown, and nothing heavy is left for a later frame.
static func finish(tree: SceneTree) -> void:
	var pieces: PieceManager = tree.get_first_node_in_group(PieceManager.GROUP)
	while pieces != null and not (pieces._jobs.is_empty() and pieces._later.is_empty()):
		wait_for_threads(tree)
		await tree.process_frame


## Stops here until the threads are done with their part. The next frames show it.
static func wait_for_threads(tree: SceneTree) -> void:
	var pieces: PieceManager = tree.get_first_node_in_group(PieceManager.GROUP)
	if pieces != null:
		for job in pieces._jobs:
			while not WorkerThreadPool.is_task_completed(job.task):
				OS.delay_usec(200)
