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
	// Use a real Fiber app with its default route settings as the oracle. In
	// particular, route registration lowercases regex patterns but keeps the
	// captured value's original bytes; RoutePatternMatch has different behavior.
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
				direct := fiber.RoutePatternMatch("/constraint/"+value, "/constraint/:value<"+constraint+">")
				t.Fatalf("Fiber route constraint %q with value %q = %t, want %t (HTTP %d, RoutePatternMatch %t)", constraint, value, got, want, response.StatusCode, direct)
			}
		})
	}
	if err := scanner.Err(); err != nil {
		t.Fatal(err)
	}
}

func TestFiberRouteConstraintInlineFlagAlternatives(t *testing.T) {
	app := fiber.New()
	app.Get("/constraint/:value<regex((?i)^ab$|cd)>", func(c *fiber.Ctx) error {
		return c.SendStatus(fiber.StatusNoContent)
	})

	for _, value := range []string{"Ab", "CD"} {
		t.Run(value, func(t *testing.T) {
			request := httptest.NewRequest("GET", "/constraint/"+value, nil)
			response, err := app.Test(request, -1)
			if err != nil {
				t.Fatal(err)
			}
			defer response.Body.Close()
			if response.StatusCode != fiber.StatusNoContent {
				t.Fatalf("Fiber inline-flag regex alternative rejected %q (HTTP %d)", value, response.StatusCode)
			}
		})
	}
}

func TestFiberRouteConstraintNestedAlternativeWordBoundary(t *testing.T) {
	for _, tc := range []struct {
		value string
		want  bool
	}{
		{value: "fooa-bar", want: true},
		{value: "fooab-bar", want: true},
		{value: "fooac-bar", want: false},
	} {
		t.Run(tc.value, func(t *testing.T) {
			app := fiber.New()
			app.Get("/constraint/:value<regex(foo(a|ab)\\b-bar)>", func(c *fiber.Ctx) error {
				return c.SendStatus(fiber.StatusNoContent)
			})
			request := httptest.NewRequest("GET", "/constraint/"+tc.value, nil)
			response, err := app.Test(request, -1)
			if err != nil {
				t.Fatal(err)
			}
			defer response.Body.Close()
			got := response.StatusCode == fiber.StatusNoContent
			if got != tc.want {
				t.Fatalf("Fiber nested alternative word-boundary match = %t, want %t (HTTP %d)", got, tc.want, response.StatusCode)
			}
		})
	}
}

func TestFiberRouteConstraintNestedAlternativeWordBoundaryAtEdge(t *testing.T) {
	for _, tc := range []struct {
		value string
		want  bool
	}{
		{value: "a-c", want: true},
		{value: "ab-c", want: true},
		{value: "ac-c", want: false},
	} {
		t.Run(tc.value, func(t *testing.T) {
			app := fiber.New()
			app.Get("/constraint/:value<regex((a|ab)\\b-c)>", func(c *fiber.Ctx) error {
				return c.SendStatus(fiber.StatusNoContent)
			})
			request := httptest.NewRequest("GET", "/constraint/"+tc.value, nil)
			response, err := app.Test(request, -1)
			if err != nil {
				t.Fatal(err)
			}
			defer response.Body.Close()
			got := response.StatusCode == fiber.StatusNoContent
			if got != tc.want {
				t.Fatalf("Fiber nested alternative word-boundary edge match = %t, want %t (HTTP %d)", got, tc.want, response.StatusCode)
			}
		})
	}
}
