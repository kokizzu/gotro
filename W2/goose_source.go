package W2

import (
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"

	"github.com/kokizzu/gotro/S"
)

// GooseSourceOptions selects Goose route names and generated output paths.
// Empty output paths use the defaults documented by GenerateGooseConfigSource.
type GooseSourceOptions struct {
	GooseImportPath     string
	ApiPrefix           string
	Port                int64
	UpdatedAt           int64
	HandlerNames        map[string]string
	WebRoutesPath       string
	CliArgsPath         string
	ApiDocsPath         string
	GraphqlSDLPath      string
	InputBindingsPath   string
	InputBindingMethods []string // selected routes with supported Goose input types
}

// GenerateGooseConfigSource parses the same Go route/model metadata as the
// existing W2 generators and writes a Goose program that feeds those typed
// descriptors into Goose's HTTP, CLI, API-doc, and optional GraphQL SDL codegen.
// This bridge keeps Go AST discovery automatic while generated HTTP code uses
// goose-http. Optional typed input binders can be generated for selected
// routes; the application still supplies its Goose handlers and domain logic.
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
	var inputBindings string
	if options.InputBindingsPath == "" && len(options.InputBindingMethods) > 0 {
		return fmt.Errorf("W2 input binding methods require InputBindingsPath")
	}
	if options.InputBindingsPath != "" {
		if filepath.Clean(options.InputBindingsPath) == filepath.Clean(path) {
			return fmt.Errorf("W2 config source and input bindings cannot share a path")
		}
		var err error
		inputBindings, err = gooseInputBindingsSource(routes, options.InputBindingMethods, options.GooseImportPath, options.ApiPrefix)
		if err != nil {
			return err
		}
	}
	var output strings.Builder
	if err := emitGooseW2Imports(&output, options.GooseImportPath); err != nil {
		return err
	}
	output.WriteString("fn main() {\n")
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
	if err := os.WriteFile(path, []byte(output.String()), 0644); err != nil {
		return err
	}
	if options.InputBindingsPath != "" {
		return os.WriteFile(options.InputBindingsPath, []byte(inputBindings), 0644)
	}
	return nil
}

func emitGooseW2Imports(output *strings.Builder, importPath string) error {
	const packageSuffix = "/W2"
	if !strings.HasSuffix(importPath, packageSuffix) {
		return fmt.Errorf("W2 Goose import path %q must end in %q", importPath, packageSuffix)
	}
	base := strings.TrimSuffix(importPath, packageSuffix)
	output.WriteString("import std;\n")
	output.WriteString("import hash from \"github.com/kaitk/goose-hash@v0.0.4\";\n")
	output.WriteString("import http from \"github.com/kaitk/goose-http@v0.5.10\";\n")
	output.WriteString("import json;\n")
	for _, name := range []string{"A", "B", "F", "I", "M", "S", "X"} {
		fmt.Fprintf(output, "import %s from %s;\n", name, gooseQuote(base+"/"+name))
	}
	output.WriteString("import W2 from ")
	output.WriteString(gooseQuote(importPath))
	output.WriteString(";\n\n")
	return nil
}

type gooseInputField struct {
	field     StructField
	gooseType string
	reader    string
	zero      string
	isArray   bool
	isMap     bool
}

func gooseInputType(field StructField) (gooseInputField, bool) {
	result := gooseInputField{field: field}
	if field.IsArray && field.IsMap {
		return gooseInputField{}, false
	}
	if field.IsMap {
		if field.MapKeyType != "string" || field.Type != "string" {
			return gooseInputField{}, false
		}
		result.gooseType = "dictionary<const u8[:], const u8[:]>"
		result.reader = "StringMap"
		result.zero = "{}"
		result.isMap = true
		return result, true
	}
	if field.IsArray {
		result.isArray = true
		result.zero = "[]"
		switch field.Type {
		case "string":
			result.gooseType = "const u8[:][>..]"
			result.reader = "StringArray"
		case "int", "int8", "int16", "int32", "int64":
			result.gooseType = "i64[>..]"
			result.reader = "IntArray"
		case "float32", "float64":
			result.gooseType = "f64[>..]"
			result.reader = "FloatArray"
		case "bool":
			result.gooseType = "bool[>..]"
			result.reader = "BoolArray"
		default:
			return gooseInputField{}, false
		}
		return result, true
	}
	switch field.Type {
	case "string":
		result.gooseType = "u8[>..]"
		result.reader = "StringChecked"
		result.zero = "[]"
	case "bool":
		result.gooseType = "bool"
		result.reader = "Bool"
		result.zero = "false"
	case "int", "int8", "int16", "int32", "int64":
		result.gooseType = "i64"
		result.reader = "Int"
		result.zero = "0"
	case "uint", "uint8", "uint16", "uint32", "uint64":
		result.gooseType = "u64"
		result.reader = "Uint"
		result.zero = "0"
	case "float32", "float64":
		result.gooseType = "f64"
		result.reader = "Float"
		result.zero = "0.0"
	default:
		return gooseInputField{}, false
	}
	return result, true
}

func gooseInputBindingsSource(routes *RoutesArgs, methods []string, importPath, apiPrefix string) (string, error) {
	if routes == nil {
		return "", fmt.Errorf("W2 routes are nil")
	}
	if len(methods) == 0 {
		return "", fmt.Errorf("select at least one W2 route for input binding")
	}
	if importPath == "" {
		importPath = "github.com/kokizzu/gotro/W2"
	}
	selected := append([]string(nil), methods...)
	sort.Strings(selected)
	for index := 1; index < len(selected); index++ {
		if selected[index] == selected[index-1] {
			return "", fmt.Errorf("W2 route %s was selected more than once for input binding", selected[index])
		}
	}

	var output strings.Builder
	if err := emitGooseW2Imports(&output, importPath); err != nil {
		return "", err
	}

	for _, method := range selected {
		if _, exists := routes.methodsPkgMap[method]; !exists {
			return "", fmt.Errorf("W2 route %s was not found for input binding", method)
		}
		path, exists := routes.methodsPathMap[method]
		if !exists || path == "" {
			return "", fmt.Errorf("W2 route %s has no path for input binding", method)
		}
		inputFields := routes.inputFieldsByMethod[method]
		if len(inputFields) == 0 {
			return "", fmt.Errorf("W2 route %s has no input fields for input binding", method)
		}
		fields := make([]gooseInputField, len(inputFields))
		fieldByName := make(map[string]int, len(inputFields))
		needsInputStorage := false
		for index, field := range inputFields {
			parsedField, supported := gooseInputType(field)
			if !supported {
				return "", fmt.Errorf("W2 route %s field %s (%s) is not a supported Goose input type", method, field.Name, field.Type)
			}
			if _, duplicate := fieldByName[field.Name]; duplicate {
				return "", fmt.Errorf("W2 route %s has duplicate input field %s", method, field.Name)
			}
			fields[index] = parsedField
			fieldByName[field.Name] = index
			if parsedField.isMap || (parsedField.isArray && field.Type == "string") {
				needsInputStorage = true
			}
		}
		typeName := method + "GooseInput"
		functionName := "Bind" + method + "Input"
		fmt.Fprintf(&output, "root struct %s {\n", typeName)
		for _, field := range fields {
			if field.isArray || field.gooseType == "u8[>..]" {
				fmt.Fprintf(&output, "    %s: %s = [],\n", field.field.Name, field.gooseType)
			} else if field.isMap {
				fmt.Fprintf(&output, "    %s: %s,\n", field.field.Name, field.gooseType)
			} else {
				fmt.Fprintf(&output, "    %s: %s,\n", field.field.Name, field.gooseType)
			}
		}
		output.WriteString("}\n\n")
		if needsInputStorage {
			fmt.Fprintf(&output, "fn %s(req: const http::Request&, body: const u8[:], out: %s&, storage: W2::ParsedRequestInput&) -> bool {\n", functionName, typeName)
		} else {
			fmt.Fprintf(&output, "fn %s(req: const http::Request&, body: const u8[:], out: %s&) -> bool {\n", functionName, typeName)
		}
		for _, field := range fields {
			if field.isMap {
				fmt.Fprintf(&output, "    M::Clear(out.%s);\n", field.field.Name)
			} else {
				fmt.Fprintf(&output, "    out.%s = %s;\n", field.field.Name, field.zero)
			}
		}
		inputStorage := "parsed"
		if needsInputStorage {
			output.WriteString("    if !W2::ParseRequestInput(req, body, storage) { return false; }\n")
			inputStorage = "storage"
		} else {
			output.WriteString("    var parsed = W2::ParsedRequestInput { .. };\n")
			output.WriteString("    if !W2::ParseRequestInput(req, body, parsed) { return false; }\n")
		}
		for index, field := range fields {
			fmt.Fprintf(&output, "    let field_%d = W2::StructField { Name: %s, Type: %s, MapKeyType: %s, Tags: %s, Comment: %s, IsArray: %t, IsMap: %t };\n",
				index, gooseQuote(field.field.Name), gooseQuote(field.field.Type), gooseQuote(field.field.MapKeyType), gooseQuote(field.field.Tags), gooseQuote(field.field.Comment), field.field.IsArray, field.field.IsMap)
			if field.isArray {
				fmt.Fprintf(&output, "    var values_%d: %s = [];\n", index, field.gooseType)
				fmt.Fprintf(&output, "    let ok_%d = W2::RequestField%s(%s, field_%d, values_%d);\n", index, field.reader, inputStorage, index, index)
				fmt.Fprintf(&output, "    if W2::RequestFieldPresent(req, %s, field_%d) && !ok_%d { return false; }\n", inputStorage, index, index)
				if field.field.Type == "string" {
					fmt.Fprintf(&output, "    out.%s = [];\n", field.field.Name)
					fmt.Fprintf(&output, "    out.%s = copy(values_%d);\n", field.field.Name, index)
				} else {
					fmt.Fprintf(&output, "    out.%s = copy(values_%d);\n", field.field.Name, index)
				}
			} else if field.isMap {
				fmt.Fprintf(&output, "    let ok_%d = W2::RequestFieldStringMap(%s, field_%d, out.%s);\n", index, inputStorage, index, field.field.Name)
				fmt.Fprintf(&output, "    if W2::RequestFieldPresent(req, %s, field_%d) && !ok_%d { return false; }\n", inputStorage, index, index)
			} else {
				fmt.Fprintf(&output, "    let value_%d, ok_%d = W2::RequestField%s(req, %s, field_%d);\n", index, index, field.reader, inputStorage, index)
				fmt.Fprintf(&output, "    if W2::RequestFieldPresent(req, %s, field_%d) && !ok_%d { return false; }\n", inputStorage, index, index)
				value := fmt.Sprintf("value_%d", index)
				if field.gooseType == "u8[>..]" {
					value = "copy(" + value + ")"
				}
				fmt.Fprintf(&output, "    out.%s = %s;\n", field.field.Name, value)
			}
		}

		params := routes.methodsUrlMap[method]
		if len(params) > 0 {
			prefix := strings.TrimRight(apiPrefix, "/")
			fullPath := prefix + "/" + strings.TrimLeft(path, "/")
			fmt.Fprintf(&output, "    if W2::RouteMatches(req, \"*\", %s) {\n", gooseQuote(fullPath))
			for _, param := range params {
				fieldName := S.PascalCase(param)
				index, exists := fieldByName[fieldName]
				if !exists {
					return "", fmt.Errorf("W2 route %s path parameter %s has no input field %s", method, param, fieldName)
				}
				field := fields[index]
				if strings.HasSuffix(param, "Id") && !strings.HasPrefix(param, "encoded") {
					if field.gooseType != "u64" {
						return "", fmt.Errorf("W2 route %s path parameter %s requires an unsigned input field", method, param)
					}
					fmt.Fprintf(&output, "        out.%s = W2::RouteParamU64(req, \"*\", %s, %s);\n", field.field.Name, gooseQuote(fullPath), gooseQuote(param))
				} else {
					if field.gooseType != "u8[>..]" {
						return "", fmt.Errorf("W2 route %s path parameter %s requires a string input field", method, param)
					}
					fmt.Fprintf(&output, "        out.%s = W2::RouteParam(req, \"*\", %s, %s);\n", field.field.Name, gooseQuote(fullPath), gooseQuote(param))
				}
			}
			output.WriteString("    }\n")
		}
		output.WriteString("    return true;\n}\n\n")
	}
	return output.String(), nil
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
