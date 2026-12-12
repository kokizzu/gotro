package main

import (
	"context"
	"net"
	"os"
	"os/exec"
	"testing"
	"time"

	"example1/domain"
	"github.com/gofiber/fiber/v2"
)

func TestGeneratedApiClientAgainstExampleFiberServer(t *testing.T) {
	app := fiber.New()
	webApiInitRoutesWithDomain(app, &domain.Domain{})

	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatalf("listen on loopback failed: %v", err)
	}
	serverDone := make(chan error, 1)
	go func() {
		serverDone <- app.Listener(listener)
	}()
	t.Cleanup(func() {
		_ = app.Shutdown()
		select {
		case err := <-serverDone:
			if err != nil {
				t.Logf("example Fiber server stopped: %v", err)
			}
		case <-time.After(3 * time.Second):
			t.Error("example Fiber server did not stop after shutdown")
		}
	})

	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, "node", "svelte/api-client.integration.mjs")
	cmd.Env = append(os.Environ(), "W2_API_BASE_URL=http://"+listener.Addr().String()+"/api")
	output, err := cmd.CombinedOutput()
	if err != nil {
		t.Fatalf("generated JavaScript client smoke test failed: %v\n%s", err, output)
	}
	t.Log(string(output))
}
