package M

import (
	"fmt"
	"go/ast"
	"go/format"
	"go/parser"
	"go/token"
	"reflect"
	"strconv"
	"strings"
	"unicode/utf8"
)

// GooseStructMapperOptions selects a Go struct and the Goose record name used
// by GenerateGooseStructMapperSource. GooseTypeName defaults to TypeName and
// XImportPath defaults to ../X for a generated Goose file stored beside M.
type GooseStructMapperOptions struct {
	TypeName               string
	GooseTypeName          string
	XImportPath            string
	TagName                string // Go struct tag for field names; defaults to "json".
	GenerateCryptoAdapters bool   // Emit typed AES and AES-GCM decrypt helpers for the root record.
	// PackageSources contains every other non-test source file from the same Go
	// package. A non-nil slice declares the method-set source complete and lets
	// the generator accept named omitzero scalar/map/fixed-array/X::Any-backed
	// slice types and local struct fields when no IsZero method is found. The
	// selected type declarations and imports remain in source.
	PackageSources [][]byte
}

type gooseStructMapperField struct {
	name         string
	key          string
	gooseType    string
	kind         string
	resizable    bool
	pointer      bool
	pointerDepth int
	omitEmpty    bool
	omitZero     bool
	quoted       bool
	min          string
	max          string
	length       int
	element      *gooseStructMapperField
	mapKey       *gooseStructMapperField
	nested       string
}

type gooseStructMapperStruct struct {
	goName    string
	gooseName string
	fields    []gooseStructMapperField
}

type gooseStructMapperContext struct {
	declarations           map[string]ast.Expr
	typeAliases            map[string]ast.Expr
	imports                map[string]string
	isZeroTypes            map[string]bool
	structs                map[string]*gooseStructMapperStruct
	visiting               map[string]bool
	order                  []*gooseStructMapperStruct
	rootGoose              string
	tagName                string
	completePackageSources bool
}

// GenerateGooseStructMapperSource emits a Goose record and typed converters
// between that record and X::Any maps. It parses Go source at
// generation time; generated Goose code has no reflection dependency. When
// GenerateCryptoAdapters is enabled, it also emits typed AES and AES-GCM
// decrypt helpers for the root record, using its configured tag namespace.
//
// Exported scalar fields (including imported time.Time), pointers to supported
// fields, nested local structs (including exported anonymous local structs),
// fixed-size arrays with literal lengths and boolean, numeric, string, or
// time.Time scalar elements, fixed-size arrays of
// nested structs and supported collection values, slices of supported values
// (including nested local structs), and maps with string, signed integer, or
// unsigned integer keys and supported values are supported. Imported
// encoding/json.Number fields preserve exact
// JSON-number tokens through X::AnyJsonNumber and X::AnyAsJsonNumber in direct,
// pointer, array, and slice fields; map values are checked while decoding.
// Imported encoding/json.RawMessage fields use byte slices as their Goose
// representation and are parsed/serialized through X::Any during conversion.
// Exact JSON-number spellings are preserved, while object key order and
// whitespace are canonicalized. The zero value is JSON null, matching a nil Go
// RawMessage; explicitly empty or malformed JSON is rejected. Direct fields
// preserve nil versus non-nil empty state, so `omitempty` omits both and
// `omitzero` omits only nil, matching Go's encoding/json behavior.
// Nested collections that cannot be represented as native Goose fields use
// owned X::Any values and are checked recursively while decoding. Go map
// fields use owned X::Any maps in the generated record, preserving dynamic
// keys and values without borrowed dictionary keys; time.Time entries must be
// represented as X::AnyTimestamp values. TagName selects the Go struct tag used
// for field names and exclusions, defaulting to `json`; set it to
// `msgpack` for MessagePack records. The generator honors `omitempty` for
// supported field kinds. For JSON tags, `omitzero` supports built-in scalar
// values, encoding/json.Number, time.Time, maps, typed slices, direct
// json.RawMessage values, and pointer chains to supported values. Fixed arrays
// with supported scalar elements, including strings, encoding/json.Number, and
// time.Time, plus zero-length fixed arrays, are also supported. Composite
// fixed arrays may contain nested fixed arrays of encoding/json.Number when
// their values can be inspected recursively. X::Any-backed
// and typed slices preserve nil versus non-nil empty values. Plain aliases to
// supported types are allowed. Named scalar, map, fixed-array, typed slice, and
// X::Any-backed slice types, plus direct local struct fields, are allowed with
// `omitzero` only when PackageSources contains every other non-test source file
// in the same package, so the generator can prove that no custom IsZero method
// exists. Direct structs with unexported or `json:"-"` fields are rejected,
// because those values cannot be inspected in the generated Goose record.
// Nested struct zero checks recurse through supported fields. Composite fixed
// arrays, custom IsZero methods, and named types whose full method set is
// unavailable also fail generation.
// For the json tag, `string` is honored for bool, numeric, string, and
// encoding/json.Number fields, including pointer fields; unsupported field
// shapes ignore it as encoding/json does. Generated JSON mappers also accept
// case-insensitive field-name matches, while exact MessagePack tag lookups
// stay case-sensitive.
// Unexported fields and fields tagged `-` in the selected namespace are skipped.
// Unsupported types return an error so fields never silently disappear.
func GenerateGooseStructMapperSource(source []byte, options GooseStructMapperOptions) (string, error) {
	if options.TypeName == "" || !token.IsIdentifier(options.TypeName) {
		return "", fmt.Errorf("Goose struct mapper type name must be a Go identifier")
	}
	if options.GooseTypeName == "" {
		options.GooseTypeName = options.TypeName
	}
	if options.TagName == "" {
		options.TagName = "json"
	}
	if !token.IsIdentifier(options.GooseTypeName) {
		return "", fmt.Errorf("Goose struct mapper Goose type name must be an identifier")
	}
	if options.XImportPath == "" {
		options.XImportPath = "../X"
	}
	if strings.ContainsAny(options.XImportPath, "\n\r\x00") {
		return "", fmt.Errorf("Goose struct mapper X import path contains a control character")
	}
	separator := strings.LastIndexByte(options.XImportPath, '/')
	if separator < 0 {
		return "", fmt.Errorf("Goose struct mapper X import path must end in /X or /X@ref")
	}
	leaf := options.XImportPath[separator+1:]
	if leaf != "X" && !strings.HasPrefix(leaf, "X@") {
		return "", fmt.Errorf("Goose struct mapper X import path must end in /X or /X@ref")
	}

	file, err := parser.ParseFile(token.NewFileSet(), "mapper.go", source, parser.AllErrors)
	if err != nil {
		return "", fmt.Errorf("parse Go mapper source: %w", err)
	}
	declarations := make(map[string]ast.Expr)
	imports := make(map[string]string, len(file.Imports))
	for _, spec := range file.Imports {
		importPath, err := strconv.Unquote(spec.Path.Value)
		if err != nil {
			return "", fmt.Errorf("parse Go mapper import path: %w", err)
		}
		name := importPath
		if separator := strings.LastIndexByte(name, '/'); separator >= 0 {
			name = name[separator+1:]
		}
		if spec.Name != nil {
			if spec.Name.Name == "." || spec.Name.Name == "_" {
				continue
			}
			name = spec.Name.Name
		}
		imports[name] = importPath
	}
	for _, decl := range file.Decls {
		gen, ok := decl.(*ast.GenDecl)
		if !ok || gen.Tok != token.TYPE {
			continue
		}
		for _, spec := range gen.Specs {
			typeSpec, ok := spec.(*ast.TypeSpec)
			if !ok {
				continue
			}
			if typeSpec.TypeParams != nil && len(typeSpec.TypeParams.List) > 0 {
				if typeSpec.Name.Name == options.TypeName {
					return "", fmt.Errorf("Goose struct mapper %s: generic types are not supported", options.TypeName)
				}
				continue
			}
			declarations[typeSpec.Name.Name] = typeSpec.Type
		}
	}
	typeAliases := make(map[string]ast.Expr)
	isZeroTypes := make(map[string]bool)
	for _, decl := range file.Decls {
		switch value := decl.(type) {
		case *ast.GenDecl:
			if value.Tok != token.TYPE {
				continue
			}
			for _, spec := range value.Specs {
				typeSpec, ok := spec.(*ast.TypeSpec)
				if !ok || !typeSpec.Assign.IsValid() {
					continue
				}
				typeAliases[typeSpec.Name.Name] = typeSpec.Type
			}
		case *ast.FuncDecl:
			if receiver, ok := gooseMapperIsZeroReceiver(value); ok {
				isZeroTypes[receiver] = true
			}
		}
	}
	for index, packageSource := range options.PackageSources {
		packageFile, err := parser.ParseFile(token.NewFileSet(), fmt.Sprintf("mapper_package_%d.go", index), packageSource, parser.AllErrors)
		if err != nil {
			return "", fmt.Errorf("parse Go mapper package source %d: %w", index, err)
		}
		if packageFile.Name.Name != file.Name.Name {
			return "", fmt.Errorf("Goose struct mapper package source %d belongs to package %s, want %s", index, packageFile.Name.Name, file.Name.Name)
		}
		for _, decl := range packageFile.Decls {
			if function, ok := decl.(*ast.FuncDecl); ok {
				if receiver, ok := gooseMapperIsZeroReceiver(function); ok {
					isZeroTypes[receiver] = true
				}
			}
		}
	}
	if _, found := declarations[options.TypeName]; !found {
		return "", fmt.Errorf("Goose struct mapper type %s was not found", options.TypeName)
	}
	mapper := gooseStructMapperContext{
		declarations:           declarations,
		typeAliases:            typeAliases,
		imports:                imports,
		isZeroTypes:            isZeroTypes,
		structs:                make(map[string]*gooseStructMapperStruct),
		visiting:               make(map[string]bool),
		rootGoose:              options.GooseTypeName,
		tagName:                options.TagName,
		completePackageSources: options.PackageSources != nil,
	}
	root, err := mapper.collectStruct(options.TypeName, options.GooseTypeName)
	if err != nil {
		return "", err
	}
	for _, mapped := range mapper.order {
		for _, field := range mapped.fields {
			if field.omitZero && !field.pointer {
				if err := mapper.validateStructZeroFieldInspectable(field, make(map[string]bool)); err != nil {
					return "", fmt.Errorf("Goose struct mapper %s field %s: %w", mapped.goName, field.name, err)
				}
			}
		}
	}

	var output strings.Builder
	fmt.Fprintf(&output, "// Generated by M.GenerateGooseStructMapperSource for Go type %s. Do not edit.\n", options.TypeName)
	output.WriteString("import std;\n")
	output.WriteString("import binary;\n")
	output.WriteString("import dictionary;\n")
	output.WriteString("import os;\n")
	output.WriteString("import base64;\n")
	output.WriteString("import hash from \"github.com/kaitk/goose-hash@v0.0.4\";\n")
	output.WriteString("import json;\n")
	for _, name := range []string{"A", "B", "F", "I", "S"} {
		importPath := gooseMapperRelatedImport(options.XImportPath, name)
		fmt.Fprintf(&output, "import %s from %s;\n", name, gooseMapperQuote(importPath))
	}
	fmt.Fprintf(&output, "import X from %s;\n", gooseMapperQuote(options.XImportPath))
	if options.GenerateCryptoAdapters {
		output.WriteString("import bignum from \"SorinS/bigmongoose@v0.9.5\";\n")
		output.WriteString("import bignum.aes;\n")
		output.WriteString("import bignum.gcm;\n")
		output.WriteString("import bignum.bcrypt;\n")
		output.WriteString("import entropy from \"SorinS/entropygoose@v0.9.5\";\n")
		cryptoImportPath := gooseMapperRelatedImport(options.XImportPath, "S/Crypto")
		fmt.Fprintf(&output, "import SCrypto from %s;\n", gooseMapperQuote(cryptoImportPath))
	}
	output.WriteString("\n")
	fixedStringDefaults := options.GooseTypeName + "FixedStringDefaults"
	if gooseMapperHasFixedStringArrays(mapper.order) {
		fmt.Fprintf(&output, "fn %s(count: i64) -> A::StringList {\n", fixedStringDefaults)
		output.WriteString("    var values = A::NewStringList();\n")
		output.WriteString("    for index in count { A::StringListPush(values, \"\"); }\n")
		output.WriteString("    return values;\n}\n\n")
	} else {
		fixedStringDefaults = ""
	}
	for _, mapped := range mapper.order {
		gooseMapperWriteStruct(&output, mapped, mapped == root, fixedStringDefaults)
	}
	structsByGooseName := make(map[string]*gooseStructMapperStruct, len(mapper.order))
	for _, mapped := range mapper.order {
		structsByGooseName[mapped.gooseName] = mapped
	}
	emittedZeroHelpers := make(map[string]bool)
	for _, mapped := range mapper.order {
		for _, field := range mapped.fields {
			if field.omitZero {
				if err := gooseMapperWriteStructZeroDependencies(&output, field, structsByGooseName, emittedZeroHelpers); err != nil {
					return "", err
				}
			}
		}
	}
	for _, mapped := range mapper.order {
		if err := gooseMapperWriteConverters(&output, mapped, mapper.tagName); err != nil {
			return "", err
		}
	}
	if options.GenerateCryptoAdapters {
		gooseMapperWriteCryptoAdapters(&output, root)
	}
	return output.String(), nil
}

func gooseMapperWriteCryptoAdapters(output *strings.Builder, mapped *gooseStructMapperStruct) {
	fmt.Fprintf(output, "fn %sDecryptAES(encrypted: const u8[:], key: const u8[:], out: %s&) -> bool {\n", mapped.gooseName, mapped.gooseName)
	output.WriteString("    let value, decrypted = SCrypto::DecryptAES(encrypted, key);\n")
	output.WriteString("    if !decrypted { return false; }\n")
	fmt.Fprintf(output, "    return %sFromAny(value, out);\n", mapped.gooseName)
	output.WriteString("}\n\n")
	fmt.Fprintf(output, "fn %sDecryptAESGCM(encrypted: const u8[:], key: const u8[:], out: %s&) -> bool {\n", mapped.gooseName, mapped.gooseName)
	output.WriteString("    let value, decrypted = SCrypto::DecryptAESGCM(encrypted, key);\n")
	output.WriteString("    if !decrypted { return false; }\n")
	fmt.Fprintf(output, "    return %sFromAny(value, out);\n", mapped.gooseName)
	output.WriteString("}\n\n")
}

func gooseMapperRelatedImport(xImportPath, packageName string) string {
	separator := strings.LastIndexByte(xImportPath, '/')
	base := xImportPath[:separator+1]
	leaf := xImportPath[separator+1:]
	ref := strings.TrimPrefix(leaf, "X")
	return base + packageName + ref
}

func gooseMapperFieldKey(tag *ast.BasicLit, name, tagName string) (string, bool, bool, bool, bool, error) {
	if tag == nil {
		return name, false, false, false, false, nil
	}
	text, err := strconv.Unquote(tag.Value)
	if err != nil {
		return "", false, false, false, false, fmt.Errorf("invalid struct tag: %w", err)
	}
	value, found := reflect.StructTag(text).Lookup(tagName)
	if !found {
		return name, false, false, false, false, nil
	}
	options := strings.Split(value, ",")
	key := options[0]
	omitEmpty := false
	omitZero := false
	quoted := false
	for _, option := range options[1:] {
		if option == "omitempty" {
			omitEmpty = true
		}
		if option == "string" {
			quoted = true
		}
		if option == "omitzero" && tagName == "json" {
			omitZero = true
		}
	}
	if key == "-" {
		return "", true, omitEmpty, omitZero, quoted, nil
	}
	if key == "" {
		key = name
	}
	return key, false, omitEmpty, omitZero, quoted, nil
}

// gooseMapperCaseInsensitiveLookup reports whether a JSON key may use the
// encoding/json case-insensitive fallback. When multiple fields have keys
// equal under Unicode simple case-folding, Go gives fallback matches to the
// first field in its resolved field order; that field must ignore exact keys
// belonging to its siblings, while the other fields continue to use exact
// matches only.
func gooseMapperCaseInsensitiveLookup(fields []gooseStructMapperField, index int) (bool, []string) {
	if index < 0 || index >= len(fields) {
		return false, nil
	}
	owner := -1
	collides := false
	for other := range fields {
		if !strings.EqualFold(fields[index].key, fields[other].key) {
			continue
		}
		collides = true
		if owner < 0 || other < owner {
			owner = other
		}
	}
	if !collides {
		return true, nil
	}
	if owner != index {
		return false, nil
	}
	excluded := make([]string, 0, len(fields)-1)
	for other := range fields {
		if other != index && strings.EqualFold(fields[index].key, fields[other].key) {
			excluded = append(excluded, fields[other].key)
		}
	}
	return true, excluded
}

func gooseMapperIsZeroReceiver(function *ast.FuncDecl) (string, bool) {
	if function.Name.Name != "IsZero" || function.Recv == nil || len(function.Recv.List) != 1 ||
		function.Type.Params == nil || len(function.Type.Params.List) != 0 ||
		function.Type.Results == nil || len(function.Type.Results.List) != 1 {
		return "", false
	}
	result, ok := function.Type.Results.List[0].Type.(*ast.Ident)
	if !ok || result.Name != "bool" {
		return "", false
	}
	receiver := function.Recv.List[0].Type
	if pointer, ok := receiver.(*ast.StarExpr); ok {
		receiver = pointer.X
	}
	name, ok := receiver.(*ast.Ident)
	return name.Name, ok
}

func (mapper *gooseStructMapperContext) hasCustomIsZeroMethod(expr ast.Expr) bool {
	for {
		if pointer, ok := expr.(*ast.StarExpr); ok {
			expr = pointer.X
			continue
		}
		name, ok := expr.(*ast.Ident)
		if !ok {
			return false
		}
		if mapper.isZeroTypes[name.Name] {
			return true
		}
		alias, ok := mapper.typeAliases[name.Name]
		if !ok {
			return false
		}
		expr = alias
	}
}

func (mapper *gooseStructMapperContext) hasUninspectableDefinedType(expr ast.Expr) bool {
	seen := make(map[string]bool)
	for {
		if pointer, ok := expr.(*ast.StarExpr); ok {
			expr = pointer.X
			continue
		}
		name, ok := expr.(*ast.Ident)
		if !ok {
			return false
		}
		if _, primitive := gooseMapperPrimitive(name.Name); primitive {
			return false
		}
		if seen[name.Name] {
			return false
		}
		seen[name.Name] = true
		if alias, ok := mapper.typeAliases[name.Name]; ok {
			expr = alias
			continue
		}
		_, defined := mapper.declarations[name.Name]
		return defined && !mapper.completePackageSources
	}
}

func (mapper *gooseStructMapperContext) collectStruct(goName, gooseName string) (*gooseStructMapperStruct, error) {
	if mapper.visiting[goName] {
		return nil, fmt.Errorf("Goose struct mapper %s: recursive struct %s is not supported", goName, goName)
	}
	if existing := mapper.structs[goName]; existing != nil {
		return existing, nil
	}
	decl, found := mapper.declarations[goName]
	if !found {
		return nil, fmt.Errorf("Goose struct mapper nested type %s was not found in the source", goName)
	}
	declaration, ok := decl.(*ast.StructType)
	if !ok {
		return nil, fmt.Errorf("Goose struct mapper nested type %s is not a struct", goName)
	}
	mapped := &gooseStructMapperStruct{goName: goName, gooseName: gooseName}
	mapper.structs[goName] = mapped
	mapper.visiting[goName] = true
	keys := make(map[string]struct{}, len(declaration.Fields.List))
	for _, field := range declaration.Fields.List {
		fieldNames := field.Names
		if len(fieldNames) == 0 {
			embeddedName, ok := gooseMapperEmbeddedFieldName(field.Type)
			if !ok {
				return nil, fmt.Errorf("Goose struct mapper %s: embedded field type %s is not a named type", goName, exprString(field.Type))
			}
			if !ast.IsExported(embeddedName) {
				continue
			}
			fieldNames = []*ast.Ident{{Name: embeddedName}}
		}
		for _, name := range fieldNames {
			if !ast.IsExported(name.Name) {
				continue
			}
			key, skip, omitEmpty, omitZero, quoted, err := gooseMapperFieldKey(field.Tag, name.Name, mapper.tagName)
			if err != nil {
				return nil, fmt.Errorf("Goose struct mapper %s field %s: %w", goName, name.Name, err)
			}
			if skip {
				continue
			}
			if _, duplicate := keys[key]; duplicate {
				return nil, fmt.Errorf("Goose struct mapper %s: duplicate map key %q", goName, key)
			}
			keys[key] = struct{}{}
			mappedField, err := mapper.fieldType(field.Type, make(map[string]bool))
			if err != nil {
				return nil, fmt.Errorf("Goose struct mapper %s field %s: %w", goName, name.Name, err)
			}
			if omitZero {
				if mappedField.pointerDepth <= 1 && mapper.hasCustomIsZeroMethod(field.Type) {
					return nil, fmt.Errorf("Goose struct mapper %s field %s: omitzero with a custom IsZero method is not supported", goName, name.Name)
				}
				supported := mappedField.pointerDepth > 1 || mappedField.kind == "bool" || mappedField.kind == "int" || mappedField.kind == "uint" ||
					mappedField.kind == "float" || mappedField.kind == "string" || mappedField.kind == "json_number" ||
					mappedField.kind == "timestamp" || mappedField.kind == "map" || mappedField.kind == "fixed_array" ||
					mappedField.kind == "fixed_string_array" ||
					mappedField.kind == "binary" || mappedField.kind == "slice" || mappedField.kind == "string_slice" ||
					mappedField.kind == "json_raw_message" || mappedField.kind == "struct" ||
					mappedField.kind == "struct_slice" || mappedField.kind == "dynamic_array" ||
					(mappedField.kind == "fixed_dynamic_array" && (mappedField.length == 0 || gooseMapperFixedArrayOmitZeroSupported(*mappedField.element)))
				if !supported {
					return nil, fmt.Errorf("Goose struct mapper %s field %s: omitzero for %s is not supported", goName, name.Name, mappedField.kind)
				}
				if mappedField.pointerDepth <= 1 && mapper.hasUninspectableDefinedType(field.Type) {
					return nil, fmt.Errorf("Goose struct mapper %s field %s: omitzero for a named type is not supported because its IsZero methods may be declared outside the supplied source", goName, name.Name)
				}
			}
			mappedField.name = name.Name
			mappedField.key = key
			mappedField.omitEmpty = omitEmpty
			mappedField.omitZero = omitZero
			mappedField.quoted = mapper.tagName == "json" && quoted && (mappedField.kind == "bool" || mappedField.kind == "int" || mappedField.kind == "uint" || mappedField.kind == "float" || mappedField.kind == "string" || mappedField.kind == "json_number")
			mapped.fields = append(mapped.fields, mappedField)
		}
	}
	if len(mapped.fields) == 0 {
		return nil, fmt.Errorf("Goose struct mapper %s has no supported exported fields", goName)
	}
	generatedNames := make(map[string]bool, len(mapped.fields)*3)
	for _, field := range mapped.fields {
		generatedFieldNames := []string{field.name, gooseMapperPresentName(field.name)}
		if gooseMapperTracksNilState(field) {
			generatedFieldNames = append(generatedFieldNames, gooseMapperNilName(field.name))
		}
		for _, generatedName := range generatedFieldNames {
			if generatedName == "" {
				continue
			}
			if generatedNames[generatedName] {
				return nil, fmt.Errorf("Goose struct mapper %s: generated field name %q conflicts with another field", goName, generatedName)
			}
			generatedNames[generatedName] = true
		}
	}
	mapper.visiting[goName] = false
	mapper.order = append(mapper.order, mapped)
	return mapped, nil
}

func gooseMapperEmbeddedFieldName(expr ast.Expr) (string, bool) {
	switch value := expr.(type) {
	case *ast.Ident:
		return value.Name, value.Name != ""
	case *ast.SelectorExpr:
		return value.Sel.Name, value.Sel.Name != ""
	case *ast.StarExpr:
		return gooseMapperEmbeddedFieldName(value.X)
	default:
		return "", false
	}
}

func (mapper *gooseStructMapperContext) validateStructZeroInspectable(goName string, seen map[string]bool) error {
	if seen[goName] {
		return nil
	}
	seen[goName] = true
	declaration, found := mapper.declarations[goName]
	structure, ok := declaration.(*ast.StructType)
	if !found || !ok {
		return fmt.Errorf("omitzero cannot inspect nested local struct %s", goName)
	}
	for _, field := range structure.Fields.List {
		fieldNames := field.Names
		if len(fieldNames) == 0 {
			embeddedName, embedded := gooseMapperEmbeddedFieldName(field.Type)
			if !embedded {
				return fmt.Errorf("omitzero cannot inspect embedded field type %s in struct %s", exprString(field.Type), goName)
			}
			fieldNames = []*ast.Ident{{Name: embeddedName}}
		}
		for _, name := range fieldNames {
			if !ast.IsExported(name.Name) {
				return fmt.Errorf("omitzero cannot inspect unexported field %s in struct %s", name.Name, goName)
			}
			_, skip, _, _, _, err := gooseMapperFieldKey(field.Tag, name.Name, mapper.tagName)
			if err != nil {
				return fmt.Errorf("omitzero cannot inspect field %s in struct %s: %w", name.Name, goName, err)
			}
			if skip {
				return fmt.Errorf("omitzero cannot inspect excluded field %s in struct %s", name.Name, goName)
			}
		}
		mappedField, err := mapper.fieldType(field.Type, make(map[string]bool))
		if err != nil {
			return fmt.Errorf("omitzero cannot inspect field type %s in struct %s: %w", exprString(field.Type), goName, err)
		}
		if err := mapper.validateStructZeroFieldInspectable(mappedField, seen); err != nil {
			return err
		}
	}
	return nil
}

func (mapper *gooseStructMapperContext) validateStructZeroFieldInspectable(field gooseStructMapperField, seen map[string]bool) error {
	if field.pointer {
		return nil
	}
	if field.kind == "struct" {
		goName := strings.TrimPrefix(field.nested, mapper.rootGoose+"_")
		return mapper.validateStructZeroInspectable(goName, seen)
	}
	if field.kind == "fixed_dynamic_array" && field.length > 0 {
		return mapper.validateStructZeroFieldInspectable(*field.element, seen)
	}
	return nil
}

func gooseMapperFixedArrayOmitZeroSupported(field gooseStructMapperField) bool {
	if field.pointer {
		value := field
		value.pointer = false
		value.pointerDepth = 0
		// A generated per-field flag retains whether a pointer that encodes as
		// null was nevertheless non-nil in the source fixed array.
		return gooseMapperNullableField(value) || gooseMapperFixedArrayOmitZeroSupported(value)
	}
	switch field.kind {
	case "bool", "int", "uint", "float", "string", "timestamp", "binary", "slice", "string_slice", "map", "struct", "struct_slice", "dynamic_array":
		return true
	case "fixed_array":
		return field.element != nil && gooseMapperFixedArrayOmitZeroSupported(*field.element)
	case "fixed_string_array":
		return field.element != nil && (field.element.kind == "string" || field.element.kind == "json_number")
	case "fixed_dynamic_array":
		return field.length == 0 || (field.element != nil && gooseMapperFixedArrayOmitZeroSupported(*field.element))
	default:
		return false
	}
}

func (mapper *gooseStructMapperContext) fieldType(expr ast.Expr, aliases map[string]bool) (gooseStructMapperField, error) {
	switch value := expr.(type) {
	case *ast.StarExpr:
		mapped, err := mapper.fieldType(value.X, aliases)
		if err != nil {
			return gooseStructMapperField{}, err
		}
		// JSON exposes outer-pointer absence separately from a nil payload. The
		// generated record keeps those states in the presence and nil flags;
		// additional pointer layers have no distinct JSON representation.
		mapped.pointer = true
		mapped.pointerDepth++
		return mapped, nil
	case *ast.ArrayType:
		if value.Len != nil {
			literal, ok := value.Len.(*ast.BasicLit)
			if !ok || literal.Kind != token.INT {
				return gooseStructMapperField{}, fmt.Errorf("fixed-size arrays require a non-negative integer literal length")
			}
			length, err := strconv.ParseInt(literal.Value, 0, 64)
			if err != nil || length < 0 {
				return gooseStructMapperField{}, fmt.Errorf("fixed-size arrays require a non-negative integer literal length")
			}
			if length > int64(int(^uint(0)>>1)) {
				return gooseStructMapperField{}, fmt.Errorf("fixed-size array length exceeds the platform int range")
			}
			element, err := mapper.fieldType(value.Elt, aliases)
			if err != nil {
				return gooseStructMapperField{}, err
			}
			if length == 0 {
				if !element.pointer && element.kind != "string" &&
					!gooseMapperFixedArrayScalarKind(element.kind) &&
					!gooseMapperFixedArrayCompositeKind(element.kind) {
					return gooseStructMapperField{}, fmt.Errorf("fixed-size arrays require supported scalar or composite elements")
				}
				return gooseStructMapperField{gooseType: "X::Any", kind: "fixed_dynamic_array", resizable: true, element: &element}, nil
			}
			if !element.pointer && element.kind == "json_number" {
				return gooseStructMapperField{
					gooseType: "A::StringList",
					kind:      "fixed_string_array",
					resizable: true,
					length:    int(length),
					element:   &element,
				}, nil
			}
			if !element.pointer && element.kind == "string" {
				return gooseStructMapperField{
					gooseType: "A::StringList",
					kind:      "fixed_string_array",
					resizable: true,
					length:    int(length),
					element:   &element,
				}, nil
			}
			if !element.pointer && gooseMapperFixedArrayScalarKind(element.kind) {
				return gooseStructMapperField{
					gooseType: fmt.Sprintf("%s[%d]", element.gooseType, length),
					kind:      "fixed_array",
					length:    int(length),
					element:   &element,
				}, nil
			}
			if element.pointer || gooseMapperFixedArrayCompositeKind(element.kind) {
				return gooseStructMapperField{gooseType: "X::Any", kind: "fixed_dynamic_array", resizable: true, length: int(length), element: &element}, nil
			}
			return gooseStructMapperField{}, fmt.Errorf("fixed-size arrays require supported scalar or composite elements")
		}
		if element, ok := value.Elt.(*ast.Ident); ok && (element.Name == "byte" || element.Name == "uint8") {
			return gooseStructMapperField{gooseType: "u8[>..]", kind: "binary", resizable: true}, nil
		}
		element, err := mapper.fieldType(value.Elt, aliases)
		if err != nil {
			return gooseStructMapperField{}, err
		}
		if element.kind == "struct" && !element.pointer {
			// Goose does not allow growable records as native array elements.
			// Keep the nested values as an owned MessagePack-backed X::Any array
			// and validate each record through its generated converter on decode.
			return gooseStructMapperField{gooseType: "X::Any", kind: "struct_slice", resizable: true, element: &element}, nil
		}
		if element.kind == "json_number" && !element.pointer {
			return gooseStructMapperField{gooseType: "A::StringList", kind: "string_slice", resizable: true, element: &element}, nil
		}
		if element.kind == "string" && !element.pointer {
			return gooseStructMapperField{gooseType: "A::StringList", kind: "string_slice", resizable: true, element: &element}, nil
		}
		if element.pointer || element.kind == "slice" || element.kind == "map" || element.kind == "fixed_array" ||
			element.kind == "fixed_string_array" || element.kind == "string_slice" || element.kind == "struct_slice" || element.kind == "dynamic_array" || element.kind == "fixed_dynamic_array" || element.kind == "json_raw_message" {
			return gooseStructMapperField{gooseType: "X::Any", kind: "dynamic_array", resizable: true, element: &element}, nil
		}
		mapped := gooseStructMapperField{
			gooseType: element.gooseType + "[>..]",
			kind:      "slice",
			resizable: true,
			element:   &element,
		}
		return mapped, nil
	case *ast.MapType:
		key, err := mapper.fieldType(value.Key, aliases)
		if err != nil {
			return gooseStructMapperField{}, err
		}
		if key.kind != "string" && key.kind != "int" && key.kind != "uint" {
			return gooseStructMapperField{}, fmt.Errorf("map keys must be string, signed integer, or unsigned integer")
		}
		element, err := mapper.fieldType(value.Value, aliases)
		if err != nil {
			return gooseStructMapperField{}, err
		}
		return gooseStructMapperField{
			gooseType: "X::Any",
			kind:      "map",
			resizable: true,
			element:   &element,
			mapKey:    &key,
		}, nil
	case *ast.Ident:
		if primitive, ok := gooseMapperPrimitive(value.Name); ok {
			return primitive, nil
		}
		decl, found := mapper.declarations[value.Name]
		if !found {
			return gooseStructMapperField{}, fmt.Errorf("unsupported Go field type %s", value.Name)
		}
		if structure, ok := decl.(*ast.StructType); ok {
			_ = structure
			nestedName := mapper.rootGoose + "_" + value.Name
			if _, err := mapper.collectStruct(value.Name, nestedName); err != nil {
				return gooseStructMapperField{}, err
			}
			return gooseStructMapperField{gooseType: nestedName, kind: "struct", nested: nestedName, resizable: true}, nil
		}
		if aliases[value.Name] {
			return gooseStructMapperField{}, fmt.Errorf("recursive type alias %s is not supported", value.Name)
		}
		aliases[value.Name] = true
		mapped, err := mapper.fieldType(decl, aliases)
		delete(aliases, value.Name)
		return mapped, err
	case *ast.SelectorExpr:
		packageName, packageNameOK := value.X.(*ast.Ident)
		if packageNameOK && mapper.imports[packageName.Name] == "encoding/json" && value.Sel.Name == "Number" {
			return gooseStructMapperField{gooseType: "u8[>..]", kind: "json_number", resizable: true}, nil
		}
		if packageNameOK && mapper.imports[packageName.Name] == "encoding/json" && value.Sel.Name == "RawMessage" {
			return gooseStructMapperField{gooseType: "u8[>..]", kind: "json_raw_message", resizable: true}, nil
		}
		if packageNameOK && mapper.imports[packageName.Name] == "time" {
			switch value.Sel.Name {
			case "Duration":
				mapped, _ := gooseMapperPrimitive("int64")
				return mapped, nil
			case "Time":
				return gooseStructMapperField{gooseType: "X::Timestamp", kind: "timestamp"}, nil
			}
		}
		return gooseStructMapperField{}, fmt.Errorf("unsupported Go field type %s", exprString(expr))
	default:
		return gooseStructMapperField{}, fmt.Errorf("unsupported Go field type %s", exprString(expr))
	}
}

func gooseMapperPrimitive(name string) (gooseStructMapperField, bool) {
	switch name {
	case "string":
		return gooseStructMapperField{gooseType: "u8[>..]", kind: "string", resizable: true}, true
	case "bool":
		return gooseStructMapperField{gooseType: "bool", kind: "bool"}, true
	case "int", "int64":
		return gooseStructMapperField{gooseType: "i64", kind: "int"}, true
	case "int8":
		return gooseStructMapperField{gooseType: "i8", kind: "int", min: "-128", max: "127"}, true
	case "int16":
		return gooseStructMapperField{gooseType: "i16", kind: "int", min: "-32768", max: "32767"}, true
	case "int32", "rune":
		return gooseStructMapperField{gooseType: "i32", kind: "int", min: "-2147483648", max: "2147483647"}, true
	case "uint", "uint64", "uintptr":
		return gooseStructMapperField{gooseType: "u64", kind: "uint"}, true
	case "uint8", "byte":
		return gooseStructMapperField{gooseType: "u8", kind: "uint", max: "255"}, true
	case "uint16":
		return gooseStructMapperField{gooseType: "u16", kind: "uint", max: "65535"}, true
	case "uint32":
		return gooseStructMapperField{gooseType: "u32", kind: "uint", max: "4294967295"}, true
	case "float32":
		return gooseStructMapperField{gooseType: "f32", kind: "float"}, true
	case "float64":
		return gooseStructMapperField{gooseType: "f64", kind: "float"}, true
	default:
		return gooseStructMapperField{}, false
	}
}

func gooseMapperWriteStruct(output *strings.Builder, mapped *gooseStructMapperStruct, root bool, fixedStringDefaults string) {
	if root {
		fmt.Fprintf(output, "root struct %s {\n", mapped.gooseName)
	} else {
		fmt.Fprintf(output, "struct %s {\n", mapped.gooseName)
	}
	fieldNames := make([]string, 0, len(mapped.fields)*3)
	nilSliceFieldCount := 0
	for _, field := range mapped.fields {
		if gooseMapperTracksNilState(field) {
			nilSliceFieldCount++
		}
		fieldNames = append(fieldNames, field.name)
		if field.pointer {
			fieldNames = append(fieldNames, gooseMapperPresentName(field.name))
		}
		if gooseMapperTracksNilState(field) {
			fieldNames = append(fieldNames, gooseMapperNilName(field.name))
		}
		if gooseMapperTracksNullablePointerPresence(field) {
			fieldNames = append(fieldNames, gooseMapperNullablePointerName(field.name))
		}
	}
	fieldNameWidth := 0
	resizableTypeWidth := 0
	for _, name := range fieldNames {
		if width := utf8.RuneCountInString(name); width > fieldNameWidth {
			fieldNameWidth = width
		}
	}
	for _, field := range mapped.fields {
		if field.resizable && field.kind != "struct" {
			if width := utf8.RuneCountInString(field.gooseType); width > resizableTypeWidth {
				resizableTypeWidth = width
			}
		}
	}
	writeField := func(name, gooseType, defaultValue string, alignResizableType bool) {
		padding := strings.Repeat(" ", fieldNameWidth-utf8.RuneCountInString(name))
		if defaultValue != "" {
			typePadding := ""
			if alignResizableType {
				typePadding = strings.Repeat(" ", resizableTypeWidth-utf8.RuneCountInString(gooseType))
			}
			fmt.Fprintf(output, "    %s:%s %s%s = %s,\n", name, padding, gooseType, typePadding, defaultValue)
		} else {
			fmt.Fprintf(output, "    %s:%s %s,\n", name, padding, gooseType)
		}
	}
	for _, field := range mapped.fields {
		if field.pointer {
			writeField(gooseMapperPresentName(field.name), "bool", "false", field.resizable && gooseMapperTracksNilState(field) && nilSliceFieldCount > 1)
		}
		if gooseMapperTracksNilState(field) {
			writeField(gooseMapperNilName(field.name), "bool", "true", field.resizable && nilSliceFieldCount > 1)
		}
		if gooseMapperTracksNullablePointerPresence(field) {
			writeField(gooseMapperNullablePointerName(field.name), "bool", "false", false)
		}
		if !field.resizable {
			writeField(field.name, field.gooseType, "", false)
		}
	}
	for _, field := range mapped.fields {
		if field.resizable {
			defaultValue := ""
			if field.kind == "string" || field.kind == "binary" || field.kind == "json_number" || field.kind == "slice" {
				defaultValue = "[]"
			} else if field.kind == "json_raw_message" {
				defaultValue = `"null"`
			} else if field.kind == "string_slice" {
				defaultValue = "A::NewStringList()"
			} else if field.kind == "fixed_string_array" {
				defaultValue = fmt.Sprintf("%s(%d)", fixedStringDefaults, field.length)
			} else if field.kind == "map" {
				defaultValue = "X::AnyNull()"
			} else if field.kind == "struct_slice" {
				defaultValue = "X::AnyNull()"
			} else if field.kind == "dynamic_array" {
				defaultValue = "X::AnyNull()"
			} else if field.kind == "fixed_dynamic_array" {
				defaultValue = "X::AnyNull()"
			}
			writeField(field.name, field.gooseType, defaultValue, true)
		}
	}
	output.WriteString("}\n\n")
}

func gooseMapperHasFixedStringArrays(structs []*gooseStructMapperStruct) bool {
	for _, structure := range structs {
		for _, field := range structure.fields {
			if field.kind == "fixed_string_array" {
				return true
			}
		}
	}
	return false
}

func gooseMapperEmitOmit(output *strings.Builder, field gooseStructMapperField, value string, index int, indent string) (string, error) {
	if field.pointer {
		return "value." + gooseMapperPresentName(field.name), nil
	}
	switch field.kind {
	case "bool":
		return value, nil
	case "int", "uint", "float":
		return value + " != 0", nil
	case "string", "json_number":
		return value + ".len > 0", nil
	case "binary", "slice", "json_raw_message":
		if field.kind == "json_raw_message" {
			if field.omitEmpty {
				return "(!value." + gooseMapperNilName(field.name) + " && " + value + ".len > 0)", nil
			}
			return "!value." + gooseMapperNilName(field.name), nil
		}
		if field.omitZero && !field.omitEmpty {
			return "(!value." + gooseMapperNilName(field.name) + " || " + value + ".len > 0)", nil
		}
		return value + ".len > 0", nil
	case "string_slice":
		if field.omitZero && !field.omitEmpty {
			return "(!value." + gooseMapperNilName(field.name) + " || A::StringListLen(" + value + ") > 0)", nil
		}
		return "A::StringListLen(" + value + ") > 0", nil
	case "timestamp":
		if field.omitZero {
			return "(" + value + ".UnixSeconds != -62135596800 || " + value + ".Nanoseconds != 0)", nil
		}
		return "true", nil
	case "fixed_array":
		if !field.omitZero {
			return "true", nil
		}
		if field.length == 0 {
			return "false", nil
		}
		include := fmt.Sprintf("include_%d", index)
		position := fmt.Sprintf("omitzero_position_%d", index)
		fmt.Fprintf(output, "%svar %s = false;\n", indent, include)
		fmt.Fprintf(output, "%sfor %s in %d {\n", indent, position, field.length)
		var condition string
		switch field.element.kind {
		case "bool":
			condition = fmt.Sprintf("%s[%s]", value, position)
		case "int", "uint", "float":
			condition = fmt.Sprintf("%s[%s] != 0", value, position)
		case "timestamp":
			condition = fmt.Sprintf("(%s[%s].UnixSeconds != -62135596800 || %s[%s].Nanoseconds != 0)", value, position, value, position)
		default:
			return "", fmt.Errorf("omitzero is not supported for fixed-array element kind %s", field.element.kind)
		}
		fmt.Fprintf(output, "%s    if %s { %s = true; }\n", indent, condition, include)
		fmt.Fprintf(output, "%s}\n", indent)
		return include, nil
	case "fixed_string_array":
		if !field.omitZero {
			return fmt.Sprintf("%t", field.length > 0), nil
		}
		fmt.Fprintf(output, "%sif A::StringListLen(%s) != %d { return X::Any { .. }; }\n", indent, value, field.length)
		include := fmt.Sprintf("include_%d", index)
		position := fmt.Sprintf("omitzero_position_%d", index)
		item := fmt.Sprintf("omitzero_string_%d", index)
		fmt.Fprintf(output, "%svar %s = false;\n", indent, include)
		fmt.Fprintf(output, "%sfor %s in %d {\n", indent, position, field.length)
		fmt.Fprintf(output, "%s    let %s = A::StringListAt(%s, %s);\n", indent, item, value, position)
		fmt.Fprintf(output, "%s    if %s.len > 0 { %s = true; }\n", indent, item, include)
		fmt.Fprintf(output, "%s}\n", indent)
		return include, nil
	case "fixed_dynamic_array":
		if field.omitZero && field.length == 0 {
			return "false", nil
		}
		if field.omitZero {
			sequence := index * 1000
			zero, err := gooseMapperAnyFieldIsZero(output, field, value, &sequence, indent)
			if err != nil {
				return "", err
			}
			if gooseMapperTracksNullablePointerPresence(field) {
				fmt.Fprintf(output, "%sif value.%s && X::AnyIsNull(%s) { return X::Any { .. }; }\n", indent, gooseMapperNullablePointerName(field.name), value)
				return "!(" + zero + ") || value." + gooseMapperNullablePointerName(field.name), nil
			}
			return "!(" + zero + ")", nil
		}
		return fmt.Sprintf("%t", field.length > 0), nil
	case "struct":
		if field.omitZero {
			return "!" + field.nested + "IsZero(" + value + ")", nil
		}
		return "true", nil
	case "struct_slice", "dynamic_array", "map":
		if field.kind == "map" {
			fmt.Fprintf(output, "%svar include_%d = false;\n", indent, index)
			fmt.Fprintf(output, "%sif !X::AnyIsNull(%s) {\n", indent, value)
			fmt.Fprintf(output, "%s    let omit_count_%d, omit_valid_%d = X::AnyMapLen(%s);\n", indent, index, index, value)
			fmt.Fprintf(output, "%s    if !omit_valid_%d { return X::Any { .. }; }\n", indent, index)
			if field.omitEmpty {
				fmt.Fprintf(output, "%s    include_%d = omit_count_%d > 0;\n", indent, index, index)
			} else {
				fmt.Fprintf(output, "%s    include_%d = true;\n", indent, index)
			}
			fmt.Fprintf(output, "%s}\n", indent)
		} else {
			fmt.Fprintf(output, "%svar include_%d = false;\n", indent, index)
			fmt.Fprintf(output, "%sif !X::AnyIsNull(%s) {\n", indent, value)
			fmt.Fprintf(output, "%s    let omit_count_%d, omit_valid_%d = X::AnyArrayLen(%s);\n", indent, index, index, value)
			fmt.Fprintf(output, "%s    if !omit_valid_%d { return X::Any { .. }; }\n", indent, index)
			if field.omitEmpty {
				fmt.Fprintf(output, "%s    include_%d = omit_count_%d > 0;\n", indent, index, index)
			} else {
				fmt.Fprintf(output, "%s    include_%d = true;\n", indent, index)
			}
			fmt.Fprintf(output, "%s}\n", indent)
		}
		return fmt.Sprintf("include_%d", index), nil
	default:
		return "", fmt.Errorf("omitempty is not supported for field kind %s", field.kind)
	}
}

func gooseMapperWriteStructIsZero(
	output *strings.Builder,
	gooseName string,
	structs map[string]*gooseStructMapperStruct,
	emitted map[string]bool,
) error {
	if emitted[gooseName] {
		return nil
	}
	mapped, ok := structs[gooseName]
	if !ok {
		return fmt.Errorf("Goose struct mapper omitzero nested struct %s was not generated", gooseName)
	}
	for _, field := range mapped.fields {
		if err := gooseMapperWriteStructZeroDependencies(output, field, structs, emitted); err != nil {
			return err
		}
	}

	fmt.Fprintf(output, "fn %sIsZero(value: %s&) -> bool {\n", mapped.gooseName, mapped.gooseName)
	for index, field := range mapped.fields {
		condition, err := gooseMapperStructFieldIsZero(output, field, "value."+field.name, index, "    ")
		if err != nil {
			return fmt.Errorf("Goose struct mapper %s field %s: %w", mapped.goName, field.name, err)
		}
		fmt.Fprintf(output, "    if !(%s) { return false; }\n", condition)
	}
	output.WriteString("    return true;\n}\n\n")
	emitted[gooseName] = true
	return nil
}

func gooseMapperWriteStructZeroDependencies(
	output *strings.Builder,
	field gooseStructMapperField,
	structs map[string]*gooseStructMapperStruct,
	emitted map[string]bool,
) error {
	if field.pointer {
		return nil
	}
	if field.kind == "struct" {
		return gooseMapperWriteStructIsZero(output, field.nested, structs, emitted)
	}
	if field.element != nil && (field.kind == "fixed_array" || field.kind == "fixed_string_array" || field.kind == "fixed_dynamic_array") {
		return gooseMapperWriteStructZeroDependencies(output, *field.element, structs, emitted)
	}
	return nil
}

func gooseMapperStructFieldIsZero(
	output *strings.Builder,
	field gooseStructMapperField,
	value string,
	index int,
	indent string,
) (string, error) {
	if field.pointer {
		return "!value." + gooseMapperPresentName(field.name), nil
	}
	switch field.kind {
	case "bool":
		return "!" + value, nil
	case "int", "uint", "float":
		return value + " == 0", nil
	case "string", "json_number":
		return value + ".len == 0", nil
	case "timestamp":
		return "(" + value + ".UnixSeconds == -62135596800 && " + value + ".Nanoseconds == 0)", nil
	case "binary", "slice", "string_slice", "json_raw_message":
		return "value." + gooseMapperNilName(field.name), nil
	case "map", "struct_slice", "dynamic_array":
		return "X::AnyIsNull(" + value + ")", nil
	case "struct":
		return field.nested + "IsZero(" + value + ")", nil
	case "fixed_array":
		include := fmt.Sprintf("struct_is_zero_%d", index)
		position := fmt.Sprintf("struct_zero_position_%d", index)
		fmt.Fprintf(output, "%svar %s = true;\n", indent, include)
		fmt.Fprintf(output, "%sfor %s in %d {\n", indent, position, field.length)
		condition := ""
		switch field.element.kind {
		case "bool":
			condition = fmt.Sprintf("%s[%s]", value, position)
		case "int", "uint", "float":
			condition = fmt.Sprintf("%s[%s] != 0", value, position)
		case "timestamp":
			condition = fmt.Sprintf("(%s[%s].UnixSeconds != -62135596800 || %s[%s].Nanoseconds != 0)", value, position, value, position)
		default:
			return "", fmt.Errorf("omitzero cannot inspect fixed-array element kind %s", field.element.kind)
		}
		fmt.Fprintf(output, "%s    if %s { %s = false; }\n", indent, condition, include)
		fmt.Fprintf(output, "%s}\n", indent)
		return include, nil
	case "fixed_string_array":
		if field.element.kind != "string" && field.element.kind != "json_number" {
			return "", fmt.Errorf("omitzero cannot inspect fixed-string-array element kind %s", field.element.kind)
		}
		include := fmt.Sprintf("struct_is_zero_%d", index)
		position := fmt.Sprintf("struct_zero_position_%d", index)
		item := fmt.Sprintf("struct_zero_string_%d", index)
		fmt.Fprintf(output, "%sif A::StringListLen(%s) != %d { return false; }\n", indent, value, field.length)
		fmt.Fprintf(output, "%svar %s = true;\n", indent, include)
		fmt.Fprintf(output, "%sfor %s in %d {\n", indent, position, field.length)
		fmt.Fprintf(output, "%s    let %s = A::StringListAt(%s, %s);\n", indent, item, value, position)
		fmt.Fprintf(output, "%s    if %s.len > 0 { %s = false; }\n", indent, item, include)
		fmt.Fprintf(output, "%s}\n", indent)
		return include, nil
	case "fixed_dynamic_array":
		if field.length == 0 {
			return "true", nil
		}
		sequence := index * 1000
		zero, err := gooseMapperAnyFieldIsZero(output, field, value, &sequence, indent)
		if err != nil {
			return "", err
		}
		if gooseMapperTracksNullablePointerPresence(field) {
			return "(" + zero + ") && !value." + gooseMapperNullablePointerName(field.name), nil
		}
		return zero, nil
	default:
		return "", fmt.Errorf("omitzero cannot inspect field kind %s", field.kind)
	}
}

func gooseMapperAnyFieldIsZero(
	output *strings.Builder,
	field gooseStructMapperField,
	value string,
	sequence *int,
	indent string,
) (string, error) {
	index := *sequence
	*sequence = *sequence + 1
	zero := fmt.Sprintf("composite_is_zero_%d", index)
	if field.pointer {
		fmt.Fprintf(output, "%slet %s = X::AnyIsNull(%s);\n", indent, zero, value)
		return zero, nil
	}
	switch field.kind {
	case "bool", "int", "uint", "float", "string", "json_number":
		reader := "AnyAsString"
		if field.kind == "bool" {
			reader = "AnyAsBool"
		} else if field.kind == "int" {
			reader = "AnyAsInt"
		} else if field.kind == "uint" {
			reader = "AnyAsUInt"
		} else if field.kind == "float" {
			reader = "AnyAsFloat"
		} else if field.kind == "json_number" {
			reader = "AnyAsJsonNumber"
		}
		decoded := fmt.Sprintf("composite_value_%d", index)
		valid := fmt.Sprintf("composite_valid_%d", index)
		fmt.Fprintf(output, "%slet %s, %s = X::%s(%s);\n", indent, decoded, valid, reader, value)
		switch field.kind {
		case "bool":
			fmt.Fprintf(output, "%svar %s = %s && !%s;\n", indent, zero, valid, decoded)
		case "string", "json_number":
			fmt.Fprintf(output, "%svar %s = %s && %s.len == 0;\n", indent, zero, valid, decoded)
		default:
			fmt.Fprintf(output, "%svar %s = %s && %s == 0;\n", indent, zero, valid, decoded)
		}
		return zero, nil
	case "timestamp":
		decoded := fmt.Sprintf("composite_time_%d", index)
		valid := fmt.Sprintf("composite_valid_%d", index)
		fmt.Fprintf(output, "%slet %s, %s = X::ToTime(%s);\n", indent, decoded, valid, value)
		fmt.Fprintf(output, "%svar %s = %s && %s.UnixSeconds == -62135596800 && %s.Nanoseconds == 0;\n", indent, zero, valid, decoded, decoded)
		return zero, nil
	case "struct":
		decoded := fmt.Sprintf("composite_struct_%d", index)
		valid := fmt.Sprintf("composite_valid_%d", index)
		fmt.Fprintf(output, "%svar %s = X::AnyIsNull(%s);\n", indent, zero, value)
		fmt.Fprintf(output, "%sif !%s {\n", indent, zero)
		body := indent + "    "
		fmt.Fprintf(output, "%svar %s = %s { .. };\n", body, decoded, field.nested)
		fmt.Fprintf(output, "%slet %s = %sFromAny(%s, %s);\n", body, valid, field.nested, value, decoded)
		fmt.Fprintf(output, "%sif %s { %s = %sIsZero(%s); }\n", body, valid, zero, field.nested, decoded)
		fmt.Fprintf(output, "%s}\n", indent)
		return zero, nil
	case "binary", "slice", "string_slice", "map", "struct_slice", "dynamic_array":
		fmt.Fprintf(output, "%slet %s = X::AnyIsNull(%s);\n", indent, zero, value)
		return zero, nil
	case "fixed_array", "fixed_string_array", "fixed_dynamic_array":
		if field.length == 0 {
			fmt.Fprintf(output, "%slet %s = true;\n", indent, zero)
			return zero, nil
		}
		count := fmt.Sprintf("composite_count_%d", index)
		valid := fmt.Sprintf("composite_count_valid_%d", index)
		position := fmt.Sprintf("composite_position_%d", index)
		item := fmt.Sprintf("composite_item_%d", index)
		fmt.Fprintf(output, "%svar %s = X::AnyIsNull(%s);\n", indent, zero, value)
		fmt.Fprintf(output, "%sif !%s {\n", indent, zero)
		body := indent + "    "
		fmt.Fprintf(output, "%slet %s, %s = X::AnyArrayLen(%s);\n", body, count, valid, value)
		fmt.Fprintf(output, "%sif %s && %s == %d {\n", body, valid, count, field.length)
		arrayBody := body + "    "
		fmt.Fprintf(output, "%s%s = true;\n", arrayBody, zero)
		fmt.Fprintf(output, "%sfor %s in %s {\n", arrayBody, position, count)
		itemBody := arrayBody + "    "
		fmt.Fprintf(output, "%slet %s, composite_item_valid_%d = X::AnyArrayAt(%s, %s);\n", itemBody, item, index, value, position)
		fmt.Fprintf(output, "%sif !composite_item_valid_%d { %s = false; }\n", itemBody, index, zero)
		fmt.Fprintf(output, "%selse {\n", itemBody)
		childBody := itemBody + "    "
		childZero, err := gooseMapperAnyFieldIsZero(output, *field.element, item, sequence, childBody)
		if err != nil {
			return "", err
		}
		fmt.Fprintf(output, "%sif !(%s) { %s = false; }\n", childBody, childZero, zero)
		fmt.Fprintf(output, "%s}\n", itemBody)
		fmt.Fprintf(output, "%s}\n", arrayBody)
		fmt.Fprintf(output, "%s}\n", body)
		fmt.Fprintf(output, "%s}\n", indent)
		return zero, nil
	default:
		return "", fmt.Errorf("omitzero cannot inspect composite fixed-array element kind %s", field.kind)
	}
}

func gooseMapperWriteConverters(output *strings.Builder, mapped *gooseStructMapperStruct, tagName string) error {
	fmt.Fprintf(output, "fn %sToAny(value: %s&) -> X::Any {\n", mapped.gooseName, mapped.gooseName)
	output.WriteString("    var result = X::AnyMapBegin();\n")
	sequence := 0
	for index, field := range mapped.fields {
		indent := "    "
		if field.omitEmpty || field.omitZero {
			include, err := gooseMapperEmitOmit(output, field, "value."+field.name, index, indent)
			if err != nil {
				return err
			}
			fmt.Fprintf(output, "    if %s {\n", include)
			indent = "        "
		}
		if field.pointer && (field.omitEmpty || field.omitZero) {
			encoded, err := gooseMapperEmitEncode(output, field, "value."+field.name, &sequence, indent, "X::Any { .. }")
			if err != nil {
				return err
			}
			fmt.Fprintf(output, "%slet field_%d = copy(%s);\n", indent, index, encoded)
		} else if field.pointer {
			fmt.Fprintf(output, "%svar field_%d = X::AnyNull();\n", indent, index)
			fmt.Fprintf(output, "%sif value.%s {\n", indent, gooseMapperPresentName(field.name))
			encoded, err := gooseMapperEmitEncode(output, field, "value."+field.name, &sequence, indent+"    ", "X::Any { .. }")
			if err != nil {
				return err
			}
			fmt.Fprintf(output, "%s    field_%d = copy(%s);\n", indent, index, encoded)
			fmt.Fprintf(output, "%s}\n", indent)
		} else {
			encoded, err := gooseMapperEmitEncode(output, field, "value."+field.name, &sequence, indent, "X::Any { .. }")
			if err != nil {
				return err
			}
			fmt.Fprintf(output, "%slet field_%d = %s;\n", indent, index, encoded)
		}
		fmt.Fprintf(output, "%sif !X::AnyMapAppendString(result, %s, field_%d) { return X::Any { .. }; }\n", indent, gooseMapperQuote(field.key), index)
		if field.omitEmpty || field.omitZero {
			output.WriteString("    }\n")
		}
	}
	output.WriteString("    return X::AnyMapFinish(result);\n}\n\n")

	fmt.Fprintf(output, "fn %sFromAny(value: X::Any&, out: %s&) -> bool {\n", mapped.gooseName, mapped.gooseName)
	output.WriteString("    if X::AnyKind(value) != X::AnyKindMap { return false; }\n")
	sequence = 0
	for index, field := range mapped.fields {
		init := "out." + field.name
		if field.kind == "string" || field.kind == "binary" || field.kind == "json_number" || field.kind == "json_raw_message" || field.kind == "slice" || field.kind == "string_slice" || field.kind == "fixed_string_array" || field.kind == "struct" || field.kind == "struct_slice" || field.kind == "map" || field.kind == "dynamic_array" || field.kind == "fixed_dynamic_array" {
			init = "copy(" + init + ")"
		}
		fmt.Fprintf(output, "    var mapped_%d = %s;\n", index, init)
		if field.pointer {
			fmt.Fprintf(output, "    var present_%d = out.%s;\n", index, gooseMapperPresentName(field.name))
		}
		if gooseMapperTracksNilState(field) {
			fmt.Fprintf(output, "    var nil_slice_%d = out.%s;\n", index, gooseMapperNilName(field.name))
		}
		if gooseMapperTracksNullablePointerPresence(field) {
			fmt.Fprintf(output, "    var non_nil_null_pointer_%d = out.%s;\n", index, gooseMapperNullablePointerName(field.name))
		}
		if tagName == "json" {
			if useFallback, excluded := gooseMapperCaseInsensitiveLookup(mapped.fields, index); useFallback {
				var excludedSource strings.Builder
				excludedSource.WriteByte('[')
				for excludedIndex, name := range excluded {
					if excludedIndex > 0 {
						excludedSource.WriteString(", ")
					}
					excludedSource.WriteString(gooseMapperQuote(name))
				}
				excludedSource.WriteByte(']')
				fmt.Fprintf(output, "    let item_%d, found_%d = X::x_any_map_get_string_case_insensitive_except(value, %s, %s);\n", index, index, gooseMapperQuote(field.key), excludedSource.String())
			} else {
				fmt.Fprintf(output, "    let item_%d, found_%d = X::AnyMapGetString(value, %s);\n", index, index, gooseMapperQuote(field.key))
			}
		} else {
			fmt.Fprintf(output, "    let item_%d, found_%d = X::AnyMapGetString(value, %s);\n", index, index, gooseMapperQuote(field.key))
		}
		if field.pointer {
			if gooseMapperTracksNilState(field) {
				fmt.Fprintf(output, "    if found_%d {\n", index)
				fmt.Fprintf(output, "        if X::AnyIsNull(item_%d) {\n", index)
				fmt.Fprintf(output, "            present_%d = false;\n", index)
				fmt.Fprintf(output, "            nil_slice_%d = true;\n", index)
				fmt.Fprintf(output, "            mapped_%d = %s;\n", index, gooseMapperZeroValue(field))
				fmt.Fprintf(output, "        } else {\n")
				fmt.Fprintf(output, "            nil_slice_%d = false;\n", index)
				if err := gooseMapperEmitDecode(output, field, fmt.Sprintf("item_%d", index), fmt.Sprintf("mapped_%d", index), &sequence, "            ", "false"); err != nil {
					return err
				}
				fmt.Fprintf(output, "            present_%d = true;\n", index)
				fmt.Fprintf(output, "        }\n    }\n")
			} else {
				fmt.Fprintf(output, "    if found_%d {\n", index)
				fmt.Fprintf(output, "        if X::AnyIsNull(item_%d) { present_%d = false; }\n", index, index)
				fmt.Fprintf(output, "        else {\n")
				if field.quoted {
					quotedText := fmt.Sprintf("pointer_quoted_text_%d", index)
					quotedValid := fmt.Sprintf("pointer_quoted_valid_%d", index)
					fmt.Fprintf(output, "            let %s, %s = X::AnyAsString(item_%d);\n", quotedText, quotedValid, index)
					fmt.Fprintf(output, "            if !%s { return false; }\n", quotedValid)
					fmt.Fprintf(output, "            if %s == \"null\" { present_%d = false; }\n", quotedText, index)
					fmt.Fprintf(output, "            else {\n")
					if err := gooseMapperEmitDecode(output, field, fmt.Sprintf("item_%d", index), fmt.Sprintf("mapped_%d", index), &sequence, "                ", "false"); err != nil {
						return err
					}
					fmt.Fprintf(output, "                present_%d = true;\n", index)
					fmt.Fprintf(output, "            }\n")
				} else {
					if err := gooseMapperEmitDecode(output, field, fmt.Sprintf("item_%d", index), fmt.Sprintf("mapped_%d", index), &sequence, "            ", "false"); err != nil {
						return err
					}
					fmt.Fprintf(output, "            present_%d = true;\n", index)
				}
				output.WriteString("        }\n    }\n")
			}
		} else if gooseMapperTracksNilState(field) ||
			field.kind == "slice" || field.kind == "string_slice" ||
			field.kind == "struct_slice" || field.kind == "map" || field.kind == "dynamic_array" || field.kind == "fixed_dynamic_array" {
			if gooseMapperTracksNullablePointerPresence(field) {
				// Go's encoding/json leaves a fixed array unchanged when its input is null.
				fmt.Fprintf(output, "    if found_%d && !X::AnyIsNull(item_%d) {\n", index, index)
			} else {
				fmt.Fprintf(output, "    if found_%d {\n", index)
			}
			if gooseMapperTracksNilState(field) {
				if field.kind == "json_raw_message" {
					fmt.Fprintf(output, "        nil_slice_%d = false;\n", index)
				} else {
					fmt.Fprintf(output, "        nil_slice_%d = X::AnyIsNull(item_%d);\n", index, index)
				}
			}
			if err := gooseMapperEmitDecode(output, field, fmt.Sprintf("item_%d", index), fmt.Sprintf("mapped_%d", index), &sequence, "        ", "false"); err != nil {
				return err
			}
			if gooseMapperTracksNullablePointerPresence(field) {
				fmt.Fprintf(output, "        non_nil_null_pointer_%d = false;\n", index)
			}
			output.WriteString("    }\n")
		} else {
			fmt.Fprintf(output, "    if found_%d && !X::AnyIsNull(item_%d) {\n", index, index)
			if err := gooseMapperEmitDecode(output, field, fmt.Sprintf("item_%d", index), fmt.Sprintf("mapped_%d", index), &sequence, "        ", "false"); err != nil {
				return err
			}
			output.WriteString("    }\n")
		}
	}
	for index, field := range mapped.fields {
		value := fmt.Sprintf("mapped_%d", index)
		if field.resizable {
			value = "copy(" + value + ")"
		}
		fmt.Fprintf(output, "    out.%s = %s;\n", field.name, value)
		if field.pointer {
			fmt.Fprintf(output, "    out.%s = present_%d;\n", gooseMapperPresentName(field.name), index)
		}
		if gooseMapperTracksNilState(field) {
			fmt.Fprintf(output, "    out.%s = nil_slice_%d;\n", gooseMapperNilName(field.name), index)
		}
		if gooseMapperTracksNullablePointerPresence(field) {
			fmt.Fprintf(output, "    out.%s = non_nil_null_pointer_%d;\n", gooseMapperNullablePointerName(field.name), index)
		}
	}
	output.WriteString("    return true;\n}\n\n")
	return nil
}

func gooseMapperEmitEncode(output *strings.Builder, field gooseStructMapperField, value string, sequence *int, indent, failure string) (string, error) {
	if field.name != "" && gooseMapperTracksNilState(field) {
		index := *sequence
		*sequence = *sequence + 1
		result := fmt.Sprintf("encoded_%d", index)
		fmt.Fprintf(output, "%svar %s = X::AnyNull();\n", indent, result)
		fmt.Fprintf(output, "%sif !value.%s {\n", indent, gooseMapperNilName(field.name))
		untracked := field
		untracked.name = ""
		child, err := gooseMapperEmitEncode(output, untracked, value, sequence, indent+"    ", failure)
		if err != nil {
			return "", err
		}
		fmt.Fprintf(output, "%s    %s = copy(%s);\n", indent, result, child)
		fmt.Fprintf(output, "%s}\n", indent)
		return result, nil
	}
	index := *sequence
	*sequence = *sequence + 1
	result := fmt.Sprintf("encoded_%d", index)
	failureReturn := "return " + failure + ";"
	switch field.kind {
	case "string", "binary", "bool", "int", "uint", "float", "timestamp":
		fmt.Fprintf(output, "%slet %s = %s;\n", indent, result, gooseMapperEncodeScalar(field, value))
		if field.quoted {
			quotedText := fmt.Sprintf("quoted_text_%d", index)
			quotedValid := fmt.Sprintf("quoted_valid_%d", index)
			quotedValue := fmt.Sprintf("quoted_value_%d", index)
			declaration := "let"
			if field.kind == "float" {
				declaration = "var"
			}
			fmt.Fprintf(output, "%s%s %s, %s = X::AnyToJson(%s);\n", indent, declaration, quotedText, quotedValid, result)
			fmt.Fprintf(output, "%sif !%s { %s }\n", indent, quotedValid, failureReturn)
			if field.kind == "float" {
				fmt.Fprintf(output, "%sif %s.len >= 5 && %s[%s.len - 4] == 'e' && %s[%s.len - 3] == '-' && %s[%s.len - 2] == '0' {\n", indent, quotedText, quotedText, quotedText, quotedText, quotedText, quotedText, quotedText)
				fmt.Fprintf(output, "%s    %s[%s.len - 2] = %s[%s.len - 1]; %s.pop();\n", indent, quotedText, quotedText, quotedText, quotedText, quotedText)
				fmt.Fprintf(output, "%s}\n", indent)
			}
			fmt.Fprintf(output, "%slet %s = X::AnyString(%s);\n", indent, quotedValue, quotedText)
			result = quotedValue
		}
	case "json_number":
		numberSource := fmt.Sprintf("number_source_%d", index)
		fmt.Fprintf(output, "%slet %s = if %s.len == 0 { \"0\" } else { %s };\n", indent, numberSource, value, value)
		valid := fmt.Sprintf("valid_%d", index)
		fmt.Fprintf(output, "%slet %s, %s = X::AnyJsonNumber(%s);\n", indent, result, valid, numberSource)
		fmt.Fprintf(output, "%sif !%s { %s }\n", indent, valid, failureReturn)
		if field.quoted {
			numberText := fmt.Sprintf("number_text_%d", index)
			numberValid := fmt.Sprintf("number_valid_%d", index)
			quotedValue := fmt.Sprintf("quoted_value_%d", index)
			fmt.Fprintf(output, "%slet %s, %s = X::AnyAsJsonNumber(%s);\n", indent, numberText, numberValid, result)
			fmt.Fprintf(output, "%sif !%s { %s }\n", indent, numberValid, failureReturn)
			fmt.Fprintf(output, "%slet %s = X::AnyString(%s);\n", indent, quotedValue, numberText)
			result = quotedValue
		}
	case "json_raw_message":
		valid := fmt.Sprintf("valid_%d", index)
		fmt.Fprintf(output, "%slet %s, %s = X::AnyFromJsonExact(%s);\n", indent, result, valid, value)
		fmt.Fprintf(output, "%sif !%s { %s }\n", indent, valid, failureReturn)
	case "struct":
		fmt.Fprintf(output, "%slet %s = %sToAny(%s);\n", indent, result, field.nested, value)
	case "slice":
		builder := fmt.Sprintf("array_%d", index)
		loopValue := fmt.Sprintf("element_%d", index)
		fmt.Fprintf(output, "%svar %s = X::AnyArrayBegin();\n", indent, builder)
		fmt.Fprintf(output, "%sfor %s in %s {\n", indent, loopValue, value)
		child, err := gooseMapperEmitEncode(output, *field.element, loopValue, sequence, indent+"    ", failure)
		if err != nil {
			return "", err
		}
		fmt.Fprintf(output, "%s    if !X::AnyArrayAppend(%s, %s) { %s }\n", indent, builder, child, failureReturn)
		fmt.Fprintf(output, "%s}\n", indent)
		fmt.Fprintf(output, "%slet %s = X::AnyArrayFinish(%s);\n", indent, result, builder)
	case "fixed_array":
		builder := fmt.Sprintf("array_%d", index)
		position := fmt.Sprintf("position_%d", index)
		valueAt := fmt.Sprintf("element_%d", index)
		fmt.Fprintf(output, "%svar %s = X::AnyArrayBegin();\n", indent, builder)
		fmt.Fprintf(output, "%sfor %s in %d {\n", indent, position, field.length)
		fmt.Fprintf(output, "%s    let %s = %s[%s];\n", indent, valueAt, value, position)
		child, err := gooseMapperEmitEncode(output, *field.element, valueAt, sequence, indent+"    ", failure)
		if err != nil {
			return "", err
		}
		fmt.Fprintf(output, "%s    if !X::AnyArrayAppend(%s, %s) { %s }\n", indent, builder, child, failureReturn)
		fmt.Fprintf(output, "%s}\n", indent)
		fmt.Fprintf(output, "%slet %s = X::AnyArrayFinish(%s);\n", indent, result, builder)
	case "fixed_string_array":
		fmt.Fprintf(output, "%sif A::StringListLen(%s) != %d { %s }\n", indent, value, field.length, failureReturn)
		builder := fmt.Sprintf("array_%d", index)
		position := fmt.Sprintf("position_%d", index)
		valueAt := fmt.Sprintf("element_%d", index)
		fmt.Fprintf(output, "%svar %s = X::AnyArrayBegin();\n", indent, builder)
		fmt.Fprintf(output, "%sfor %s in %d {\n", indent, position, field.length)
		fmt.Fprintf(output, "%s    let %s = A::StringListAt(%s, %s);\n", indent, valueAt, value, position)
		child, err := gooseMapperEmitEncode(output, *field.element, valueAt, sequence, indent+"    ", failure)
		if err != nil {
			return "", err
		}
		fmt.Fprintf(output, "%s    if !X::AnyArrayAppend(%s, %s) { %s }\n", indent, builder, child, failureReturn)
		fmt.Fprintf(output, "%s}\n", indent)
		fmt.Fprintf(output, "%slet %s = X::AnyArrayFinish(%s);\n", indent, result, builder)
	case "string_slice":
		builder := fmt.Sprintf("array_%d", index)
		position := fmt.Sprintf("position_%d", index)
		valueAt := fmt.Sprintf("element_%d", index)
		fmt.Fprintf(output, "%svar %s = X::AnyArrayBegin();\n", indent, builder)
		fmt.Fprintf(output, "%sfor %s in A::StringListLen(%s) {\n", indent, position, value)
		fmt.Fprintf(output, "%s    let %s = A::StringListAt(%s, %s);\n", indent, valueAt, value, position)
		child, err := gooseMapperEmitEncode(output, *field.element, valueAt, sequence, indent+"    ", failure)
		if err != nil {
			return "", err
		}
		fmt.Fprintf(output, "%s    if !X::AnyArrayAppend(%s, %s) { %s }\n", indent, builder, child, failureReturn)
		fmt.Fprintf(output, "%s}\n", indent)
		fmt.Fprintf(output, "%slet %s = X::AnyArrayFinish(%s);\n", indent, result, builder)
	case "map", "struct_slice", "dynamic_array":
		if !gooseMapperFieldHasPointer(field) && (field.kind != "map" || !gooseMapperFieldHasIntegerMapKey(field)) {
			fmt.Fprintf(output, "%slet %s = copy(%s);\n", indent, result, value)
			break
		}
		validated := fmt.Sprintf("validated_%d", index)
		fmt.Fprintf(output, "%svar %s = X::AnyNull();\n", indent, validated)
		if err := gooseMapperEmitDecode(output, field, value, validated, sequence, indent, failure); err != nil {
			return "", err
		}
		fmt.Fprintf(output, "%slet %s = copy(%s);\n", indent, result, validated)
	case "fixed_dynamic_array":
		builder := fmt.Sprintf("fixed_array_%d", index)
		position := fmt.Sprintf("fixed_position_%d", index)
		valueAt := fmt.Sprintf("fixed_element_%d", index)
		fmt.Fprintf(output, "%svar %s = X::AnyNull();\n", indent, result)
		fmt.Fprintf(output, "%sif X::AnyIsNull(%s) {\n", indent, value)
		body := indent + "    "
		fmt.Fprintf(output, "%svar %s = X::AnyArrayBegin();\n", body, builder)
		fmt.Fprintf(output, "%sfor %s in %d {\n", body, position, field.length)
		inner := body + "    "
		if gooseMapperNullableField(*field.element) {
			fmt.Fprintf(output, "%slet fixed_child_%d = X::AnyNull();\n", inner, index)
			fmt.Fprintf(output, "%sif !X::AnyArrayAppend(%s, fixed_child_%d) { %s }\n", inner, builder, index, failureReturn)
		} else {
			gooseMapperEmitZeroLocal(output, *field.element, valueAt, inner)
			child, err := gooseMapperEmitEncode(output, *field.element, valueAt, sequence, inner, failure)
			if err != nil {
				return "", err
			}
			fmt.Fprintf(output, "%sif !X::AnyArrayAppend(%s, %s) { %s }\n", inner, builder, child, failureReturn)
		}
		fmt.Fprintf(output, "%s}\n", body)
		fmt.Fprintf(output, "%s%s = X::AnyArrayFinish(%s);\n", body, result, builder)
		fmt.Fprintf(output, "%s} else {\n", indent)
		body = indent + "    "
		count := fmt.Sprintf("fixed_count_%d", index)
		valid := fmt.Sprintf("fixed_count_valid_%d", index)
		fmt.Fprintf(output, "%slet %s, %s = X::AnyArrayLen(%s);\n", body, count, valid, value)
		fmt.Fprintf(output, "%sif !%s || %s != %d { %s }\n", body, valid, count, field.length, failureReturn)
		fmt.Fprintf(output, "%svar %s = X::AnyArrayBegin();\n", body, builder)
		fmt.Fprintf(output, "%sfor %s in %s {\n", body, position, count)
		inner = body + "    "
		fmt.Fprintf(output, "%slet %s, fixed_item_valid_%d = X::AnyArrayAt(%s, %s);\n", inner, valueAt, index, value, position)
		fmt.Fprintf(output, "%sif !fixed_item_valid_%d { %s }\n", inner, index, failureReturn)
		fmt.Fprintf(output, "%sif X::AnyIsNull(%s) && %t {\n", inner, valueAt, gooseMapperNullableField(*field.element))
		nullBody := inner + "    "
		fmt.Fprintf(output, "%sif !X::AnyArrayAppend(%s, %s) { %s }\n", nullBody, builder, valueAt, failureReturn)
		fmt.Fprintf(output, "%s} else {\n", inner)
		valueBody := inner + "    "
		decoded := fmt.Sprintf("fixed_value_%d", index)
		gooseMapperEmitZeroLocal(output, *field.element, decoded, valueBody)
		var decodeOutput strings.Builder
		if err := gooseMapperEmitDecode(&decodeOutput, *field.element, valueAt, decoded, sequence, valueBody, failure); err != nil {
			return "", err
		}
		output.WriteString(decodeOutput.String())
		encoded, err := gooseMapperEmitEncode(output, *field.element, decoded, sequence, valueBody, failure)
		if err != nil {
			return "", err
		}
		fmt.Fprintf(output, "%sif !X::AnyArrayAppend(%s, %s) { %s }\n", valueBody, builder, encoded, failureReturn)
		fmt.Fprintf(output, "%s}\n", inner)
		fmt.Fprintf(output, "%s}\n", body)
		fmt.Fprintf(output, "%s%s = X::AnyArrayFinish(%s);\n", body, result, builder)
		fmt.Fprintf(output, "%s}\n", indent)
	default:
		fmt.Fprintf(output, "%slet %s = X::AnyNull();\n", indent, result)
	}
	return result, nil
}

func gooseMapperEncodeScalar(field gooseStructMapperField, value string) string {
	switch field.kind {
	case "string":
		return "X::AnyString(" + value + ")"
	case "binary":
		return "X::AnyBinary(" + value + ")"
	case "bool":
		return "X::AnyBool(" + value + ")"
	case "int":
		return "X::AnyInt(" + value + ")"
	case "uint":
		return "X::AnyUInt(" + value + ")"
	case "float":
		if field.gooseType == "f32" {
			return "X::AnyFloat32(" + value + ")"
		}
		return "X::AnyFloat(" + value + ")"
	case "timestamp":
		return "X::AnyTimestamp(" + value + ")"
	default:
		return "X::AnyNull()"
	}
}

func gooseMapperEmitDecode(output *strings.Builder, field gooseStructMapperField, source, target string, sequence *int, indent, failure string) error {
	index := *sequence
	*sequence = *sequence + 1
	failureReturn := "return " + failure + ";"
	switch field.kind {
	case "string", "binary", "bool", "int", "uint", "float":
		if field.kind == "binary" {
			fmt.Fprintf(output, "%sif X::AnyIsNull(%s) { %s = []; }\n", indent, source, target)
			fmt.Fprintf(output, "%selse if X::AnyKind(%s) == X::AnyKindString {\n", indent, source)
			encoded := fmt.Sprintf("encoded_binary_%d", index)
			encodedValid := fmt.Sprintf("encoded_binary_valid_%d", index)
			decoded := fmt.Sprintf("decoded_binary_%d", index)
			fmt.Fprintf(output, "%s    let %s, %s = X::AnyAsString(%s);\n", indent, encoded, encodedValid, source)
			fmt.Fprintf(output, "%s    if !%s { %s }\n", indent, encodedValid, failureReturn)
			fmt.Fprintf(output, "%s    var %s: u8[>..] = [];\n", indent, decoded)
			fmt.Fprintf(output, "%s    if !base64::decode(%s, %s) { %s }\n", indent, decoded, encoded, failureReturn)
			fmt.Fprintf(output, "%s    %s = copy(%s);\n", indent, target, decoded)
			fmt.Fprintf(output, "%s} else {\n", indent)
			gooseMapperDecodeScalar(output, field, source, target, index, indent+"    ", failure)
			fmt.Fprintf(output, "%s}\n", indent)
			return nil
		}
		if field.quoted {
			fmt.Fprintf(output, "%sif !X::AnyIsNull(%s) {\n", indent, source)
			body := indent + "    "
			quotedText := fmt.Sprintf("quoted_text_%d", index)
			quotedValid := fmt.Sprintf("quoted_valid_%d", index)
			fmt.Fprintf(output, "%slet %s, %s = X::AnyAsString(%s);\n", body, quotedText, quotedValid, source)
			fmt.Fprintf(output, "%sif !%s { %s }\n", body, quotedValid, failureReturn)
			decodeBody := body + "    "
			fmt.Fprintf(output, "%sif %s != \"null\" {\n", body, quotedText)
			if err := gooseMapperDecodeQuotedScalar(output, field, quotedText, target, index, decodeBody, failure); err != nil {
				return err
			}
			fmt.Fprintf(output, "%s}\n", body)
			fmt.Fprintf(output, "%s}\n", indent)
		} else {
			gooseMapperDecodeScalar(output, field, source, target, index, indent, failure)
		}
	case "json_number":
		if field.quoted {
			fmt.Fprintf(output, "%sif !X::AnyIsNull(%s) {\n", indent, source)
			body := indent + "    "
			quotedText := fmt.Sprintf("quoted_text_%d", index)
			quotedValid := fmt.Sprintf("quoted_valid_%d", index)
			numberValue := fmt.Sprintf("number_value_%d", index)
			numberValid := fmt.Sprintf("number_valid_%d", index)
			decoded := fmt.Sprintf("decoded_%d", index)
			decodedValid := fmt.Sprintf("valid_%d", index)
			fmt.Fprintf(output, "%slet %s, %s = X::AnyAsString(%s);\n", body, quotedText, quotedValid, source)
			fmt.Fprintf(output, "%sif !%s { %s }\n", body, quotedValid, failureReturn)
			fmt.Fprintf(output, "%sif %s != \"null\" {\n", body, quotedText)
			numberBody := body + "    "
			fmt.Fprintf(output, "%slet %s, %s = X::AnyJsonNumber(%s);\n", numberBody, numberValue, numberValid, quotedText)
			fmt.Fprintf(output, "%sif !%s { %s }\n", numberBody, numberValid, failureReturn)
			fmt.Fprintf(output, "%slet %s, %s = X::AnyAsJsonNumber(%s);\n", numberBody, decoded, decodedValid, numberValue)
			fmt.Fprintf(output, "%sif !%s { %s }\n", numberBody, decodedValid, failureReturn)
			fmt.Fprintf(output, "%s%s = str(%s);\n", numberBody, target, decoded)
			fmt.Fprintf(output, "%s}\n", body)
			fmt.Fprintf(output, "%s}\n", indent)
		} else {
			decoded := fmt.Sprintf("decoded_%d", index)
			valid := fmt.Sprintf("valid_%d", index)
			fmt.Fprintf(output, "%sif X::AnyIsNull(%s) {\n", indent, source)
			fmt.Fprintf(output, "%s    %s = \"\";\n", indent, target)
			fmt.Fprintf(output, "%s} else if X::AnyKind(%s) == X::AnyKindInt {\n", indent, source)
			integer := fmt.Sprintf("integer_%d", index)
			integerValid := fmt.Sprintf("integer_valid_%d", index)
			fmt.Fprintf(output, "%s    let %s, %s = X::AnyAsInt(%s);\n", indent, integer, integerValid, source)
			fmt.Fprintf(output, "%s    if !%s { %s }\n", indent, integerValid, failureReturn)
			fmt.Fprintf(output, "%s    %s = I::ToS(%s);\n", indent, target, integer)
			fmt.Fprintf(output, "%s} else if X::AnyKind(%s) == X::AnyKindUInt {\n", indent, source)
			unsigned := fmt.Sprintf("unsigned_%d", index)
			unsignedValid := fmt.Sprintf("unsigned_valid_%d", index)
			fmt.Fprintf(output, "%s    let %s, %s = X::AnyAsUInt(%s);\n", indent, unsigned, unsignedValid, source)
			fmt.Fprintf(output, "%s    if !%s { %s }\n", indent, unsignedValid, failureReturn)
			fmt.Fprintf(output, "%s    %s = I::UToS(%s);\n", indent, target, unsigned)
			fmt.Fprintf(output, "%s} else if X::AnyKind(%s) == X::AnyKindFloat {\n", indent, source)
			floatText := fmt.Sprintf("float_text_%d", index)
			floatValid := fmt.Sprintf("float_valid_%d", index)
			fmt.Fprintf(output, "%s    let %s, %s = X::AnyToJson(%s);\n", indent, floatText, floatValid, source)
			fmt.Fprintf(output, "%s    if !%s { %s }\n", indent, floatValid, failureReturn)
			fmt.Fprintf(output, "%s    %s = copy(%s);\n", indent, target, floatText)
			fmt.Fprintf(output, "%s} else {\n", indent)
			fmt.Fprintf(output, "%s    let %s, %s = X::AnyAsJsonNumber(%s);\n", indent, decoded, valid, source)
			fmt.Fprintf(output, "%s    if !%s { %s }\n", indent, valid, failureReturn)
			fmt.Fprintf(output, "%s    %s = str(%s);\n", indent, target, decoded)
			fmt.Fprintf(output, "%s}\n", indent)
		}
	case "json_raw_message":
		decoded := fmt.Sprintf("decoded_%d", index)
		valid := fmt.Sprintf("valid_%d", index)
		fmt.Fprintf(output, "%slet %s, %s = X::AnyToJson(%s);\n", indent, decoded, valid, source)
		fmt.Fprintf(output, "%sif !%s { %s }\n", indent, valid, failureReturn)
		fmt.Fprintf(output, "%s%s = copy(%s);\n", indent, target, decoded)
	case "timestamp":
		decoded := fmt.Sprintf("decoded_%d", index)
		valid := fmt.Sprintf("valid_%d", index)
		fmt.Fprintf(output, "%slet %s, %s = X::ToTime(%s);\n", indent, decoded, valid, source)
		fmt.Fprintf(output, "%sif !%s { %s }\n", indent, valid, failureReturn)
		fmt.Fprintf(output, "%s%s = %s;\n", indent, target, decoded)
	case "struct":
		decoded := fmt.Sprintf("nested_%d", index)
		fmt.Fprintf(output, "%sif !X::AnyIsNull(%s) {\n", indent, source)
		body := indent + "    "
		fmt.Fprintf(output, "%svar %s = %s { .. };\n", body, decoded, field.nested)
		fmt.Fprintf(output, "%sif !%sFromAny(%s, %s) { %s }\n", body, field.nested, source, decoded, failureReturn)
		fmt.Fprintf(output, "%s%s = copy(%s);\n", body, target, decoded)
		fmt.Fprintf(output, "%s}\n", indent)
	case "fixed_array":
		fmt.Fprintf(output, "%sif !X::AnyIsNull(%s) {\n", indent, source)
		body := indent + "    "
		count := fmt.Sprintf("count_%d", index)
		valid := fmt.Sprintf("count_valid_%d", index)
		position := fmt.Sprintf("position_%d", index)
		item := fmt.Sprintf("array_item_%d", index)
		fmt.Fprintf(output, "%slet %s, %s = X::AnyArrayLen(%s);\n", body, count, valid, source)
		fmt.Fprintf(output, "%sif !%s || %s != %d { %s }\n", body, valid, count, field.length, failureReturn)
		fmt.Fprintf(output, "%sfor %s in %s {\n", body, position, count)
		inner := body + "    "
		fmt.Fprintf(output, "%slet %s, item_valid_%d = X::AnyArrayAt(%s, %s);\n", inner, item, index, source, position)
		fmt.Fprintf(output, "%sif !item_valid_%d { %s }\n", inner, index, failureReturn)
		value := fmt.Sprintf("array_value_%d", index)
		fmt.Fprintf(output, "%svar %s: %s = %s;\n", inner, value, field.element.gooseType, gooseMapperZeroValue(*field.element))
		if err := gooseMapperEmitDecode(output, *field.element, item, value, sequence, inner, failure); err != nil {
			return err
		}
		fmt.Fprintf(output, "%s%s[%s] = %s;\n", inner, target, position, value)
		fmt.Fprintf(output, "%s}\n", body)
		fmt.Fprintf(output, "%s}\n", indent)
	case "fixed_string_array":
		fmt.Fprintf(output, "%sif !X::AnyIsNull(%s) {\n", indent, source)
		body := indent + "    "
		count := fmt.Sprintf("count_%d", index)
		valid := fmt.Sprintf("count_valid_%d", index)
		position := fmt.Sprintf("position_%d", index)
		item := fmt.Sprintf("array_item_%d", index)
		decodedList := fmt.Sprintf("decoded_strings_%d", index)
		fmt.Fprintf(output, "%slet %s, %s = X::AnyArrayLen(%s);\n", body, count, valid, source)
		fmt.Fprintf(output, "%sif !%s || %s != %d { %s }\n", body, valid, count, field.length, failureReturn)
		fmt.Fprintf(output, "%svar %s = A::NewStringList();\n", body, decodedList)
		fmt.Fprintf(output, "%sfor %s in %s {\n", body, position, count)
		inner := body + "    "
		fmt.Fprintf(output, "%slet %s, item_valid_%d = X::AnyArrayAt(%s, %s);\n", inner, item, index, source, position)
		fmt.Fprintf(output, "%sif !item_valid_%d { %s }\n", inner, index, failureReturn)
		value := fmt.Sprintf("array_value_%d", index)
		fmt.Fprintf(output, "%svar %s: u8[>..] = [];\n", inner, value)
		if err := gooseMapperEmitDecode(output, *field.element, item, value, sequence, inner, failure); err != nil {
			return err
		}
		fmt.Fprintf(output, "%sA::StringListPush(%s, %s);\n", inner, decodedList, value)
		fmt.Fprintf(output, "%s}\n", body)
		fmt.Fprintf(output, "%s%s = copy(%s);\n", body, target, decodedList)
		fmt.Fprintf(output, "%s}\n", indent)
	case "slice":
		count := fmt.Sprintf("count_%d", index)
		valid := fmt.Sprintf("count_valid_%d", index)
		position := fmt.Sprintf("position_%d", index)
		item := fmt.Sprintf("array_item_%d", index)
		fmt.Fprintf(output, "%sif X::AnyIsNull(%s) { %s.clear(); }\n", indent, source, target)
		fmt.Fprintf(output, "%selse {\n", indent)
		body := indent + "    "
		fmt.Fprintf(output, "%slet %s, %s = X::AnyArrayLen(%s);\n", body, count, valid, source)
		fmt.Fprintf(output, "%sif !%s { %s }\n", body, valid, failureReturn)
		fmt.Fprintf(output, "%s%s.clear();\n", body, target)
		fmt.Fprintf(output, "%sfor %s in %s {\n", body, position, count)
		inner := body + "    "
		fmt.Fprintf(output, "%slet %s, item_valid_%d = X::AnyArrayAt(%s, %s);\n", inner, item, index, source, position)
		fmt.Fprintf(output, "%sif !item_valid_%d { %s }\n", inner, index, failureReturn)
		value := fmt.Sprintf("array_value_%d", index)
		fmt.Fprintf(output, "%svar %s: %s = %s;\n", inner, value, field.element.gooseType, gooseMapperZeroValue(*field.element))
		if err := gooseMapperEmitDecode(output, *field.element, item, value, sequence, inner, failure); err != nil {
			return err
		}
		fmt.Fprintf(output, "%s%s.push(%s);\n", inner, target, value)
		fmt.Fprintf(output, "%s}\n", body)
		fmt.Fprintf(output, "%s}\n", indent)
	case "string_slice":
		count := fmt.Sprintf("count_%d", index)
		valid := fmt.Sprintf("count_valid_%d", index)
		position := fmt.Sprintf("position_%d", index)
		item := fmt.Sprintf("array_item_%d", index)
		decodedList := fmt.Sprintf("decoded_strings_%d", index)
		fmt.Fprintf(output, "%sif X::AnyIsNull(%s) { %s = A::NewStringList(); }\n", indent, source, target)
		fmt.Fprintf(output, "%selse {\n", indent)
		body := indent + "    "
		fmt.Fprintf(output, "%slet %s, %s = X::AnyArrayLen(%s);\n", body, count, valid, source)
		fmt.Fprintf(output, "%sif !%s { %s }\n", body, valid, failureReturn)
		fmt.Fprintf(output, "%svar %s = A::NewStringList();\n", body, decodedList)
		fmt.Fprintf(output, "%sfor %s in %s {\n", body, position, count)
		inner := body + "    "
		fmt.Fprintf(output, "%slet %s, item_valid_%d = X::AnyArrayAt(%s, %s);\n", inner, item, index, source, position)
		fmt.Fprintf(output, "%sif !item_valid_%d { %s }\n", inner, index, failureReturn)
		value := fmt.Sprintf("array_value_%d", index)
		fmt.Fprintf(output, "%svar %s: u8[>..] = [];\n", inner, value)
		if err := gooseMapperEmitDecode(output, *field.element, item, value, sequence, inner, failure); err != nil {
			return err
		}
		fmt.Fprintf(output, "%sA::StringListPush(%s, %s);\n", inner, decodedList, value)
		fmt.Fprintf(output, "%s}\n", body)
		fmt.Fprintf(output, "%s%s = copy(%s);\n", body, target, decodedList)
		fmt.Fprintf(output, "%s}\n", indent)
	case "struct_slice":
		count := fmt.Sprintf("count_%d", index)
		valid := fmt.Sprintf("count_valid_%d", index)
		position := fmt.Sprintf("position_%d", index)
		item := fmt.Sprintf("array_item_%d", index)
		decoded := fmt.Sprintf("nested_%d", index)
		fmt.Fprintf(output, "%sif X::AnyIsNull(%s) { %s = X::AnyNull(); }\n", indent, source, target)
		fmt.Fprintf(output, "%selse {\n", indent)
		body := indent + "    "
		fmt.Fprintf(output, "%slet %s, %s = X::AnyArrayLen(%s);\n", body, count, valid, source)
		fmt.Fprintf(output, "%sif !%s { %s }\n", body, valid, failureReturn)
		fmt.Fprintf(output, "%sfor %s in %s {\n", body, position, count)
		inner := body + "    "
		fmt.Fprintf(output, "%slet %s, item_valid_%d = X::AnyArrayAt(%s, %s);\n", inner, item, index, source, position)
		fmt.Fprintf(output, "%sif !item_valid_%d { %s }\n", inner, index, failureReturn)
		fmt.Fprintf(output, "%svar %s = %s { .. };\n", inner, decoded, field.element.nested)
		fmt.Fprintf(output, "%sif !%sFromAny(%s, %s) { %s }\n", inner, field.element.nested, item, decoded, failureReturn)
		fmt.Fprintf(output, "%s}\n", body)
		fmt.Fprintf(output, "%s%s = copy(%s);\n", body, target, source)
		fmt.Fprintf(output, "%s}\n", indent)
	case "dynamic_array":
		count := fmt.Sprintf("count_%d", index)
		valid := fmt.Sprintf("count_valid_%d", index)
		position := fmt.Sprintf("position_%d", index)
		item := fmt.Sprintf("array_item_%d", index)
		fmt.Fprintf(output, "%sif X::AnyIsNull(%s) { %s = X::AnyNull(); }\n", indent, source, target)
		fmt.Fprintf(output, "%selse {\n", indent)
		body := indent + "    "
		fmt.Fprintf(output, "%slet %s, %s = X::AnyArrayLen(%s);\n", body, count, valid, source)
		fmt.Fprintf(output, "%sif !%s { %s }\n", body, valid, failureReturn)
		fmt.Fprintf(output, "%sfor %s in %s {\n", body, position, count)
		inner := body + "    "
		fmt.Fprintf(output, "%slet %s, item_valid_%d = X::AnyArrayAt(%s, %s);\n", inner, item, index, source, position)
		fmt.Fprintf(output, "%sif !item_valid_%d { %s }\n", inner, index, failureReturn)
		value := fmt.Sprintf("array_value_%d", index)
		fmt.Fprintf(output, "%svar %s: %s = %s;\n", inner, value, field.element.gooseType, gooseMapperZeroValue(*field.element))
		if err := gooseMapperEmitDecodeCollectionElement(output, *field.element, item, value, sequence, inner, failure); err != nil {
			return err
		}
		fmt.Fprintf(output, "%s}\n", body)
		fmt.Fprintf(output, "%s%s = copy(%s);\n", body, target, source)
		fmt.Fprintf(output, "%s}\n", indent)
	case "fixed_dynamic_array":
		fmt.Fprintf(output, "%sif !X::AnyIsNull(%s) {\n", indent, source)
		body := indent + "    "
		builder := fmt.Sprintf("normalized_array_%d", index)
		count := fmt.Sprintf("count_%d", index)
		valid := fmt.Sprintf("count_valid_%d", index)
		position := fmt.Sprintf("position_%d", index)
		item := fmt.Sprintf("array_item_%d", index)
		fmt.Fprintf(output, "%slet %s, %s = X::AnyArrayLen(%s);\n", body, count, valid, source)
		fmt.Fprintf(output, "%sif !%s || %s != %d { %s }\n", body, valid, count, field.length, failureReturn)
		fmt.Fprintf(output, "%svar %s = X::AnyArrayBegin();\n", body, builder)
		fmt.Fprintf(output, "%sfor %s in %s {\n", body, position, count)
		inner := body + "    "
		fmt.Fprintf(output, "%slet %s, item_valid_%d = X::AnyArrayAt(%s, %s);\n", inner, item, index, source, position)
		fmt.Fprintf(output, "%sif !item_valid_%d { %s }\n", inner, index, failureReturn)
		fmt.Fprintf(output, "%sif X::AnyIsNull(%s) && %t {\n", inner, item, gooseMapperNullableField(*field.element))
		nullBody := inner + "    "
		fmt.Fprintf(output, "%sif !X::AnyArrayAppend(%s, %s) { %s }\n", nullBody, builder, item, failureReturn)
		fmt.Fprintf(output, "%s} else {\n", inner)
		valueBody := inner + "    "
		decoded := fmt.Sprintf("array_value_%d", index)
		gooseMapperEmitZeroLocal(output, *field.element, decoded, valueBody)
		var decodeOutput strings.Builder
		if err := gooseMapperEmitDecode(&decodeOutput, *field.element, item, decoded, sequence, valueBody, failure); err != nil {
			return err
		}
		output.WriteString(decodeOutput.String())
		var encodeOutput strings.Builder
		encoded, err := gooseMapperEmitEncode(&encodeOutput, *field.element, decoded, sequence, valueBody, failure)
		if err != nil {
			return err
		}
		output.WriteString(encodeOutput.String())
		fmt.Fprintf(output, "%sif !X::AnyArrayAppend(%s, %s) { %s }\n", valueBody, builder, encoded, failureReturn)
		fmt.Fprintf(output, "%s}\n", inner)
		fmt.Fprintf(output, "%s}\n", body)
		fmt.Fprintf(output, "%s%s = X::AnyArrayFinish(%s);\n", body, target, builder)
		fmt.Fprintf(output, "%s}\n", indent)
	case "map":
		count := fmt.Sprintf("count_%d", index)
		valid := fmt.Sprintf("count_valid_%d", index)
		position := fmt.Sprintf("position_%d", index)
		keyAny := fmt.Sprintf("key_any_%d", index)
		valueAny := fmt.Sprintf("value_any_%d", index)
		key := fmt.Sprintf("map_key_%d", index)
		mapValue := fmt.Sprintf("map_value_%d", index)
		fmt.Fprintf(output, "%sif X::AnyIsNull(%s) { %s = X::AnyNull(); }\n", indent, source, target)
		fmt.Fprintf(output, "%selse {\n", indent)
		body := indent + "    "
		fmt.Fprintf(output, "%sif X::AnyKind(%s) != X::AnyKindMap { %s }\n", body, source, failureReturn)
		fmt.Fprintf(output, "%slet %s, %s = X::AnyMapLen(%s);\n", body, count, valid, source)
		fmt.Fprintf(output, "%sif !%s { %s }\n", body, valid, failureReturn)
		integerBuilder := ""
		integerPositions := ""
		integerLatest := ""
		stringBuilder := ""
		normalizeMapValues := (field.mapKey != nil && field.mapKey.kind != "string") || gooseMapperFieldHasIntegerMapKey(*field.element)
		if field.mapKey != nil && field.mapKey.kind != "string" {
			integerBuilder = fmt.Sprintf("integer_map_builder_%d", index)
			integerPositions = fmt.Sprintf("integer_map_positions_%d", index)
			integerLatest = fmt.Sprintf("integer_map_latest_%d", index)
			fmt.Fprintf(output, "%svar %s = X::AnyIntegerMapBegin();\n", body, integerBuilder)
			fmt.Fprintf(output, "%svar %s = dictionary<u64, i64> {};\n", body, integerPositions)
			fmt.Fprintf(output, "%svar %s = dictionary<u64, i64> {};\n", body, integerLatest)
		} else if normalizeMapValues {
			stringBuilder = fmt.Sprintf("string_map_builder_%d", index)
			fmt.Fprintf(output, "%svar %s = X::AnyMapBegin();\n", body, stringBuilder)
		}
		fmt.Fprintf(output, "%sfor %s in %s {\n", body, position, count)
		inner := body + "    "
		fmt.Fprintf(output, "%slet %s, %s, entry_valid_%d = X::AnyMapEntry(%s, %s);\n", inner, keyAny, valueAny, index, source, position)
		fmt.Fprintf(output, "%sif !entry_valid_%d { %s }\n", inner, index, failureReturn)
		if integerBuilder == "" {
			fmt.Fprintf(output, "%slet %s, key_valid_%d = X::AnyAsString(%s);\n", inner, key, index, keyAny)
			fmt.Fprintf(output, "%sif !key_valid_%d { %s }\n", inner, index, failureReturn)
		} else {
			gooseMapperEmitDecodeMapKey(output, *field.mapKey, keyAny, index, inner, failure)
		}
		encodedMapValue := fmt.Sprintf("encoded_map_value_%d", index)
		if normalizeMapValues {
			fmt.Fprintf(output, "%svar %s = X::AnyNull();\n", inner, encodedMapValue)
			nullableValue := gooseMapperNullableField(*field.element)
			valueBody := inner
			if nullableValue {
				fmt.Fprintf(output, "%sif !X::AnyIsNull(%s) {\n", inner, valueAny)
				valueBody += "    "
			}
			fmt.Fprintf(output, "%svar %s: %s = %s;\n", valueBody, mapValue, field.element.gooseType, gooseMapperZeroValue(*field.element))
			if nullableValue {
				if err := gooseMapperEmitDecodeCollectionElement(output, *field.element, valueAny, mapValue, sequence, valueBody, failure); err != nil {
					return err
				}
			} else {
				fmt.Fprintf(output, "%sif !X::AnyIsNull(%s) {\n", valueBody, valueAny)
				if err := gooseMapperEmitDecodeCollectionElement(output, *field.element, valueAny, mapValue, sequence, valueBody+"    ", failure); err != nil {
					return err
				}
				fmt.Fprintf(output, "%s}\n", valueBody)
			}
			encoded, err := gooseMapperEmitEncode(output, *field.element, mapValue, sequence, valueBody, failure)
			if err != nil {
				return err
			}
			fmt.Fprintf(output, "%s%s = copy(%s);\n", valueBody, encodedMapValue, encoded)
			if nullableValue {
				fmt.Fprintf(output, "%s}\n", inner)
			}
		} else {
			fmt.Fprintf(output, "%svar %s: %s = %s;\n", inner, mapValue, field.element.gooseType, gooseMapperZeroValue(*field.element))
			if err := gooseMapperEmitDecodeCollectionElement(output, *field.element, valueAny, mapValue, sequence, inner, failure); err != nil {
				return err
			}
		}
		if integerBuilder != "" {
			setFunction := "AnyIntegerMapSetInt"
			if field.mapKey.kind == "uint" {
				setFunction = "AnyIntegerMapSetUInt"
			}
			fmt.Fprintf(output, "%sif !X::%s(%s, %s, %s, decoded_map_key_%d, %s) { %s }\n", inner, setFunction, integerBuilder, integerPositions, integerLatest, index, encodedMapValue, failureReturn)
		} else if stringBuilder != "" {
			fmt.Fprintf(output, "%sif !X::AnyMapAppendString(%s, %s, %s) { %s }\n", inner, stringBuilder, key, encodedMapValue, failureReturn)
		}
		fmt.Fprintf(output, "%s}\n", body)
		if integerBuilder != "" {
			unsigned := "false"
			if field.mapKey.kind == "uint" {
				unsigned = "true"
			}
			fmt.Fprintf(output, "%s%s = X::AnyIntegerMapFinish(%s, %s, %s, %s);\n", body, target, integerBuilder, integerPositions, integerLatest, unsigned)
		} else if stringBuilder != "" {
			fmt.Fprintf(output, "%s%s = X::AnyMapFinish(%s);\n", body, target, stringBuilder)
		} else {
			fmt.Fprintf(output, "%s%s = copy(%s);\n", body, target, source)
		}
		fmt.Fprintf(output, "%s}\n", indent)
	default:
		return fmt.Errorf("unsupported mapper value kind %q", field.kind)
	}
	return nil
}

func gooseMapperEmitDecodeMapKey(output *strings.Builder, field gooseStructMapperField, source string, index int, indent, failure string) {
	failureReturn := "return " + failure + ";"
	reader := "AnyAsInt"
	parser := "parse_int"
	gooseType := "i64"
	if field.kind == "uint" {
		reader = "AnyAsUInt"
		parser = "parse_uint"
		gooseType = "u64"
	}
	fmt.Fprintf(output, "%svar decoded_map_key_%d: %s = 0;\n", indent, index, gooseType)
	fmt.Fprintf(output, "%svar map_key_valid_%d = false;\n", indent, index)
	fmt.Fprintf(output, "%sif X::AnyKind(%s) == X::AnyKindString {\n", indent, source)
	body := indent + "    "
	fmt.Fprintf(output, "%slet map_key_text_%d, map_key_text_valid_%d = X::AnyAsString(%s);\n", body, index, index, source)
	fmt.Fprintf(output, "%sif !map_key_text_valid_%d { %s }\n", body, index, failureReturn)
	fmt.Fprintf(output, "%slet parsed_text_key_%d, parsed_text_key_valid_%d = %s(map_key_text_%d, 10);\n", body, index, index, parser, index)
	fmt.Fprintf(output, "%sdecoded_map_key_%d = parsed_text_key_%d;\n", body, index, index)
	fmt.Fprintf(output, "%smap_key_valid_%d = parsed_text_key_valid_%d;\n", body, index, index)
	fmt.Fprintf(output, "%s} else {\n", indent)
	body = indent + "    "
	fmt.Fprintf(output, "%slet parsed_any_key_%d, parsed_any_key_valid_%d = X::%s(%s);\n", body, index, index, reader, source)
	fmt.Fprintf(output, "%sdecoded_map_key_%d = parsed_any_key_%d;\n", body, index, index)
	fmt.Fprintf(output, "%smap_key_valid_%d = parsed_any_key_valid_%d;\n", body, index, index)
	fmt.Fprintf(output, "%s}\n", indent)
	fmt.Fprintf(output, "%sif !map_key_valid_%d { %s }\n", indent, index, failureReturn)
	if field.kind == "int" && field.min != "" {
		fmt.Fprintf(output, "%sif decoded_map_key_%d < %s || decoded_map_key_%d > %s { %s }\n", indent, index, field.min, index, field.max, failureReturn)
	}
	if field.kind == "uint" && field.max != "" {
		fmt.Fprintf(output, "%sif decoded_map_key_%d > %s { %s }\n", indent, index, field.max, failureReturn)
	}
}

func gooseMapperFixedArrayScalarKind(kind string) bool {
	switch kind {
	case "bool", "int", "uint", "float", "timestamp":
		return true
	default:
		return false
	}
}

func gooseMapperFixedArrayCompositeKind(kind string) bool {
	switch kind {
	case "struct", "fixed_array", "fixed_string_array", "fixed_dynamic_array", "binary", "slice", "map", "string_slice", "struct_slice", "dynamic_array", "json_raw_message":
		return true
	default:
		return false
	}
}

func gooseMapperNullableField(field gooseStructMapperField) bool {
	if field.pointer {
		return true
	}
	switch field.kind {
	case "binary", "slice", "map", "string_slice", "struct_slice", "dynamic_array", "json_raw_message":
		return true
	default:
		return false
	}
}

func gooseMapperFieldHasPointer(field gooseStructMapperField) bool {
	if field.pointer {
		return true
	}
	return field.element != nil && gooseMapperFieldHasPointer(*field.element)
}

func gooseMapperFieldHasIntegerMapKey(field gooseStructMapperField) bool {
	if field.kind == "map" && field.mapKey != nil && field.mapKey.kind != "string" {
		return true
	}
	return field.element != nil && gooseMapperFieldHasIntegerMapKey(*field.element)
}

func gooseMapperEmitDecodeCollectionElement(output *strings.Builder, field gooseStructMapperField, source, target string, sequence *int, indent, failure string) error {
	if field.pointer {
		fmt.Fprintf(output, "%sif !X::AnyIsNull(%s) {\n", indent, source)
		body := indent + "    "
		field.pointer = false
		if err := gooseMapperEmitDecode(output, field, source, target, sequence, body, failure); err != nil {
			return err
		}
		fmt.Fprintf(output, "%s}\n", indent)
		return nil
	}
	return gooseMapperEmitDecode(output, field, source, target, sequence, indent, failure)
}

func gooseMapperEmitZeroLocal(output *strings.Builder, field gooseStructMapperField, name, indent string) {
	if field.kind == "fixed_string_array" {
		fmt.Fprintf(output, "%svar %s = A::NewStringList();\n", indent, name)
		for range field.length {
			fmt.Fprintf(output, "%sA::StringListPush(%s, \"\");\n", indent, name)
		}
		return
	}
	fmt.Fprintf(output, "%svar %s: %s = %s;\n", indent, name, field.gooseType, gooseMapperZeroValue(field))
}

func gooseMapperDecodeScalar(output *strings.Builder, field gooseStructMapperField, source, target string, index int, indent, failure string) {
	decoded := fmt.Sprintf("decoded_%d", index)
	valid := fmt.Sprintf("valid_%d", index)
	failureReturn := "return " + failure + ";"
	reader := "AnyAsInt"
	switch field.kind {
	case "string":
		reader = "AnyAsString"
	case "binary":
		reader = "AnyAsBinary"
	case "bool":
		reader = "AnyAsBool"
	case "uint":
		reader = "AnyAsUInt"
	case "float":
		reader = "AnyAsFloat"
	}
	fmt.Fprintf(output, "%slet %s, %s = X::%s(%s);\n", indent, decoded, valid, reader, source)
	fmt.Fprintf(output, "%sif !%s { %s }\n", indent, valid, failureReturn)
	if field.kind == "int" && field.min != "" {
		fmt.Fprintf(output, "%sif %s < %s || %s > %s { %s }\n", indent, decoded, field.min, decoded, field.max, failureReturn)
	}
	if field.kind == "uint" && field.max != "" {
		fmt.Fprintf(output, "%sif %s > %s { %s }\n", indent, decoded, field.max, failureReturn)
	}
	if field.kind == "float" {
		if field.gooseType == "f32" {
			fmt.Fprintf(output, "%sif %s != %s || %s < -3.4028234663852886e38 || %s > 3.4028234663852886e38 { %s }\n", indent, decoded, decoded, decoded, decoded, failureReturn)
		} else if field.gooseType == "f64" {
			fmt.Fprintf(output, "%sif %s != %s || %s < -1.7976931348623157e308 || %s > 1.7976931348623157e308 { %s }\n", indent, decoded, decoded, decoded, decoded, failureReturn)
		}
	}
	assign := decoded
	switch field.kind {
	case "string", "binary":
		assign = "str(" + decoded + ")"
	case "int", "uint", "float":
		if field.gooseType != "i64" && field.gooseType != "u64" && field.gooseType != "f64" {
			assign += " as! " + field.gooseType
		}
	}
	fmt.Fprintf(output, "%s%s = %s;\n", indent, target, assign)
}

func gooseMapperDecodeQuotedScalar(output *strings.Builder, field gooseStructMapperField, source, target string, index int, indent, failure string) error {
	failureReturn := "return " + failure + ";"
	switch field.kind {
	case "string":
		fmt.Fprintf(output, "%sif %s.len < 2 { %s }\n", indent, source, failureReturn)
		fmt.Fprintf(output, "%sif %s[0] != '\"' || %s[%s.len - 1] != '\"' { %s }\n", indent, source, source, source, failureReturn)
		decodedJSON := fmt.Sprintf("decoded_json_%d", index)
		decodedJSONValid := fmt.Sprintf("decoded_json_valid_%d", index)
		fmt.Fprintf(output, "%slet %s, %s = X::AnyFromJsonExact(%s);\n", indent, decodedJSON, decodedJSONValid, source)
		fmt.Fprintf(output, "%sif !%s { %s }\n", indent, decodedJSONValid, failureReturn)
		unquotedField := field
		unquotedField.quoted = false
		gooseMapperDecodeScalar(output, unquotedField, decodedJSON, target, index, indent, failure)
	case "bool":
		fmt.Fprintf(output, "%sif %s == \"true\" { %s = true; }\n", indent, source, target)
		fmt.Fprintf(output, "%selse if %s == \"false\" { %s = false; }\n", indent, source, target)
		fmt.Fprintf(output, "%selse { %s }\n", indent, failureReturn)
	case "int", "uint", "float":
		decoded := fmt.Sprintf("decoded_%d", index)
		valid := fmt.Sprintf("valid_%d", index)
		parseFunction := "parse_int"
		if field.kind == "uint" {
			parseFunction = "parse_uint"
		} else if field.kind == "float" {
			parseFunction = "parse_flt"
		}
		if field.kind == "int" || field.kind == "uint" {
			fmt.Fprintf(output, "%sif %s.len == 0 || (%s[0] != '-' && (%s[0] < '0' || %s[0] > '9')) { %s }\n", indent, source, source, source, source, failureReturn)
			fmt.Fprintf(output, "%slet %s, %s = %s(%s, 10);\n", indent, decoded, valid, parseFunction, source)
		} else {
			fmt.Fprintf(output, "%sif %s.len == 0 || (%s[0] != '-' && (%s[0] < '0' || %s[0] > '9')) { %s }\n", indent, source, source, source, source, failureReturn)
			fmt.Fprintf(output, "%slet %s, %s = parse_flt(%s);\n", indent, decoded, valid, source)
		}
		fmt.Fprintf(output, "%sif !%s { %s }\n", indent, valid, failureReturn)
		if field.kind == "int" && field.min != "" {
			fmt.Fprintf(output, "%sif %s < %s || %s > %s { %s }\n", indent, decoded, field.min, decoded, field.max, failureReturn)
		}
		if field.kind == "uint" && field.max != "" {
			fmt.Fprintf(output, "%sif %s > %s { %s }\n", indent, decoded, field.max, failureReturn)
		}
		if field.kind == "float" {
			if field.gooseType == "f32" {
				fmt.Fprintf(output, "%sif %s != %s || %s < -3.4028234663852886e38 || %s > 3.4028234663852886e38 { %s }\n", indent, decoded, decoded, decoded, decoded, failureReturn)
			} else if field.gooseType == "f64" {
				fmt.Fprintf(output, "%sif %s != %s || %s < -1.7976931348623157e308 || %s > 1.7976931348623157e308 { %s }\n", indent, decoded, decoded, decoded, decoded, failureReturn)
			}
		}
		assign := decoded
		if field.gooseType != "i64" && field.gooseType != "u64" && field.gooseType != "f64" {
			assign += " as! " + field.gooseType
		}
		fmt.Fprintf(output, "%s%s = %s;\n", indent, target, assign)
	default:
		return fmt.Errorf("json string option is not supported for field kind %s", field.kind)
	}
	return nil
}

func gooseMapperZeroValue(field gooseStructMapperField) string {
	switch field.kind {
	case "string", "binary", "json_number", "slice":
		return "[]"
	case "json_raw_message":
		return `"null"`
	case "fixed_array":
		values := make([]string, field.length)
		zero := gooseMapperZeroValue(*field.element)
		for index := range values {
			values[index] = zero
		}
		return "[" + strings.Join(values, ", ") + "]"
	case "string_slice":
		return "A::NewStringList()"
	case "fixed_string_array":
		return "A::NewStringList()"
	case "struct_slice":
		return "X::AnyNull()"
	case "dynamic_array":
		return "X::AnyNull()"
	case "fixed_dynamic_array":
		return "X::AnyNull()"
	case "map":
		return "X::AnyNull()"
	case "bool":
		return "false"
	case "float":
		return "0.0"
	case "timestamp":
		return "X::Timestamp { .. }"
	case "struct":
		return field.nested + " { .. }"
	default:
		return "0"
	}
}

func gooseMapperPresentName(name string) string {
	return "has" + name
}

func gooseMapperNilName(name string) string {
	return "isNil" + name
}

func gooseMapperNullablePointerName(name string) string {
	return "hasNonNilNullPointer" + name
}

func gooseMapperContainsNullablePointer(field gooseStructMapperField) bool {
	if field.pointer {
		if field.pointerDepth > 1 {
			return true
		}
		value := field
		value.pointer = false
		value.pointerDepth = 0
		return gooseMapperNullableField(value)
	}
	return field.element != nil && gooseMapperContainsNullablePointer(*field.element)
}

func gooseMapperTracksNullablePointerPresence(field gooseStructMapperField) bool {
	return field.omitZero && !field.pointer && field.kind == "fixed_dynamic_array" && field.length > 0 &&
		field.element != nil && gooseMapperContainsNullablePointer(*field.element)
}

func gooseMapperTracksNilState(field gooseStructMapperField) bool {
	if field.pointerDepth > 1 {
		return true
	}
	switch field.kind {
	case "binary", "slice", "string_slice":
		return true
	case "json_raw_message":
		return true
	default:
		return false
	}
}

func gooseMapperQuote(value string) string {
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
			if b < 0x20 {
				fmt.Fprintf(&output, "\\x%02x", b)
			} else {
				output.WriteByte(b)
			}
		}
	}
	output.WriteByte('"')
	return output.String()
}

func exprString(expr ast.Expr) string {
	var output strings.Builder
	_ = format.Node(&output, token.NewFileSet(), expr)
	return output.String()
}
