module gitcli

import childprocess
import os
import strings

$if windows {
	#flag -I @VMODROOT/gitcli
	#include "native.h"

	@[typedef]
	struct C.OpenideaGitProcess {
		process voidptr
		out     voidptr
		err     voidptr
	}

	fn C.openidea_git_start(&u16, &u16, &u16, &u16, &u16, &C.OpenideaGitProcess, &u32) u32
	fn C.openidea_git_read_pipe(&C.OpenideaGitProcess, int, &u8, int) int
	fn C.openidea_git_running(&C.OpenideaGitProcess) int
	fn C.openidea_git_wait(&C.OpenideaGitProcess, &i32) int
	fn C.openidea_git_terminate(&C.OpenideaGitProcess)
	fn C.openidea_git_close(&C.OpenideaGitProcess)
	fn C.openidea_git_cmd_path(&u16, u32) u32

	struct Child {
		pid u32
	mut:
		native C.OpenideaGitProcess
	}

	fn spawn_child(cmd &Command, input &string) !Child {
		process := prepare_child(cmd, input)
		path := os.find_abs_path_of_executable(process.filename.clone()) or {
			return error_with_code(err.msg(), 2)
		}
		line, exe := windows_command_line(&path, &process.args)!
		if utf16_units(&line).len >= 32767 {
			return error_with_code('Git command line exceeds the Windows limit', 206)
		}
		mut env := []u16{}
		for entry in process.env.sorted() {
			env << utf16_units(&entry)
			env << u16(0)
		}
		if env.len == 0 {
			env << u16(0)
		}
		env << u16(0)
		raw_program := exe.to_wide()
		raw_args := line.to_wide()
		raw_input := input.to_wide()
		raw_cwd := if process.work_folder == '' {
			&u16(unsafe { nil })
		} else {
			process.work_folder.to_wide()
		}
		defer {
			unsafe {
				free(raw_program)
				free(raw_args)
				free(raw_input)
				free(raw_cwd)
			}
		}
		mut native := C.OpenideaGitProcess{}
		mut pid := u32(0)
		code := C.openidea_git_start(raw_program, raw_args, env.data, raw_cwd, raw_input, &native, &pid)
		if code != 0 {
			return error_with_code(os.get_error_msg(int(code)), int(code))
		}
		return Child{ pid: pid, native: native }
	}

	fn (mut child Child) read_pipe(stream Stream, mut buffer []u8) int {
		return C.openidea_git_read_pipe(&child.native, int(stream == .stderr), buffer.data, buffer.len)
	}

	fn (mut child Child) running() bool {
		return C.openidea_git_running(&child.native) != 0
	}

	fn (mut child Child) wait() ?int {
		mut status := i32(0)
		if C.openidea_git_wait(&child.native, &status) != 0 {
			return int(status)
		}
		return none
	}

	fn (mut child Child) terminate() {
		childprocess.kill_tree_of(child.pid)
		C.openidea_git_terminate(&child.native)
	}

	fn (mut child Child) close() {
		C.openidea_git_close(&child.native)
	}

	fn windows_command_line(program &string, args &[]string) !(string, string) {
		mut line := strings.new_builder(128)
		if os.file_ext(*program).to_lower_ascii() in ['.cmd', '.bat'] {
			if program.contains_any('"^%\r\n') || program.ends_with('\\') {
				return error('batch file has an invalid executable path')
			}
			mut path := []u16{len: 32768}
			count := C.openidea_git_cmd_path(path.data, u32(path.len))
			if count == 0 {
				return error_with_code('could not locate the Windows shell', 2)
			}
			exe := unsafe { string_from_wide2(path.data, int(count)) }
			line.write_string('cmd.exe /d /e:on /v:off /s /c ""')
			line.write_string(*program)
			line.write_u8(`"`)
			for arg in args {
				if arg.contains_any('\r\n') {
					return error('batch file argument contains a line break')
				}
				line.write_u8(` `)
				write_windows_arg(mut line, arg, true)
			}
			line.write_u8(`"`)
			return line.str(), exe
		}
		write_windows_arg(mut line, program, false)
		for arg in args {
			line.write_u8(` `)
			write_windows_arg(mut line, arg, false)
		}
		return line.str(), program.clone()
	}

	fn write_windows_arg(mut line strings.Builder, arg &string, batch bool) {
		quoted := needs_windows_quotes(arg, batch)
		if quoted {
			line.write_u8(`"`)
		}
		mut slash_count := 0
		for ch in arg.bytes() {
			if ch == `\\` {
				slash_count++
				line.write_u8(ch)
				continue
			}
			if ch == `"` {
				for _ in 0 .. slash_count {
					line.write_u8(`\\`)
				}
				line.write_u8(if batch { `"` } else { `\\` })
			} else if batch && ch == `%` {
				// Consume the percent with an empty substring expansion.
				line.write_string('%%cd:~,')
			}
			line.write_u8(ch)
			slash_count = 0
		}
		if quoted {
			for _ in 0 .. slash_count {
				line.write_u8(`\\`)
			}
			line.write_u8(`"`)
		}
	}

	fn needs_windows_quotes(arg &string, batch bool) bool {
		if !batch || arg.len == 0 || arg.ends_with('\\') {
			return true
		}
		for ch in arg.bytes() {
			if ch < 128 && !ch.is_alnum() && ch !in r'#$*+-./:?@\_'.bytes() {
				return true
			}
		}
		return false
	}

	fn utf16_units(text &string) []u16 {
		mut units := []u16{cap: text.len}
		for ch in text.runes() {
			if ch <= 0xffff {
				units << u16(ch)
			} else {
				code := u32(ch) - 0x10000
				units << u16(0xd800 + (code >> 10))
				units << u16(0xdc00 + (code & 0x3ff))
			}
		}
		return units
	}
}
