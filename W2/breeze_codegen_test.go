package W2

import (
	"bytes"
	"go/parser"
	"go/token"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/kokizzu/gotro/M"
)

func TestGenerateBreezeRoutesUsesConfiguredMethodsAndBlockingHandlers(t *testing.T) {
	const domainSource = `package domain

type RequestCommon struct{}
type ResponseCommon struct{}
type Echo_In struct { RequestCommon; UserId uint64 }
type Echo_Out struct { ResponseCommon }
type Domain struct{}

const Echo_Url = "/echo/:userId"

func (d *Domain) Echo(in *Echo_In) *Echo_Out { return &Echo_Out{} }
`
	output := generateBreezeFixture(t, domainSource, []string{"GET", "PURGE"})

	checks := []string{
		`func webApiInitBreezeRoutes(router *breeze.Router) *domain.Domain`,
		`for _, method := range []string{"GET", "PURGE"}`,
		`router.HandleBlocking(breeze.Method(method), conf.API_PREFIX+domain.Echo_Url`,
		`in.UserId = S.ToU(ctx.Param("userId"))`,
		`conf.T.Start(webApiBreezeTraceContext(ctx), url, trace.WithSpanKind(trace.SpanKindServer))`,
		`webApiParseBreezeInput(ctx, &in.RequestCommon, &in, url)`,
		`webApiHandleBreezeError(ctx, err)`,
		`in.FromBreezeCtx(ctx, tracerCtx)`,
		`out.ToBreezeCtx(ctx, &in.RequestCommon, &in)`,
		`in.ToBreezeCtx(ctx, out)`,
	}
	for _, check := range checks {
		if !strings.Contains(output, check) {
			t.Errorf("generated Breeze routes missing %q:\n%s", check, output)
		}
	}
	if strings.Contains(output, "github.com/gofiber/fiber") || strings.Contains(output, "app.All(") {
		t.Fatalf("Breeze routes unexpectedly depend on Fiber:\n%s", output)
	}
	if _, err := parser.ParseFile(token.NewFileSet(), "breeze_routes.go", output, parser.AllErrors); err != nil {
		t.Fatalf("generated Breeze source is not valid Go: %v", err)
	}
}

func TestGenerateBreezeRoutesDefaultsToFiberMethodsAndRejectsUnsupportedRoutes(t *testing.T) {
	const simpleDomain = `package domain
type RequestCommon struct{}
type ResponseCommon struct{}
type Echo_In struct { RequestCommon }
type Echo_Out struct { ResponseCommon }
type Domain struct{}
const Echo_Url = "/echo"
func (d *Domain) Echo(in *Echo_In) *Echo_Out { return &Echo_Out{} }
`
	output := generateBreezeFixture(t, simpleDomain, nil)
	if !strings.Contains(output, `[]string{"GET", "HEAD", "POST", "PUT", "DELETE", "CONNECT", "OPTIONS", "TRACE", "PATCH"}`) {
		t.Fatalf("default Breeze method list differs from Fiber's defaults:\n%s", output)
	}
	if !strings.Contains(output, `router.HandleBlocking(breeze.Method(method), conf.API_PREFIX+domain.Echo_Url`) {
		t.Fatalf("default Breeze methods are not registered through the blocking router:\n%s", output)
	}

	for _, route := range []string{
		`"/echo/:userId-:slug"`,
		`"/echo/:userId<int>"`,
		`"/echo/:userId?"`,
		`"/echo/*filepath"`,
	} {
		domainSource := strings.Replace(simpleDomain, `"/echo"`, route, 1)
		dir := t.TempDir()
		if err := os.Mkdir(filepath.Join(dir, "domain"), 0755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(dir, "domain", "echo.go"), []byte(domainSource), 0644); err != nil {
			t.Fatal(err)
		}
		oldDir, err := os.Getwd()
		if err != nil {
			t.Fatal(err)
		}
		if err := os.Chdir(dir); err != nil {
			t.Fatal(err)
		}
		cfg := &BreezeGeneratorConfig{ProjectName: "example/project", ModelPath: "domain", WebRoutesFile: filepath.Join(dir, "routes.go")}
		generateErr := GenerateBreezeRoutes(cfg)
		if restoreErr := os.Chdir(oldDir); restoreErr != nil {
			t.Fatal(restoreErr)
		}
		if generateErr == nil {
			t.Errorf("route %s should be rejected", route)
		}
		if _, statErr := os.Stat(cfg.WebRoutesFile); !os.IsNotExist(statErr) {
			t.Errorf("unsupported route %s created output: stat error %v", route, statErr)
		}
	}
}

func TestGenerateBreezeRoutesRejectsDuplicateMethods(t *testing.T) {
	const domainSource = `package domain
type RequestCommon struct{}
type ResponseCommon struct{}
type Echo_In struct { RequestCommon }
type Echo_Out struct { ResponseCommon }
type Domain struct{}
const Echo_Url = "/echo"
func (d *Domain) Echo(in *Echo_In) *Echo_Out { return &Echo_Out{} }
`
	dir := t.TempDir()
	if err := os.Mkdir(filepath.Join(dir, "domain"), 0755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dir, "domain", "echo.go"), []byte(domainSource), 0644); err != nil {
		t.Fatal(err)
	}
	oldDir, err := os.Getwd()
	if err != nil {
		t.Fatal(err)
	}
	if err := os.Chdir(dir); err != nil {
		t.Fatal(err)
	}
	cfg := &BreezeGeneratorConfig{ProjectName: "example/project", ModelPath: "domain", WebRoutesFile: filepath.Join(dir, "routes.go"), Methods: []string{"GET", "GET"}}
	generateErr := GenerateBreezeRoutes(cfg)
	if restoreErr := os.Chdir(oldDir); restoreErr != nil {
		t.Fatal(restoreErr)
	}
	if generateErr == nil {
		t.Fatal("duplicate HTTP methods should be rejected")
	}
}

func TestGenerateBreezeRoutesAllowsOnlyNamedInlineRoutes(t *testing.T) {
	const domainSource = `package domain
type RequestCommon struct{}
type ResponseCommon struct{}
type Echo_In struct { RequestCommon }
type Echo_Out struct { ResponseCommon }
type Domain struct{}
const Echo_Url = "/echo"
func (d *Domain) Echo(in *Echo_In) *Echo_Out { return &Echo_Out{} }
`
	output := generateBreezeFixtureWithInline(t, domainSource, nil, []string{"Echo"})
	if !strings.Contains(output, `router.Handle(breeze.Method(method), conf.API_PREFIX+domain.Echo_Url`) {
		t.Fatalf("explicitly inline route was not registered with Handle:\n%s", output)
	}
	if strings.Contains(output, `router.HandleBlocking`) {
		t.Fatalf("inline route unexpectedly uses blocking dispatch:\n%s", output)
	}
}

func TestGenerateBreezeV2RoutesUsesErrorHandlersAndVersionedImport(t *testing.T) {
	const domainSource = `package domain
type RequestCommon struct{}
type ResponseCommon struct{}
type Echo_In struct { RequestCommon; UserId uint64 }
type Echo_Out struct { ResponseCommon }
type Domain struct{}
const Echo_Url = "/echo/:userId"
func (d *Domain) Echo(in *Echo_In) *Echo_Out { return &Echo_Out{} }
`
	output := generateBreezeV2Fixture(t, domainSource, []string{"GET", "PURGE"}, []string{"Echo"})

	checks := []string{
		`func webApiInitBreezeV2Routes(router *breeze.Router) *domain.Domain`,
		`for _, method := range []string{"GET", "PURGE"}`,
		`router.Handle(breeze.Method(method), conf.API_PREFIX+domain.Echo_Url, func(ctx *breeze.Context) error`,
		`in.UserId = S.ToU(ctx.Param("userId"))`,
		`webApiBreezeV2TraceContext(ctx)`,
		`if err := webApiParseBreezeV2Input(ctx, &in.RequestCommon, &in, url); err != nil`,
		`return webApiHandleBreezeV2Error(ctx, err)`,
		`in.FromBreezeV2Ctx(ctx, tracerCtx)`,
		`if err := in.ToBreezeV2Ctx(ctx, out); err != nil`,
		`return nil`,
		`github.com/nelthaarion/breeze/v2`,
	}
	for _, check := range checks {
		if !strings.Contains(output, check) {
			t.Errorf("generated Breeze v2 routes missing %q:\n%s", check, output)
		}
	}
	if strings.Contains(output, `func(ctx *breeze.Context) {`) || strings.Contains(output, `router.HandleBlocking`) {
		t.Fatalf("explicitly inline v2 route has the wrong handler mode:\n%s", output)
	}
	if _, err := parser.ParseFile(token.NewFileSet(), "breeze_v2_routes.go", output, parser.AllErrors); err != nil {
		t.Fatalf("generated Breeze v2 source is not valid Go: %v", err)
	}
}

func TestGenerateBreezeV2RoutesDefaultsToBlockingAndRejectsUnsupportedRoutes(t *testing.T) {
	const simpleDomain = `package domain
type RequestCommon struct{}
type ResponseCommon struct{}
type Echo_In struct { RequestCommon }
type Echo_Out struct { ResponseCommon }
type Domain struct{}
const Echo_Url = "/echo"
func (d *Domain) Echo(in *Echo_In) *Echo_Out { return &Echo_Out{} }
`
	output := generateBreezeV2Fixture(t, simpleDomain, nil, nil)
	if !strings.Contains(output, `[]string{"GET", "HEAD", "POST", "PUT", "DELETE", "CONNECT", "OPTIONS", "TRACE", "PATCH"}`) {
		t.Fatalf("default Breeze v2 method list differs from Fiber's defaults:\n%s", output)
	}
	if !strings.Contains(output, `router.HandleBlocking(breeze.Method(method), conf.API_PREFIX+domain.Echo_Url, func(ctx *breeze.Context) error`) {
		t.Fatalf("default v2 routes are not registered as blocking error-returning handlers:\n%s", output)
	}

	for _, route := range []string{
		`"/echo/:userId-:slug"`,
		`"/echo/:userId<int>"`,
		`"/echo/:userId?"`,
		`"/echo/*filepath"`,
	} {
		domainSource := strings.Replace(simpleDomain, `"/echo"`, route, 1)
		dir := t.TempDir()
		if err := os.Mkdir(filepath.Join(dir, "domain"), 0755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(dir, "domain", "echo.go"), []byte(domainSource), 0644); err != nil {
			t.Fatal(err)
		}
		oldDir, err := os.Getwd()
		if err != nil {
			t.Fatal(err)
		}
		if err := os.Chdir(dir); err != nil {
			t.Fatal(err)
		}
		cfg := &BreezeV2GeneratorConfig{ProjectName: "example/project", ModelPath: "domain", WebRoutesFile: filepath.Join(dir, "routes.go")}
		generateErr := GenerateBreezeV2Routes(cfg)
		if restoreErr := os.Chdir(oldDir); restoreErr != nil {
			t.Fatal(restoreErr)
		}
		if generateErr == nil {
			t.Errorf("route %s should be rejected", route)
		}
		if _, statErr := os.Stat(cfg.WebRoutesFile); !os.IsNotExist(statErr) {
			t.Errorf("unsupported route %s created output: stat error %v", route, statErr)
		}
	}
}

func TestGenerateBreezeV2RoutesRejectsUnknownInlineRoute(t *testing.T) {
	const domainSource = `package domain
type RequestCommon struct{}
type ResponseCommon struct{}
type Echo_In struct { RequestCommon }
type Echo_Out struct { ResponseCommon }
type Domain struct{}
const Echo_Url = "/echo"
func (d *Domain) Echo(in *Echo_In) *Echo_Out { return &Echo_Out{} }
`
	dir := t.TempDir()
	if err := os.Mkdir(filepath.Join(dir, "domain"), 0755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dir, "domain", "echo.go"), []byte(domainSource), 0644); err != nil {
		t.Fatal(err)
	}
	oldDir, err := os.Getwd()
	if err != nil {
		t.Fatal(err)
	}
	if err := os.Chdir(dir); err != nil {
		t.Fatal(err)
	}
	cfg := &BreezeV2GeneratorConfig{ProjectName: "example/project", ModelPath: "domain", WebRoutesFile: filepath.Join(dir, "routes.go"), InlineRoutes: []string{"Missing"}}
	generateErr := GenerateBreezeV2Routes(cfg)
	if restoreErr := os.Chdir(oldDir); restoreErr != nil {
		t.Fatal(restoreErr)
	}
	if generateErr == nil {
		t.Fatal("unknown inline route should be rejected")
	}
}

func TestBreezeWriterDoesNotChangeFiberOutput(t *testing.T) {
	routes := &RoutesArgs{
		ProjectName:    "example/project",
		methodsPkgMap:  M.SS{"Echo": "domain"},
		methodsPathMap: map[string]string{"Echo": "/echo/:userId"},
		methodsUrlMap:  map[string][]string{"Echo": {"userId"}},
	}
	dir := t.TempDir()
	fiberBeforePath := filepath.Join(dir, "fiber-before.go")
	fiberAfterPath := filepath.Join(dir, "fiber-after.go")
	breezePath := filepath.Join(dir, "breeze.go")
	routes.WriteWebRoutes(fiberBeforePath)
	if err := routes.WriteBreezeRoutes(breezePath, nil); err != nil {
		t.Fatal(err)
	}
	routes.WriteWebRoutes(fiberAfterPath)
	fiberBefore, err := os.ReadFile(fiberBeforePath)
	if err != nil {
		t.Fatal(err)
	}
	fiberAfter, err := os.ReadFile(fiberAfterPath)
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(fiberBefore, fiberAfter) {
		t.Fatal("Breeze route generation changed Fiber output")
	}
	if !bytes.Contains(fiberAfter, []byte("app.All(conf.API_PREFIX+domain.Echo_Url")) {
		t.Fatalf("existing Fiber route output changed:\n%s", fiberAfter)
	}
}

func generateBreezeFixture(t *testing.T, domainSource string, methods []string) string {
	return generateBreezeFixtureWithInline(t, domainSource, methods, nil)
}

func generateBreezeFixtureWithInline(t *testing.T, domainSource string, methods, inlineRoutes []string) string {
	t.Helper()
	dir := t.TempDir()
	if err := os.Mkdir(filepath.Join(dir, "domain"), 0755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dir, "domain", "echo.go"), []byte(domainSource), 0644); err != nil {
		t.Fatal(err)
	}
	oldDir, err := os.Getwd()
	if err != nil {
		t.Fatal(err)
	}
	if err := os.Chdir(dir); err != nil {
		t.Fatal(err)
	}
	cfg := &BreezeGeneratorConfig{ProjectName: "example/project", ModelPath: "domain", WebRoutesFile: filepath.Join(dir, "routes.go"), Methods: methods, InlineRoutes: inlineRoutes}
	generateErr := GenerateBreezeRoutes(cfg)
	if restoreErr := os.Chdir(oldDir); restoreErr != nil {
		t.Fatal(restoreErr)
	}
	if generateErr != nil {
		t.Fatalf("GenerateBreezeRoutes failed: %v", generateErr)
	}
	output, err := os.ReadFile(cfg.WebRoutesFile)
	if err != nil {
		t.Fatalf("read generated Breeze routes: %v", err)
	}
	return string(output)
}

func generateBreezeV2Fixture(t *testing.T, domainSource string, methods, inlineRoutes []string) string {
	t.Helper()
	dir := t.TempDir()
	if err := os.Mkdir(filepath.Join(dir, "domain"), 0755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dir, "domain", "echo.go"), []byte(domainSource), 0644); err != nil {
		t.Fatal(err)
	}
	oldDir, err := os.Getwd()
	if err != nil {
		t.Fatal(err)
	}
	if err := os.Chdir(dir); err != nil {
		t.Fatal(err)
	}
	cfg := &BreezeV2GeneratorConfig{ProjectName: "example/project", ModelPath: "domain", WebRoutesFile: filepath.Join(dir, "routes.go"), Methods: methods, InlineRoutes: inlineRoutes}
	generateErr := GenerateBreezeV2Routes(cfg)
	if restoreErr := os.Chdir(oldDir); restoreErr != nil {
		t.Fatal(restoreErr)
	}
	if generateErr != nil {
		t.Fatalf("GenerateBreezeV2Routes failed: %v", generateErr)
	}
	output, err := os.ReadFile(cfg.WebRoutesFile)
	if err != nil {
		t.Fatalf("read generated Breeze v2 routes: %v", err)
	}
	return string(output)
}
