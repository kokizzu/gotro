package W2

import (
	"fmt"
	"os"
	"sort"
	"strconv"
	"strings"
)

// GooseSourceOptions selects Goose route names and generated output paths.
// Empty output paths use the defaults documented by GenerateGooseConfigSource.
type GooseSourceOptions struct {
	GooseImportPath string
	ApiPrefix       string
	Port            int64
	UpdatedAt       int64
	HandlerNames    map[string]string
	WebRoutesPath   string
	CliArgsPath     string
	ApiDocsPath     string
	GraphqlSDLPath  string
}

// GenerateGooseConfigSource parses the same Go route/model metadata as the
// existing W2 generators and writes a Goose program that feeds those typed
// descriptors into Goose's HTTP, CLI, API-doc, and optional GraphQL SDL codegen.
// This bridge keeps Go AST discovery automatic while generated HTTP code uses
// goose-http. The application still supplies its Goose handler functions.
func GenerateGooseConfigSource(c *GeneratorConfig, options GooseSourceOptions, path string) error {
	if c == nil {
		return fmt.Errorf("W2 generator config is nil")
	}
	if path == "" {
		return fmt.Errorf("Goose config source path is empty")
	}
	if options.GooseImportPath == "" {
		options.GooseImportPath = "github.com/kokizzu/gotro/W2"
	}
	if options.ApiPrefix == "" {
		options.ApiPrefix = "/api"
	}
	if options.Port <= 0 {
		options.Port = 8080
	}
	if options.WebRoutesPath == "" {
		options.WebRoutesPath = "main_restApi_routes.GEN.goose"
	}
	if options.CliArgsPath == "" {
		options.CliArgsPath = "main_cli_args.GEN.goose"
	}
	if options.ApiDocsPath == "" {
		options.ApiDocsPath = "svelte/src/pages/api.js"
	}
	if options.GraphqlSDLPath == "" && c.GenGraphQl {
		options.GraphqlSDLPath = "api.graphqls"
	}

	routes := c.ParseRoutes(true)
	var output strings.Builder
	output.WriteString("import std;\nimport W2 from ")
	output.WriteString(gooseQuote(options.GooseImportPath))
	output.WriteString(";\n\nfn main() {\n")
	output.WriteString("    var routes: W2::RouteSpec[>..] = [];\n")
	output.WriteString("    var models: W2::ModelSpec[>..] = [];\n")

	for routeIndex, method := range routes.methodsPkgMap.SortedKeys() {
		pathValue, found := routes.methodsPathMap[method]
		if !found {
			return fmt.Errorf("W2 route %s has no string-literal URL", method)
		}
		handler := options.HandlerNames[method]
		if handler == "" {
			handler = "handle" + method
		}
		inputName := fmt.Sprintf("route_%d_input", routeIndex)
		outputName := fmt.Sprintf("route_%d_output", routeIndex)
		errName := fmt.Sprintf("route_%d_errors", routeIndex)
		readName := fmt.Sprintf("route_%d_reads", routeIndex)
		writeName := fmt.Sprintf("route_%d_writes", routeIndex)
		statsName := fmt.Sprintf("route_%d_stats", routeIndex)
		depsName := fmt.Sprintf("route_%d_deps", routeIndex)

		emitGooseFields(&output, inputName, routes.inputFieldsByMethod[method])
		emitGooseFields(&output, outputName, routes.outputFieldsByMethod[method])
		emitGooseErrors(&output, errName, routes.funcSetErrorMap[method])
		emitGooseStrings(&output, readName, gooseReadDependencies(routes.funcNewRqList[method]))
		emitGooseStrings(&output, writeName, gooseWriteDependencies(routes.funcNewWcList[method]))
		emitGooseStrings(&output, statsName, gooseStatisticsDependencies(routes.funcStatistics[method]))
		emitGooseStrings(&output, depsName, gooseThirdPartyDependencies(routes, method))

		fmt.Fprintf(&output,
			"    routes.push(W2::RouteSpec { Name: %s, Method: \"*\", Path: %s, Handler: %s, InputFields: %s, OutputFields: %s, Reads: %s, Writes: %s, Statistics: %s, Dependencies: %s, Errors: %s });\n",
			gooseQuote(method), gooseQuote(pathValue), gooseQuote(handler), inputName, outputName,
			readName, writeName, statsName, depsName, errName,
		)
	}

	if routes.models != nil {
		modelNames := make([]string, 0, len(routes.models.fieldsByModel))
		for name := range routes.models.fieldsByModel {
			modelNames = append(modelNames, name)
		}
		sort.Strings(modelNames)
		for modelIndex, modelName := range modelNames {
			fieldName := fmt.Sprintf("model_%d_fields", modelIndex)
			emitGooseFields(&output, fieldName, routes.models.fieldsByModel[modelName])
			fmt.Fprintf(&output, "    models.push(W2::ModelSpec { Name: %s, Fields: %s });\n", gooseQuote(modelName), fieldName)
		}
	}

	emitGooseStrings(&output, "third_parties", c.ThirdParties)
	output.WriteString("    let config = W2::GeneratorConfig {\n")
	fmt.Fprintf(&output, "        ProjectName: %s,\n", gooseQuote(c.ProjectName))
	fmt.Fprintf(&output, "        ApiPrefix: %s,\n", gooseQuote(options.ApiPrefix))
	fmt.Fprintf(&output, "        UpdatedAt: %d,\n", options.UpdatedAt)
	fmt.Fprintf(&output, "        Port: %d,\n", options.Port)
	output.WriteString("        Routes: routes,\n        Models: models,\n        ThirdParties: third_parties,\n    };\n")
	fmt.Fprintf(&output, "    assert(W2::GenerateGooseHttpAndCli(config, %s, %s));\n", gooseQuote(options.WebRoutesPath), gooseQuote(options.CliArgsPath))
	fmt.Fprintf(&output, "    assert(W2::GenerateApiDocs(config, %s));\n", gooseQuote(options.ApiDocsPath))
	if options.GraphqlSDLPath != "" {
		fmt.Fprintf(&output, "    assert(W2::GenerateGraphqlSDL(config, %s));\n", gooseQuote(options.GraphqlSDLPath))
	}
	output.WriteString("}\n")
	return os.WriteFile(path, []byte(output.String()), 0644)
}

func emitGooseFields(output *strings.Builder, variable string, fields []StructField) {
	fmt.Fprintf(output, "    var %s: W2::StructField[>..] = [];\n", variable)
	for _, field := range fields {
		fmt.Fprintf(output, "    %s.push(W2::StructField { Name: %s, Type: %s, MapKeyType: %s, Tags: %s, Comment: %s, IsArray: %t, IsMap: %t });\n",
			variable, gooseQuote(field.Name), gooseQuote(field.Type), gooseQuote(field.MapKeyType), gooseQuote(field.Tags), gooseQuote(field.Comment), field.IsArray, field.IsMap)
	}
}

func emitGooseErrors(output *strings.Builder, variable string, errMap *ErrMap) {
	fmt.Fprintf(output, "    var %s: W2::ErrorSpec[>..] = [];\n", variable)
	if errMap == nil {
		return
	}
	pairs := make([]ErrPair, 0, len(errMap.List))
	for _, pair := range errMap.List {
		pairs = append(pairs, pair)
	}
	sort.Slice(pairs, func(i, j int) bool {
		if pairs[i].Code == pairs[j].Code {
			return pairs[i].Msg < pairs[j].Msg
		}
		return pairs[i].Code < pairs[j].Code
	})
	for _, pair := range pairs {
		message := pair.Msg
		if unquoted, err := strconv.Unquote(message); err == nil {
			message = unquoted
		}
		fmt.Fprintf(output, "    %s.push(W2::ErrorSpec { Code: %d, Message: %s });\n", variable, pair.Code, gooseQuote(message))
	}
}

func emitGooseStrings(output *strings.Builder, variable string, values []string) {
	fmt.Fprintf(output, "    var %s: const u8[:][>..] = [];\n", variable)
	for _, value := range values {
		fmt.Fprintf(output, "    %s.push(%s);\n", variable, gooseQuote(value))
	}
}

func gooseQuote(value string) string {
	var output strings.Builder
	output.WriteByte('"')
	for i := 0; i < len(value); i++ {
		b := value[i]
		switch b {
		case '"', '\\':
			output.WriteByte('\\')
			output.WriteByte(b)
		case '\n':
			output.WriteString("\\n")
		case '\r':
			output.WriteString("\\r")
		case '\t':
			output.WriteString("\\t")
		default:
			if b < 0x20 || b == 0x7F {
				fmt.Fprintf(&output, "\\x%02X", b)
			} else {
				output.WriteByte(b)
			}
		}
	}
	output.WriteByte('"')
	return output.String()
}

func gooseReadDependencies(calls *CallList) []string {
	if calls == nil {
		return nil
	}
	values := calls.SortedKeys()
	for index, value := range values {
		value = strings.ReplaceAll(value, ".New", ".")
		value = strings.ReplaceAll(value, "rq", "")
		values[index] = value
	}
	return values
}

func gooseWriteDependencies(calls *CallList) []string {
	if calls == nil {
		return nil
	}
	values := calls.SortedKeys()
	for index, value := range values {
		value = strings.ReplaceAll(value, ".New", ".")
		value = strings.ReplaceAll(value, "Mutator", "")
		value = strings.ReplaceAll(value, "wc", "")
		values[index] = value
	}
	return values
}

func gooseStatisticsDependencies(calls *CallList) []string {
	if calls == nil {
		return nil
	}
	values := calls.SortedKeys()
	for index, value := range values {
		if len(value) > 2 {
			values[index] = value[2:]
		}
	}
	return values
}

func gooseThirdPartyDependencies(routes *RoutesArgs, method string) []string {
	values := make([]string, 0, len(routes.ThirdParties))
	for _, dependency := range routes.ThirdParties {
		if routes.func3rdParty[method+"|"+dependency] {
			values = append(values, dependency)
		}
	}
	return values
}
