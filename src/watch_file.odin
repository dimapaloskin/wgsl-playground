package main

import "core:log"
import "core:os"
import "core:path/filepath"

Watch_File :: struct {
	fd:      os.Handle,
	tm:      os.File_Time,
	path:    string,
	content: string,
	frame:   u32,
}

WATCH_FILE_FRAMES_THRESHOLD: u32 = 10

watch_file_init :: proc(
	path: string,
	allocator := context.allocator,
	loc := #caller_location,
) -> Maybe(Watch_File) {
	abs_path: string
	ok: bool

	abs_path, ok = filepath.abs(path, allocator)
	if !ok {
		return nil
	}

	fd: os.Handle
	err: os.Error
	fd, err = os.open(abs_path, os.O_RDONLY)

	if err != .NONE {
		log.errorf("Failed to open file: %s", err)
		return nil
	}

	tm: os.File_Time
	tm, err = os.last_write_time(fd)
	if err != .NONE {
		log.errorf("Failed to get file time: %s", err)
		return nil
	}

	content: []u8
	content, ok = os.read_entire_file(fd, allocator)
	if !ok {
		log.errorf("Failed to read file")
		return nil
	}

	return Watch_File{fd = fd, tm = tm, path = abs_path, content = string(content)}
}

watch_file_deint :: proc(
	watch_file: ^Watch_File,
	allocator := context.allocator,
	loc := #caller_location,
) {
	os.close(watch_file.fd)
	delete(watch_file.path, allocator)
	delete(watch_file.content, allocator)
}

watch_file_recreate :: proc(watch_file: ^Maybe(Watch_File)) -> Maybe(Watch_File) {
	if watch_file, ok := &watch_file.?; ok {
		new_watch_file := watch_file_init(watch_file.path)
		watch_file_deint(watch_file)

		return new_watch_file
	}

	return nil
}

watch_file_is_changed :: proc(watch_file: Maybe(Watch_File)) -> bool {
	if watch_file, ok := &state.watch_file.?; ok {
		if watch_file.frame > WATCH_FILE_FRAMES_THRESHOLD {
			watch_file.frame = 0
			tm, _ := os.last_write_time(watch_file.fd)
			if tm > watch_file.tm do return true
		}

		watch_file.frame += 1
	}

	return false
}
