package main

import (
	"reflect"
	"testing"
)

func TestDispatchApplication(t *testing.T) {
	tests := []struct {
		name      string
		args      []string
		wantCalls []string
		wantCLI   []string
		wantStart bool
	}{
		{name: "REST mode", args: []string{"example1", "rest"}, wantCalls: []string{"migrate", "rest"}, wantStart: true},
		{name: "web alias", args: []string{"example1", "web"}, wantCalls: []string{"migrate", "rest"}, wantStart: true},
		{name: "CLI mode", args: []string{"example1", "run", "User", "List"}, wantCalls: []string{"migrate", "cli"}, wantCLI: []string{"example1", "run", "User", "List"}, wantStart: true},
		{name: "gRPC mode", args: []string{"example1", "grpc"}, wantCalls: []string{"migrate", "grpc"}, wantStart: true},
		{name: "cron mode", args: []string{"example1", "cron"}, wantCalls: []string{"migrate", "cron"}, wantStart: true},
		{name: "unknown mode does not migrate", args: []string{"example1", "unknown"}},
		{name: "missing mode", args: []string{"example1"}},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			var calls []string
			var gotCLI []string
			started := dispatchApplication(tt.args, applicationEntrypoints{
				migrate: func() { calls = append(calls, "migrate") },
				cli: func(args []string) {
					calls = append(calls, "cli")
					gotCLI = append([]string(nil), args...)
				},
				rest: func() { calls = append(calls, "rest") },
				grpc: func() { calls = append(calls, "grpc") },
				cron: func() { calls = append(calls, "cron") },
			})

			if started != tt.wantStart {
				t.Fatalf("dispatchApplication() = %v, want %v", started, tt.wantStart)
			}
			if !reflect.DeepEqual(calls, tt.wantCalls) {
				t.Errorf("calls = %v, want %v", calls, tt.wantCalls)
			}
			if !reflect.DeepEqual(gotCLI, tt.wantCLI) {
				t.Errorf("CLI args = %v, want %v", gotCLI, tt.wantCLI)
			}
		})
	}
}
