module gitcli

import childprocess

pub type TextConsumer = fn (&string)

pub enum Stream {
	stdout
	stderr
}

struct StreamLine {
	stream Stream
	text   string
}

fn ignore_text(_ &string) {}

pub fn run_cancellable_lines(repo &Repository, args &[]string, cancel Cancellation, consume LineConsumer) ! {
	if cancel() {
		return problem(.cancelled, 'cancelled')
	}
	mut cmd := command(repo)!
	cmd.args << args.clone()
	mut session := start_session(mut cmd)
	defer { session.drop() }
	input := []u8{}
	program := 'git'
	sink := StdoutSink{ lines: true, consume: consume }
	out := capture_with_stdout(&cmd, &input, cancel, sink, capture_stderr_max, false, &program)!
	stderr := lossy_text(&out.stderr)
	session.finish(out.success(), &stderr)
	_ = check_output(out, args)!
}

pub fn run_streaming(repo &Repository, args &[]string, cancel Cancellation, emit TextConsumer) ! {
	env := []childprocess.Change{}
	run_streaming_env(repo, args, &env, cancel, emit)!
}

pub fn run_streaming_stdout(repo &Repository, args &[]string, cancel Cancellation, emit TextConsumer, stdout TextConsumer) ! {
	env := []childprocess.Change{}
	run_streaming_command(repo, args, &env, cancel, StreamingSink{ emit: emit, capture: stdout })!
}

pub fn run_streaming_stderr(repo &Repository, args &[]string, cancel Cancellation, emit TextConsumer, stderr TextConsumer, silent bool) ! {
	env := []childprocess.Change{}
	run_streaming_command(repo, args, &env, cancel, StreamingSink{ emit: emit, stream: .stderr, capture: stderr, silent: silent })!
}

pub fn run_streaming_env(repo &Repository, args &[]string, env &[]childprocess.Change, cancel Cancellation, emit TextConsumer) ! {
	run_streaming_env_until(repo, args, env, cancel, emit)!
}

pub fn run_streaming_env_until(repo &Repository, args &[]string, env &[]childprocess.Change, should_cancel Cancellation, emit TextConsumer) ! {
	run_streaming_command(repo, args, env, should_cancel, StreamingSink{ emit: emit })!
}

struct StreamingSink {
	emit    TextConsumer = ignore_text
	stream  Stream
	capture TextConsumer = ignore_text
	silent  bool
}

@[heap]
struct StreamingOutput {
	sink StreamingSink
	push bool
mut:
	stdout      PipeState
	stderr      PipeState
	tail        []string
	diagnostics []string
}

fn run_streaming_command(repo &Repository, args &[]string, env &[]childprocess.Change, cancel Cancellation, sink StreamingSink) ! {
	if cancel() {
		return problem(.cancelled, 'cancelled')
	}
	mut cmd := command(repo)!
	cmd.env << env.clone()
	if sink.silent {
		suppress_credential_prompts(mut cmd)
	}
	cmd.args << args.clone()
	mut session := start_session(mut cmd)
	defer { session.drop() }
	mut output := &StreamingOutput{ sink: sink, push: args.len != 0 && args[0] == 'push' }
	input := []u8{}
	program := 'git'
	code := pump_child(&cmd, &input, cancel, &program, fn [output] (stream Stream, bytes &[]u8) ! {
		mut collected := output
		collected.read(stream, bytes, false)
	})!
	output.read(.stdout, &input, true)
	output.read(.stderr, &input, true)
	tail := output.tail.join('\n')
	session.finish(code.value == ?int(0), &tail)
	if code.value != ?int(0) {
		text := output.error_text()
		data := text.bytes()
		return failure(args, &data, &input, code.value)
	}
}

fn (output &StreamingOutput) error_text() string {
	mut relevant := []string{}
	for source in [&output.diagnostics, &output.tail] {
		for line in *source {
			if !is_progress_line(&line) {
				relevant << line.clone()
			}
		}
	}
	return relevant.join('\n')
}

fn (mut output StreamingOutput) read(stream Stream, data &[]u8, eof bool) {
	lines := if stream == .stdout {
		output.stdout.feed(data, true, eof)
	} else {
		output.stderr.feed(data, true, eof)
	}
	for bytes in lines {
		line := lossy_text(&bytes).trim_right(' \t\r\n')
		if line != '' {
			output.accept(StreamLine{ stream: stream, text: line })
		}
	}
}

fn (mut output StreamingOutput) accept(line StreamLine) {
	if line.stream == output.sink.stream {
		output.sink.capture(&line.text)
	}
	if line.stream == .stderr {
		output.tail << line.text.clone()
		if output.tail.len > 40 {
			output.tail.delete(0)
		}
	} else if output.diagnostics.len < 40 && (line.text.starts_with('CONFLICT') || (output.push && line.text.starts_with('!\t'))) {
		output.diagnostics << line.text.clone()
	}
	output.sink.emit(&line.text)
}
