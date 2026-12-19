package L

import (
	"context"
	"os"
	"os/exec"
	"time"
)

// CommandStatus describes whether a command ended, could not start, or was
// stopped before it exited.
type CommandStatus string

const (
	CommandEnded      CommandStatus = "ENDED"
	CommandNotStarted CommandStatus = "NOT_STARTED"
	CommandStopped    CommandStatus = "STOPPED"
)

// CommandOptions configures optional timeout, working directory, and
// environment entries for a command. Environment entries override matching
// inherited variables; unspecified variables remain inherited.
type CommandOptions struct {
	Timeout time.Duration
	Dir     string
	Env     []string
}

// CommandResult contains the command status, exit code, captured output, and
// the underlying Go error when a command did not exit successfully.
type CommandResult struct {
	Status CommandStatus
	Code   int
	Output []byte
	Err    error
}

// RunCmdWithOptions runs cmd with an argument vector, without a shell, and
// captures combined stdout/stderr. A positive Timeout stops the command when
// it expires; a nonpositive timeout leaves it unbounded.
func RunCmdWithOptions(cmd string, args []string, options CommandOptions) CommandResult {
	command, cancel := commandWithOptions(cmd, args, options)
	defer cancel()

	output, err := command.CombinedOutput()
	return commandResult(command, output, err)
}

// PipeRunCmdWithOptions runs cmd without a shell, writes child stdout/stderr
// to the corresponding process streams, and returns its status and code.
func PipeRunCmdWithOptions(cmd string, args []string, options CommandOptions) CommandResult {
	command, cancel := commandWithOptions(cmd, args, options)
	defer cancel()

	command.Stdout = os.Stdout
	command.Stderr = os.Stderr
	err := command.Run()
	return commandResult(command, nil, err)
}

func commandWithOptions(cmd string, args []string, options CommandOptions) (*exec.Cmd, context.CancelFunc) {
	ctx := context.Background()
	cancel := func() {}
	if options.Timeout > 0 {
		ctx, cancel = context.WithTimeout(ctx, options.Timeout)
	}
	command := exec.CommandContext(ctx, cmd, args...)
	command.Dir = options.Dir
	if len(options.Env) > 0 {
		command.Env = append(os.Environ(), options.Env...)
	}
	return command, cancel
}

func commandResult(command *exec.Cmd, output []byte, err error) CommandResult {
	result := CommandResult{Code: -1, Output: output, Err: err}
	if err == nil {
		result.Status = CommandEnded
		result.Code = 0
		return result
	}
	if command.ProcessState == nil {
		result.Status = CommandNotStarted
		return result
	}
	if code := command.ProcessState.ExitCode(); code >= 0 {
		result.Status = CommandEnded
		result.Code = code
		return result
	}
	result.Status = CommandStopped
	return result
}
