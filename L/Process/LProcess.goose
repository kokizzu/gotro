import std;
import os;
import process from "github.com/rekanalar/goose-process@v1.0.0";

namespace LProcess;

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

// PipeRunCmd captures stdout and stderr separately, writes them after the child
// exits, then returns its status and code. Stream interleaving is not retained.
// It never invokes a shell.
fn PipeRunCmd(cmd: const u8[:], args: const u8[:][>..]&) -> process::Outcome {
    var opts = process::options();
    return PipeRunCmd(cmd, args, opts);
}

fn PipeRunCmd(cmd: const u8[:], args: const u8[:][>..]&, opts: process::Options&) -> process::Outcome {
    var output:       u8[>..] = [];
    var error_output: u8[>..] = [];
    let outcome = process::run_split(cmd, args, "", opts, output, error_output);
    write_stdout(output);
    write_stderr(error_output);
    return outcome;
}
