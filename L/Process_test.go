package L

import (
	"testing"
	"time"
)

func TestRunCmdWithOptions(t *testing.T) {
	t.Setenv("PATH", "gotro-inherited-path")
	result := RunCmdWithOptions(
		"/usr/bin/printenv",
		[]string{"PATH"},
		CommandOptions{Env: []string{"PATH=gotro-process-override"}},
	)
	if result.Status != CommandEnded || result.Code != 0 || string(result.Output) != "gotro-process-override\n" || result.Err != nil {
		t.Fatalf("environment override result = %#v", result)
	}

	result = RunCmdWithOptions("/usr/bin/pwd", nil, CommandOptions{Dir: "/tmp"})
	if result.Status != CommandEnded || result.Code != 0 || string(result.Output) != "/tmp\n" || result.Err != nil {
		t.Fatalf("working-directory result = %#v", result)
	}

	result = RunCmdWithOptions(
		"/usr/bin/printenv",
		[]string{"GOTRO_PROCESS_PARITY"},
		CommandOptions{Env: []string{"GOTRO_PROCESS_PARITY=go"}},
	)
	if result.Status != CommandEnded || result.Code != 0 || string(result.Output) != "go\n" || result.Err != nil {
		t.Fatalf("environment result = %#v", result)
	}

	result = RunCmdWithOptions("/usr/bin/false", nil, CommandOptions{})
	if result.Status != CommandEnded || result.Code != 1 || result.Err == nil {
		t.Fatalf("nonzero exit result = %#v", result)
	}

	result = RunCmdWithOptions("/tmp/gotro-no-such-command", nil, CommandOptions{})
	if result.Status != CommandNotStarted || result.Code != -1 || result.Err == nil {
		t.Fatalf("missing-command result = %#v", result)
	}

	result = RunCmdWithOptions("/usr/bin/sleep", []string{"5"}, CommandOptions{Timeout: 50 * time.Millisecond})
	if result.Status != CommandStopped || result.Code != -1 || result.Err == nil {
		t.Fatalf("timed-out result = %#v", result)
	}
}

func TestPipeRunCmdWithOptions(t *testing.T) {
	result := PipeRunCmdWithOptions("/usr/bin/true", nil, CommandOptions{})
	if result.Status != CommandEnded || result.Code != 0 || result.Err != nil {
		t.Fatalf("successful pipe result = %#v", result)
	}

	result = PipeRunCmdWithOptions("/usr/bin/sleep", []string{"5"}, CommandOptions{Timeout: 50 * time.Millisecond})
	if result.Status != CommandStopped || result.Code != -1 || result.Err == nil {
		t.Fatalf("timed-out pipe result = %#v", result)
	}
}
