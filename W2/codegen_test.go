package W2

import (
	"bytes"
	"go/ast"
	"go/parser"
	"go/token"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"testing"

	"github.com/kokizzu/gotro/M"
)

func TestCodegenHelpers(t *testing.T) {
	sf := StructField{Name: "UserId", Type: "int64"}
	if sf.LowerName() != "userId" {
		t.Fatalf("LowerName mismatch: %q", sf.LowerName())
	}
	if sf.ApiComment() != "// int64" {
		t.Fatalf("ApiComment mismatch: %q", sf.ApiComment())
	}
	if (StructField{}).ApiComment() != "" {
		t.Fatalf("ApiComment for empty field should be empty")
	}
	if (StructField{Type: "int", Comment: "some comment"}).ApiComment() != "//int | some comment" {
		t.Fatalf("ApiComment with comment mismatch")
	}
	if (StructField{Type: "string", MapKeyType: "string", IsMap: true}).ApiComment() != "// map[string]string" {
		t.Fatalf("ApiComment map type mismatch")
	}

	ep := ErrPair{Code: 400, Msg: `"bad"`}
	if ep.String() != `400"bad"` {
		t.Fatalf("ErrPair.String mismatch: %q", ep.String())
	}
	var em *ErrMap
	em = em.Add(ep)
	em = em.Add(ep) // duplicate key overwrite
	if len(em.List) != 1 {
		t.Fatalf("ErrMap.Add duplicate should not increase size: %#v", em.List)
	}
}

func TestCallListHelpers(t *testing.T) {
	var nilList *CallList
	if len(nilList.SortedKeys()) != 0 {
		t.Fatalf("nil CallList should have zero keys")
	}

	var cl *CallList
	cl = cl.Add("B")
	cl = cl.Add("A")
	cl.IncCallCount("A")
	cl.ZeroCallCount("B")
	keys := cl.SortedKeys()
	if !reflect.DeepEqual(keys, []string{"A", "B"}) {
		t.Fatalf("CallList keys mismatch: %#v", keys)
	}
	if cl.List["A"].CallCount != 2 || cl.List["B"].CallCount != 0 {
		t.Fatalf("CallList call counts mismatch: %#v", cl.List)
	}

	expr, err := parser.ParseExpr(`saAuth.LoginStat{}`)
	if err != nil {
		t.Fatalf("ParseExpr failed: %v", err)
	}
	cl.AddCallParam([]ast.Expr{expr})
	if cl.List["saAuth.LoginStat"] == nil || cl.List["saAuth.LoginStat"].CallCount != 1 {
		t.Fatalf("AddCallParam mismatch: %#v", cl.List)
	}

	if (&CallParam{FirstParam: "x.y"}).ToString() != "x.y" {
		t.Fatalf("CallParam.ToString mismatch")
	}
}

func TestParseStructFieldsAndSplitHelpers(t *testing.T) {
	expr, err := parser.ParseExpr(`struct{
		A string ` + "`json:\"a\"`" + `
		B *rqAuth.User
		C []int
		D []*rqAuth.User
		E []rqAuth.User
		F map[string]any
		G rqAuth.MapSlice
		H time.Time
	}`)
	if err != nil {
		t.Fatalf("ParseExpr failed: %v", err)
	}
	fields := parseStructFields(nil, expr)
	if len(fields) != 8 {
		t.Fatalf("parseStructFields count mismatch: %#v", fields)
	}
	if fields[0].Type != "string" || !strings.Contains(fields[0].Tags, `json:"a"`) {
		t.Fatalf("field A mismatch: %#v", fields[0])
	}
	if fields[1].Type != "rqAuth.User" || fields[1].IsArray || fields[1].IsMap {
		t.Fatalf("field B mismatch: %#v", fields[1])
	}
	if fields[2].Type != "int" || !fields[2].IsArray {
		t.Fatalf("field C mismatch: %#v", fields[2])
	}
	if fields[3].Type != "rqAuth.User" || !fields[3].IsArray {
		t.Fatalf("field D mismatch: %#v", fields[3])
	}
	if fields[4].Type != "rqAuth.User" || !fields[4].IsArray {
		t.Fatalf("field E mismatch: %#v", fields[4])
	}
	if !fields[5].IsMap || fields[5].MapKeyType != "string" || fields[5].Type != "any" {
		t.Fatalf("field F should be map: %#v", fields[5])
	}
	if fields[6].Type != "rqAuth.MapSlice" || !fields[6].IsMap || fields[6].MapKeyType != "" {
		t.Fatalf("field G mismatch: %#v", fields[6])
	}
	if fields[7].Type != "time.Time" || fields[7].IsMap {
		t.Fatalf("field H mismatch: %#v", fields[7])
	}

	params, idx := unquoteAndSplit(`"/v1/:userId/:encodedId"`)
	if !reflect.DeepEqual(params, []string{"userId", "encodedId"}) {
		t.Fatalf("unquoteAndSplit params mismatch: %#v", params)
	}
	if idx["userId"] != 2 || idx["encodedId"] != 3 {
		t.Fatalf("unquoteAndSplit idx mismatch: %#v", idx)
	}

	embeddedParams, embeddedIdx := unquoteAndSplit(`"/v1/:from-:to/:filename.:extension/:id<int>/:optional?"`)
	if !reflect.DeepEqual(embeddedParams, []string{"from", "to", "filename", "extension", "id", "optional"}) {
		t.Fatalf("unquoteAndSplit Fiber embedded params mismatch: %#v", embeddedParams)
	}
	if embeddedIdx["from"] != 2 || embeddedIdx["to"] != 2 ||
		embeddedIdx["filename"] != 3 || embeddedIdx["extension"] != 3 ||
		embeddedIdx["id"] != 4 || embeddedIdx["optional"] != 5 {
		t.Fatalf("unquoteAndSplit Fiber embedded segment indexes mismatch: %#v", embeddedIdx)
	}

	if q("abc") != `"abc"` {
		t.Fatalf("q mismatch")
	}
	if lowerFirstLetter("") != "" || lowerFirstLetter("UserId") != "userId" {
		t.Fatalf("lowerFirstLetter mismatch")
	}
}

func TestWriteUrlAndGraphqlHelpers(t *testing.T) {
	buf := bytes.Buffer{}
	writeUrlSegmentToIn(&buf, []string{"userId", "encodedId", "slug"}, `ctx.Params(%s)`)
	out := buf.String()
	if !strings.Contains(out, `in.UserId = S.ToU(ctx.Params("userId"))`) {
		t.Fatalf("writeUrlSegmentToIn userId conversion missing:\n%s", out)
	}
	if !strings.Contains(out, `in.EncodedId = ctx.Params("encodedId")`) {
		t.Fatalf("writeUrlSegmentToIn encodedId conversion mismatch:\n%s", out)
	}
	if !strings.Contains(out, `in.Slug = ctx.Params("slug")`) {
		t.Fatalf("writeUrlSegmentToIn slug conversion mismatch:\n%s", out)
	}

	r := &RoutesArgs{ProjectName: "example/project", funcStatistics: map[string]*CallList{}}
	imports := M.SB{}
	types := M.SB{}

	sfIntID := StructField{Name: "CreatedBy", Type: "Int"}
	if got := r.graphqlType(&sfIntID, imports, types); got != "graphql.ID, // Int" {
		t.Fatalf("graphqlType Int/Id mismatch: %q", got)
	}
	for _, test := range []struct {
		name string
		typ  string
		want string
	}{
		{name: "Count", typ: "int", want: "graphql.Int"},
		{name: "Count8", typ: "int8", want: "graphql.Int"},
		{name: "Count16", typ: "int16", want: "graphql.Int"},
		{name: "Count32", typ: "int32", want: "graphql.Int"},
		{name: "Count64", typ: "int64", want: "graphql.Int"},
		{name: "CountU", typ: "uint", want: "graphql.Int"},
		{name: "CountU8", typ: "uint8", want: "graphql.Int"},
		{name: "CountU16", typ: "uint16", want: "graphql.Int"},
		{name: "CountU32", typ: "uint32", want: "graphql.Int"},
		{name: "CountU64", typ: "uint64", want: "graphql.Int"},
		{name: "ByteCount", typ: "byte", want: "graphql.Int"},
		{name: "RuneCount", typ: "rune", want: "graphql.Int"},
		{name: "Address", typ: "uintptr", want: "graphql.Int"},
		{name: "Ratio32", typ: "float32", want: "graphql.Float"},
		{name: "Ratio64", typ: "float64", want: "graphql.Float"},
		{name: "UserId", typ: "uint64", want: "graphql.ID"},
		{name: "CreatedBy", typ: "int32", want: "graphql.ID"},
	} {
		field := StructField{Name: test.name, Type: test.typ}
		if got := r.graphqlType(&field, imports, types); !strings.HasPrefix(got, test.want) {
			t.Errorf("graphqlType(%s %s) = %q, want prefix %q", test.name, test.typ, got, test.want)
		}
	}

	sfNumericMap := StructField{Name: "Counts", Type: "int64", MapKeyType: "string", IsMap: true}
	if got := r.graphqlType(&sfNumericMap, imports, types); !strings.HasPrefix(got, "graphql.String") {
		t.Errorf("graphqlType map should use Goose's string representation: %q", got)
	}
	sfNumericMapArray := StructField{Name: "CountGroups", Type: "int32", MapKeyType: "string", IsMap: true, IsArray: true}
	if got := r.graphqlType(&sfNumericMapArray, imports, types); !strings.HasPrefix(got, "graphql.NewList(graphql.String)") {
		t.Errorf("graphqlType map-of-arrays should use Goose's list-of-string representation: %q", got)
	}

	sfCustomArr := StructField{Name: "Users", Type: "rqAuth.User", IsArray: true}
	gotCustom := r.graphqlType(&sfCustomArr, imports, types)
	if gotCustom != "graphql.NewList(rqAuth.GraphqlTypeUser), //  []rqAuth.User" {
		t.Fatalf("graphqlType custom array mismatch: %q", gotCustom)
	}
	if !imports["example/project/model/mAuth/rqAuth"] {
		t.Fatalf("graphqlType should add model import: %#v", imports)
	}

	sfMapArray := StructField{Name: "TagGroups", Type: "string", MapKeyType: "string", IsArray: true, IsMap: true}
	if got := r.graphqlType(&sfMapArray, imports, types); !strings.HasPrefix(got, "graphql.NewList(graphql.String)") {
		t.Fatalf("graphqlType map-of-array should preserve Go's list schema: %q", got)
	}

	sfUnknown := StructField{Name: "Unknown", Type: "Whatever"}
	if got := r.graphqlType(&sfUnknown, imports, types); got != "graphql.String, // Whatever" {
		t.Fatalf("graphqlType unknown mismatch: %q", got)
	}
	if r.graphqlTypeComment(&StructField{Type: "int"}) != "int" {
		t.Fatalf("graphqlTypeComment scalar mismatch")
	}
	if r.graphqlTypeComment(&StructField{Type: "int", IsArray: true}) != " []int" {
		t.Fatalf("graphqlTypeComment array mismatch")
	}
	if r.graphqlTypeComment(&StructField{Type: "int", IsMap: true}) != " map[?]int" {
		t.Fatalf("graphqlTypeComment map mismatch")
	}

	r.IncStatisticsCalls("Login", &CallParam{FirstParam: "saAuth.LoginStat", CallCount: 3})
	if r.funcStatistics["Login"] == nil || r.funcStatistics["Login"].List["saAuth.LoginStat"] == nil {
		t.Fatalf("IncStatisticsCalls mismatch: %#v", r.funcStatistics)
	}
}

func TestGooseInputByteArrayType(t *testing.T) {
	for _, fieldType := range []string{"byte", "uint8"} {
		field, ok := gooseInputType(StructField{Name: "Payload", Type: fieldType, IsArray: true})
		if !ok {
			t.Fatalf("gooseInputType rejected []%s", fieldType)
		}
		if field.gooseType != "u8[>..]" || field.reader != "BytesArray" {
			t.Fatalf("gooseInputType([]%s) = type %q, reader %q; want byte-slice base64 input", fieldType, field.gooseType, field.reader)
		}
	}
	numeric, ok := gooseInputType(StructField{Name: "Values", Type: "uint16", IsArray: true})
	if !ok || numeric.gooseType != "u64[>..]" || numeric.reader != "UintArray" {
		t.Fatalf("gooseInputType([]uint16) = %#v, %v; want unsigned numeric array", numeric, ok)
	}
}

func TestGooseInputFloat32ArrayType(t *testing.T) {
	field, ok := gooseInputType(StructField{Name: "Ratios", Type: "float32", IsArray: true})
	if !ok {
		t.Fatal("gooseInputType rejected []float32")
	}
	if field.gooseType != "f32[>..]" || field.reader != "Float32Array" {
		t.Fatalf("gooseInputType([]float32) = type %q, reader %q; want f32 array binding", field.gooseType, field.reader)
	}
	field, ok = gooseInputType(StructField{Name: "Ratio", Type: "float32"})
	if !ok || field.gooseType != "f32" || field.reader != "Float32" {
		t.Fatalf("gooseInputType(float32) = %#v, %v; want f32 scalar binding", field, ok)
	}
	field, ok = gooseInputType(StructField{Name: "Ratios", Type: "float64", IsArray: true})
	if !ok || field.gooseType != "f64[>..]" || field.reader != "FloatArray" {
		t.Fatalf("gooseInputType([]float64) = %#v, %v; want f64 array binding", field, ok)
	}
}

func TestGooseInputStringArrayMapType(t *testing.T) {
	field, ok := gooseInputType(StructField{
		Name:       "Filters",
		Type:       "[]string",
		MapKeyType: "string",
		IsMap:      true,
	})
	if !ok {
		t.Fatal("gooseInputType rejected map[string][]string")
	}
	if field.gooseType != "W2::StringArrayMap" || field.reader != "StringArrayMap" || !field.isMap || !field.isStringArrayMap || !field.isResizable || !field.needsStorage {
		t.Fatalf("gooseInputType(map[string][]string) = %#v; want string-array map with request-owned storage", field)
	}

	bindings, err := gooseInputBindingsSource(&RoutesArgs{
		methodsPkgMap:       M.SS{"Echo": "dAuth"},
		methodsPathMap:      map[string]string{"Echo": "/echo"},
		methodsUrlMap:       map[string][]string{},
		inputFieldsByMethod: map[string][]StructField{"Echo": {{Name: "Filters", Type: "[]string", MapKeyType: "string", IsMap: true}}},
	}, []string{"Echo"}, "github.com/kokizzu/gotro/W2", "/api")
	if err != nil {
		t.Fatalf("map[string][]string Goose input source failed: %v", err)
	}
	if !strings.Contains(bindings, "Filters: W2::StringArrayMap") || !strings.Contains(bindings, "W2::RequestFieldStringArrayMap(storage, field_0, out.Filters)") {
		t.Fatalf("map[string][]string Goose input source is incomplete:\n%s", bindings)
	}

	nestedBindings, err := gooseInputBindingsSource(&RoutesArgs{
		methodsPkgMap:  M.SS{"Echo": "dAuth"},
		methodsPathMap: map[string]string{"Echo": "/echo"},
		methodsUrlMap:  map[string][]string{},
		inputFieldsByMethod: map[string][]StructField{
			"Echo": {{Name: "FilterOptions", Type: "rqAuth.FilterOptions"}},
		},
		models: &ModelArgs{fieldsByModel: map[string][]StructField{
			"rqAuth.FilterOptions": {{Name: "Filters", Type: "[]string", MapKeyType: "string", IsMap: true}},
		}},
	}, []string{"Echo"}, "github.com/kokizzu/gotro/W2", "/api")
	if err != nil {
		t.Fatalf("nested map[string][]string Goose input source failed: %v", err)
	}
	if !strings.Contains(nestedBindings, "Filters: W2::StringArrayMap") || !strings.Contains(nestedBindings, "W2::RequestModelStringArrayMap(node, model_field_0, out.Filters)") || !strings.Contains(nestedBindings, "if !map_ok_0 { return false; }") {
		t.Fatalf("nested map[string][]string Goose input source is incomplete:\n%s", nestedBindings)
	}
}

func TestGooseInputBindingsUseAnyForNestedMultiResizableModel(t *testing.T) {
	bindings, err := gooseInputBindingsSource(&RoutesArgs{
		methodsPkgMap:  M.SS{"EchoDynamic": "dAuth"},
		methodsPathMap: map[string]string{"EchoDynamic": "/echo-dynamic"},
		inputFieldsByMethod: map[string][]StructField{
			"EchoDynamic": {
				{Name: "Profile", Type: "rqAuth.User", Tags: `json:"profile"`},
				{Name: "Items", Type: "rqAuth.Label", IsArray: true, Tags: `json:"items"`},
			},
		},
		models: &ModelArgs{fieldsByModel: map[string][]StructField{
			"rqAuth.User": {
				{Name: "Name", Type: "string", Tags: `json:"name"`},
				{Name: "Preferences", Type: "rqAuth.Preferences", Tags: `json:"preferences"`},
			},
			"rqAuth.Preferences": {
				{Name: "Flags", Type: "bool", IsArray: true},
				{Name: "Metadata", Type: "string", MapKeyType: "string", IsMap: true},
			},
			"rqAuth.Label": {{Name: "Tags", Type: "string", IsArray: true}},
		}},
	}, []string{"EchoDynamic"}, "github.com/kokizzu/gotro/W2", "/api")
	if err != nil {
		t.Fatalf("nested Goose model with multiple collection paths should use the dynamic fallback: %v", err)
	}
	for _, want := range []string{
		"root struct EchoDynamicGooseInput",
		"fn BindEchoDynamicInput(",
		"Profile: EchoDynamicGooseModel_rqAuth_User",
		"Preferences: X::Any",
		"Items: X::Any = X::AnyInvalid()",
		"X::AnyFromJsonNode",
		"W2::RequestModelEachFieldObject(node, model_field_1)",
		"W2::RequestFieldJsonNode(storage, field_1)",
		"var nested_value_0 = copy(out.Profile)",
		"BindEchoDynamicGooseModel_rqAuth_UserPatch(nested_node_0, nested_value_0)",
		"out.Profile = copy(nested_value_0)",
	} {
		if !strings.Contains(bindings, want) {
			t.Fatalf("dynamic nested-model binding missing %q:\n%s", want, bindings)
		}
	}
	if !strings.Contains(bindings, "struct EchoDynamicGooseModel_rqAuth_User {") || strings.Contains(bindings, "struct EchoDynamicGooseModel_rqAuth_Preferences {") {
		t.Fatalf("dynamic fallback should keep representable parent models typed and omit the unsupported child:\n%s", bindings)
	}
}

func TestGooseInputBindingsUseAnyForRecursiveModelGraph(t *testing.T) {
	bindings, err := gooseInputBindingsSource(&RoutesArgs{
		methodsPkgMap:  M.SS{"Echo": "dAuth"},
		methodsPathMap: M.SS{"Echo": "/echo"},
		methodsUrlMap:  map[string][]string{},
		inputFieldsByMethod: map[string][]StructField{
			"Echo": {{Name: "Node", Type: "rqAuth.Node", Tags: `json:"node"`}},
		},
		models: &ModelArgs{fieldsByModel: map[string][]StructField{
			"rqAuth.Node": {
				{Name: "Value", Type: "string", Tags: `json:"value"`},
				{Name: "Child", Type: "rqAuth.Node", IsPointer: true, Tags: `json:"child"`},
			},
		}},
	}, []string{"Echo"}, "github.com/kokizzu/gotro/W2", "/api")
	if err != nil {
		t.Fatalf("recursive Goose model should use a dynamic binding fallback: %v", err)
	}
	for _, want := range []string{
		"root struct EchoGooseInput",
		"Node: EchoGooseModel_rqAuth_Node",
		"Child: X::Any",
		"X::AnyFromJsonNode",
		"W2::RequestModelEachFieldObject(node, model_field_1)",
	} {
		if !strings.Contains(bindings, want) {
			t.Errorf("recursive Goose model binding missing %q:\n%s", want, bindings)
		}
	}
}

func TestGenerateFiberCliApiDocsAndGraphql(t *testing.T) {
	tmp := t.TempDir()
	domainDir := filepath.Join(tmp, "domain")
	modelRqDir := filepath.Join(tmp, "model", "rqAuth")
	modelSaDir := filepath.Join(tmp, "model", "saAuth")
	svelteDir := filepath.Join(tmp, "svelte", "src", "pages")
	if err := os.MkdirAll(domainDir, 0755); err != nil {
		t.Fatalf("mkdir domain failed: %v", err)
	}
	if err := os.MkdirAll(modelRqDir, 0755); err != nil {
		t.Fatalf("mkdir model rq failed: %v", err)
	}
	if err := os.MkdirAll(modelSaDir, 0755); err != nil {
		t.Fatalf("mkdir model sa failed: %v", err)
	}
	if err := os.MkdirAll(svelteDir, 0755); err != nil {
		t.Fatalf("mkdir svelte failed: %v", err)
	}

	domainSrc := `package dAuth

const (
	Login_Url = "/login/:userId/:encodedId"
	Echo_Url = "/echo/:userId-:slug"
	ErrConst = "invalid"
)

type RequestCommon struct {
	RequestId uint64 ` + "`json:\"requestId,string\"`" + `
	Internal string ` + "`json:\"-\"`" + `
}

type ResponseCommon struct {
	StatusCode int ` + "`json:\"status\"`" + `
}

type LocalProfile struct {
	Nickname string ` + "`json:\"nickname,omitempty\"`" + `
}

type Login_In struct {
	RequestCommon
	UserId uint64
	Name string ` + "`json:\",string\"`" + `
	OptionalName *string ` + "`json:\"optionalName,omitempty\"`" + `
	OptionalAliases *[]string ` + "`json:\"optionalAliases\"`" + `
	LocalProfile LocalProfile ` + "`json:\"localProfile\"`" + `
	Password string ` + "`json:\"password\" graphql:\"-\"`" + `
	Profile rqAuth.User
	Metadata map[string]string ` + "`json:\"metadata\"`" + `
}

type Login_Out struct {
	ResponseCommon
	SessionToken string
	AccessToken string ` + "`json:\"accessToken\" graphql:\"-\"`" + `
	Ok bool
}

type Echo_In struct {
	RequestCommon
	UserId uint64 ` + "`json:\"userId,string\"`" + `
	Slug string ` + "`json:\"slug\"`" + `
	Count int64 ` + "`json:\"count\"`" + `
	Enabled bool ` + "`json:\"enabled\"`" + `
	Tags []string ` + "`json:\"tags\" query:\"tags\"`" + `
	Counts []int64 ` + "`json:\"counts\" query:\"counts\"`" + `
	Ratios []float64 ` + "`json:\"ratios\" query:\"ratios\"`" + `
	Flags []bool ` + "`json:\"flags\" query:\"flags\"`" + `
	Metadata map[string]string ` + "`json:\"metadata\" query:\"metadata\"`" + `
	Profile rqAuth.User ` + "`json:\"profile\"`" + `
	Profiles []rqAuth.User ` + "`json:\"profiles\"`" + `
	Preferences rqAuth.Preferences ` + "`json:\"preferences\"`" + `
	Labels rqAuth.Labels ` + "`json:\"labels\"`" + `
	Hierarchy rqAuth.Hierarchy ` + "`json:\"hierarchy\"`" + `
	Directory rqAuth.Directory ` + "`json:\"directory\"`" + `
	Stats rqAuth.Stats ` + "`json:\"stats\"`" + `
	Counters map[string]int8 ` + "`json:\"counters\"`" + `
	Weights map[string]float64 ` + "`json:\"weights\"`" + `
	ActiveByName map[string]bool ` + "`json:\"activeByName\"`" + `
	IDs []uint64 ` + "`json:\"ids\" query:\"ids\"`" + `
	Quotas map[string]uint32 ` + "`json:\"quotas\"`" + `
	Ratios32 map[string]float32 ` + "`json:\"ratios32\"`" + `
	Identifiers rqAuth.Identifiers ` + "`json:\"identifiers\"`" + `
	Payload []byte ` + "`json:\"payload\" form:\"payload\" query:\"payload\"`" + `
	Binary rqAuth.Binary ` + "`json:\"binary\"`" + `
	Ratios32Array []float32 ` + "`json:\"ratios32Array\" form:\"ratios32Array\" query:\"ratios32Array\"`" + `
	Float32Holder rqAuth.Float32Holder ` + "`json:\"float32Holder\"`" + `
	Ratio float32 ` + "`json:\"ratio\"`" + `
	Filters map[string][]string ` + "`json:\"filters\"`" + `
	FilterOptions rqAuth.FilterOptions ` + "`json:\"filterOptions\"`" + `
}

type Echo_Out struct {
	ResponseCommon
	Ok bool
	Count int64 ` + "`json:\"count\"`" + `
	User rqAuth.User ` + "`json:\"user\"`" + `
}

type Domain struct {}

func (d *Domain) mustLogin() {}
func (d *Domain) helper() {}

func (d *Domain) Login(in *Login_In) (out Login_Out) {
	d.mustLogin()
	d.helper()
	out.SetError(400, "bad")
	out.SetError(401, ErrConst)
	out.SetError(402, "bad" + ErrConst)
	rqAuth.NewFoo()
	wcAuth.NewBarMutator()
	metrics.Statistics(saAuth.LoginStat{})
	external.Call()
	out.SessionToken = "tok"
	return
}

func (d *Domain) Echo(in *Echo_In) (out Echo_Out) { return }
`
	if err := os.WriteFile(filepath.Join(domainDir, "login.go"), []byte(domainSrc), 0644); err != nil {
		t.Fatalf("write domain file failed: %v", err)
	}

	modelRqSrc := `package rqAuth
type User struct {
	Name string ` + "`json:\"name\"`" + `
	Age int64 ` + "`json:\"age\"`" + `
	Location Location ` + "`json:\"location\"`" + `
	Private HiddenProfile ` + "`json:\"private\" graphql:\"-\"`" + `
	Adapter string ` + "`json:\"adapter\"`" + `
	Hidden string ` + "`json:\"hidden\" graphql:\"-\"`" + `
}
type Location struct {
	City string ` + "`json:\"city\"`" + `
}
type HiddenProfile struct {
	Value string ` + "`json:\"value\"`" + `
}
type Preferences struct {
	Metadata map[string]string ` + "`json:\"metadata\"`" + `
}
type FilterOptions struct {
	Filters map[string][]string ` + "`json:\"filters\"`" + `
}
type Labels struct {
	Tags []string ` + "`json:\"tags\"`" + `
}
type Hierarchy struct {
	Locations []Location ` + "`json:\"locations\"`" + `
}
type Directory struct {
	Name string ` + "`json:\"name\"`" + `
	Hierarchy Hierarchy ` + "`json:\"hierarchy\"`" + `
}
type Stats struct {
	Counts map[string]uint64 ` + "`json:\"counts\"`" + `
}
type Identifiers struct {
	Values []uint16 ` + "`json:\"values\"`" + `
}
type Binary struct {
	Payload []byte ` + "`json:\"payload\"`" + `
}
type Float32Holder struct {
	Ratio float32 ` + "`json:\"ratio\"`" + `
	Values []float32 ` + "`json:\"values\"`" + `
}
`
	if err := os.WriteFile(filepath.Join(modelRqDir, "user.go"), []byte(modelRqSrc), 0644); err != nil {
		t.Fatalf("write model rq file failed: %v", err)
	}
	modelSaSrc := `package saAuth
type LoginStat struct {
	Count int64
}
`
	if err := os.WriteFile(filepath.Join(modelSaDir, "stat.go"), []byte(modelSaSrc), 0644); err != nil {
		t.Fatalf("write model sa file failed: %v", err)
	}

	wd, err := os.Getwd()
	if err != nil {
		t.Fatalf("Getwd failed: %v", err)
	}
	defer func() {
		_ = os.Chdir(wd)
	}()
	if err := os.Chdir(domainDir); err != nil {
		t.Fatalf("Chdir failed: %v", err)
	}

	cfg := &GeneratorConfig{
		ProjectName:  "example/project",
		GenGraphQl:   true,
		ThirdParties: []string{"external"},
	}
	GenerateFiberAndCli(cfg)
	GenerateApiDocs(cfg)
	GenerateApiClient(cfg)

	webRoutesPath := filepath.Join(tmp, "main_restApi_routes.GEN.go")
	webGraphqlPath := filepath.Join(tmp, "main_restApi_graphql.GEN.go")
	cliArgsPath := filepath.Join(tmp, "main_cli_args.GEN.go")
	apiDocsPath := filepath.Join(tmp, "svelte", "src", "pages", "api.js")

	webRoutes, err := os.ReadFile(webRoutesPath)
	if err != nil {
		t.Fatalf("read web routes failed: %v", err)
	}
	webRoutesStr := string(webRoutes)
	if !strings.Contains(webRoutesStr, `return webApiInitRoutesWithDomain(app, domain.NewDomain())`) ||
		!strings.Contains(webRoutesStr, `func webApiInitRoutesWithDomain(app *fiber.App, vdomain *domain.Domain) *domain.Domain`) ||
		!strings.Contains(webRoutesStr, `in.UserId = S.ToU(ctx.Params("userId"))`) ||
		!strings.Contains(webRoutesStr, `in.EncodedId = ctx.Params("encodedId")`) ||
		!strings.Contains(webRoutesStr, `in.Slug = ctx.Params("slug")`) {
		t.Fatalf("web routes content mismatch:\n%s", webRoutesStr)
	}

	cliArgs, err := os.ReadFile(cliArgsPath)
	if err != nil {
		t.Fatalf("read cli args failed: %v", err)
	}
	cliArgsStr := string(cliArgs)
	if !strings.Contains(cliArgsStr, `cliSegmentFromIdx(args[0],patterns[pattern]["userId"])`) {
		t.Fatalf("cli args content mismatch:\n%s", cliArgsStr)
	}
	if !strings.Contains(cliArgsStr, `cliSegmentFromIdx(args[0],patterns[pattern]["slug"])`) {
		t.Fatalf("CLI args did not map the embedded Fiber parameter:\n%s", cliArgsStr)
	}

	apiDocs, err := os.ReadFile(apiDocsPath)
	if err != nil {
		t.Fatalf("read api docs failed: %v", err)
	}
	apiDocsStr := string(apiDocs)
	if !strings.Contains(apiDocsStr, `Login:`) ||
		!strings.Contains(apiDocsStr, `"Auth.Foo"`) ||
		!strings.Contains(apiDocsStr, `"Auth.Bar"`) ||
		!strings.Contains(apiDocsStr, `"Auth.LoginStat"`) ||
		!strings.Contains(apiDocsStr, `"external"`) ||
		!strings.Contains(apiDocsStr, `[400, "bad"]`) {
		t.Fatalf("api docs content mismatch:\n%s", apiDocsStr)
	}

	apiClientPath := filepath.Join(tmp, "svelte", "api-client.js")
	apiClient, err := os.ReadFile(apiClientPath)
	if err != nil {
		t.Fatalf("read generated API client failed: %v", err)
	}
	apiClientStr := string(apiClient)
	for _, want := range []string{
		`export const API_ROUTES = Object.freeze({`,
		`"Login": "/login/:userId/:encodedId"`,
		`"Echo": "/echo/:userId-:slug"`,
		`export function createApiClient`,
		`credentials: "same-origin"`,
		`parseLosslessJSON`,
		`stringifyApiInput`,
	} {
		if !strings.Contains(apiClientStr, want) {
			t.Fatalf("generated API client missing %q:\n%s", want, apiClientStr)
		}
	}

	apiClientTypesPath := filepath.Join(tmp, "svelte", "api-client.d.ts")
	apiClientTypes, err := os.ReadFile(apiClientTypesPath)
	if err != nil {
		t.Fatalf("read generated API client declarations failed: %v", err)
	}
	apiClientTypesStr := string(apiClientTypes)
	for _, want := range []string{
		`export interface ApiLoginInput`,
		`userId: ApiIntegerInput;`,
		`encodedId: string | number | bigint;`,
		`requestId?: string;`,
		`export interface ApiEchoInput`,
		`userId: string;`,
		`counts?: ApiIntegerInput[];`,
		`profile?: ApiModel_rqAuth_UserInput;`,
		`localProfile?: ApiDomain_LocalProfileInput;`,
		`optionalName?: string | null;`,
		`optionalAliases?: string[] | null;`,
		`export interface ApiDomain_LocalProfileInput`,
		`nickname?: string;`,
		`export interface ApiEchoOutput`,
		`status: ApiInteger;`,
		`count: ApiInteger;`,
		`user: ApiModel_rqAuth_User;`,
		`export interface ApiModel_rqAuth_UserInput`,
		`age?: ApiIntegerInput;`,
		`export interface ApiClient`,
		`Login(input: ApiLoginInput, requestOptions?: ApiRequestOptions): Promise<ApiLoginOutput>;`,
	} {
		if !strings.Contains(apiClientTypesStr, want) {
			t.Fatalf("generated API client declarations missing %q:\n%s", want, apiClientTypesStr)
		}
	}

	webGraphql, err := os.ReadFile(webGraphqlPath)
	if err != nil {
		t.Fatalf("read graphql failed: %v", err)
	}
	webGraphqlStr := string(webGraphql)
	for _, want := range []string{
		"`github.com/gql-go/graphql`", `graphqlTypeLoginOut`, "`Login`: &graphql.Field",
		"`example/project/model/mAuth/rqAuth`", "`profile`: &graphql.ArgumentConfig{\n\t\t\t\t\t\tType: graphqlInputType_rqAuth_User",
		`var graphqlInputType_rqAuth_User = graphql.NewInputObject(graphql.InputObjectConfig{`, "Name: `rqAuth_UserInput`",
		"`location`: &graphql.InputObjectFieldConfig{", "Type: graphqlInputType_rqAuth_Location, // Location",
		"`age`: &graphql.InputObjectFieldConfig{", "Type: graphql.Int, // int64",
	} {
		if !strings.Contains(webGraphqlStr, want) {
			t.Errorf("generated GraphQL source missing %q", want)
		}
	}
	for _, forbidden := range []string{
		"`password`: &graphql.ArgumentConfig", "`accessToken`: &graphql.Field",
		"`adapter`: &graphql.InputObjectFieldConfig", "`hidden`: &graphql.InputObjectFieldConfig",
		`var graphqlInputType_rqAuth_HiddenProfile = graphql.NewInputObject`,
	} {
		if strings.Contains(webGraphqlStr, forbidden) {
			t.Errorf("generated GraphQL source unexpectedly contains %q", forbidden)
		}
	}
	if t.Failed() {
		t.Fatalf("graphql content mismatch:\n%s", webGraphqlStr)
	}
	if _, err := parser.ParseFile(token.NewFileSet(), webGraphqlPath, webGraphql, parser.AllErrors); err != nil {
		t.Fatalf("generated GraphQL Go source has invalid syntax: %v\n%s", err, webGraphqlStr)
	}

	gooseSourcePath := filepath.Join(tmp, "w2_codegen.goose")
	graphqlResolversPath := filepath.Join(tmp, "main_graphql_resolvers.GEN.go")
	err = GenerateGooseConfigSource(cfg, GooseSourceOptions{
		GooseImportPath:      "github.com/kokizzu/gotro/W2",
		ApiPrefix:            "/api",
		Port:                 8080,
		UpdatedAt:            1700000000,
		HandlerNames:         map[string]string{"Login": "loginHandler"},
		UploadFields:         map[string]string{"Login": "rawFile"},
		WebRoutesPath:        "main_routes.goose",
		CliArgsPath:          "cli_args.goose",
		ApiDocsPath:          "api.js",
		ApiClientPath:        "api-client.js",
		ApiClientTypesPath:   "api-client.d.ts",
		GraphqlSDLPath:       "api.graphqls",
		GraphqlResolversPath: graphqlResolversPath,
		InputBindingsPath:    "main_input_bindings.GEN.goose",
		InputBindingMethods:  []string{"Echo"},
	}, gooseSourcePath)
	if err != nil {
		t.Fatalf("GenerateGooseConfigSource failed: %v", err)
	}
	graphqlResolvers, err := os.ReadFile(graphqlResolversPath)
	if err != nil {
		t.Fatalf("read generated GraphQL resolvers failed: %v", err)
	}
	graphqlResolversText := string(graphqlResolvers)
	for _, want := range []string{
		`func NewGooseGraphqlResolvers(baseURL string, client *http.Client, headers W2.GooseGraphqlHeaderProvider)`,
		`ApiPrefix: "/api"`,
		`{Name: "Login", Path: "/login/:userId/:encodedId"}`,
		`{Name: "Echo", Path: "/echo/:userId-:slug"}`,
	} {
		if !strings.Contains(graphqlResolversText, want) {
			t.Fatalf("generated GraphQL resolvers missing %q:\n%s", want, graphqlResolversText)
		}
	}
	if _, err := parser.ParseFile(token.NewFileSet(), graphqlResolversPath, graphqlResolvers, parser.AllErrors); err != nil {
		t.Fatalf("generated GraphQL resolver source is invalid Go: %v\n%s", err, graphqlResolversText)
	}
	gooseSource, err := os.ReadFile(gooseSourcePath)
	if err != nil {
		t.Fatalf("read Goose config source failed: %v", err)
	}
	gooseText := string(gooseSource)
	for _, want := range []string{
		`import hash from "github.com/kaitk/goose-hash@v0.0.4";`,
		`import A from "github.com/kokizzu/gotro/A";`,
		`import B from "github.com/kokizzu/gotro/B";`,
		`import W2 from "github.com/kokizzu/gotro/W2";`,
		`GooseImportPath: "github.com/kokizzu/gotro/W2"`,
		`Name: "Login", Method: "*", Path: "/login/:userId/:encodedId", Handler: "loginHandler", UploadField: "rawFile"`,
		`Name: "Echo", Method: "*", Path: "/echo/:userId-:slug", Handler: "handleEcho", UploadField: ""`,
		`Name: "Profile", Type: "rqAuth.User"`,
		`Name: "Metadata", Type: "string", MapKeyType: "string"`,
		`"Auth.Foo"`, `"Auth.Bar"`, `"Auth.LoginStat"`, `"external"`,
		`W2::GenerateGooseHttpAndCli(config, "main_routes.goose", "cli_args.goose")`,
		`W2::GenerateApiDocs(config, "api.js")`,
		`W2::GenerateApiClient(config, "api-client.js", "api-client.d.ts")`,
		`Name: "OptionalName", Type: "string"`,
		`Name: "OptionalAliases", Type: "[]string"`,
		`IsPointer: true`,
		`ApiClientInputFields: route_0_api_client_input`,
		`ApiClientOutputFields: route_0_api_client_output`,
		`api_client_models.push(W2::ModelSpec { Name: "LocalProfile", Fields: api_client_model_`,
		`ApiClientModels: api_client_models`,
		`W2::GenerateGraphqlSDL(config, "api.graphqls")`,
	} {
		if !strings.Contains(gooseText, want) {
			t.Fatalf("Goose config source missing %q:\n%s", want, gooseText)
		}
	}
	if err := GenerateGooseConfigSource(cfg, GooseSourceOptions{
		UploadFields: map[string]string{"Missing": "rawFile"},
	}, filepath.Join(tmp, "unknown_upload_route.goose")); err == nil {
		t.Fatal("GenerateGooseConfigSource accepted an upload mapping for an unknown route")
	}
	if err := GenerateGooseConfigSource(cfg, GooseSourceOptions{
		UploadFields: map[string]string{"Login": ""},
	}, filepath.Join(tmp, "empty_upload_field.goose")); err == nil {
		t.Fatal("GenerateGooseConfigSource accepted an empty upload field")
	}
	passwordTagPreserved := false
	for _, line := range strings.Split(gooseText, "\n") {
		if strings.Contains(line, `Name: "Password"`) && strings.Contains(line, "graphql") {
			passwordTagPreserved = true
			break
		}
	}
	if !passwordTagPreserved {
		t.Fatalf("Goose source did not preserve the password field's GraphQL exclusion tag:\n%s", gooseText)
	}
	inputBindingsPath := filepath.Join(domainDir, "main_input_bindings.GEN.goose")
	inputBindings, err := os.ReadFile(inputBindingsPath)
	if err != nil {
		t.Fatalf("read Goose input bindings failed: %v", err)
	}
	inputBindingsText := string(inputBindings)
	for _, want := range []string{
		`import http from "github.com/kaitk/goose-http@v0.5.10";`,
		`import X from "github.com/kokizzu/gotro/X";`,
		`root struct EchoGooseInput`,
		`UserId: u64`,
		`fn BindEchoInput(req: const http::Request&, body: const u8[:], out: EchoGooseInput&, storage: W2::ParsedRequestInput&)`,
		`W2::RequestFieldPresent(req, storage, field_0)`,
		`W2::RouteParamU64(req, "*", "/api/echo/:userId-:slug", "userId")`,
		`out.Slug = W2::RouteParam(req, "*", "/api/echo/:userId-:slug", "slug")`,
		`out.Slug = copy(value_1)`,
		`Tags: A::StringList = A::NewStringList()`,
		`Counts: i64[>..] = []`,
		`Ratios: f64[>..] = []`,
		`Flags: bool[>..] = []`,
		`Payload: u8[>..] = []`,
		`Binary: EchoGooseModel_rqAuth_Binary`,
		`Metadata: dictionary<const u8[:], const u8[:]>`,
		`W2::RequestFieldStringArrayInput(req, storage, field_4, out.Tags)`,
		`W2::RequestFieldIntArrayInput(req, storage, field_5, values_5)`,
		`W2::RequestFieldFloatArrayInput(req, storage, field_6, values_6)`,
		`W2::RequestFieldBoolArrayInput(req, storage, field_7, values_7)`,
		`W2::RequestFieldBytesArrayInput(req, storage, field_23, values_23)`,
		`out.Payload = copy(values_23)`,
		`Ratios32Array: f32[>..] = []`,
		`Ratio: f32`,
		`W2::RequestFieldFloat32(req, storage, field_27)`,
		`W2::RequestFieldFloat32ArrayInput(req, storage, field_25, values_25)`,
		`out.Ratios32Array = copy(values_25)`,
		`W2::RequestModelBytesArray(node, model_field_0, out.Payload)`,
		`struct EchoGooseModel_rqAuth_Binary`,
		`W2::RequestFieldStringMap(storage, field_8, out.Metadata)`,
		`W2::RequestFieldIntMap(storage, field_16, out.Counters)`,
		`W2::RequestFieldFloatMap(storage, field_17, out.Weights)`,
		`W2::RequestFieldBoolMap(storage, field_18, out.ActiveByName)`,
		`IDs: u64[>..] = []`,
		`W2::RequestFieldUintArrayInput(req, storage, field_19, values_19)`,
		`Quotas: dictionary<const u8[:], u64>`,
		`W2::RequestFieldUintMap(storage, field_20, out.Quotas)`,
		`Ratios32: dictionary<const u8[:], f32>`,
		`W2::RequestFieldFloat32Map(storage, field_21, out.Ratios32)`,
		`Identifiers: EchoGooseModel_rqAuth_Identifiers`,
		`struct EchoGooseModel_rqAuth_Identifiers`,
		`Values: u64[>..]`,
		`W2::RequestModelUintArray(node, model_field_0, out.Values)`,
		`Float32Holder: EchoGooseModel_rqAuth_Float32Holder`,
		`W2::RequestModelFloat32(node, model_field_0)`,
		`Values: f32[>..]`,
		`W2::RequestModelFloat32Array(node, model_field_1, out.Values)`,
		`struct EchoGooseModel_rqAuth_FilterOptions`,
		`Filters: W2::StringArrayMap`,
		`W2::RequestModelStringArrayMap(node, model_field_0, out.Filters)`,
		`Counters: dictionary<const u8[:], i64>`,
		`Name: "Counters", Type: "int8", MapKeyType: "string"`,
		`Weights: dictionary<const u8[:], f64>`,
		`ActiveByName: dictionary<const u8[:], bool>`,
		`IDs: u64[>..] = []`,
		`W2::RequestFieldUintArrayInput(req, storage, field_19, values_19)`,
		`out.IDs = copy(values_19)`,
		`Quotas: dictionary<const u8[:], u64>`,
		`W2::RequestFieldUintMap(storage, field_20, out.Quotas)`,
		`Ratios32: dictionary<const u8[:], f32>`,
		`W2::RequestFieldFloat32Map(storage, field_21, out.Ratios32)`,
		`Profiles: EchoGooseModel_rqAuth_User[>..] = []`,
		`W2::RequestFieldEachModel(storage, field_10)`,
		`BindEchoGooseModel_rqAuth_User(item_node_10, item_10)`,
		`out.Profiles.push(item_10)`,
		`out.Profiles = []; return false;`,
		`struct EchoGooseModel_rqAuth_User`,
		`struct EchoGooseModel_rqAuth_Location`,
		`struct EchoGooseModel_rqAuth_Preferences`,
		`struct EchoGooseModel_rqAuth_Labels`,
		`struct EchoGooseModel_rqAuth_Hierarchy`,
		`struct EchoGooseModel_rqAuth_Directory`,
		`struct EchoGooseModel_rqAuth_Stats`,
		`Name: const u8[:]`,
		`Tags: const u8[:][>..]`,
		`Metadata: dictionary<const u8[:], const u8[:]>`,
		`fn BindEchoGooseModel_rqAuth_User(node: json::Node?`,
		`fn BindEchoGooseModel_rqAuth_UserPatch(node: json::Node?`,
		`fn BindEchoGooseModel_rqAuth_Location(node: json::Node?`,
		`W2::RequestModelEachFieldObject(node, model_field_2)`,
		`BindEchoGooseModel_rqAuth_LocationPatch(nested_node_2, out.Location)`,
		`W2::RequestModelEachFieldValue(node, model_field_0)`,
		`W2::RequestModelStringMapValue(map_node_0, out.Metadata)`,
		`W2::RequestModelUintMapValue(map_node_0, model_field_0, out.Counts)`,
		`W2::RequestModelStringArray(node, model_field_0, out.Tags)`,
		`W2::RequestModelEachModel(node, model_field_0)`,
		`BindEchoGooseModel_rqAuth_Location(item_node_0, item_0)`,
		`BindEchoGooseModel_rqAuth_PreferencesPatch(nested_node_11, nested_value_11)`,
		`out.Preferences = copy(nested_value_11)`,
		`BindEchoGooseModel_rqAuth_LabelsPatch(nested_node_12, nested_value_12)`,
		`out.Labels = copy(nested_value_12)`,
		`BindEchoGooseModel_rqAuth_HierarchyPatch(nested_node_13, nested_value_13)`,
		`out.Hierarchy = copy(nested_value_13)`,
		`BindEchoGooseModel_rqAuth_DirectoryPatch(nested_node_14, nested_value_14)`,
		`out.Directory = copy(nested_value_14)`,
		`W2::RequestModelStringView(node, model_field_0)`,
		`W2::RequestModelFieldIsNull(node, model_field_0)`,
		`match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }`,
		`out.Profile = EchoGooseModel_rqAuth_User { .. }`,
		`W2::RequestFieldEachFieldObject(storage, field_9)`,
		`BindEchoGooseModel_rqAuth_UserPatch(nested_node_9, out.Profile)`,
	} {
		if !strings.Contains(inputBindingsText, want) {
			t.Fatalf("Goose input bindings missing %q:\n%s", want, inputBindingsText)
		}
	}
	directoryStruct := strings.Index(inputBindingsText, "struct EchoGooseModel_rqAuth_Directory {")
	if directoryStruct < 0 {
		t.Fatalf("Goose input bindings missing directory model struct:\n%s", inputBindingsText)
	}
	directoryBodyEnd := strings.Index(inputBindingsText[directoryStruct:], "}\n")
	if directoryBodyEnd < 0 {
		t.Fatalf("Goose input bindings have an unterminated directory model struct:\n%s", inputBindingsText[directoryStruct:])
	}
	directoryBody := inputBindingsText[directoryStruct : directoryStruct+directoryBodyEnd]
	nameIndex := strings.Index(directoryBody, "Name: const u8[:]")
	hierarchyIndex := strings.Index(directoryBody, "Hierarchy: EchoGooseModel_rqAuth_Hierarchy")
	if nameIndex < 0 || hierarchyIndex < 0 || nameIndex > hierarchyIndex {
		t.Fatalf("resizable nested model field should be emitted last:\n%s", directoryBody)
	}
	scalarBindings, err := gooseInputBindingsSource(&RoutesArgs{
		methodsPkgMap:       M.SS{"Echo": "dAuth"},
		methodsPathMap:      map[string]string{"Echo": "/echo"},
		methodsUrlMap:       map[string][]string{},
		inputFieldsByMethod: map[string][]StructField{"Echo": {{Name: "Count", Type: "int64"}}},
	}, []string{"Echo"}, "github.com/kokizzu/gotro/W2", "/api")
	if err != nil {
		t.Fatalf("scalar Goose input generation failed: %v", err)
	}
	if !strings.Contains(scalarBindings, "fn BindEchoInput(req: const http::Request&, body: const u8[:], out: EchoGooseInput&) -> bool") || strings.Contains(scalarBindings, "storage: W2::ParsedRequestInput&") {
		t.Fatalf("scalar-only Goose input binder should keep its storage-free signature:\n%s", scalarBindings)
	}
	arrayBindings, err := gooseInputBindingsSource(&RoutesArgs{
		methodsPkgMap:       M.SS{"Echo": "dAuth"},
		methodsPathMap:      map[string]string{"Echo": "/echo/:userId/:slug"},
		methodsUrlMap:       map[string][]string{"Echo": {"userId", "slug"}},
		inputFieldsByMethod: map[string][]StructField{"Echo": {{Name: "Profile", Type: "rqAuth.User"}}},
	}, []string{"Echo"}, "github.com/kokizzu/gotro/W2", "/api")
	if err == nil || !strings.Contains(err.Error(), "Echo field Profile") {
		t.Fatalf("unsupported Goose input field should fail with route context, got %v", err)
	}
	_, err = gooseInputBindingsSource(&RoutesArgs{
		methodsPkgMap:       M.SS{"Echo": "dAuth"},
		methodsPathMap:      map[string]string{"Echo": "/echo"},
		methodsUrlMap:       map[string][]string{},
		inputFieldsByMethod: map[string][]StructField{"Echo": {{Name: "Metadata", Type: "string", MapKeyType: "int", IsMap: true}}},
	}, []string{"Echo"}, "github.com/kokizzu/gotro/W2", "/api")
	if err == nil || !strings.Contains(err.Error(), "Echo field Metadata") {
		t.Fatalf("unsupported Goose map key should fail with route context, got %v", err)
	}
	_, err = gooseInputBindingsSource(&RoutesArgs{
		methodsPkgMap:       M.SS{"Echo": "dAuth"},
		methodsPathMap:      map[string]string{"Echo": "/echo"},
		methodsUrlMap:       map[string][]string{},
		inputFieldsByMethod: map[string][]StructField{"Echo": {{Name: "Profile", Type: "rqAuth.User"}}},
		models: &ModelArgs{fieldsByModel: map[string][]StructField{
			"rqAuth.User": {{Name: "Metadata", Type: "string", MapKeyType: "int", IsMap: true}},
		}},
	}, []string{"Echo"}, "github.com/kokizzu/gotro/W2", "/api")
	if err == nil || !strings.Contains(err.Error(), "nested model rqAuth.User field Metadata") {
		t.Fatalf("unsupported nested Goose map should fail with model and field context, got %v", err)
	}
	arrayBindings, err = gooseInputBindingsSource(&RoutesArgs{
		methodsPkgMap:       M.SS{"Echo": "dAuth"},
		methodsPathMap:      map[string]string{"Echo": "/echo"},
		methodsUrlMap:       map[string][]string{},
		inputFieldsByMethod: map[string][]StructField{"Echo": {{Name: "Profiles", Type: "rqAuth.User", IsArray: true}}},
		models: &ModelArgs{fieldsByModel: map[string][]StructField{
			"rqAuth.User": {{Name: "Tags", Type: "string", IsArray: true}},
		}},
	}, []string{"Echo"}, "github.com/kokizzu/gotro/W2", "/api")
	if err != nil || !strings.Contains(arrayBindings, "Profiles: X::Any") || !strings.Contains(arrayBindings, "X::AnyFromJsonNode") {
		t.Fatalf("Goose model arrays with resizable elements should use the dynamic fallback, got err=%v:\n%s", err, arrayBindings)
	}
	nestedArrayBindings, err := gooseInputBindingsSource(&RoutesArgs{
		methodsPkgMap:       M.SS{"Echo": "dAuth"},
		methodsPathMap:      map[string]string{"Echo": "/echo"},
		methodsUrlMap:       map[string][]string{},
		inputFieldsByMethod: map[string][]StructField{"Echo": {{Name: "Profile", Type: "rqAuth.User"}}},
		models: &ModelArgs{fieldsByModel: map[string][]StructField{
			"rqAuth.User":  {{Name: "Children", Type: "rqAuth.Child", IsArray: true}},
			"rqAuth.Child": {{Name: "Tags", Type: "string", IsArray: true}},
		}},
	}, []string{"Echo"}, "github.com/kokizzu/gotro/W2", "/api")
	if err != nil || !strings.Contains(nestedArrayBindings, "Children: X::Any") || !strings.Contains(nestedArrayBindings, "X::AnyFromJsonNode") {
		t.Fatalf("nested Goose arrays with resizable elements should use the dynamic fallback, got err=%v:\n%s", err, nestedArrayBindings)
	}
	multiResizableBindings, err := gooseInputBindingsSource(&RoutesArgs{
		methodsPkgMap:       M.SS{"Echo": "dAuth"},
		methodsPathMap:      map[string]string{"Echo": "/echo"},
		methodsUrlMap:       map[string][]string{},
		inputFieldsByMethod: map[string][]StructField{"Echo": {{Name: "Profile", Type: "rqAuth.User"}}},
		models: &ModelArgs{fieldsByModel: map[string][]StructField{
			"rqAuth.User": {
				{Name: "Tags", Type: "string", IsArray: true},
				{Name: "Metadata", Type: "string", MapKeyType: "string", IsMap: true},
			},
		}},
	}, []string{"Echo"}, "github.com/kokizzu/gotro/W2", "/api")
	if err != nil || !strings.Contains(multiResizableBindings, "Profile: X::Any") || !strings.Contains(multiResizableBindings, "X::AnyFromJsonNode") {
		t.Fatalf("nested Goose model with multiple resizable fields should use the dynamic fallback, got err=%v:\n%s", err, multiResizableBindings)
	}
}
