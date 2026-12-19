package main

import (
	"bufio"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/gofiber/fiber/v2"
)

func TestFiberRouteConstraintParityFixture(t *testing.T) {
	file, err := os.Open(filepath.Join("..", "..", "testdata", "fiber_route_constraint_parity.tsv"))
	if err != nil {
		t.Fatal(err)
	}
	defer file.Close()

	scanner := bufio.NewScanner(file)
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 4 {
			t.Fatalf("invalid fixture row %q", line)
		}
		name, constraint, value := fields[0], fields[1], fields[2]
		want := fields[3] == "true"

		t.Run(name, func(t *testing.T) {
			app := fiber.New()
			app.Get("/constraint/:value<"+constraint+">", func(c *fiber.Ctx) error {
				return c.SendStatus(fiber.StatusNoContent)
			})
			request := httptest.NewRequest("GET", "/constraint/"+value, nil)
			response, err := app.Test(request, -1)
			if err != nil {
				t.Fatal(err)
			}
			defer response.Body.Close()
			got := response.StatusCode == fiber.StatusNoContent
			if got != want {
				t.Fatalf("Fiber route constraint %q with value %q = %t, want %t (HTTP %d)", constraint, value, got, want, response.StatusCode)
			}
		})
	}
	if err := scanner.Err(); err != nil {
		t.Fatal(err)
	}
}
