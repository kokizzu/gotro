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
    let timed_command = LProcess::RunCmdWithOptions("/usr/bin/printf", run_args, opts);
    assert(timed_command.status == process::ENDED && timed_command.output == "gotro-child-output");

    var pwd_args: const u8[:][>..] = [];
    var cwd_options = process::options();
    cwd_options.cwd = "/tmp";
    let cwd_command = LProcess::RunCmd("/usr/bin/pwd", pwd_args, cwd_options);
    assert(cwd_command.status == process::ENDED && cwd_command.code == 0 && cwd_command.output == "/tmp\n");

    var env_args: const u8[:][>..] = [];
    env_args.push("GOTRO_PROCESS_PARITY");
    var env_options = process::options();
    env_options.env.push("GOTRO_PROCESS_PARITY=goose");
    let env_command = LProcess::RunCmd("/usr/bin/printenv", env_args, env_options);
    assert(env_command.status == process::ENDED && env_command.code == 0 && env_command.output == "goose\n");

    var inherited_path: u8[>..] = [];
    assert(env("PATH", inherited_path) && inherited_path.len > 0);
    var path_args: const u8[:][>..] = [];
    path_args.push("PATH");
    var path_options = process::options();
    path_options.env.push("PATH=gotro-process-options-override");
    let path_command = LProcess::RunCmd("/usr/bin/printenv", path_args, path_options);
    assert(path_command.status == process::ENDED && path_command.output == "gotro-process-options-override\n");

    var gotro_options = LProcess::CommandOptions { timeout_ms: 1000, dir: "/tmp", .. };
    gotro_options.env.push("GOTRO_PROCESS_PARITY=goose-command-options");
    gotro_options.env.push("PATH=gotro-command-options-override");
    let gotro_env_command = LProcess::RunCmdWithOptions("/usr/bin/printenv", env_args, gotro_options);
    assert(gotro_env_command.status == process::ENDED && gotro_env_command.output == "goose-command-options\n");
    let gotro_path_command = LProcess::RunCmdWithOptions("/usr/bin/printenv", path_args, gotro_options);
    assert(gotro_path_command.status == process::ENDED && gotro_path_command.output == "gotro-command-options-override\n");
    let gotro_cwd_command = LProcess::RunCmdWithOptions("/usr/bin/pwd", pwd_args, gotro_options);
    assert(gotro_cwd_command.status == process::ENDED && gotro_cwd_command.output == "/tmp\n");

    var fail_args: const u8[:][>..] = [];
    let failed_command = LProcess::RunCmd("/usr/bin/false", fail_args);
    assert(failed_command.status == process::ENDED && failed_command.code == 1);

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
    let timed_pipe = LProcess::PipeRunCmdWithOptions("/usr/bin/sleep", pipe_sleep_args, pipe_timeout);
    assert(timed_pipe.status == process::STOPPED);
    var gotro_pipe_timeout = LProcess::CommandOptions { timeout_ms: 50, .. };
    let gotro_timed_pipe = LProcess::PipeRunCmdWithOptions("/usr/bin/sleep", pipe_sleep_args, gotro_pipe_timeout);
    assert(gotro_timed_pipe.status == process::STOPPED);

    print("Gotro Goose L process tests: ok");
}
