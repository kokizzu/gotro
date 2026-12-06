import std;
import process from "github.com/rekanalar/goose-process@v1.0.0";
import LProcess from "./Process";

fn main() {
    var run_args: const u8[:][>..] = [];
    run_args.push("%s");
    run_args.push("gotro-child-output");
    let command = LProcess::RunCmd("/usr/bin/printf", run_args);
    assert(command.status == process::ENDED && command.code == 0 && command.output == "gotro-child-output");

    var opts = process::options();
    opts.timeout_ms = 1000;
    let timed_command = LProcess::RunCmd("/usr/bin/printf", run_args, opts);
    assert(timed_command.status == process::ENDED && timed_command.output == "gotro-child-output");

    var sleep_args: const u8[:][>..] = [];
    sleep_args.push("5");
    var short_timeout = process::options();
    short_timeout.timeout_ms = 50;
    let timed_out = LProcess::RunCmd("/usr/bin/sleep", sleep_args, short_timeout);
    assert(timed_out.status == process::STOPPED);

    let missing_command = LProcess::RunCmd("/tmp/gotro-no-such-command", run_args);
    assert(missing_command.status == process::NOT_STARTED);

    var pipe_args: const u8[:][>..] = [];
    pipe_args.push("%s");
    pipe_args.push("gotro-pipe-output");
    let pipe_outcome = LProcess::PipeRunCmd("/usr/bin/printf", pipe_args);
    assert(pipe_outcome.status == process::ENDED && pipe_outcome.code == 0);

    var pipe_sleep_args: const u8[:][>..] = [];
    pipe_sleep_args.push("5");
    var pipe_timeout = process::options();
    pipe_timeout.timeout_ms = 50;
    let timed_pipe = LProcess::PipeRunCmd("/usr/bin/sleep", pipe_sleep_args, pipe_timeout);
    assert(timed_pipe.status == process::STOPPED);

    print("Gotro Goose L process tests: ok");
}
