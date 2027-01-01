package W2

import (
	"fmt"
	"go/format"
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
	GooseImportPath      string
	ApiPrefix            string
	Port                 int64
	UpdatedAt            int64
	HandlerNames         map[string]string
	UploadFields         map[string]string // maps Go handler methods to multipart field names in generated Goose routes
	WebRoutesPath        string
	CliArgsPath          string
	ApiDocsPath          string
	ApiClientPath        string
	ApiClientTypesPath   string
	GraphqlSDLPath       string
	GraphqlResolversPath string // optional generated Go HTTP resolvers for a GraphQL executor
	InputBindingsPath    string
	InputBindingMethods  []string // selected routes with supported Goose input types
}

// GenerateGooseConfigSource parses the same Go route/model metadata as the
// existing W2 generators and writes a Goose program that feeds those typed
// descriptors into Goose's HTTP, CLI, API-doc, JavaScript REST client,
// TypeScript declaration, and optional GraphQL SDL code generators.
// It can also emit a Go HTTP resolver adapter for a caller-selected GraphQL
// executor.
// This bridge keeps Go AST discovery automatic while generated HTTP code uses
// goose-http. Optional typed input binders can be generated for selected
// routes; the application still supplies its Goose handlers and domain logic.
func GenerateGooseConfigSource(c *GeneratorConfig, options GooseSourceOptions, path string) error {
	if c == nil {
		return fmt.Errorf("W2 generator config is nil")
	}
	if c.ModelPath == "" {
		c.ModelPath = "../model"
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
	if options.ApiClientPath == "" {
		options.ApiClientPath = "svelte/api-client.js"
	}
	if options.ApiClientTypesPath == "" {
		options.ApiClientTypesPath = strings.TrimSuffix(options.ApiClientPath, filepath.Ext(options.ApiClientPath)) + ".d.ts"
	}
	if options.GraphqlSDLPath == "" && c.GenGraphQl {
		options.GraphqlSDLPath = "api.graphqls"
	}
	if options.GraphqlResolversPath != "" && options.GraphqlSDLPath == "" {
		return fmt.Errorf("W2 GraphQL resolver generation requires GraphqlSDLPath or GenGraphQl")
	}

	routes := c.ParseRoutes(true)
	for method, fieldName := range options.UploadFields {
		if fieldName == "" {
			return fmt.Errorf("W2 upload field for route %q is empty", method)
		}
		if _, found := routes.methodsPathMap[method]; !found {
			return fmt.Errorf("W2 upload field references unknown route %q", method)
		}
	}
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
	for _, outputPath := range []string{options.GraphqlResolversPath, options.InputBindingsPath} {
		if outputPath != "" && filepath.Clean(outputPath) == filepath.Clean(path) {
			return fmt.Errorf("W2 config source and generated outputs cannot share a path")
		}
	}
	if options.GraphqlResolversPath != "" && options.InputBindingsPath != "" && filepath.Clean(options.GraphqlResolversPath) == filepath.Clean(options.InputBindingsPath) {
		return fmt.Errorf("W2 GraphQL resolvers and input bindings cannot share a path")
	}
	var output strings.Builder
	if err := emitGooseW2Imports(&output, options.GooseImportPath); err != nil {
		return err
	}
	output.WriteString("fn main() {\n")
	output.WriteString("    var routes: W2::RouteSpec[>..] = [];\n")
	output.WriteString("    var models: W2::ModelSpec[>..] = [];\n")
	output.WriteString("    var api_client_models: W2::ModelSpec[>..] = [];\n")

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
		apiInputName := fmt.Sprintf("route_%d_api_client_input", routeIndex)
		apiOutputName := fmt.Sprintf("route_%d_api_client_output", routeIndex)
		errName := fmt.Sprintf("route_%d_errors", routeIndex)
		readName := fmt.Sprintf("route_%d_reads", routeIndex)
		writeName := fmt.Sprintf("route_%d_writes", routeIndex)
		statsName := fmt.Sprintf("route_%d_stats", routeIndex)
		depsName := fmt.Sprintf("route_%d_deps", routeIndex)
		uploadField := options.UploadFields[method]

		emitGooseFields(&output, inputName, routes.inputFieldsByMethod[method])
		emitGooseFields(&output, outputName, routes.outputFieldsByMethod[method])
		emitGooseFields(&output, apiInputName, apiClientMethodFields(routes, method, true))
		emitGooseFields(&output, apiOutputName, apiClientMethodFields(routes, method, false))
		emitGooseErrors(&output, errName, routes.funcSetErrorMap[method])
		emitGooseStrings(&output, readName, gooseReadDependencies(routes.funcNewRqList[method]))
		emitGooseStrings(&output, writeName, gooseWriteDependencies(routes.funcNewWcList[method]))
		emitGooseStrings(&output, statsName, gooseStatisticsDependencies(routes.funcStatistics[method]))
		emitGooseStrings(&output, depsName, gooseThirdPartyDependencies(routes, method))

		fmt.Fprintf(&output,
			"    routes.push(W2::RouteSpec { Name: %s, Method: \"*\", Path: %s, Handler: %s, UploadField: %s, InputFields: %s, OutputFields: %s, ApiClientInputFields: %s, ApiClientOutputFields: %s, Reads: %s, Writes: %s, Statistics: %s, Dependencies: %s, Errors: %s });\n",
			gooseQuote(method), gooseQuote(pathValue), gooseQuote(handler), gooseQuote(uploadField), inputName, outputName, apiInputName, apiOutputName,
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

	domainNames := make([]string, 0, len(routes.clientStructFields))
	for name := range routes.clientStructFields {
		domainNames = append(domainNames, name)
	}
	sort.Strings(domainNames)
	for modelIndex, modelName := range domainNames {
		fieldName := fmt.Sprintf("api_client_model_%d_fields", modelIndex)
		emitGooseFields(&output, fieldName, routes.apiClientEmbeddedFields(modelName, map[string]bool{}))
		fmt.Fprintf(&output, "    api_client_models.push(W2::ModelSpec { Name: %s, Fields: %s, IsDomain: true });\n", gooseQuote(modelName), fieldName)
	}

	emitGooseStrings(&output, "third_parties", c.ThirdParties)
	output.WriteString("    let config = W2::GeneratorConfig {\n")
	fmt.Fprintf(&output, "        ProjectName: %s,\n", gooseQuote(c.ProjectName))
	fmt.Fprintf(&output, "        ApiPrefix: %s,\n", gooseQuote(options.ApiPrefix))
	fmt.Fprintf(&output, "        GooseImportPath: %s,\n", gooseQuote(options.GooseImportPath))
	fmt.Fprintf(&output, "        UpdatedAt: %d,\n", options.UpdatedAt)
	fmt.Fprintf(&output, "        Port: %d,\n", options.Port)
	output.WriteString("        Routes: routes,\n        Models: models,\n        ApiClientModels: api_client_models,\n        ThirdParties: third_parties,\n    };\n")
	fmt.Fprintf(&output, "    assert(W2::GenerateGooseHttpAndCli(config, %s, %s));\n", gooseQuote(options.WebRoutesPath), gooseQuote(options.CliArgsPath))
	fmt.Fprintf(&output, "    assert(W2::GenerateApiDocs(config, %s));\n", gooseQuote(options.ApiDocsPath))
	fmt.Fprintf(&output, "    assert(W2::GenerateApiClient(config, %s, %s));\n", gooseQuote(options.ApiClientPath), gooseQuote(options.ApiClientTypesPath))
	if options.GraphqlSDLPath != "" {
		fmt.Fprintf(&output, "    assert(W2::GenerateGraphqlSDL(config, %s));\n", gooseQuote(options.GraphqlSDLPath))
	}
	output.WriteString("}\n")
	if err := os.WriteFile(path, []byte(output.String()), 0644); err != nil {
		return err
	}
	if options.InputBindingsPath != "" {
		if err := os.WriteFile(options.InputBindingsPath, []byte(inputBindings), 0644); err != nil {
			return err
		}
	}
	if options.GraphqlResolversPath != "" {
		resolverSource, err := gooseGraphqlResolversSource(routes, options)
		if err != nil {
			return err
		}
		if err := os.WriteFile(options.GraphqlResolversPath, []byte(resolverSource), 0644); err != nil {
			return err
		}
	}
	return nil
}

func gooseGraphqlResolversSource(routes *RoutesArgs, options GooseSourceOptions) (string, error) {
	if routes == nil {
		return "", fmt.Errorf("W2 GraphQL routes are nil")
	}
	if options.GooseImportPath == "" {
		options.GooseImportPath = "github.com/kokizzu/gotro/W2"
	}
	if !strings.HasSuffix(options.GooseImportPath, "/W2") {
		return "", fmt.Errorf("W2 Goose import path %q must end in %q", options.GooseImportPath, "/W2")
	}
	apiPrefix := options.ApiPrefix
	if apiPrefix == "" {
		apiPrefix = "/api"
	}
	var output strings.Builder
	output.WriteString("package main\n\nimport (\n    \"net/http\"\n    W2 ")
	output.WriteString(gooseQuote(options.GooseImportPath))
	output.WriteString("\n)\n\n")
	output.WriteString("// NewGooseGraphqlResolvers adapts GraphQL root fields to the generated Goose JSON routes.\n")
	output.WriteString("func NewGooseGraphqlResolvers(baseURL string, client *http.Client, headers W2.GooseGraphqlHeaderProvider) (map[string]W2.GooseGraphqlResolver, error) {\n")
	output.WriteString("    return W2.NewGooseGraphqlResolvers(W2.GooseGraphqlResolverOptions{\n")
	output.WriteString("        BaseURL: baseURL,\n")
	fmt.Fprintf(&output, "        ApiPrefix: %s,\n", gooseQuote(apiPrefix))
	output.WriteString("        Client: client,\n")
	output.WriteString("        Headers: headers,\n")
	output.WriteString("    }, []W2.GooseGraphqlResolverSpec{\n")
	for _, method := range routes.methodsPkgMap.SortedKeys() {
		if method == "XXX" {
			continue
		}
		pathValue, found := routes.methodsPathMap[method]
		if !found {
			return "", fmt.Errorf("W2 GraphQL route %s has no string-literal URL", method)
		}
		fmt.Fprintf(&output, "        {Name: %s, Path: %s},\n", gooseQuote(method), gooseQuote(pathValue))
	}
	output.WriteString("    })\n}\n")
	formatted, err := format.Source([]byte(output.String()))
	if err != nil {
		return "", fmt.Errorf("format generated Goose GraphQL resolvers: %w", err)
	}
	return string(formatted), nil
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
	field            StructField
	gooseType        string
	reader           string
	zero             string
	isArray          bool
	isMap            bool
	isStringArrayMap bool
	isModel          bool
	isAny            bool
	isResizable      bool
	modelName        string
	needsStorage     bool
}

type gooseInputModel struct {
	typeName     string
	fields       []gooseInputField
	needsStorage bool
	isResizable  bool
	isAny        bool
}

func gooseInputType(field StructField) (gooseInputField, bool) {
	result := gooseInputField{field: field}
	if field.IsArray && field.IsMap {
		return gooseInputField{}, false
	}
	if field.IsMap {
		if field.MapKeyType != "string" {
			return gooseInputField{}, false
		}
		if field.Type == "[]string" {
			result.gooseType = "W2::StringArrayMap"
			result.reader = "StringArrayMap"
			result.zero = "W2::StringArrayMap { .. }"
			result.isMap = true
			result.isStringArrayMap = true
			result.isResizable = true
			result.needsStorage = true
			return result, true
		}
		switch field.Type {
		case "string":
			result.gooseType = "dictionary<const u8[:], const u8[:]>"
			result.reader = "StringMap"
		case "int", "int8", "int16", "int32", "int64":
			result.gooseType = "dictionary<const u8[:], i64>"
			result.reader = "IntMap"
		case "uint", "uint8", "uint16", "uint32", "uint64":
			result.gooseType = "dictionary<const u8[:], u64>"
			result.reader = "UintMap"
		case "float32":
			result.gooseType = "dictionary<const u8[:], f32>"
			result.reader = "Float32Map"
		case "float64":
			result.gooseType = "dictionary<const u8[:], f64>"
			result.reader = "FloatMap"
		case "bool":
			result.gooseType = "dictionary<const u8[:], bool>"
			result.reader = "BoolMap"
		default:
			return gooseInputField{}, false
		}
		result.zero = "{}"
		result.isMap = true
		result.isResizable = true
		result.needsStorage = true
		return result, true
	}
	if field.IsArray {
		result.isArray = true
		result.isResizable = true
		result.zero = "[]"
		switch field.Type {
		case "string":
			result.gooseType = "A::StringList"
			result.zero = "A::NewStringList()"
			result.reader = "StringArray"
		case "byte", "uint8":
			result.gooseType = "u8[>..]"
			result.reader = "BytesArray"
		case "int", "int8", "int16", "int32", "int64":
			result.gooseType = "i64[>..]"
			result.reader = "IntArray"
		case "uint", "uint16", "uint32", "uint64":
			result.gooseType = "u64[>..]"
			result.reader = "UintArray"
		case "float32":
			result.gooseType = "f32[>..]"
			result.reader = "Float32Array"
		case "float64":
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
	case "float32":
		result.gooseType = "f32"
		result.reader = "Float32"
		result.zero = "0.0"
	case "float64":
		result.gooseType = "f64"
		result.reader = "Float"
		result.zero = "0.0"
	default:
		return gooseInputField{}, false
	}
	return result, true
}

func gooseNestedModelTypeName(method, model string) string {
	var name strings.Builder
	for _, character := range model {
		if (character >= 'a' && character <= 'z') || (character >= 'A' && character <= 'Z') || (character >= '0' && character <= '9') || character == '_' {
			name.WriteRune(character)
		} else {
			name.WriteByte('_')
		}
	}
	return method + "GooseModel_" + name.String()
}

func gooseAnyInputField(field StructField, modelName string) gooseInputField {
	return gooseInputField{
		field:       field,
		gooseType:   "X::Any",
		zero:        "X::AnyInvalid()",
		isAny:       true,
		isResizable: true,
		modelName:   modelName,
	}
}

func resolveGooseInputModel(method, modelName string, models *ModelArgs, cache map[string]*gooseInputModel, visiting map[string]bool, order *[]*gooseInputModel) (*gooseInputModel, error) {
	if model := cache[modelName]; model != nil {
		return model, nil
	}
	if visiting[modelName] {
		// A recursive value cannot be embedded by value in a finite Goose struct.
		// The caller turns this edge into X::Any, which keeps the JSON subtree
		// dynamic while allowing the surrounding model graph to be generated.
		return &gooseInputModel{isAny: true}, nil
	}
	if models == nil || len(models.fieldsByModel[modelName]) == 0 {
		return nil, fmt.Errorf("nested Go model %s was not found in the scanned model path", modelName)
	}
	visiting[modelName] = true
	model := &gooseInputModel{typeName: gooseNestedModelTypeName(method, modelName)}
	for _, field := range models.fieldsByModel[modelName] {
		parsedField, supported := gooseInputType(field)
		if supported {
			parsedField.isResizable = parsedField.isArray || parsedField.isMap
			if field.IsMap {
				parsedField.needsStorage = true
			} else if field.IsArray && field.Type == "string" {
				parsedField.gooseType = "const u8[:][>..]"
				parsedField.reader = "StringArray"
				parsedField.zero = "[]"
				parsedField.needsStorage = true
			} else if field.Type == "string" {
				parsedField.gooseType = "const u8[:]"
				parsedField.reader = "StringView"
				parsedField.zero = `""`
				parsedField.needsStorage = true
			}
		} else if field.IsArray && !field.IsMap {
			childName := field.Type
			if !strings.Contains(childName, ".") {
				if packageEnd := strings.LastIndex(modelName, "."); packageEnd >= 0 {
					childName = modelName[:packageEnd+1] + childName
				}
			}
			child, err := resolveGooseInputModel(method, childName, models, cache, visiting, order)
			if err != nil {
				delete(visiting, modelName)
				return nil, fmt.Errorf("nested model %s field %s: %w", modelName, field.Name, err)
			}
			if child.isAny {
				parsedField = gooseAnyInputField(field, childName)
			} else if child.isResizable {
				parsedField = gooseAnyInputField(field, childName)
			} else {
				parsedField = gooseInputField{
					field:        field,
					gooseType:    child.typeName + "[>..]",
					zero:         "[]",
					isArray:      true,
					isModel:      true,
					isResizable:  true,
					modelName:    childName,
					needsStorage: child.needsStorage,
				}
			}
		} else if field.IsArray || field.IsMap {
			delete(visiting, modelName)
			return nil, fmt.Errorf("nested model %s field %s uses an unsupported array or map type", modelName, field.Name)
		} else {
			childName := field.Type
			if !strings.Contains(childName, ".") {
				if packageEnd := strings.LastIndex(modelName, "."); packageEnd >= 0 {
					childName = modelName[:packageEnd+1] + childName
				}
			}
			child, err := resolveGooseInputModel(method, childName, models, cache, visiting, order)
			if err != nil {
				delete(visiting, modelName)
				return nil, fmt.Errorf("nested model %s field %s: %w", modelName, field.Name, err)
			}
			if child.isAny {
				parsedField = gooseAnyInputField(field, childName)
			} else {
				parsedField = gooseInputField{
					field:        field,
					gooseType:    child.typeName,
					zero:         child.typeName + " { .. }",
					isModel:      true,
					isResizable:  child.isResizable,
					modelName:    childName,
					needsStorage: child.needsStorage,
				}
			}
		}
		model.fields = append(model.fields, parsedField)
		model.needsStorage = model.needsStorage || parsedField.needsStorage
	}
	collectionFields := 0
	for _, field := range model.fields {
		if field.isResizable {
			collectionFields++
		}
	}
	if collectionFields > 1 {
		model.isAny = true
		model.needsStorage = false
	}
	model.isResizable = collectionFields > 0
	delete(visiting, modelName)
	cache[modelName] = model
	*order = append(*order, model)
	return model, nil
}

func resolveGooseInputField(method string, field StructField, models *ModelArgs, cache map[string]*gooseInputModel, visiting map[string]bool, order *[]*gooseInputModel) (gooseInputField, error) {
	parsedField, supported := gooseInputType(field)
	if supported {
		return parsedField, nil
	}
	if field.IsArray && !field.IsMap {
		model, err := resolveGooseInputModel(method, field.Type, models, cache, visiting, order)
		if err == nil {
			if model.isResizable {
				return gooseAnyInputField(field, field.Type), nil
			}
			return gooseInputField{
				field:        field,
				gooseType:    model.typeName + "[>..]",
				zero:         "[]",
				isArray:      true,
				isModel:      true,
				modelName:    field.Type,
				needsStorage: model.needsStorage,
			}, nil
		}
		return gooseInputField{}, fmt.Errorf("field %s (%s) uses an unsupported array or map type: %w", field.Name, field.Type, err)
	}
	if field.IsArray || field.IsMap {
		return gooseInputField{}, fmt.Errorf("field %s (%s) uses an unsupported array or map type", field.Name, field.Type)
	}
	model, err := resolveGooseInputModel(method, field.Type, models, cache, visiting, order)
	if err != nil {
		return gooseInputField{}, fmt.Errorf("field %s (%s): %w", field.Name, field.Type, err)
	}
	if model.isAny {
		return gooseAnyInputField(field, field.Type), nil
	}
	return gooseInputField{
		field:        field,
		gooseType:    model.typeName,
		zero:         model.typeName + " { .. }",
		isModel:      true,
		modelName:    field.Type,
		needsStorage: model.needsStorage,
	}, nil
}

func emitGooseModelStruct(output *strings.Builder, model *gooseInputModel) {
	fmt.Fprintf(output, "struct %s {\n", model.typeName)
	for _, field := range model.fields {
		if !field.isResizable {
			fmt.Fprintf(output, "    %s: %s,\n", field.field.Name, field.gooseType)
		}
	}
	for _, field := range model.fields {
		if field.isResizable {
			fmt.Fprintf(output, "    %s: %s,\n", field.field.Name, field.gooseType)
		}
	}
	output.WriteString("}\n\n")
}

func emitGooseModelBinder(output *strings.Builder, model *gooseInputModel, models map[string]*gooseInputModel) {
	fmt.Fprintf(output, "fn Bind%s(node: json::Node?, out: %s&) -> bool {\n", model.typeName, model.typeName)
	output.WriteString("    guard node else { return false; }\n")
	output.WriteString("    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }\n")
	for _, field := range model.fields {
		if field.isMap {
			if field.isStringArrayMap {
				fmt.Fprintf(output, "    W2::StringArrayMapReset(out.%s);\n", field.field.Name)
			} else {
				fmt.Fprintf(output, "    M::Clear(out.%s);\n", field.field.Name)
			}
		} else {
			fmt.Fprintf(output, "    out.%s = %s;\n", field.field.Name, field.zero)
		}
	}
	fmt.Fprintf(output, "    return Bind%sPatch(node, out);\n}\n\n", model.typeName)
	fmt.Fprintf(output, "fn Bind%sPatch(node: json::Node?, out: %s&) -> bool {\n", model.typeName, model.typeName)
	output.WriteString("    guard node else { return false; }\n")
	output.WriteString("    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }\n")
	for index, field := range model.fields {
		fmt.Fprintf(output, "    let model_field_%d = W2::StructField { Name: %s, Type: %s, MapKeyType: %s, Tags: %s, Comment: %s, IsArray: %t, IsMap: %t };\n",
			index, gooseQuote(field.field.Name), gooseQuote(field.field.Type), gooseQuote(field.field.MapKeyType), gooseQuote(field.field.Tags), gooseQuote(field.field.Comment), field.field.IsArray, field.field.IsMap)
		if field.isAny {
			if field.field.IsArray {
				fmt.Fprintf(output, "    var any_value_%d = X::AnyInvalid();\n", index)
				fmt.Fprintf(output, "    var any_found_%d = false;\n", index)
				output.WriteString("    {\n")
				fmt.Fprintf(output, "        let any_node_%d = W2::RequestModelFieldNode(node, model_field_%d);\n", index, index)
				fmt.Fprintf(output, "        if any_node_%d {\n", index)
				fmt.Fprintf(output, "            let parsed_any_value_%d, any_ok_%d = X::AnyFromJsonNode(any_node_%d);\n", index, index, index)
				fmt.Fprintf(output, "            if !any_ok_%d { return false; }\n", index)
				fmt.Fprintf(output, "            any_value_%d = copy(parsed_any_value_%d);\n", index, index)
				fmt.Fprintf(output, "            any_found_%d = true;\n", index)
				output.WriteString("        }\n    }\n")
				fmt.Fprintf(output, "    if any_found_%d { out.%s = copy(any_value_%d); }\n", index, field.field.Name, index)
			} else {
				fmt.Fprintf(output, "    var any_value_%d = X::AnyInvalid();\n", index)
				fmt.Fprintf(output, "    var any_valid_%d = true;\n", index)
				fmt.Fprintf(output, "    var any_found_%d = false;\n", index)
				fmt.Fprintf(output, "    let any_ok_%d, _ = W2::RequestModelEachFieldObject(node, model_field_%d) { any_node_%d =>\n", index, index, index)
				output.WriteString("        match any_node_" + strconv.Itoa(index) + ".val {\n")
				output.WriteString("            Null => {},\n")
				output.WriteString("            Obj => {\n")
				fmt.Fprintf(output, "                any_found_%d = true;\n", index)
				fmt.Fprintf(output, "                let parsed_any_value_%d, any_node_ok_%d = X::AnyFromJsonNode(any_node_%d);\n", index, index, index)
				fmt.Fprintf(output, "                if any_node_ok_%d { any_value_%d = copy(parsed_any_value_%d); } else { any_valid_%d = false; }\n", index, index, index, index)
				output.WriteString("            },\n            _ => { any_valid_" + strconv.Itoa(index) + " = false; },\n        }\n    };\n")
				fmt.Fprintf(output, "    if !any_ok_%d || !any_valid_%d { return false; }\n", index, index)
				fmt.Fprintf(output, "    if any_found_%d { out.%s = copy(any_value_%d); }\n", index, field.field.Name, index)
			}
			continue
		}
		if field.isModel && field.isArray {
			modelType := models[field.modelName].typeName
			fmt.Fprintf(output, "    if W2::RequestModelFieldNode(node, model_field_%d) {\n", index)
			fmt.Fprintf(output, "        out.%s = [];\n", field.field.Name)
			fmt.Fprintf(output, "        var valid_%d = true;\n", index)
			fmt.Fprintf(output, "        let model_ok_%d = W2::RequestModelEachModel(node, model_field_%d) { item_node_%d =>\n", index, index, index)
			fmt.Fprintf(output, "            var item_%d = %s { .. };\n", index, modelType)
			fmt.Fprintf(output, "            if !Bind%s(item_node_%d, item_%d) { valid_%d = false; } else { out.%s.push(item_%d); }\n", modelType, index, index, index, field.field.Name, index)
			output.WriteString("        };\n")
			fmt.Fprintf(output, "        if !model_ok_%d || !valid_%d { out.%s = []; return false; }\n", index, index, field.field.Name)
			output.WriteString("    }\n")
			continue
		}
		if field.isModel {
			modelType := models[field.modelName].typeName
			if models[field.modelName].isResizable {
				fmt.Fprintf(output, "    var nested_value_%d = copy(out.%s);\n", index, field.field.Name)
			}
			fmt.Fprintf(output, "    var valid_%d = true;\n", index)
			fmt.Fprintf(output, "    let nested_ok_%d, _ = W2::RequestModelEachFieldObject(node, model_field_%d) { nested_node_%d =>\n", index, index, index)
			nestedValue := "out." + field.field.Name
			if models[field.modelName].isResizable {
				nestedValue = fmt.Sprintf("nested_value_%d", index)
			}
			fmt.Fprintf(output, "        if !Bind%sPatch(nested_node_%d, %s) { valid_%d = false; }\n", modelType, index, nestedValue, index)
			output.WriteString("    };\n")
			fmt.Fprintf(output, "    if !nested_ok_%d || !valid_%d { return false; }\n", index, index)
			if models[field.modelName].isResizable {
				fmt.Fprintf(output, "    out.%s = copy(nested_value_%d);\n", field.field.Name, index)
			}
			continue
		}
		if field.isMap {
			if field.isStringArrayMap {
				fmt.Fprintf(output, "    let map_ok_%d = W2::RequestModelStringArrayMap(node, model_field_%d, out.%s);\n", index, index, field.field.Name)
				fmt.Fprintf(output, "    if !map_ok_%d { return false; }\n", index)
				continue
			}
			mapValueCall := fmt.Sprintf("W2::RequestModel%sValue(map_node_%d, out.%s)", field.reader, index, field.field.Name)
			if field.reader == "IntMap" || field.reader == "UintMap" {
				mapValueCall = fmt.Sprintf("W2::RequestModel%sValue(map_node_%d, model_field_%d, out.%s)", field.reader, index, index, field.field.Name)
			}
			fmt.Fprintf(output, "    var valid_%d = true;\n", index)
			fmt.Fprintf(output, "    let map_ok_%d, _ = W2::RequestModelEachFieldValue(node, model_field_%d) { map_node_%d =>\n", index, index, index)
			fmt.Fprintf(output, "        if !%s { valid_%d = false; }\n", mapValueCall, index)
			output.WriteString("    };\n")
			fmt.Fprintf(output, "    if !map_ok_%d || !valid_%d { M::Clear(out.%s); return false; }\n", index, index, field.field.Name)
			continue
		}
		if field.isArray {
			fmt.Fprintf(output, "    if W2::RequestModelFieldNode(node, model_field_%d) {\n", index)
			fmt.Fprintf(output, "        let model_ok_%d = W2::RequestModel%s(node, model_field_%d, out.%s);\n", index, field.reader, index, field.field.Name)
			fmt.Fprintf(output, "        if !W2::RequestModelFieldIsNull(node, model_field_%d) && !model_ok_%d { return false; }\n", index, index)
			output.WriteString("    }\n")
			continue
		}
		fmt.Fprintf(output, "    let model_value_node_%d = W2::RequestModelScalarFieldNode(node, model_field_%d);\n", index, index)
		fmt.Fprintf(output, "    if model_value_node_%d && !W2::RequestModelFieldIsNull(node, model_field_%d) {\n", index, index)
		fmt.Fprintf(output, "        let model_value_%d, model_ok_%d = W2::RequestModel%s(node, model_field_%d);\n", index, index, field.reader, index)
		fmt.Fprintf(output, "        if !model_ok_%d { return false; }\n", index)
		fmt.Fprintf(output, "        out.%s = model_value_%d;\n", field.field.Name, index)
		output.WriteString("    }\n")
	}
	output.WriteString("    return true;\n}\n\n")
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
		modelCache := make(map[string]*gooseInputModel)
		modelOrder := make([]*gooseInputModel, 0)
		visitingModels := make(map[string]bool)
		for index, field := range inputFields {
			parsedField, err := resolveGooseInputField(method, field, routes.models, modelCache, visitingModels, &modelOrder)
			if err != nil {
				return "", fmt.Errorf("W2 route %s %w", method, err)
			}
			if _, duplicate := fieldByName[field.Name]; duplicate {
				return "", fmt.Errorf("W2 route %s has duplicate input field %s", method, field.Name)
			}
			fields[index] = parsedField
			fieldByName[field.Name] = index
			if parsedField.needsStorage || parsedField.isMap {
				needsInputStorage = true
			}
		}
		typeName := method + "GooseInput"
		functionName := "Bind" + method + "Input"
		for _, model := range modelOrder {
			if !model.isAny {
				emitGooseModelStruct(&output, model)
			}
		}
		for _, model := range modelOrder {
			if !model.isAny {
				emitGooseModelBinder(&output, model, modelCache)
			}
		}
		fmt.Fprintf(&output, "root struct %s {\n", typeName)
		for _, field := range fields {
			if field.isAny {
				fmt.Fprintf(&output, "    %s: X::Any = X::AnyInvalid(),\n", field.field.Name)
			} else if field.isModel && field.isArray {
				fmt.Fprintf(&output, "    %s: %s = [],\n", field.field.Name, field.gooseType)
			} else if field.isModel || field.isMap {
				fmt.Fprintf(&output, "    %s: %s,\n", field.field.Name, field.gooseType)
			} else if field.isArray && field.field.Type == "string" {
				fmt.Fprintf(&output, "    %s: %s = A::NewStringList(),\n", field.field.Name, field.gooseType)
			} else if field.isArray || field.gooseType == "u8[>..]" {
				fmt.Fprintf(&output, "    %s: %s = [],\n", field.field.Name, field.gooseType)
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
				if field.isStringArrayMap {
					fmt.Fprintf(&output, "    W2::StringArrayMapReset(out.%s);\n", field.field.Name)
				} else {
					fmt.Fprintf(&output, "    M::Clear(out.%s);\n", field.field.Name)
				}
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
			if field.isAny {
				if field.field.IsArray {
					fmt.Fprintf(&output, "    var any_value_%d = X::AnyInvalid();\n", index)
					fmt.Fprintf(&output, "    var any_found_%d = false;\n", index)
					output.WriteString("    {\n")
					fmt.Fprintf(&output, "        let any_node_%d = W2::RequestFieldJsonNode(%s, field_%d);\n", index, inputStorage, index)
					fmt.Fprintf(&output, "        if any_node_%d {\n", index)
					fmt.Fprintf(&output, "            let parsed_any_value_%d, any_ok_%d = X::AnyFromJsonNode(any_node_%d);\n", index, index, index)
					fmt.Fprintf(&output, "            if !any_ok_%d { return false; }\n", index)
					fmt.Fprintf(&output, "            any_value_%d = copy(parsed_any_value_%d);\n", index, index)
					fmt.Fprintf(&output, "            any_found_%d = true;\n", index)
					output.WriteString("        }\n    }\n")
					fmt.Fprintf(&output, "    if any_found_%d { out.%s = copy(any_value_%d); }\n", index, field.field.Name, index)
				} else {
					fmt.Fprintf(&output, "    if W2::RequestFieldPresent(req, %s, field_%d) {\n", inputStorage, index)
					fmt.Fprintf(&output, "        var any_value_%d = X::AnyInvalid();\n", index)
					fmt.Fprintf(&output, "        var any_valid_%d = true;\n", index)
					fmt.Fprintf(&output, "        var any_found_%d = false;\n", index)
					fmt.Fprintf(&output, "        let any_ok_%d, any_present_%d = W2::RequestFieldEachFieldObject(%s, field_%d) { any_node_%d =>\n", index, index, inputStorage, index, index)
					output.WriteString("            match any_node_" + strconv.Itoa(index) + ".val {\n")
					output.WriteString("                Null => {},\n")
					output.WriteString("                Obj => {\n")
					fmt.Fprintf(&output, "                    any_found_%d = true;\n", index)
					fmt.Fprintf(&output, "                    let parsed_any_value_%d, any_node_ok_%d = X::AnyFromJsonNode(any_node_%d);\n", index, index, index)
					fmt.Fprintf(&output, "                    if any_node_ok_%d { any_value_%d = copy(parsed_any_value_%d); } else { any_valid_%d = false; }\n", index, index, index, index)
					output.WriteString("                },\n                _ => { any_valid_" + strconv.Itoa(index) + " = false; },\n            }\n        };\n")
					fmt.Fprintf(&output, "        if !any_ok_%d || !any_present_%d || !any_valid_%d { return false; }\n", index, index, index)
					fmt.Fprintf(&output, "        if any_found_%d { out.%s = copy(any_value_%d); }\n", index, field.field.Name, index)
					output.WriteString("    }\n")
				}
				continue
			}
			if field.isModel && field.isArray {
				modelType := modelCache[field.modelName].typeName
				fmt.Fprintf(&output, "    var valid_%d = true;\n", index)
				fmt.Fprintf(&output, "    let ok_%d = W2::RequestFieldEachModel(%s, field_%d) { item_node_%d =>\n", index, inputStorage, index, index)
				fmt.Fprintf(&output, "        var item_%d = %s { .. };\n", index, modelType)
				fmt.Fprintf(&output, "        if !Bind%s(item_node_%d, item_%d) { valid_%d = false; } else { out.%s.push(item_%d); }\n", modelType, index, index, index, field.field.Name, index)
				output.WriteString("    };\n")
				fmt.Fprintf(&output, "    if W2::RequestFieldPresent(req, %s, field_%d) && (!ok_%d || !valid_%d) { out.%s = []; return false; }\n", inputStorage, index, index, index, field.field.Name)
			} else if field.isModel {
				fmt.Fprintf(&output, "    if W2::RequestFieldPresent(req, %s, field_%d) {\n", inputStorage, index)
				if modelCache[field.modelName].isResizable {
					fmt.Fprintf(&output, "        var nested_value_%d = copy(out.%s);\n", index, field.field.Name)
				}
				fmt.Fprintf(&output, "        var valid_%d = true;\n", index)
				fmt.Fprintf(&output, "        let nested_ok_%d, nested_present_%d = W2::RequestFieldEachFieldObject(%s, field_%d) { nested_node_%d =>\n", index, index, inputStorage, index, index)
				nestedValue := "out." + field.field.Name
				if modelCache[field.modelName].isResizable {
					nestedValue = fmt.Sprintf("nested_value_%d", index)
				}
				fmt.Fprintf(&output, "            if !Bind%sPatch(nested_node_%d, %s) { valid_%d = false; }\n", modelCache[field.modelName].typeName, index, nestedValue, index)
				output.WriteString("        };\n")
				fmt.Fprintf(&output, "        if !nested_ok_%d || !nested_present_%d || !valid_%d { return false; }\n", index, index, index)
				if modelCache[field.modelName].isResizable {
					fmt.Fprintf(&output, "        out.%s = copy(nested_value_%d);\n", field.field.Name, index)
				}
				output.WriteString("    }\n")
			} else if field.isArray {
				if field.field.Type == "string" {
					fmt.Fprintf(&output, "    let ok_%d = W2::RequestFieldStringArrayInput(req, %s, field_%d, out.%s);\n", index, inputStorage, index, field.field.Name)
					fmt.Fprintf(&output, "    if W2::RequestFieldPresent(req, %s, field_%d) && !ok_%d { return false; }\n", inputStorage, index, index)
				} else {
					fmt.Fprintf(&output, "    var values_%d: %s = [];\n", index, field.gooseType)
					fmt.Fprintf(&output, "    let ok_%d = W2::RequestField%sInput(req, %s, field_%d, values_%d);\n", index, field.reader, inputStorage, index, index)
					fmt.Fprintf(&output, "    if W2::RequestFieldPresent(req, %s, field_%d) && !ok_%d { return false; }\n", inputStorage, index, index)
					fmt.Fprintf(&output, "    out.%s = copy(values_%d);\n", field.field.Name, index)
				}
			} else if field.isMap {
				fmt.Fprintf(&output, "    let ok_%d = W2::RequestField%s(%s, field_%d, out.%s);\n", index, field.reader, inputStorage, index, field.field.Name)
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
		fmt.Fprintf(output, "    %s.push(W2::StructField { Name: %s, Type: %s, MapKeyType: %s, Tags: %s, Comment: %s, IsArray: %t, IsMap: %t, IsPointer: %t, ArrayElementIsPointer: %t });\n",
			variable, gooseQuote(field.Name), gooseQuote(field.Type), gooseQuote(field.MapKeyType), gooseQuote(field.Tags), gooseQuote(field.Comment), field.IsArray, field.IsMap, field.IsPointer, field.ArrayElementIsPointer)
	}
}

func apiClientMethodFields(routes *RoutesArgs, method string, input bool) []StructField {
	fields := make([]StructField, 0)
	embedded := routes.outputEmbeddedByMethod[method]
	if input {
		embedded = routes.inputEmbeddedByMethod[method]
	}
	for _, typeName := range embedded {
		fields = append(fields, routes.apiClientEmbeddedFields(typeName, map[string]bool{})...)
	}
	if input {
		fields = append(fields, routes.inputFieldsByMethod[method]...)
	} else {
		fields = append(fields, routes.outputFieldsByMethod[method]...)
	}
	return fields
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
