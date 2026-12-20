import std;
import os;
import process from "github.com/rekanalar/goose-process@v1.0.0";

namespace LProcess;

// CommandOptions mirrors Go's command options using Goose's millisecond timeout.
root struct CommandOptions {
    timeout_ms: i32              = 0,
    dir:        u8[>..]          = [],
    env:        const u8[:][>..] = [],
}

// CommandResult contains joined stdout/stderr and the process status/code.
// status matches process::ENDED, NOT_STARTED, STOPPED, or REFUSED.
struct CommandResult {
    status: i32     = 0,
    code:   i32     = 0,
    output: u8[>..] = [],
}

// RunCmd starts cmd with an argument vector, without a shell, and captures
// joined stdout/stderr. The default has no timeout, matching Go exec.Command.
// Use the Options overload to set a timeout, working directory, or environment.
fn RunCmd(cmd: const u8[:], args: const u8[:][>..]&) -> CommandResult {
    var opts = process::options();
    return RunCmd(cmd, args, opts);
}

fn RunCmd(cmd: const u8[:], args: const u8[:][>..]&, opts: process::Options&) -> CommandResult {
    let child_result = process::run(cmd, args, "", opts);
    return CommandResult { status: child_result.status, code: child_result.code, output: copy(child_result.output) };
}

// RunCmdWithOptions mirrors Go's option-based entry point name.
fn RunCmdWithOptions(cmd: const u8[:], args: const u8[:][>..]&, opts: process::Options&) -> CommandResult {
    return RunCmd(cmd, args, opts);
}

fn RunCmdWithOptions(cmd: const u8[:], args: const u8[:][>..]&, options: CommandOptions&) -> CommandResult {
    var opts = process::options();
    apply_command_options(options, opts);
    return RunCmd(cmd, args, opts);
}

fn apply_command_options(options: CommandOptions&, opts: process::Options&) {
    opts.timeout_ms = options.timeout_ms;
    opts.cwd = copy(options.dir);
    for entry in options.env { opts.env.push(entry); }
}

// PipeRunCmd forwards the child's stdout and stderr as they arrive, then
// returns its status and code. Ordering between the two streams is not retained.
// It never invokes a shell.
fn PipeRunCmd(cmd: const u8[:], args: const u8[:][>..]&) -> process::Outcome {
    var opts = process::options();
    return PipeRunCmd(cmd, args, opts);
}

fn PipeRunCmd(cmd: const u8[:], args: const u8[:][>..]&, opts: process::Options&) -> process::Outcome {
    var child_opts = process::options();
    child_opts.cwd = opts.cwd;
    child_opts.separate = true;
    for entry in opts.env { child_opts.env.push(entry); }

    let child = process::spawn(cmd, args, child_opts);
    if child.status != process::RUNNING {
        return process::Outcome { status: child.status };
    }

    var output:       u8[>..] = [];
    var error_output: u8[>..] = [];
    let start_ns = time_ns();
    while process::alive(child) {
        process::read(child, output, error_output);
        if output.len > 0 {
            write_stdout(output);
            flush_stdout();
            output = [];
        }
        if error_output.len > 0 {
            write_stderr(error_output);
            error_output = [];
        }

        if opts.timeout_ms > 0 && time_ns() - start_ns >= (opts.timeout_ms as! i64) * 1000000 {
            process::kill(child);
        } else {
            sleep(0.001);
        }
    }

    let outcome = process::wait(child, 0);
    process::read(child, output, error_output);
    if output.len > 0 {
        write_stdout(output);
        flush_stdout();
    }
    if error_output.len > 0 { write_stderr(error_output); }
    process::free(child);
    return outcome;
}

// PipeRunCmdWithOptions mirrors Go's option-based streaming entry point name.
// The Goose result retains status and code; it has no Go runtime error value.
fn PipeRunCmdWithOptions(cmd: const u8[:], args: const u8[:][>..]&, opts: process::Options&) -> CommandResult {
    let outcome = PipeRunCmd(cmd, args, opts);
    return CommandResult { status: outcome.status, code: outcome.code };
}

fn PipeRunCmdWithOptions(cmd: const u8[:], args: const u8[:][>..]&, options: CommandOptions&) -> CommandResult {
    var opts = process::options();
    apply_command_options(options, opts);
    let outcome = PipeRunCmd(cmd, args, opts);
    return CommandResult { status: outcome.status, code: outcome.code };
}
