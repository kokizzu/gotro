package M

import (
	"bytes"
	"encoding/json"
	"fmt"
	"os"
	"reflect"
	"strings"
	"testing"
	"time"
)

func gooseMapperGeneratedSourceEqual(generated string, fixture []byte) bool {
	return gooseMapperNormalizeGeneratedSource(generated) == gooseMapperNormalizeGeneratedSource(string(fixture))
}

func gooseMapperNormalizeGeneratedSource(source string) string {
	lines := strings.Split(source, "\n")
	inStruct := false
	for index, line := range lines {
		trimmed := strings.TrimSpace(line)
		if strings.HasPrefix(trimmed, "struct ") || strings.HasPrefix(trimmed, "root struct ") {
			inStruct = true
			continue
		}
		if inStruct && trimmed == "}" {
			inStruct = false
			continue
		}
		if !inStruct {
			continue
		}
		colon := strings.IndexByte(line, ':')
		if colon < 0 {
			continue
		}
		indent := line[:len(line)-len(strings.TrimLeft(line, " \t"))]
		right := strings.TrimSpace(line[colon+1:])
		if equals := strings.IndexByte(right, '='); equals >= 0 {
			right = strings.TrimSpace(right[:equals]) + " = " + strings.TrimSpace(right[equals+1:])
		}
		lines[index] = indent + strings.TrimSpace(line[:colon]) + ": " + right
	}
	return strings.Join(lines, "\n")
}

func gooseMapperFixtureSource() []byte {
	return []byte("package example\n" +
		"type Details struct {\n" +
		"Code string `json:\"code\"`\n" +
		"}\n" +
		"type Preferences struct {\n" +
		"Locale string `json:\"locale\"`\n" +
		"}\n" +
		"type Account struct {\n" +
		"Details `json:\"details\"`\n" +
		"*Preferences `json:\"preferences,omitempty\"`\n" +
		"ID uint64 `json:\"id\"`\n" +
		"Small int8 `json:\"small,omitempty\"`\n" +
		"Active bool `json:\"active,omitempty\"`\n" +
		"Score float32 `json:\"score,omitempty\"`\n" +
		"Name string `json:\"displayName,omitempty\"`\n" +
		"Greek string `json:\"Σ\"`\n" +
		"Data []byte `json:\"data,omitempty\"`\n" +
		"Labels map[int16]string `json:\"labels,omitempty\"`\n" +
		"Flags map[uint8]bool `json:\"flags\"`\n" +
		"WideSigned map[int64]string `json:\"wideSigned\"`\n" +
		"WideUnsigned map[uint64]string `json:\"wideUnsigned\"`\n" +
		"Nested map[int16]map[uint8]string `json:\"nested\"`\n" +
		"StringNested map[string]map[uint8]string `json:\"stringNested\"`\n" +
		"OptionalCount **int32 `json:\"optionalCount\"`\n" +
		"private string\n" +
		"Omitted string `json:\"-\"`\n" +
		"}\n")
}

func gooseMapperStringOptionFixtureSource() []byte {
	return []byte("package example\n" +
		"import \"encoding/json\"\n" +
		"type StringOptions struct {\n" +
		"Flag bool `json:\",string\"`; Signed int64 `json:\",string\"`; Unsigned uint64 `json:\",string\"`; Ratio float32 `json:\",string\"`; WideRatio float64 `json:\",string\"`; Text string `json:\",string\"`; Number json.Number `json:\",string\"`; Optional *int32 `json:\",string\"`; Omit int32 `json:\"omit,string,omitempty\"`; Values []int `json:\",string\"`\n" +
		"}\n")
}

func gooseMapperOmitZeroFixtureSource() []byte {
	return []byte("package example\n" +
		"import \"encoding/json\"\n" +
		"import \"time\"\n" +
		"type NamedCount int64\n" +
		"type NamedLabels map[string]int\n" +
		"type NamedFlags [2]bool\n" +
		"type OmitZeroChild struct { Value int }\n" +
		"type OmitZeroOptions struct {\n" +
		"Flag bool `json:\",omitzero\"`; Count int64 `json:\",omitzero\"`; Unsigned uint64 `json:\",omitzero\"`; Ratio float64 `json:\",omitzero\"`; SmallRatio float32 `json:\",omitzero\"`; Name string `json:\",omitzero\"`; Number json.Number `json:\",omitzero\"`; Optional *int32 `json:\",omitzero\"`; OptionalChain **int32 `json:\",omitempty\"`; ZeroChain ***int32 `json:\",omitzero\"`; BothChain **int32 `json:\",omitempty,omitzero\"`;\n" +
		"Moment time.Time `json:\",omitzero\"`; Labels map[string]int `json:\",omitzero\"`; Both map[string]int `json:\",omitempty,omitzero\"`; NamedCount NamedCount `json:\",omitzero\"`; NamedLabels NamedLabels `json:\",omitzero\"`; Flags [2]bool `json:\",omitzero\"`; Counts [3]int64 `json:\",omitzero\"`; Unsigneds [2]uint64 `json:\",omitzero\"`; Ratios [2]float32 `json:\",omitzero\"`; Instants [2]time.Time `json:\",omitzero\"`; Named NamedFlags `json:\",omitzero\"`; Names [2]string `json:\",omitzero\"`; NumberPair [2]json.Number `json:\",omitzero\"`; Empty [0]string `json:\",omitzero\"`;\n" +
		"PlainInts []int; Ints []int `json:\",omitzero\"`; Texts []string `json:\",omitzero\"`; Numbers []json.Number `json:\",omitzero\"`; Bytes []byte `json:\",omitzero\"`; BothInts []int `json:\",omitempty,omitzero\"`; OptionalInts *[]int `json:\",omitzero\"`; PlainChildren []OmitZeroChild; Children []OmitZeroChild `json:\",omitzero\"`; Rows []map[string]int `json:\",omitzero\"`; RowsBoth []map[string]int `json:\",omitempty,omitzero\"`\n" +
		"}\n")
}

func gooseMapperOmitZeroStructFixtureSource() []byte {
	return []byte("package example\n" +
		"type Leaf struct { Name string }\n" +
		"type Child struct { Count int; Fixed [2]int; Optional *int; Nested Leaf }\n" +
		"type MapChild struct { Value int; Labels map[string]int }\n" +
		"type SliceChild struct { Value int; Items []int }\n" +
		"type Wanted struct { Child Child `json:\",omitzero\"`; MapChild MapChild `json:\",omitzero\"`; SliceChild SliceChild `json:\",omitzero\"` }\n")
}

func gooseMapperOmitZeroArrayFixtureSource() []byte {
	return []byte("package example\n" +
		"import \"encoding/json\"\n" +
		"type ArrayChild struct { Count int; Enabled bool; Labels map[string]int }\n" +
		"type Wanted struct { Children [2]ArrayChild `json:\",omitzero\"`; Groups [2][]ArrayChild `json:\",omitzero\"`; Matrix [2][2]int `json:\",omitzero\"`; Pointers [2]*int `json:\",omitzero\"`; PointerChildren [2]*ArrayChild `json:\",omitzero\"`; PointerMatrix [2][2]*int `json:\",omitzero\"`; Bytes [2][]byte `json:\",omitzero\"`; Ints [2][]int `json:\",omitzero\"`; Texts [2][]string `json:\",omitzero\"`; Numbers [2][2]json.Number `json:\",omitzero\"`; MapPointers [2]*map[string]int `json:\",omitzero\"`; SlicePointers [2]*[]int `json:\",omitzero\"`; ByteSlicePointers [2]*[]byte `json:\",omitzero\"`; RawPointers [2]*json.RawMessage `json:\",omitzero\"`; PointerChains [2]**int `json:\",omitzero\"` }\n")
}

const gooseMapperOmitZeroStructFixtureMain = `fn main() {
    var zero = Wanted { .. };
    let zero_any = WantedToAny(zero);
    let zero_json, zero_valid = X::AnyToJson(zero_any);
    assert(zero_valid && zero_json == "{}");

    var value = Wanted { .. };
    value.Child.Nested.Name = "nested";
    value.Child.Fixed[0] = 1;
    value.Child.hasOptional = true;
    let empty_map, empty_map_valid = X::AnyMapFromJson("{}");
    assert(empty_map_valid);
    value.MapChild.Labels = copy(empty_map);
    value.SliceChild.Items = [];
    value.SliceChild.isNilItems = false;

    let encoded = WantedToAny(value);
    let encoded_json, encoded_valid = X::AnyToJson(encoded);
    assert(encoded_valid && encoded_json == "{\"Child\":{\"Count\":0,\"Fixed\":[1,0],\"Nested\":{\"Name\":\"nested\"},\"Optional\":0},\"MapChild\":{\"Labels\":{},\"Value\":0},\"SliceChild\":{\"Items\":[],\"Value\":0}}");
    var decoded = Wanted { .. };
    assert(WantedFromAny(encoded, decoded));
    let round_trip = WantedToAny(decoded);
    let round_trip_json, round_trip_valid = X::AnyToJson(round_trip);
    assert(round_trip_valid && round_trip_json == encoded_json);

    print("Goose struct mapper nested omitzero tests: ok");
}`

const gooseMapperOmitZeroArrayFixtureMain = `fn main() {
    var zero = Wanted { .. };
    let zero_any = WantedToAny(zero);
    let zero_json, zero_valid = X::AnyToJson(zero_any);
    assert(zero_valid && zero_json == "{}");

    let empty_map, empty_map_valid = X::AnyMapFromJson("{}");
    assert(empty_map_valid);
    var empty_map_child = Wanted_ArrayChild { .. };
    empty_map_child.Labels = copy(empty_map);
    let empty_map_child_any = Wanted_ArrayChildToAny(empty_map_child);
    var zero_child = Wanted_ArrayChild { .. };
    let zero_child_any = Wanted_ArrayChildToAny(zero_child);
    var empty_map_children = X::AnyArrayBegin();
    assert(X::AnyArrayAppend(empty_map_children, empty_map_child_any));
    assert(X::AnyArrayAppend(empty_map_children, zero_child_any));
    var empty_map_value = Wanted { .. };
    empty_map_value.Children = X::AnyArrayFinish(empty_map_children);
    let empty_map_json_any = WantedToAny(empty_map_value);
    let empty_map_json, empty_map_json_valid = X::AnyToJson(empty_map_json_any);
    assert(empty_map_json_valid && empty_map_json == "{\"Children\":[{\"Count\":0,\"Enabled\":false,\"Labels\":{}},{\"Count\":0,\"Enabled\":false,\"Labels\":null}]}");

    var children = Wanted_ArrayChild { .. };
    children.Count = 3;
    children.Enabled = true;
    let child_any = Wanted_ArrayChildToAny(children);
    var child_array = X::AnyArrayBegin();
    assert(X::AnyArrayAppend(child_array, zero_child_any));
    assert(X::AnyArrayAppend(child_array, child_any));

    var value = Wanted { .. };
    value.Children = X::AnyArrayFinish(child_array);
    let nil_pointers, nil_pointers_valid = X::AnyFromJsonExact("[null,null]");
    assert(nil_pointers_valid);
    var all_nil_pointers = Wanted { .. };
    all_nil_pointers.Pointers = copy(nil_pointers);
    let all_nil_any = WantedToAny(all_nil_pointers);
    let all_nil_json, all_nil_json_valid = X::AnyToJson(all_nil_any);
    assert(all_nil_json_valid && all_nil_json == "{}");
    var nullable_payloads = Wanted { .. };
    let null_nullable_array, null_nullable_array_valid = X::AnyFromJsonExact("[null,null]");
    assert(null_nullable_array_valid);
    nullable_payloads.MapPointers = copy(null_nullable_array);
    nullable_payloads.hasNonNilNullPointerMapPointers = true;
    nullable_payloads.SlicePointers = copy(null_nullable_array);
    nullable_payloads.hasNonNilNullPointerSlicePointers = true;
    nullable_payloads.ByteSlicePointers = copy(null_nullable_array);
    nullable_payloads.hasNonNilNullPointerByteSlicePointers = true;
    nullable_payloads.RawPointers = copy(null_nullable_array);
    nullable_payloads.hasNonNilNullPointerRawPointers = true;
    nullable_payloads.PointerChains = copy(null_nullable_array);
    nullable_payloads.hasNonNilNullPointerPointerChains = true;
    let nullable_payloads_any = WantedToAny(nullable_payloads);
    let nullable_payloads_json, nullable_payloads_valid = X::AnyToJson(nullable_payloads_any);
    assert(nullable_payloads_valid && nullable_payloads_json == "{\"ByteSlicePointers\":[null,null],\"MapPointers\":[null,null],\"PointerChains\":[null,null],\"RawPointers\":[null,null],\"SlicePointers\":[null,null]}");
    var all_nil_nullable = Wanted { .. };
    all_nil_nullable.MapPointers = copy(null_nullable_array);
    all_nil_nullable.SlicePointers = copy(null_nullable_array);
    all_nil_nullable.ByteSlicePointers = copy(null_nullable_array);
    all_nil_nullable.RawPointers = copy(null_nullable_array);
    all_nil_nullable.PointerChains = copy(null_nullable_array);
    let all_nil_nullable_any = WantedToAny(all_nil_nullable);
    let all_nil_nullable_json, all_nil_nullable_valid = X::AnyToJson(all_nil_nullable_any);
    assert(all_nil_nullable_valid && all_nil_nullable_json == "{}");
    let null_field, null_field_valid = X::AnyFromJsonExact("{\"MapPointers\":null}");
    assert(null_field_valid && WantedFromAny(null_field, nullable_payloads));
    let preserved_nullable_any = WantedToAny(nullable_payloads);
    let preserved_nullable_json, preserved_nullable_valid = X::AnyToJson(preserved_nullable_any);
    assert(preserved_nullable_valid && preserved_nullable_json == "{\"ByteSlicePointers\":[null,null],\"MapPointers\":[null,null],\"PointerChains\":[null,null],\"RawPointers\":[null,null],\"SlicePointers\":[null,null]}");
    var decoded_nil_payloads = Wanted { .. };
    assert(WantedFromAny(nullable_payloads_any, decoded_nil_payloads));
    let decoded_nil_any = WantedToAny(decoded_nil_payloads);
    let decoded_nil_json, decoded_nil_valid = X::AnyToJson(decoded_nil_any);
    assert(decoded_nil_valid && decoded_nil_json == "{}");

    var empty_payloads = Wanted { .. };
    let empty_map_pointers, empty_map_pointers_valid = X::AnyFromJsonExact("[{},null]");
    assert(empty_map_pointers_valid);
    empty_payloads.MapPointers = copy(empty_map_pointers);
    let empty_slice_pointers, empty_slice_pointers_valid = X::AnyFromJsonExact("[[],null]");
    assert(empty_slice_pointers_valid);
    empty_payloads.SlicePointers = copy(empty_slice_pointers);
    let empty_byte_slice_pointers, empty_byte_slice_pointers_valid = X::AnyFromJsonExact("[\"\",null]");
    assert(empty_byte_slice_pointers_valid);
    empty_payloads.ByteSlicePointers = copy(empty_byte_slice_pointers);
    empty_payloads.RawPointers = copy(null_nullable_array);
    empty_payloads.hasNonNilNullPointerRawPointers = true;
    empty_payloads.PointerChains = copy(null_nullable_array);
    empty_payloads.hasNonNilNullPointerPointerChains = true;
    let empty_payloads_any = WantedToAny(empty_payloads);
    let empty_payloads_json, empty_payloads_valid = X::AnyToJson(empty_payloads_any);
    assert(empty_payloads_valid && empty_payloads_json == "{\"ByteSlicePointers\":[\"\",null],\"MapPointers\":[{},null],\"PointerChains\":[null,null],\"RawPointers\":[null,null],\"SlicePointers\":[[],null]}");
    var decoded_empty_payloads = Wanted { .. };
    assert(WantedFromAny(empty_payloads_any, decoded_empty_payloads));
    let decoded_empty_any = WantedToAny(decoded_empty_payloads);
    let decoded_empty_json, decoded_empty_valid = X::AnyToJson(decoded_empty_any);
    assert(decoded_empty_valid && decoded_empty_json == "{\"ByteSlicePointers\":[\"\",null],\"MapPointers\":[{},null],\"SlicePointers\":[[],null]}");

    let nil_int_slices, nil_int_slices_valid = X::AnyFromJsonExact("[null,null]");
    assert(nil_int_slices_valid);
    var all_nil_int_slices = Wanted { .. };
    all_nil_int_slices.Ints = copy(nil_int_slices);
    let all_nil_ints_any = WantedToAny(all_nil_int_slices);
    let all_nil_ints_json, all_nil_ints_json_valid = X::AnyToJson(all_nil_ints_any);
    assert(all_nil_ints_json_valid && all_nil_ints_json == "{}");
    let matrix, matrix_valid = X::AnyFromJsonExact("[[0,0],[1,0]]");
    assert(matrix_valid);
    value.Matrix = copy(matrix);
    let number_input, number_input_valid = X::AnyFromJsonExact("{\"Numbers\":[[0,1.20],[-0,1e+2]]}");
    assert(number_input_valid);
    var number_decoded = Wanted { .. };
    assert(WantedFromAny(number_input, number_decoded));
    let number_any = WantedToAny(number_decoded);
    let number_json, number_json_valid = X::AnyToJson(number_any);
    assert(number_json_valid && number_json == "{\"Numbers\":[[0,1.20],[-0,1e+2]]}");
    let number_round_trip = WantedToAny(number_decoded);
    let number_round_trip_json, number_round_trip_valid = X::AnyToJson(number_round_trip);
    assert(number_round_trip_valid && number_round_trip_json == number_json);
    let native_number_input, native_number_input_valid = X::AnyFromJson("{\"Numbers\":[[18446744073709551615,1.5],[-2,3]]}");
    assert(native_number_input_valid);
    var native_number_decoded = Wanted { .. };
    assert(WantedFromAny(native_number_input, native_number_decoded));
    let native_number_any = WantedToAny(native_number_decoded);
    let native_number_json, native_number_json_valid = X::AnyToJson(native_number_any);
    assert(native_number_json_valid && native_number_json == "{\"Numbers\":[[18446744073709551615,1.5],[-2,3]]}");
    let null_number_input, null_number_input_valid = X::AnyFromJsonExact("{\"Numbers\":[[null,1],[2,3]]}");
    assert(null_number_input_valid);
    var null_number_decoded = Wanted { .. };
    assert(WantedFromAny(null_number_input, null_number_decoded));
    let null_number_any = WantedToAny(null_number_decoded);
    let null_number_json, null_number_json_valid = X::AnyToJson(null_number_any);
    assert(null_number_json_valid && null_number_json == "{\"Numbers\":[[0,1],[2,3]]}");
    let malformed_numbers, malformed_numbers_valid = X::AnyFromJsonExact("{\"Numbers\":[[0],[1,2]]}");
    assert(malformed_numbers_valid);
    var invalid_number_target = Wanted { .. };
    assert(!WantedFromAny(malformed_numbers, invalid_number_target));
    let pointers, pointers_valid = X::AnyFromJsonExact("[null,0]");
    assert(pointers_valid);
    value.Pointers = copy(pointers);
    let pointer_children, pointer_children_valid = X::AnyFromJsonExact("[null,{\"Count\":0,\"Enabled\":false,\"Labels\":null}]");
    assert(pointer_children_valid);
    value.PointerChildren = copy(pointer_children);
    let pointer_matrix, pointer_matrix_valid = X::AnyFromJsonExact("[[null,0],[null,null]]");
    assert(pointer_matrix_valid);
    value.PointerMatrix = copy(pointer_matrix);
    let bytes, bytes_valid = X::AnyFromJsonExact("[null,\"\"]");
    assert(bytes_valid);
    value.Bytes = copy(bytes);
    let int_slices, int_slices_valid = X::AnyFromJsonExact("[null,[]]");
    assert(int_slices_valid);
    value.Ints = copy(int_slices);
    let text_slices, text_slices_valid = X::AnyFromJsonExact("[null,[]]");
    assert(text_slices_valid);
    value.Texts = copy(text_slices);
    var groups = X::AnyArrayBegin();
    let empty_group = X::AnyEmptyArray();
    let nil_group = X::AnyNull();
    assert(X::AnyArrayAppend(groups, empty_group));
    assert(X::AnyArrayAppend(groups, nil_group));
    value.Groups = X::AnyArrayFinish(groups);
    let encoded = WantedToAny(value);
    let encoded_json, encoded_valid = X::AnyToJson(encoded);
    assert(encoded_valid && encoded_json == "{\"Bytes\":[null,\"\"],\"Children\":[{\"Count\":0,\"Enabled\":false,\"Labels\":null},{\"Count\":3,\"Enabled\":true,\"Labels\":null}],\"Groups\":[[],null],\"Ints\":[null,[]],\"Matrix\":[[0,0],[1,0]],\"PointerChildren\":[null,{\"Count\":0,\"Enabled\":false,\"Labels\":null}],\"PointerMatrix\":[[null,0],[null,null]],\"Pointers\":[null,0],\"Texts\":[null,[]]}");

    var decoded = Wanted { .. };
    assert(WantedFromAny(encoded, decoded));
    let round_trip = WantedToAny(decoded);
    let round_trip_json, round_trip_valid = X::AnyToJson(round_trip);
    assert(round_trip_valid && round_trip_json == encoded_json);

    let malformed_children, malformed_children_valid = X::AnyFromJsonExact("[{\"Count\":0}]");
    assert(malformed_children_valid);
    value.Children = copy(malformed_children);
    let malformed = WantedToAny(value);
    let _, malformed_valid = X::AnyToJson(malformed);
    assert(!malformed_valid);

    print("Goose struct mapper composite-array omitzero tests: ok");
}`

func TestGenerateGooseStructMapperSource(t *testing.T) {
	generated, err := GenerateGooseStructMapperSource(gooseMapperFixtureSource(), GooseStructMapperOptions{
		TypeName:      "Account",
		GooseTypeName: "AccountRecord",
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource: %v", err)
	}
	if strings.Contains(generated, "SCrypto::") || strings.Contains(generated, "import SCrypto") {
		t.Fatal("crypto adapters and their dependency imports must stay opt-in")
	}
	for _, want := range []string{
		"import std;\nimport binary;\nimport dictionary;\nimport os;\nimport base64;\nimport hash from \"github.com/kaitk/goose-hash@v0.0.4\";\nimport json;\nimport A from \"../A\";\nimport B from \"../B\";\nimport F from \"../F\";\nimport I from \"../I\";\nimport S from \"../S\";\nimport X from \"../X\";",
		"struct AccountRecord_Details {\n    Code: u8[>..] = [],\n}",
		"root struct AccountRecord {",
		"hasPreferences:",
		"hasOptionalCount:",
		"ID:",
		"OptionalCount:",
		"Details:",
		"Preferences:",
		"Name:",
		`X::AnyMapAppendString(result, "details", field_0)`,
		"AccountRecord_DetailsToAny(value.Details)",
		"AccountRecord_DetailsFromAny(item_0, nested_0)",
		"AccountRecord_PreferencesToAny(value.Preferences)",
		"AccountRecord_PreferencesFromAny(item_1, nested_1)",
		`X::AnyMapAppendString(result, "id", field_2)`,
		`X::AnyMapAppendString(result, "optionalCount", field_15)`,
		"if value.Small != 0 {",
		"if value.Active {",
		"if value.Score != 0 {",
		"if value.Name.len > 0 {",
		"if value.Data.len > 0 {",
		"var include_9 = false;",
		`X::AnyUInt(value.ID)`,
		`X::AnyBinary(value.Data)`,
		`if decoded_3 < -128 || decoded_3 > 127 { return false; }`,
		`mapped_6 = str(decoded_6);`,
		`var mapped_6 = copy(out.Name);`,
		`if X::AnyKind(value) != X::AnyKindMap { return false; }`,
		`out.ID = mapped_2;`,
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
	for _, excluded := range []string{"private", "Omitted", `"-"`} {
		if strings.Contains(generated, excluded) {
			t.Errorf("generated mapper unexpectedly contains %q:\n%s", excluded, generated)
		}
	}
	if strings.Index(generated, "ID:") > strings.Index(generated, "Name:") {
		t.Fatal("fixed-size fields must precede resizable fields in the generated root struct")
	}

	fixture, err := os.ReadFile("StructMapper_test.goose")
	if err != nil {
		t.Fatalf("read compiled Goose mapper fixture: %v", err)
	}
	mainStart := bytes.Index(fixture, []byte("fn main() {"))
	if mainStart < 0 || !gooseMapperGeneratedSourceEqual(generated, fixture[:mainStart]) {
		t.Fatalf("compiled Goose mapper fixture is stale; regenerate its generated section\nwant:\n%s\ngot:\n%s", generated, fixture[:max(0, mainStart)])
	}
}

func TestGenerateGooseStructMapperSourcePointerChains(t *testing.T) {
	source := []byte("package example\n" +
		"type Wanted struct {\n" +
		"Scalar ***int16 `json:\"scalar\"`;\n" +
		"Values []**int32 `json:\"values\"`;\n" +
		"ByName map[string]***uint64 `json:\"byName\"`;\n" +
		"}\n")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Wanted"})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource rejected pointer chains: %v", err)
	}
	for _, want := range []string{
		"hasScalar:",
		"Scalar:",
		"Values:",
		"ByName:",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
}

func TestGenerateGooseStructMapperSourcePointerChainOmitOptions(t *testing.T) {
	source := []byte("package example\n" +
		"type Wanted struct {\n" +
		"Optional **int64 `json:\"optional,omitempty\"`;\n" +
		"Zero ***int64 `json:\"zero,omitzero\"`;\n" +
		"Both **int64 `json:\"both,omitempty,omitzero\"`;\n" +
		"}\n")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Wanted"})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with pointer-chain omit options: %v", err)
	}
	for _, want := range []string{
		"hasOptional:",
		"isNilOptional: bool = true,",
		"hasZero:",
		"isNilZero:",
		"hasBoth:",
		"isNilBoth:",
		"if value.hasOptional {",
		"if value.hasZero {",
		"if value.hasBoth {",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated pointer-chain mapper missing %q:\n%s", want, generated)
		}
	}
}

func TestGenerateGooseStructMapperSourcePointerChainOmitZeroIgnoresInnerMethods(t *testing.T) {
	source := []byte("package example\n" +
		"type Count int64\n" +
		"func (Count) IsZero() bool { return true }\n" +
		"type Wanted struct { Value **Count `json:\",omitzero\"` }\n")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{
		TypeName:       "Wanted",
		PackageSources: [][]byte{},
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with pointer-chain omitzero and inner IsZero: %v", err)
	}
	for _, want := range []string{"hasValue:", "isNilValue:", "if value.hasValue {"} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated pointer-chain mapper missing %q:\n%s", want, generated)
		}
	}
}

func TestGenerateGooseStructMapperSourceOmitEmpty(t *testing.T) {
	source := []byte("package example\n" +
		"type Wanted struct {\n" +
		"Texts []string `json:\"texts,omitempty\"`;\n" +
		"Values []int `json:\"values,omitempty\"`;\n" +
		"Empty [0]int `json:\"empty,omitempty\"`;\n" +
		"Fixed [2]int `json:\"fixed,omitempty\"`;\n" +
		"}\n")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Wanted"})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with omitempty: %v", err)
	}
	for _, want := range []string{
		"if A::StringListLen(value.Texts) > 0 {",
		"if value.Values.len > 0 {",
		"if false {",
		"if true {",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
}

func TestGenerateGooseStructMapperSourceStringOption(t *testing.T) {
	generated, err := GenerateGooseStructMapperSource(gooseMapperStringOptionFixtureSource(), GooseStructMapperOptions{
		TypeName:      "StringOptions",
		GooseTypeName: "StringOptionRecord",
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with string option: %v", err)
	}
	for _, want := range []string{
		"X::AnyToJson(encoded_0)",
		"X::AnyFloat32(value.Ratio)",
		"X::AnyString(quoted_text_0)",
		"X::AnyFromJsonExact(quoted_text_5)",
		"X::AnyJsonNumber(number_source_6)",
		"X::AnyJsonNumber(quoted_text_6)",
		"X::AnyString(number_text_6)",
		"X::AnyArrayBegin()",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
	fixture, err := os.ReadFile("StructMapperStringOption_test.goose")
	if err != nil {
		t.Fatalf("read compiled Goose string option fixture: %v", err)
	}
	mainStart := bytes.Index(fixture, []byte("fn main() {"))
	if mainStart < 0 || !gooseMapperGeneratedSourceEqual(generated, fixture[:mainStart]) {
		t.Fatalf("compiled Goose string option fixture is stale; regenerate its generated section")
	}
	msgpackSource := []byte("package p\ntype Wanted struct { Count int64 `msgpack:\",string\"` }\n")
	msgpackGenerated, err := GenerateGooseStructMapperSource(msgpackSource, GooseStructMapperOptions{
		TypeName: "Wanted",
		TagName:  "msgpack",
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with msgpack tags: %v", err)
	}
	if strings.Contains(msgpackGenerated, "quoted_text_0") {
		t.Fatalf("JSON string option unexpectedly affected the msgpack tag namespace:\n%s", msgpackGenerated)
	}
}

func TestGenerateGooseStructMapperSourceOmitZero(t *testing.T) {
	generated, err := GenerateGooseStructMapperSource(gooseMapperOmitZeroFixtureSource(), GooseStructMapperOptions{
		TypeName:       "OmitZeroOptions",
		GooseTypeName:  "OmitZeroRecord",
		PackageSources: [][]byte{},
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with omitzero: %v", err)
	}
	for _, want := range []string{
		"if value.Flag",
		"value.Count != 0",
		"value.Unsigned != 0",
		"value.Ratio != 0",
		"value.SmallRatio != 0",
		"value.Name.len > 0",
		"value.Number.len > 0",
		"value.hasOptional",
		"(value.Moment.UnixSeconds != -62135596800 || value.Moment.Nanoseconds != 0)",
		"!X::AnyIsNull(value.Labels)",
		"value.NamedCount != 0",
		"!X::AnyIsNull(value.NamedLabels)",
		"X::AnyMapLen(value.Both)",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated omitzero mapper missing %q:\n%s", want, generated)
		}
	}
	fixture, err := os.ReadFile("StructMapperOmitZero_test.goose")
	if err != nil {
		t.Fatalf("read compiled Goose omitzero fixture: %v", err)
	}
	mainStart := bytes.Index(fixture, []byte("fn main() {"))
	fixtureGenerated := fixture[:max(0, mainStart)]
	if mainStart < 0 || !gooseMapperGeneratedSourceEqual(generated, fixtureGenerated) {
		mismatch := 0
		for mismatch < len(fixtureGenerated) && mismatch < len(generated) && fixtureGenerated[mismatch] == generated[mismatch] {
			mismatch++
		}
		start := max(0, mismatch-24)
		wantEnd := min(len(generated), mismatch+48)
		gotEnd := min(len(fixtureGenerated), mismatch+48)
		t.Fatalf("compiled Goose omitzero fixture is stale at byte %d; regenerate its generated section\nwant: %q\ngot:  %q", mismatch, generated[start:wantEnd], fixtureGenerated[start:gotEnd])
	}

	msgpackSource := []byte("package p\ntype Wanted struct { Count int64 `msgpack:\",omitzero\"` }\n")
	msgpackGenerated, err := GenerateGooseStructMapperSource(msgpackSource, GooseStructMapperOptions{
		TypeName: "Wanted",
		TagName:  "msgpack",
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with msgpack tags: %v", err)
	}
	if strings.Contains(msgpackGenerated, "if value.Count != 0") {
		t.Fatalf("JSON omitzero unexpectedly affected the msgpack tag namespace:\n%s", msgpackGenerated)
	}
	aliasGenerated, err := GenerateGooseStructMapperSource([]byte("package p\ntype Count = int64; type Wanted struct { Value Count `json:\",omitzero\"` }"), GooseStructMapperOptions{TypeName: "Wanted"})
	if err != nil || !strings.Contains(aliasGenerated, "value.Value != 0") {
		t.Fatalf("omitzero rejected a plain alias of a built-in scalar: err=%v\n%s", err, aliasGenerated)
	}
}

func TestGenerateGooseStructMapperSourceRejectsUnsupportedOmitZero(t *testing.T) {
	tests := []struct {
		name   string
		source string
	}{
		{name: "struct without complete method set", source: "package p\ntype Child struct { Value int }; type Wanted struct { Child Child `json:\",omitzero\"` }"},
		{name: "struct with custom IsZero method", source: "package p\ntype Child struct { Value int }; func (Child) IsZero() bool { return false }; type Wanted struct { Child Child `json:\",omitzero\"` }"},
		{name: "named scalar method set", source: "package p\ntype Count int64; type Wanted struct { Value Count `json:\",omitzero\"` }"},
		{name: "named map method set", source: "package p\ntype Labels map[string]int; type Wanted struct { Values Labels `json:\",omitzero\"` }"},
		{name: "custom IsZero method", source: "package p\ntype Count int; func (Count) IsZero() bool { return true }; type Wanted struct { Value Count `json:\",omitzero\"` }"},
		{name: "aliased custom IsZero method", source: "package p\ntype Count int; type Alias = Count; func (Count) IsZero() bool { return true }; type Wanted struct { Value Alias `json:\",omitzero\"` }"},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			_, err := GenerateGooseStructMapperSource([]byte(tc.source), GooseStructMapperOptions{TypeName: "Wanted"})
			if err == nil || !strings.Contains(err.Error(), "omitzero") {
				t.Fatalf("GenerateGooseStructMapperSource error = %v, want an omitzero limitation", err)
			}
		})
	}
}

func TestGenerateGooseStructMapperSourceOmitZeroStructs(t *testing.T) {
	source := gooseMapperOmitZeroStructFixtureSource()
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{
		TypeName:       "Wanted",
		GooseTypeName:  "Wanted",
		PackageSources: [][]byte{},
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with struct omitzero: %v", err)
	}
	for _, want := range []string{
		"fn Wanted_LeafIsZero(value: Wanted_Leaf&) -> bool",
		"fn Wanted_ChildIsZero(value: Wanted_Child&) -> bool",
		"value.Fixed[struct_zero_position_1] != 0",
		"!value.hasOptional",
		"X::AnyIsNull(value.Labels)",
		"value.isNilItems",
		"Wanted_LeafIsZero(value.Nested)",
		"if !Wanted_ChildIsZero(value.Child) {",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
	fixture, err := os.ReadFile("StructMapperOmitZeroStruct_test.goose")
	if err != nil {
		t.Fatalf("read compiled Goose struct omitzero fixture: %v", err)
	}
	mainStart := bytes.Index(fixture, []byte("fn main() {"))
	if mainStart < 0 || !gooseMapperGeneratedSourceEqual(generated, fixture[:mainStart]) {
		t.Fatal("compiled Goose struct omitzero fixture is stale; regenerate its generated section")
	}
	for _, source := range []string{
		"package p\ntype Child struct { Value int; hidden int }; type Wanted struct { Child Child `json:\",omitzero\"` }",
		"package p\ntype Child struct { Value int; Hidden int `json:\"-\"` }; type Wanted struct { Child Child `json:\",omitzero\"` }",
	} {
		if _, err := GenerateGooseStructMapperSource([]byte(source), GooseStructMapperOptions{
			TypeName:       "Wanted",
			PackageSources: [][]byte{},
		}); err == nil || !strings.Contains(err.Error(), "cannot inspect") {
			t.Errorf("GenerateGooseStructMapperSource with unobservable struct field error = %v, want inspection limitation", err)
		}
	}

	if _, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Wanted"}); err == nil || !strings.Contains(err.Error(), "named type") {
		t.Fatalf("incomplete package source set error = %v, want named-type method-set limitation", err)
	}
}

func TestGenerateGooseStructMapperSourceOmitZeroNamedTypes(t *testing.T) {
	source := []byte("package p\n" +
		"type Count int64\n" +
		"type Labels map[string]int\n" +
		"type Wanted struct { Scalar Count `json:\",omitzero\"`; Values Labels `json:\",omitzero\"` }\n")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{
		TypeName:       "Wanted",
		PackageSources: [][]byte{},
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with a complete package source set: %v", err)
	}
	for _, want := range []string{"value.Scalar != 0", "!X::AnyIsNull(value.Values)"} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}

	if _, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Wanted"}); err == nil || !strings.Contains(err.Error(), "named type") {
		t.Fatalf("incomplete package source set error = %v, want named-type method-set limitation", err)
	}

	withMethod := [][]byte{[]byte("package p\nfunc (Count) IsZero() bool { return true }\n")}
	if _, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{
		TypeName:       "Wanted",
		PackageSources: withMethod,
	}); err == nil || !strings.Contains(err.Error(), "custom IsZero") {
		t.Fatalf("custom IsZero method error = %v, want explicit unsupported-method error", err)
	}
}

func TestGenerateGooseStructMapperSourceOmitZeroArrays(t *testing.T) {
	source := []byte("package p\n" +
		"import \"encoding/json\"\n" +
		"import \"time\"\n" +
		"type NamedFlags [2]bool\n" +
		"type Wanted struct { Flags [2]bool `json:\",omitzero\"`; Counts [3]int64 `json:\",omitzero\"`; Unsigned [2]uint64 `json:\",omitzero\"`; Ratios [2]float32 `json:\",omitzero\"`; Instants [2]time.Time `json:\",omitzero\"`; Named NamedFlags `json:\",omitzero\"`; Names [2]string `json:\",omitzero\"`; NumberPair [2]json.Number `json:\",omitzero\"`; Empty [0]string `json:\",omitzero\"` }\n")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{
		TypeName:       "Wanted",
		PackageSources: [][]byte{},
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with fixed-array omitzero: %v", err)
	}
	for _, want := range []string{
		"for omitzero_position_0 in 2",
		"value.Flags[omitzero_position_0]",
		"value.Counts[omitzero_position_1] != 0",
		"value.Unsigned[omitzero_position_2] != 0",
		"value.Ratios[omitzero_position_3] != 0",
		"value.Instants[omitzero_position_4].UnixSeconds != -62135596800",
		"value.Named[omitzero_position_5]",
		"A::StringListLen(value.Names) != 2",
		"A::StringListAt(value.Names, omitzero_position_6)",
		"A::StringListLen(value.NumberPair) != 2",
		"A::StringListAt(value.NumberPair, omitzero_position_7)",
		"if false {",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
	withMethod := [][]byte{[]byte("package p\nfunc (NamedFlags) IsZero() bool { return true }\n")}
	if _, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{
		TypeName:       "Wanted",
		PackageSources: withMethod,
	}); err == nil || !strings.Contains(err.Error(), "custom IsZero") {
		t.Fatalf("named array custom IsZero error = %v, want explicit unsupported-method error", err)
	}
}

func TestGenerateGooseStructMapperSourceOmitZeroCompositeArrays(t *testing.T) {
	source := gooseMapperOmitZeroArrayFixtureSource()
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{
		TypeName:       "Wanted",
		PackageSources: [][]byte{},
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with composite fixed-array omitzero: %v", err)
	}
	for _, want := range []string{
		"fn Wanted_ArrayChildIsZero(value: Wanted_ArrayChild&) -> bool",
		"fn Wanted_ArrayChildFromAny(value: X::Any&, out: Wanted_ArrayChild&) -> bool",
		"X::AnyArrayLen(value.Children)",
		"Wanted_ArrayChildIsZero(composite_struct_",
		"X::AnyArrayLen(value.Matrix)",
		"X::AnyAsJsonNumber(composite_item_",
		"X::AnyKind(array_item_",
		"X::AnyAsUInt(array_item_",
		"X::AnyToJson(array_item_",
		"X::AnyIsNull(composite_item_3000)",
		"hasNonNilNullPointerMapPointers:",
		"hasNonNilNullPointerSlicePointers:",
		"hasNonNilNullPointerByteSlicePointers:",
		"hasNonNilNullPointerRawPointers:",
		"hasNonNilNullPointerPointerChains:",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
	for _, unexpected := range []string{
		"hasNonNilNullPointerPointers:",
		"hasNonNilNullPointerPointerChildren:",
		"hasNonNilNullPointerPointerMatrix:",
	} {
		if strings.Contains(generated, unexpected) {
			t.Errorf("generated mapper unnecessarily tracks %q", unexpected)
		}
	}
	fixture, err := os.ReadFile("StructMapperOmitZeroArray_test.goose")
	if err != nil {
		t.Fatalf("read compiled Goose composite-array omitzero fixture: %v", err)
	}
	mainStart := bytes.Index(fixture, []byte("fn main() {"))
	if mainStart < 0 || !gooseMapperGeneratedSourceEqual(generated, fixture[:mainStart]) {
		t.Fatal("compiled Goose composite-array omitzero fixture is stale; regenerate its generated section")
	}
	for _, source := range []string{
		"package p\ntype Child struct { Value int; hidden int }; type Wanted struct { Children [2]Child `json:\",omitzero\"` }",
		"package p\ntype Child struct { Value int; Hidden int `json:\"-\"` }; type Wanted struct { Children [2]Child `json:\",omitzero\"` }",
	} {
		if _, err := GenerateGooseStructMapperSource([]byte(source), GooseStructMapperOptions{
			TypeName:       "Wanted",
			PackageSources: [][]byte{},
		}); err == nil || !strings.Contains(err.Error(), "cannot inspect") {
			t.Fatalf("uninspectable array element error = %v, want explicit field inspection error; source: %s", err, source)
		}
	}
}

func TestGooseStructMapperJSONOmitZeroCompositeArraysOracle(t *testing.T) {
	type child struct {
		Count   int
		Enabled bool
		Labels  map[string]int
	}
	type values struct {
		Children [2]child          `json:",omitzero"`
		Groups   [2][]child        `json:",omitzero"`
		Matrix   [2][2]int         `json:",omitzero"`
		Numbers  [2][2]json.Number `json:",omitzero"`
	}
	zeroJSON, err := json.Marshal(values{})
	if err != nil || string(zeroJSON) != `{}` {
		t.Fatalf("zero composite arrays = %s, %v", zeroJSON, err)
	}
	gotJSON, err := json.Marshal(values{
		Children: [2]child{{}, {Count: 3, Enabled: true}},
		Groups:   [2][]child{{}, nil},
		Matrix:   [2][2]int{{}, {1, 0}},
		Numbers:  [2][2]json.Number{{"0", "1.20"}, {"-0", "1e+2"}},
	})
	const want = `{"Children":[{"Count":0,"Enabled":false,"Labels":null},{"Count":3,"Enabled":true,"Labels":null}],"Groups":[[],null],"Matrix":[[0,0],[1,0]],"Numbers":[[0,1.20],[-0,1e+2]]}`
	if err != nil || string(gotJSON) != want {
		t.Fatalf("nonzero composite arrays = %s, %v; want %s", gotJSON, err, want)
	}
	const nativeJSON = `{"Numbers":[[18446744073709551615,1.5],[-2,3]]}`
	var nativeValues values
	if err := json.Unmarshal([]byte(nativeJSON), &nativeValues); err != nil {
		t.Fatalf("unmarshal composite json.Number array: %v", err)
	}
	nativeRoundTrip, err := json.Marshal(nativeValues)
	if err != nil || string(nativeRoundTrip) != nativeJSON {
		t.Fatalf("round-trip composite json.Number array = %s, %v; want %s", nativeRoundTrip, err, nativeJSON)
	}
	const nullNumberJSON = `{"Numbers":[[null,1],[2,3]]}`
	var nullNumberValues values
	if err := json.Unmarshal([]byte(nullNumberJSON), &nullNumberValues); err != nil {
		t.Fatalf("unmarshal null composite json.Number array: %v", err)
	}
	nullNumberRoundTrip, err := json.Marshal(nullNumberValues)
	const wantNullNumberJSON = `{"Numbers":[[0,1],[2,3]]}`
	if err != nil || string(nullNumberRoundTrip) != wantNullNumberJSON {
		t.Fatalf("round-trip null composite json.Number array = %s, %v; want %s", nullNumberRoundTrip, err, wantNullNumberJSON)
	}
}

func TestGooseStructMapperJSONOmitZeroPointerArraysOracle(t *testing.T) {
	type child struct {
		Count   int
		Enabled bool
		Labels  map[string]int
	}
	zeroJSON, err := json.Marshal(struct {
		Pointers      [2]*int    `json:",omitzero"`
		Children      [2]*child  `json:",omitzero"`
		PointerMatrix [2][2]*int `json:",omitzero"`
	}{})
	if err != nil || string(zeroJSON) != `{}` {
		t.Fatalf("zero pointer arrays = %s, %v", zeroJSON, err)
	}

	zero := 0
	gotJSON, err := json.Marshal(struct {
		Pointers      [2]*int    `json:",omitzero"`
		Children      [2]*child  `json:",omitzero"`
		PointerMatrix [2][2]*int `json:",omitzero"`
	}{
		Pointers:      [2]*int{nil, &zero},
		Children:      [2]*child{nil, {}},
		PointerMatrix: [2][2]*int{{nil, &zero}, {nil, nil}},
	})
	const want = `{"Pointers":[null,0],"Children":[null,{"Count":0,"Enabled":false,"Labels":null}],"PointerMatrix":[[null,0],[null,null]]}`
	if err != nil || string(gotJSON) != want {
		t.Fatalf("nonzero pointer arrays = %s, %v; want %s", gotJSON, err, want)
	}
}

func TestGooseStructMapperJSONOmitZeroNullablePointerArraysOracle(t *testing.T) {
	type values struct {
		MapPointers       [2]*map[string]int  `json:",omitzero"`
		SlicePointers     [2]*[]int           `json:",omitzero"`
		ByteSlicePointers [2]*[]byte          `json:",omitzero"`
		RawPointers       [2]*json.RawMessage `json:",omitzero"`
		PointerChains     [2]**int            `json:",omitzero"`
	}
	zeroJSON, err := json.Marshal(values{})
	if err != nil || string(zeroJSON) != `{}` {
		t.Fatalf("zero nullable pointer arrays = %s, %v", zeroJSON, err)
	}

	var nilMap map[string]int
	var nilInts []int
	var nilBytes []byte
	var nilRaw json.RawMessage
	var nilIntPointer *int
	mapPointer := &nilMap
	intsPointer := &nilInts
	bytesPointer := &nilBytes
	rawPointer := &nilRaw
	intChain := &nilIntPointer
	gotJSON, err := json.Marshal(values{
		MapPointers:       [2]*map[string]int{mapPointer, nil},
		SlicePointers:     [2]*[]int{intsPointer, nil},
		ByteSlicePointers: [2]*[]byte{bytesPointer, nil},
		RawPointers:       [2]*json.RawMessage{rawPointer, nil},
		PointerChains:     [2]**int{intChain, nil},
	})
	const want = `{"MapPointers":[null,null],"SlicePointers":[null,null],"ByteSlicePointers":[null,null],"RawPointers":[null,null],"PointerChains":[null,null]}`
	if err != nil || string(gotJSON) != want {
		t.Fatalf("non-nil pointers to nil payloads = %s, %v; want %s", gotJSON, err, want)
	}

	emptyMap := map[string]int{}
	emptyInts := []int{}
	emptyBytes := []byte{}
	gotEmptyJSON, err := json.Marshal(values{
		MapPointers:       [2]*map[string]int{&emptyMap, nil},
		SlicePointers:     [2]*[]int{&emptyInts, nil},
		ByteSlicePointers: [2]*[]byte{&emptyBytes, nil},
	})
	const wantEmpty = `{"MapPointers":[{},null],"SlicePointers":[[],null],"ByteSlicePointers":["",null]}`
	if err != nil || string(gotEmptyJSON) != wantEmpty {
		t.Fatalf("non-nil pointers to empty payloads = %s, %v; want %s", gotEmptyJSON, err, wantEmpty)
	}

	const nullPointersJSON = `{"MapPointers":[null,null],"SlicePointers":[null,null],"ByteSlicePointers":[null,null],"RawPointers":[null,null],"PointerChains":[null,null]}`
	var decodedNullPointers values
	if err := json.Unmarshal([]byte(nullPointersJSON), &decodedNullPointers); err != nil {
		t.Fatalf("unmarshal null pointer arrays: %v", err)
	}
	decodedNullJSON, err := json.Marshal(decodedNullPointers)
	if err != nil || string(decodedNullJSON) != `{}` {
		t.Fatalf("round-trip null pointer arrays = %s, %v; want {}", decodedNullJSON, err)
	}

	const emptyPointersJSON = `{"MapPointers":[{},null],"SlicePointers":[[],null],"ByteSlicePointers":["",null]}`
	var decodedEmptyPointers values
	if err := json.Unmarshal([]byte(emptyPointersJSON), &decodedEmptyPointers); err != nil {
		t.Fatalf("unmarshal empty pointer payload arrays: %v", err)
	}
	decodedEmptyJSON, err := json.Marshal(decodedEmptyPointers)
	if err != nil || string(decodedEmptyJSON) != emptyPointersJSON {
		t.Fatalf("round-trip empty pointer payload arrays = %s, %v; want %s", decodedEmptyJSON, err, emptyPointersJSON)
	}

	preserved := values{MapPointers: [2]*map[string]int{mapPointer, nil}}
	if err := json.Unmarshal([]byte(`{"MapPointers":null}`), &preserved); err != nil {
		t.Fatalf("unmarshal null into existing pointer array: %v", err)
	}
	preservedJSON, err := json.Marshal(preserved)
	if err != nil || string(preservedJSON) != `{"MapPointers":[null,null]}` {
		t.Fatalf("null input changed existing pointer array = %s, %v; want {\"MapPointers\":[null,null]}", preservedJSON, err)
	}
}

func TestGooseStructMapperJSONOmitZeroNativeSliceArraysOracle(t *testing.T) {
	type values struct {
		Bytes [2][]byte   `json:",omitzero"`
		Ints  [2][]int    `json:",omitzero"`
		Texts [2][]string `json:",omitzero"`
	}
	zeroJSON, err := json.Marshal(values{})
	if err != nil || string(zeroJSON) != `{}` {
		t.Fatalf("zero native-slice arrays = %s, %v", zeroJSON, err)
	}
	gotJSON, err := json.Marshal(values{
		Bytes: [2][]byte{nil, {}},
		Ints:  [2][]int{nil, {}},
		Texts: [2][]string{nil, {}},
	})
	const want = `{"Bytes":[null,""],"Ints":[null,[]],"Texts":[null,[]]}`
	if err != nil || string(gotJSON) != want {
		t.Fatalf("nonzero native-slice arrays = %s, %v; want %s", gotJSON, err, want)
	}
}

func TestGenerateGooseStructMapperSourceOmitZeroSliceCollections(t *testing.T) {
	source := []byte("package p\n" +
		"type Child struct { Value int }\n" +
		"type NamedChildren []Child\n" +
		"type Wanted struct { Children []Child `json:\",omitzero\"`; Rows []map[string]int `json:\",omitzero\"`; Named NamedChildren `json:\",omitzero\"`; Both []Child `json:\",omitempty,omitzero\"` }\n")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{
		TypeName:       "Wanted",
		PackageSources: [][]byte{},
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with X::Any-backed slice omitzero: %v", err)
	}
	for _, want := range []string{
		"Children: X::Any = X::AnyNull()",
		"Rows:     X::Any = X::AnyNull()",
		"Named:    X::Any = X::AnyNull()",
		"Both:     X::Any = X::AnyNull()",
		"if !X::AnyIsNull(value.Children)",
		"if !X::AnyIsNull(value.Rows)",
		"if !X::AnyIsNull(value.Named)",
		"if !X::AnyIsNull(value.Both)",
		"include_3 = omit_count_3 > 0",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
	withMethod := [][]byte{[]byte("package p\nfunc (NamedChildren) IsZero() bool { return true }\n")}
	if _, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{
		TypeName:       "Wanted",
		PackageSources: withMethod,
	}); err == nil || !strings.Contains(err.Error(), "custom IsZero") {
		t.Fatalf("named slice custom IsZero error = %v, want explicit unsupported-method error", err)
	}
}

func TestGooseStructMapperJSONOmitZeroSliceCollectionsOracle(t *testing.T) {
	type child struct {
		Value int
	}
	type values struct {
		PlainChildren []child          `json:"PlainChildren"`
		PlainRows     []map[string]int `json:"PlainRows"`
		Children      []child          `json:",omitzero"`
		Rows          []map[string]int `json:",omitzero"`
		RowsBoth      []map[string]int `json:",omitempty,omitzero"`
	}
	zeroJSON, err := json.Marshal(values{})
	if err != nil || string(zeroJSON) != `{"PlainChildren":null,"PlainRows":null}` {
		t.Fatalf("nil slice omitzero record = %s, %v", zeroJSON, err)
	}
	emptyJSON, err := json.Marshal(values{Children: []child{}, Rows: []map[string]int{}, RowsBoth: []map[string]int{}})
	if err != nil || string(emptyJSON) != `{"PlainChildren":null,"PlainRows":null,"Children":[],"Rows":[]}` {
		t.Fatalf("empty slice omitzero record = %s, %v", emptyJSON, err)
	}
	populatedJSON, err := json.Marshal(values{
		PlainChildren: []child{{Value: 1}},
		PlainRows:     []map[string]int{{"plain": 2}},
		Children:      []child{{Value: 3}},
		Rows:          []map[string]int{{"count": 4}},
		RowsBoth:      []map[string]int{{"both": 5}},
	})
	if err != nil || string(populatedJSON) != `{"PlainChildren":[{"Value":1}],"PlainRows":[{"plain":2}],"Children":[{"Value":3}],"Rows":[{"count":4}],"RowsBoth":[{"both":5}]}` {
		t.Fatalf("populated slice omitzero record = %s, %v", populatedJSON, err)
	}
}

func TestGenerateGooseStructMapperSourceOmitZeroTypedSlices(t *testing.T) {
	source := []byte("package p\n" +
		"import \"encoding/json\"\n" +
		"type Wanted struct { Plain []int; Ints []int `json:\",omitzero\"`; Texts []string `json:\",omitzero\"`; Numbers []json.Number `json:\",omitzero\"`; Bytes []byte `json:\",omitzero\"`; Both []int `json:\",omitempty,omitzero\"`; Optional *[]int `json:\",omitzero\"` }\n")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Wanted"})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with typed slice omitzero: %v", err)
	}
	for _, want := range []string{
		"isNilPlain",
		"isNilInts",
		"isNilTexts",
		"isNilNumbers",
		"isNilBytes",
		"hasOptional:",
		"isNilOptional",
		"if (!value.isNilInts || value.Ints.len > 0)",
		"if (!value.isNilTexts || A::StringListLen(value.Texts) > 0)",
		"if (!value.isNilNumbers || A::StringListLen(value.Numbers) > 0)",
		"if (!value.isNilBytes || value.Bytes.len > 0)",
		"if value.Both.len > 0",
		"nil_slice_6 = true;",
		"mapped_6 = [];",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
}

func TestGooseStructMapperJSONOmitZeroTypedSlicesOracle(t *testing.T) {
	type values struct {
		Plain    []int         `json:"Plain"`
		Ints     []int         `json:",omitzero"`
		Texts    []string      `json:",omitzero"`
		Numbers  []json.Number `json:",omitzero"`
		Bytes    []byte        `json:",omitzero"`
		Both     []int         `json:",omitempty,omitzero"`
		Optional *[]int        `json:",omitzero"`
	}
	zeroJSON, err := json.Marshal(values{})
	if err != nil || string(zeroJSON) != `{"Plain":null}` {
		t.Fatalf("nil typed slices = %s, %v", zeroJSON, err)
	}
	empty := []int{}
	emptyJSON, err := json.Marshal(values{
		Plain: []int{}, Ints: []int{}, Texts: []string{}, Numbers: []json.Number{}, Bytes: []byte{}, Both: []int{}, Optional: &empty,
	})
	if err != nil || string(emptyJSON) != `{"Plain":[],"Ints":[],"Texts":[],"Numbers":[],"Bytes":"","Optional":[]}` {
		t.Fatalf("empty typed slices = %s, %v", emptyJSON, err)
	}
	nilSlice := []int(nil)
	populatedJSON, err := json.Marshal(values{
		Plain: []int{1}, Ints: []int{2}, Texts: []string{"x"}, Numbers: []json.Number{"3"}, Bytes: []byte{0, 1}, Both: []int{4}, Optional: &nilSlice,
	})
	if err != nil || string(populatedJSON) != `{"Plain":[1],"Ints":[2],"Texts":["x"],"Numbers":[3],"Bytes":"AAE=","Both":[4],"Optional":null}` {
		t.Fatalf("populated typed slices = %s, %v", populatedJSON, err)
	}
}

func TestGooseStructMapperJSONOmitZeroOracle(t *testing.T) {
	type child struct {
		Value    int            `json:"value"`
		Fixed    [2]int         `json:"fixed"`
		Optional *int           `json:"optional"`
		Labels   map[string]int `json:"labels"`
		Items    []int          `json:"items"`
	}
	type nestedValues struct {
		Child child `json:"child,omitzero"`
	}
	zeroChildJSON, err := json.Marshal(nestedValues{})
	if err != nil || string(zeroChildJSON) != `{}` {
		t.Fatalf("zero nested struct = %s, %v; want {}", zeroChildJSON, err)
	}
	emptyChildJSON, err := json.Marshal(nestedValues{Child: child{Labels: map[string]int{}, Items: []int{}}})
	if err != nil || string(emptyChildJSON) != `{"child":{"value":0,"fixed":[0,0],"optional":null,"labels":{},"items":[]}}` {
		t.Fatalf("nested struct with non-nil empty collections = %s, %v", emptyChildJSON, err)
	}
	populatedChildJSON, err := json.Marshal(nestedValues{Child: child{Value: 7}})
	if err != nil || string(populatedChildJSON) != `{"child":{"value":7,"fixed":[0,0],"optional":null,"labels":null,"items":null}}` {
		t.Fatalf("populated nested struct = %s, %v", populatedChildJSON, err)
	}
	zeroPointer := 0
	zeroPointerJSON, err := json.Marshal(nestedValues{Child: child{Optional: &zeroPointer}})
	if err != nil || string(zeroPointerJSON) != `{"child":{"value":0,"fixed":[0,0],"optional":0,"labels":null,"items":null}}` {
		t.Fatalf("nested struct with pointer to zero = %s, %v", zeroPointerJSON, err)
	}

	type NamedCount int64
	type NamedLabels map[string]int
	type NamedFlags [2]bool
	type values struct {
		Flag        bool           `json:",omitzero"`
		Count       int64          `json:",omitzero"`
		Unsigned    uint64         `json:",omitzero"`
		Ratio       float64        `json:",omitzero"`
		Small       float32        `json:",omitzero"`
		Name        string         `json:",omitzero"`
		Number      json.Number    `json:",omitzero"`
		Optional    *int32         `json:",omitzero"`
		Moment      time.Time      `json:",omitzero"`
		Labels      map[string]int `json:",omitzero"`
		Both        map[string]int `json:",omitempty,omitzero"`
		NamedCount  NamedCount     `json:",omitzero"`
		NamedLabels NamedLabels    `json:",omitzero"`
		Flags       [2]bool        `json:",omitzero"`
		Counts      [3]int64       `json:",omitzero"`
		Unsigneds   [2]uint64      `json:",omitzero"`
		Ratios      [2]float32     `json:",omitzero"`
		Instants    [2]time.Time   `json:",omitzero"`
		Named       NamedFlags     `json:",omitzero"`
		Names       [2]string      `json:",omitzero"`
		NumberPair  [2]json.Number `json:",omitzero"`
		Empty       [0]string      `json:",omitzero"`
	}
	zeroJSON, err := json.Marshal(values{})
	if err != nil || string(zeroJSON) != `{}` {
		t.Fatalf("zero omitzero record = %s, %v; want {}", zeroJSON, err)
	}
	zero := int32(0)
	value := values{
		Flag: true, Count: 9, Unsigned: 10, Ratio: 1.5, Small: 0.25, Name: "active",
		Number: json.Number("0"), Optional: &zero, Moment: time.Unix(1, 0).UTC(),
		Labels: map[string]int{}, Both: map[string]int{},
		NamedCount: 11, NamedLabels: NamedLabels{}, Flags: [2]bool{true, false}, Counts: [3]int64{1, 0, -2},
		Unsigneds: [2]uint64{0, 9}, Ratios: [2]float32{0.25, 0},
		Instants: [2]time.Time{{}, time.Unix(1, 0).UTC()}, Named: NamedFlags{false, true}, Names: [2]string{"", "active"},
		NumberPair: [2]json.Number{"0", "1"},
	}
	encoded, err := json.Marshal(value)
	if err != nil {
		t.Fatalf("json.Marshal omitzero record: %v", err)
	}
	const want = `{"Flag":true,"Count":9,"Unsigned":10,"Ratio":1.5,"Small":0.25,"Name":"active","Number":0,"Optional":0,"Moment":"1970-01-01T00:00:01Z","Labels":{},"NamedCount":11,"NamedLabels":{},"Flags":[true,false],"Counts":[1,0,-2],"Unsigneds":[0,9],"Ratios":[0.25,0],"Instants":["0001-01-01T00:00:00Z","1970-01-01T00:00:01Z"],"Named":[false,true],"Names":["","active"],"NumberPair":[0,1]}`
	if string(encoded) != want {
		t.Fatalf("json.Marshal omitzero = %s, want %s", encoded, want)
	}
}

func TestGooseStructMapperJSONPointerChainOmitOracle(t *testing.T) {
	type values struct {
		OptionalChain **int32  `json:",omitempty"`
		ZeroChain     ***int32 `json:",omitzero"`
		BothChain     **int32  `json:",omitempty,omitzero"`
	}
	zeroJSON, err := json.Marshal(values{})
	if err != nil || string(zeroJSON) != `{}` {
		t.Fatalf("nil pointer chains = %s, %v", zeroJSON, err)
	}
	var nilInner *int32
	nilMiddle := &nilInner
	nullJSON, err := json.Marshal(values{
		OptionalChain: &nilInner,
		ZeroChain:     &nilMiddle,
		BothChain:     &nilInner,
	})
	if err != nil || string(nullJSON) != `{"OptionalChain":null,"ZeroChain":null,"BothChain":null}` {
		t.Fatalf("non-nil outer pointers with nil payloads = %s, %v", nullJSON, err)
	}
	zero, seven := int32(0), int32(7)
	zeroPointer, sevenPointer := &zero, &seven
	zeroDouble := &zeroPointer
	valueJSON, err := json.Marshal(values{
		OptionalChain: &sevenPointer,
		ZeroChain:     &zeroDouble,
		BothChain:     zeroDouble,
	})
	if err != nil || string(valueJSON) != `{"OptionalChain":7,"ZeroChain":0,"BothChain":0}` {
		t.Fatalf("pointer chains with scalar payloads = %s, %v", valueJSON, err)
	}
	var decoded values
	if err := json.Unmarshal([]byte(`{"OptionalChain":null,"ZeroChain":null,"BothChain":5}`), &decoded); err != nil {
		t.Fatalf("json.Unmarshal pointer chains: %v", err)
	}
	if decoded.OptionalChain != nil || decoded.ZeroChain != nil || decoded.BothChain == nil || *decoded.BothChain == nil || **decoded.BothChain != 5 {
		t.Fatalf("decoded pointer chains = %#v", decoded)
	}
}

func TestGooseStructMapperJSONStringOptionOracle(t *testing.T) {
	type quotedValues struct {
		Flag      bool        `json:",string"`
		Signed    int64       `json:",string"`
		Unsigned  uint64      `json:",string"`
		Ratio     float32     `json:",string"`
		WideRatio float64     `json:",string"`
		Text      string      `json:",string"`
		Number    json.Number `json:",string"`
		Omit      int32       `json:"omit,string,omitempty"`
		Values    []int       `json:",string"`
		Pointer   *int32      `json:",string"`
	}
	pointer := int32(7)
	value := quotedValues{
		Flag: true, Signed: -42, Unsigned: ^uint64(0), Ratio: 1e-7, WideRatio: 1e-7,
		Text: `hello "world"`, Number: json.Number("1.20"), Values: []int{1, 2}, Pointer: &pointer,
	}
	encoded, err := json.Marshal(value)
	if err != nil {
		t.Fatalf("json.Marshal: %v", err)
	}
	const want = `{"Flag":"true","Signed":"-42","Unsigned":"18446744073709551615","Ratio":"1e-7","WideRatio":"1e-7","Text":"\"hello \\\"world\\\"\"","Number":"1.20","Values":[1,2],"Pointer":"7"}`
	if string(encoded) != want {
		t.Fatalf("json.Marshal = %s, want %s", encoded, want)
	}
	var decoded quotedValues
	if err := json.Unmarshal(encoded, &decoded); err != nil {
		t.Fatalf("json.Unmarshal round trip: %v", err)
	}
	if decoded.Flag != value.Flag || decoded.Signed != value.Signed || decoded.Unsigned != value.Unsigned ||
		decoded.Ratio != value.Ratio || decoded.WideRatio != value.WideRatio || decoded.Text != value.Text || decoded.Number != value.Number ||
		decoded.Omit != value.Omit || !reflect.DeepEqual(decoded.Values, value.Values) || decoded.Pointer == nil || *decoded.Pointer != pointer {
		t.Fatalf("round trip = %#v, want %#v", decoded, value)
	}
	for _, input := range []string{
		`{"Signed":42}`,
		`{"Signed":"1.0"}`,
		`{"Flag":"True"}`,
		`{"Ratio":"3.5e38"}`,
		`{"WideRatio":"1e400"}`,
		`{"Text":"hello"}`,
		`{"Text":" \"quoted\" "}`,
		`{"Number":"not-a-number"}`,
	} {
		var got quotedValues
		if err := json.Unmarshal([]byte(input), &got); err == nil {
			t.Errorf("json.Unmarshal(%s) unexpectedly succeeded", input)
		}
	}
	var permissiveQuotedNumbers struct {
		Signed int64   `json:",string"`
		Float  float64 `json:",string"`
	}
	if err := json.Unmarshal([]byte(`{"Signed":"00042","Float":"01.25"}`), &permissiveQuotedNumbers); err != nil {
		t.Fatalf("json.Unmarshal accepts leading zeroes inside quoted numbers: %v", err)
	}
	if permissiveQuotedNumbers.Signed != 42 || permissiveQuotedNumbers.Float != 1.25 {
		t.Fatalf("quoted leading-zero numbers = %#v", permissiveQuotedNumbers)
	}
	var plainFloat32 struct {
		Score float32 `json:"Score"`
	}
	if err := json.Unmarshal([]byte(`{"Score":3.5e38}`), &plainFloat32); err == nil {
		t.Fatal("json.Unmarshal accepted float32 overflow")
	}
	emptyNumber, err := json.Marshal(struct {
		Number json.Number `json:",string"`
	}{})
	if err != nil || string(emptyNumber) != `{"Number":"0"}` {
		t.Fatalf("zero json.Number with string option = %s, %v", emptyNumber, err)
	}
	quotedNullPointer := int32(13)
	quotedNulls := quotedValues{
		Flag: true, Signed: 42, Unsigned: 43, Ratio: 1.5, WideRatio: 2.5,
		Text: "keep", Number: json.Number("3.25"), Pointer: &quotedNullPointer,
	}
	if err := json.Unmarshal([]byte(`{"Flag":"null","Signed":"null","Unsigned":"null","Ratio":"null","WideRatio":"null","Text":"null","Number":"null","Pointer":"null"}`), &quotedNulls); err != nil {
		t.Fatalf("json.Unmarshal quoted null values: %v", err)
	}
	if !quotedNulls.Flag || quotedNulls.Signed != 42 || quotedNulls.Unsigned != 43 || quotedNulls.Ratio != 1.5 || quotedNulls.WideRatio != 2.5 || quotedNulls.Text != "keep" || quotedNulls.Number != "3.25" || quotedNulls.Pointer != nil {
		t.Fatalf("quoted null values = %#v", quotedNulls)
	}
}

func TestGenerateGooseStructMapperIntegerMapKeys(t *testing.T) {
	generated, err := GenerateGooseStructMapperSource([]byte("package example\n"+
		"type Wanted struct { Signed map[int16]string `json:\"signed\"`; Unsigned map[uint8]bool `json:\"unsigned\"` }\n"), GooseStructMapperOptions{
		TypeName: "Wanted",
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with integer map keys: %v", err)
	}
	for _, want := range []string{
		`parse_int(map_key_text_`,
		`parse_uint(map_key_text_`,
		`if decoded_map_key_0 < -32768 || decoded_map_key_0 > 32767 { return false; }`,
		` > 255 { return false; }`,
		`X::AnyIntegerMapSetInt(integer_map_builder_`,
		`X::AnyIntegerMapSetUInt(integer_map_builder_`,
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
}

func TestGooseStructMapperJSONCaseInsensitiveFieldOracle(t *testing.T) {
	type details struct {
		Code string `json:"code"`
	}
	type record struct {
		ID      int     `json:"id"`
		Name    string  `json:"displayName"`
		Details details `json:"details"`
	}
	tests := []struct {
		input string
		want  record
	}{
		{input: `{"ID":17}`, want: record{ID: 17}},
		{input: `{"DISPLAYNAME":"Ada"}`, want: record{Name: "Ada"}},
		{input: `{"DETAILS":{"CODE":"nested"}}`, want: record{Details: details{Code: "nested"}}},
		{input: `{"id":1,"ID":2}`, want: record{ID: 2}},
		{input: `{"ID":3,"id":4}`, want: record{ID: 4}},
	}
	for _, test := range tests {
		var got record
		if err := json.Unmarshal([]byte(test.input), &got); err != nil {
			t.Fatalf("json.Unmarshal(%s): %v", test.input, err)
		}
		if got != test.want {
			t.Errorf("json.Unmarshal(%s) = %#v, want %#v", test.input, got, test.want)
		}
	}
	type caseCollision struct {
		Lower int `json:"id"`
		Upper int `json:"ID"`
	}
	var collision caseCollision
	if err := json.Unmarshal([]byte(`{"Id":7}`), &collision); err != nil {
		t.Fatalf("json.Unmarshal case-colliding field: %v", err)
	}
	if collision.Lower != 7 || collision.Upper != 0 {
		t.Fatalf("case-colliding JSON fallback = %#v, want first declared field to own fallback", collision)
	}
	type unicodeRecord struct {
		Sigma string `json:"Σ"`
	}
	var unicodeValue unicodeRecord
	if err := json.Unmarshal([]byte(`{"ς":"folded"}`), &unicodeValue); err != nil || unicodeValue.Sigma != "folded" {
		t.Fatalf("json.Unmarshal Greek sigma field = %#v, %v; want folded", unicodeValue, err)
	}
}

func TestGenerateGooseStructMapperJSONCaseInsensitiveCollision(t *testing.T) {
	source := []byte("package example\ntype Wanted struct { Lower int `json:\"id\"`; Upper int `json:\"ID\"` }\n")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Wanted"})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with case-colliding JSON names: %v", err)
	}
	for _, want := range []string{
		`X::x_any_map_get_string_case_insensitive_except(value, "id", ["ID"])`,
		`X::AnyMapGetString(value, "ID")`,
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
}

func TestGenerateGooseStructMapperIntegerMapKeyWidths(t *testing.T) {
	for _, keyType := range []string{
		"int", "int8", "int16", "int32", "int64", "rune",
		"uint", "uint8", "uint16", "uint32", "uint64", "uintptr", "byte",
	} {
		t.Run(keyType, func(t *testing.T) {
			source := []byte("package example\ntype Wanted struct { Values map[" + keyType + "]bool }\n")
			if _, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Wanted"}); err != nil {
				t.Fatalf("GenerateGooseStructMapperSource with map[%s]bool: %v", keyType, err)
			}
		})
	}
}

func TestGoStructMapperIntegerMapKeyOracle(t *testing.T) {
	type Keys struct {
		Signed       map[int16]string  `json:"signed"`
		Unsigned     map[uint8]bool    `json:"unsigned"`
		WideSigned   map[int64]string  `json:"wideSigned"`
		WideUnsigned map[uint64]string `json:"wideUnsigned"`
	}
	value := Keys{
		Signed:       map[int16]string{-7: "negative", 12: "positive"},
		Unsigned:     map[uint8]bool{0: false, 255: true},
		WideSigned:   map[int64]string{-9223372036854775808: "min", 9223372036854775807: "max"},
		WideUnsigned: map[uint64]string{18446744073709551615: "max"},
	}
	mapped := ParseStruct(&value, FieldTag("json")).StructToMap(&value)
	encoded, err := json.Marshal(mapped)
	if err != nil {
		t.Fatalf("marshal Go StructMapper integer-keyed maps: %v", err)
	}
	if got, want := string(encoded), `{"signed":{"-7":"negative","12":"positive"},"unsigned":{"0":false,"255":true},"wideSigned":{"-9223372036854775808":"min","9223372036854775807":"max"},"wideUnsigned":{"18446744073709551615":"max"}}`; got != want {
		t.Fatalf("Go StructMapper integer-keyed map JSON = %s, want %s", got, want)
	}

	var duplicate Keys
	if err := json.Unmarshal([]byte(`{"signed":{"1":"first","01":"middle","+1":"last"}}`), &duplicate); err != nil {
		t.Fatalf("unmarshal Go integer-key aliases: %v", err)
	}
	if got := duplicate.Signed[1]; got != "last" || len(duplicate.Signed) != 1 {
		t.Fatalf("Go integer-key aliases = %#v, want map[int16]string{1: \"last\"}", duplicate.Signed)
	}
	var nullValues Keys
	if err := json.Unmarshal([]byte(`{"signed":{"1":null},"unsigned":{"0":null}}`), &nullValues); err != nil {
		t.Fatalf("unmarshal Go null integer-map values: %v", err)
	}
	if nullValues.Signed[1] != "" || nullValues.Unsigned[0] {
		t.Fatalf("Go null integer-map values = %#v, want empty string and false", nullValues)
	}
	for _, input := range []string{
		`{"signed":{"32768":"too large"}}`,
		`{"unsigned":{"-1":true}}`,
		`{"unsigned":{"256":true}}`,
	} {
		var invalid Keys
		if err := json.Unmarshal([]byte(input), &invalid); err == nil {
			t.Errorf("Go encoding/json unexpectedly accepted invalid integer map key: %s", input)
		}
	}
}

func TestGenerateGooseStructMapperSourceEmbeddedLocalStruct(t *testing.T) {
	source := []byte("package example\n" +
		"type Details struct { Code string `json:\"code\"` }\n" +
		"type Preferences struct { Locale string `json:\"locale\"` }\n" +
		"type Account struct { Details `json:\"details\"`; *Preferences `json:\"preferences\"`; ID int64 `json:\"id\"` }\n")
	generator, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{
		TypeName:      "Account",
		GooseTypeName: "AccountRecord",
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with embedded local struct: %v", err)
	}
	for _, want := range []string{
		"Details:",
		"AccountRecord_Details,",
		"hasPreferences: bool = false,",
		"Preferences:",
		"AccountRecord_Preferences,",
		`X::AnyMapAppendString(result, "details", field_0)`,
		`X::AnyMapAppendString(result, "preferences", field_1)`,
		"AccountRecord_DetailsToAny(value.Details)",
		"AccountRecord_PreferencesToAny(value.Preferences)",
		"AccountRecord_DetailsFromAny(item_0, nested_0)",
		"AccountRecord_PreferencesFromAny(item_1, nested_1)",
	} {
		if !strings.Contains(generator, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generator)
		}
	}
}

func TestGoStructMapperEmbeddedFieldOracle(t *testing.T) {
	type Details struct {
		Code string `json:"code"`
	}
	type Preferences struct {
		Locale string `json:"locale"`
	}
	type Account struct {
		Details      `json:"details"`
		*Preferences `json:"preferences"`
		ID           int64 `json:"id"`
	}
	source := Account{Details: Details{Code: "embedded"}, Preferences: &Preferences{Locale: "id-ID"}, ID: 7}
	values := ParseStruct(&source, FieldTag("json")).StructToMap(&source)
	encoded, err := json.Marshal(values)
	if err != nil {
		t.Fatalf("marshal Go StructMapper output: %v", err)
	}
	if got, want := string(encoded), `{"details":{"code":"embedded"},"id":7,"preferences":{"locale":"id-ID"}}`; got != want {
		t.Fatalf("Go StructMapper embedded field JSON = %s, want %s", got, want)
	}
}

func gooseMapperMessagePackFixtureSource() []byte {
	return []byte("package example\n" +
		"type TtReply struct {\n" +
		"ID uint64 `json:\"id\" msgpack:\"user_id\"`\n" +
		"DisplayName string `json:\"displayName\" msgpack:\"display_name\"`\n" +
		"Ignored string `json:\"ignored\" msgpack:\"-\"`\n" +
		"}\n")
}

const gooseMapperMessagePackFixtureMain = `fn main() {
    let original = TtReplyRecord { ID: 42, DisplayName: "Ada Lovelace", .. };
    let encoded = TtReplyRecordToAny(original);
    assert(X::AnyMapGetUIntValue(encoded, "user_id") == 42);
    assert(X::AnyMapGetStringValue(encoded, "display_name") == "Ada Lovelace");
    let _, has_json_id = X::AnyMapGetString(encoded, "id");
    let _, has_ignored_field = X::AnyMapGetString(encoded, "ignored");
    assert(!has_json_id && !has_ignored_field);

    var decoded = TtReplyRecord { .. };
    assert(TtReplyRecordFromAny(encoded, decoded));
    assert(decoded.ID == 42 && decoded.DisplayName == "Ada Lovelace");
    print("Gotro Goose MessagePack-tagged mapper tests: ok");
}`

func TestGenerateGooseStructMapperSourceMessagePackTags(t *testing.T) {
	generated, err := GenerateGooseStructMapperSource(gooseMapperMessagePackFixtureSource(), GooseStructMapperOptions{
		TypeName:      "TtReply",
		GooseTypeName: "TtReplyRecord",
		TagName:       "msgpack",
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with msgpack tags: %v", err)
	}
	for _, want := range []string{
		`X::AnyMapAppendString(result, "user_id", field_0)`,
		`X::AnyMapAppendString(result, "display_name", field_1)`,
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
	for _, excluded := range []string{`"id"`, `"displayName"`, `"ignored"`, "Ignored"} {
		if strings.Contains(generated, excluded) {
			t.Errorf("generated msgpack mapper unexpectedly contains %q:\n%s", excluded, generated)
		}
	}
	if strings.Contains(generated, "x_any_map_get_string_case_insensitive_except") {
		t.Fatal("MessagePack-tagged mapper unexpectedly enables JSON case-insensitive field lookup")
	}

	fixture, err := os.ReadFile("StructMapperMsgpack_test.goose")
	if err != nil {
		t.Fatalf("read compiled Goose MessagePack mapper fixture: %v", err)
	}
	mainStart := bytes.Index(fixture, []byte("fn main() {"))
	if mainStart < 0 || !gooseMapperGeneratedSourceEqual(generated, fixture[:mainStart]) {
		t.Fatalf("compiled Goose MessagePack mapper fixture is stale; regenerate its generated section")
	}
}

func TestGenerateGooseStructMapperSourceCryptoAdapters(t *testing.T) {
	generated, err := GenerateGooseStructMapperSource(gooseMapperMessagePackFixtureSource(), GooseStructMapperOptions{
		TypeName:               "TtReply",
		GooseTypeName:          "TtReplyRecord",
		TagName:                "msgpack",
		GenerateCryptoAdapters: true,
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with crypto adapters: %v", err)
	}
	for _, want := range []string{
		`import SCrypto from "../S/Crypto";`,
		`import bignum from "SorinS/bigmongoose@v0.9.5";`,
		`import entropy from "SorinS/entropygoose@v0.9.5";`,
		"fn TtReplyRecordDecryptAES(encrypted: const u8[:], key: const u8[:], out: TtReplyRecord&) -> bool {",
		"let value, decrypted = SCrypto::DecryptAES(encrypted, key);",
		"return TtReplyRecordFromAny(value, out);",
		"fn TtReplyRecordDecryptAESGCM(encrypted: const u8[:], key: const u8[:], out: TtReplyRecord&) -> bool {",
		"let value, decrypted = SCrypto::DecryptAESGCM(encrypted, key);",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing crypto adapter fragment %q:\n%s", want, generated)
		}
	}

	fixture, err := os.ReadFile("StructMapperCrypto_test.goose")
	if err != nil {
		t.Fatalf("read compiled Goose crypto mapper fixture: %v", err)
	}
	mainStart := bytes.Index(fixture, []byte("fn main() {"))
	if mainStart < 0 || !gooseMapperGeneratedSourceEqual(generated, fixture[:mainStart]) {
		t.Fatalf("compiled Goose crypto mapper fixture is stale; regenerate its generated section")
	}
}

const gooseMapperCryptoFixtureMain = `fn main() {
    let original = TtReplyRecord { ID: 42, DisplayName: "Ada Lovelace", .. };
    let value = TtReplyRecordToAny(original);

    let aes_encrypted, aes_encrypt_ok = SCrypto::EncryptAESAny(value, "gotro-test-key");
    assert(aes_encrypt_ok);
    var aes_decoded = TtReplyRecord { .. };
    assert(TtReplyRecordDecryptAES(aes_encrypted, "gotro-test-key", aes_decoded));
    assert(aes_decoded.ID == original.ID && aes_decoded.DisplayName == original.DisplayName);

    let gcm_key = "0123456789abcdef0123456789abcdef";
    let gcm_encrypted, gcm_encrypt_ok = SCrypto::EncryptAESGCMAny(value, gcm_key);
    assert(gcm_encrypt_ok);
    var gcm_decoded = TtReplyRecord { .. };
    assert(TtReplyRecordDecryptAESGCM(gcm_encrypted, gcm_key, gcm_decoded));
    assert(gcm_decoded.ID == original.ID && gcm_decoded.DisplayName == original.DisplayName);

    var unchanged = TtReplyRecord { ID: 99, DisplayName: "preserved", .. };
    assert(!TtReplyRecordDecryptAES("invalid!", "gotro-test-key", unchanged));
    assert(unchanged.ID == 99 && unchanged.DisplayName == "preserved");

    var bad_record_builder = X::AnyMapBegin();
    let bad_id = X::AnyString("not an unsigned integer");
    assert(X::AnyMapAppendString(bad_record_builder, "user_id", bad_id));
    let bad_record = X::AnyMapFinish(bad_record_builder);
    let bad_record_encrypted, bad_record_encrypt_ok = SCrypto::EncryptAESAny(bad_record, "gotro-test-key");
    assert(bad_record_encrypt_ok);
    assert(!TtReplyRecordDecryptAES(bad_record_encrypted, "gotro-test-key", unchanged));
    assert(unchanged.ID == 99 && unchanged.DisplayName == "preserved");

    var wrong_key: u8[>..] = [];
    wrong_key.append(gcm_key);
    wrong_key[0] ^= 1;
    assert(!TtReplyRecordDecryptAESGCM(gcm_encrypted, wrong_key, unchanged));
    assert(unchanged.ID == 99 && unchanged.DisplayName == "preserved");
    let bad_record_gcm_encrypted, bad_record_gcm_encrypt_ok = SCrypto::EncryptAESGCMAny(bad_record, gcm_key);
    assert(bad_record_gcm_encrypt_ok);
    assert(!TtReplyRecordDecryptAESGCM(bad_record_gcm_encrypted, gcm_key, unchanged));
    assert(unchanged.ID == 99 && unchanged.DisplayName == "preserved");

    print("Gotro Goose generated typed AES mapper tests: ok");
}`

func gooseMapperCollectionsFixtureSource() []byte {
	return []byte("package example\n" +
		"import (\n\"time\"\n\"encoding/json\"\n)\n" +
		"type LabelKey string\n" +
		"type Address struct {\n" +
		"City string `json:\"city\"`\n" +
		"}\n" +
		"type Account struct {\n" +
		"Profile Address `json:\"profile\"`\n" +
		"Timeout time.Duration `json:\"timeout\"`\n" +
		"OptionalTimeout *time.Duration `json:\"optionalTimeout\"`\n" +
		"Intervals []time.Duration `json:\"intervals\"`\n" +
		"Timeouts map[string]time.Duration `json:\"timeouts\"`\n" +
		"Contacts []Address `json:\"contacts\"`\n" +
		"Tags []string `json:\"tags\"`\n" +
		"Scores []int16 `json:\"scores\"`\n" +
		"FixedScores [3]int16 `json:\"fixedScores\"`\n" +
		"FixedBytes [4]byte `json:\"fixedBytes\"`\n" +
		"FixedFlags [2]bool `json:\"fixedFlags\"`\n" +
		"FixedRates [2]float64 `json:\"fixedRates\"`\n" +
		"FixedNames [2]string `json:\"fixedNames\"`\n" +
		"FixedContacts [2]Address `json:\"fixedContacts\"`\n" +
		"FixedContactGrid [2][2]Address `json:\"fixedContactGrid\"`\n" +
		"FixedScoreGroups [2][]int16 `json:\"fixedScoreGroups\"`\n" +
		"FixedMatrix [2][3]int16 `json:\"fixedMatrix\"`\n" +
		"FixedTagGroups [2][]string `json:\"fixedTagGroups\"`\n" +
		"FixedScoreMaps [2]map[string][]int16 `json:\"fixedScoreMaps\"`\n" +
		"OptionalCodes *[2]uint16 `json:\"optionalCodes\"`\n" +
		"OptionalNames *[2]string `json:\"optionalNames\"`\n" +
		"Flags map[string]bool `json:\"flags\"`\n" +
		"Aliases map[string][]string `json:\"aliases\"`\n" +
		"ScoreGroups map[string][]int16 `json:\"scoreGroups\"`\n" +
		"NestedScores map[string][][]int16 `json:\"nestedScores\"`\n" +
		"FixedScorePairs [][2]int16 `json:\"fixedScorePairs\"`\n" +
		"FixedScoresByName map[string][2]int16 `json:\"fixedScoresByName\"`\n" +
		"FixedNamesByLabel map[string][2]string `json:\"fixedNamesByLabel\"`\n" +
		"Labels map[LabelKey]string `json:\"labels\"`\n" +
		"Nickname *string `json:\"nickname\"`\n" +
		"NullableScores []*int16 `json:\"nullableScores\"`\n" +
		"NullableContacts []*Address `json:\"nullableContacts\"`\n" +
		"NullableNames map[string]*string `json:\"nullableNames\"`\n" +
		"NullableScoreGroups map[string][]*int16 `json:\"nullableScoreGroups\"`\n" +
		"FixedNullableScores [2]*int16 `json:\"fixedNullableScores\"`\n" +
		"EmptyScores [0]int16 `json:\"emptyScores\"`\n" +
		"EmptyNames [0]string `json:\"emptyNames\"`\n" +
		"Amount json.Number `json:\"amount\"`\n" +
		"Numbers []json.Number `json:\"numbers\"`\n" +
		"FixedAmounts [2]json.Number `json:\"fixedAmounts\"`\n" +
		"NumberByName map[string]json.Number `json:\"numberByName\"`\n" +
		"OptionalAmount *json.Number `json:\"optionalAmount\"`\n" +
		"}\n")
}

func TestGenerateGooseStructMapperSourceNestedCollections(t *testing.T) {
	generated, err := GenerateGooseStructMapperSource(gooseMapperCollectionsFixtureSource(), GooseStructMapperOptions{
		TypeName:      "Account",
		GooseTypeName: "AccountRecord",
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource: %v", err)
	}
	for _, want := range []string{
		"struct AccountRecord_Address {",
		"Profile:",
		"AccountRecord_Address,",
		"Contacts:",
		"A::StringList",
		"i16[>..]",
		"FixedScores:",
		"i16[3]",
		"FixedBytes:",
		"u8[4]",
		"FixedFlags:",
		"bool[2]",
		"f64[2]",
		"FixedNames:",
		"OptionalNames:",
		"A::StringList",
		"fn AccountRecordFixedStringDefaults(count: i64) -> A::StringList",
		"AccountRecordFixedStringDefaults(2)",
		"A::StringListLen(value.FixedNames) != 2",
		"X::AnyAsString(array_item_",
		"hasOptionalCodes:",
		"hasOptionalNames:",
		"u16[2]",
		"X::AnyArrayLen(item_",
		"X::AnyUInt(element_",
		" != 3 { return false; }",
		"Flags:",
		"Aliases:",
		"ScoreGroups:",
		"Labels:",
		"hasNickname:",
		"fn AccountRecord_AddressToAny(value: AccountRecord_Address&) -> X::Any {",
		"X::AnyArrayBegin()",
		"copy(value.Contacts)",
		"X::AnyArrayLen(item_",
		"AccountRecord_AddressFromAny(array_item_",
		"X::AnyMapEntry(item_",
		"X::AnyArrayLen(value_any_",
		"X::AnyNull()",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
	fixture, err := os.ReadFile("StructMapperCollections_test.goose")
	if err != nil {
		t.Fatalf("read compiled Goose mapper fixture: %v", err)
	}
	mainStart := bytes.Index(fixture, []byte("fn main() {"))
	if mainStart < 0 || !gooseMapperGeneratedSourceEqual(generated, fixture[:mainStart]) {
		got := fixture[:max(0, mainStart)]
		mismatch := 0
		for mismatch < len(generated) && mismatch < len(got) && generated[mismatch] == got[mismatch] {
			mismatch++
		}
		start := max(0, mismatch-24)
		wantEnd := min(len(generated), mismatch+48)
		gotEnd := min(len(got), mismatch+48)
		normalizedGenerated := gooseMapperNormalizeGeneratedSource(generated)
		normalizedGot := gooseMapperNormalizeGeneratedSource(string(got))
		normalizedMismatch := 0
		for normalizedMismatch < len(normalizedGenerated) && normalizedMismatch < len(normalizedGot) && normalizedGenerated[normalizedMismatch] == normalizedGot[normalizedMismatch] {
			normalizedMismatch++
		}
		normalizedStart := max(0, normalizedMismatch-24)
		normalizedWantEnd := min(len(normalizedGenerated), normalizedMismatch+48)
		normalizedGotEnd := min(len(normalizedGot), normalizedMismatch+48)
		t.Fatalf("compiled Goose collection mapper fixture is stale at byte %d; regenerate its generated section\ngenerated: %q\nfixture:   %q\nnormalized generated: %q\nnormalized fixture:   %q", mismatch, generated[start:wantEnd], string(got[start:gotEnd]), normalizedGenerated[normalizedStart:normalizedWantEnd], normalizedGot[normalizedStart:normalizedGotEnd])
	}
}

func TestGenerateGooseStructMapperSourceNestedMapSlices(t *testing.T) {
	source := []byte("package example\n" +
		"type Account struct { Values map[string][][]int16 `json:\"values\"`; Pairs [][2]int16 `json:\"pairs\"`; Fixed map[string][2]string `json:\"fixed\"` }\n")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Account"})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource: %v", err)
	}
	for _, want := range []string{
		"Values: X::Any = X::AnyNull()",
		"X::AnyArrayLen(value_any_",
		"X::AnyAsInt(array_item_",
		"Pairs:  X::Any = X::AnyNull()",
		"if !count_valid_",
		"Fixed:  X::Any = X::AnyNull()",
		"!= 2 { return false; }",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
}

func TestGenerateGooseStructMapperSourceFixedCompositeArrays(t *testing.T) {
	source := []byte("package example\n" +
		"type Child struct { Value int16 `json:\"value\"` }\n" +
		"type Account struct { Children [2]Child `json:\"children\"`; Groups [2][]int16 `json:\"groups\"`; Matrix [2][3]int16 `json:\"matrix\"`; ChildGrid [2][2]Child `json:\"childGrid\"`; Tags [2][]string `json:\"tags\"`; Scores [2]map[string][]int16 `json:\"scores\"` }\n")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Account"})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource: %v", err)
	}
	for _, want := range []string{
		"Children:  X::Any",
		"Groups:    X::Any",
		"Matrix:    X::Any",
		"ChildGrid: X::Any",
		"fixed_count_",
		"fixed_count_valid_",
		"if !count_valid_",
		"!= 2 { return false; }",
		"Account_ChildFromAny(array_item_",
		"X::AnyArrayLen(array_item_",
		"X::AnyAsInt(array_item_",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
}

func TestGenerateGooseStructMapperSourceZeroLengthFixedArrays(t *testing.T) {
	source := []byte("package p\ntype Wanted struct { Scores [0]int16 `json:\"scores\"`; Names [0]string `json:\"names\"` }")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Wanted"})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource: %v", err)
	}
	for _, want := range []string{
		"Scores:",
		"Names:",
		"X::AnyArrayLen(value.Scores)",
		"X::AnyArrayLen(value.Names)",
		"!= 0 { return X::Any { .. }; }",
		"!= 0 { return false; }",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q", want)
		}
	}
}

func TestGenerateGooseStructMapperSourceJSONNumber(t *testing.T) {
	source := []byte("package p\nimport number \"encoding/json\"\ntype Wanted struct { Amount number.Number `json:\"amount\"` }")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Wanted"})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource: %v", err)
	}
	for _, want := range []string{
		"Amount:",
		"X::AnyJsonNumber(number_source_0)",
		"X::AnyAsJsonNumber(item_0)",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q", want)
		}
	}
}

func TestGenerateGooseStructMapperSourceNullablePointerCollections(t *testing.T) {
	source := []byte("package example\n" +
		"type Child struct { Score int16 `json:\"score\"` }\n" +
		"type Account struct { Scores []*int16 `json:\"scores\"`; Children []*Child `json:\"children\"`; Labels map[string]*string `json:\"labels\"`; Groups map[string][]*int16 `json:\"groups\"` }\n")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Account"})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource: %v", err)
	}
	for _, want := range []string{
		"Scores:   X::Any = X::AnyNull()",
		"Children: X::Any = X::AnyNull()",
		"Labels:   X::Any = X::AnyNull()",
		"Groups:   X::Any = X::AnyNull()",
		"X::AnyIsNull(array_item_",
		"Account_ChildFromAny(array_item_",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
}

func TestGenerateGooseStructMapperSourceTimeTime(t *testing.T) {
	source := gooseMapperTimeFixtureSource()
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Audit", GooseTypeName: "AuditRecord"})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource: %v", err)
	}
	for _, want := range []string{
		"When:",
		"X::Timestamp",
		"hasOptionalTime:",
		"History:",
		"ByName:",
		"Fixed:",
		"X::AnyTimestamp(value.When)",
		"X::ToTime(item_",
		"X::AnyTimestamp(element_",
		"X::Timestamp[2]",
		"RawPayload:",
		"X::AnyFromJsonExact(value.RawPayload)",
		"X::AnyToJson(item_",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
	fixture, err := os.ReadFile("StructMapperTime_test.goose")
	if err != nil {
		t.Fatalf("read compiled Goose time mapper fixture: %v", err)
	}
	mainStart := bytes.Index(fixture, []byte("fn main() {"))
	if mainStart < 0 || !gooseMapperGeneratedSourceEqual(generated, fixture[:mainStart]) {
		got := fixture[:max(0, mainStart)]
		mismatch := 0
		for mismatch < len(generated) && mismatch < len(got) && generated[mismatch] == got[mismatch] {
			mismatch++
		}
		start := max(0, mismatch-24)
		wantEnd := min(len(generated), mismatch+48)
		gotEnd := min(len(got), mismatch+48)
		t.Fatalf("compiled Goose time mapper fixture is stale at byte %d; regenerate its generated section\ngenerated: %q\nfixture:   %q", mismatch, generated[start:wantEnd], string(got[start:gotEnd]))
	}
}

func TestGenerateGooseStructMapperSourceRawMessageOptions(t *testing.T) {
	source := []byte("package p\n" +
		"import rawjson \"encoding/json\"\n" +
		"type Wanted struct { Raw rawjson.RawMessage; Omitted rawjson.RawMessage `json:\",omitempty\"`; Zero rawjson.RawMessage `json:\",omitzero\"`; Both rawjson.RawMessage `json:\",omitempty,omitzero\"`; Optional *rawjson.RawMessage `json:\",omitempty\"` }\n")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "Wanted"})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource with RawMessage options: %v", err)
	}
	for _, want := range []string{
		"isNilRaw:",
		"isNilOmitted:",
		"isNilZero:",
		"isNilBoth:",
		"hasOptional:",
		"isNilOptional:",
		"if !value.isNilRaw",
		"if (!value.isNilOmitted && value.Omitted.len > 0)",
		"if !value.isNilZero",
		"if (!value.isNilBoth && value.Both.len > 0)",
		"X::AnyFromJsonExact(value.Raw)",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated RawMessage mapper missing %q:\n%s", want, generated)
		}
	}
}

func TestGooseStructMapperRawMessageGoOracle(t *testing.T) {
	value := SX{
		"payload": json.RawMessage(`{"decimal":1.2300e-4,"integer":9007199254740993}`),
	}
	got, ok := value.IntoJson()
	if !ok {
		t.Fatal("IntoJson rejected a valid json.RawMessage")
	}
	want := `{"payload":{"decimal":1.2300e-4,"integer":9007199254740993}}`
	if got != want {
		t.Fatalf("IntoJson() = %s, want %s", got, want)
	}
}

func TestGooseStructMapperJSONRawMessageOmitOracle(t *testing.T) {
	type values struct {
		Plain        json.RawMessage  `json:"plain"`
		EmptyOmit    json.RawMessage  `json:"emptyOmit,omitempty"`
		Zero         json.RawMessage  `json:"zero,omitzero"`
		Both         json.RawMessage  `json:"both,omitempty,omitzero"`
		Optional     *json.RawMessage `json:"optional,omitempty"`
		OptionalZero *json.RawMessage `json:"optionalZero,omitzero"`
	}
	zeroJSON, err := json.Marshal(values{})
	if err != nil || string(zeroJSON) != `{"plain":null}` {
		t.Fatalf("zero RawMessage fields = %s, %v", zeroJSON, err)
	}
	var nilRaw json.RawMessage
	emptyJSON, err := json.Marshal(values{
		EmptyOmit: json.RawMessage{}, Both: json.RawMessage{}, Optional: &nilRaw, OptionalZero: &nilRaw,
	})
	if err != nil || string(emptyJSON) != `{"plain":null,"optional":null,"optionalZero":null}` {
		t.Fatalf("empty and pointer RawMessage fields = %s, %v", emptyJSON, err)
	}
	populatedJSON, err := json.Marshal(values{
		Plain: json.RawMessage(`[1,2]`), EmptyOmit: json.RawMessage(`true`),
		Zero: json.RawMessage(`{"zero":3}`), Both: json.RawMessage(`"both"`),
	})
	if err != nil || string(populatedJSON) != `{"plain":[1,2],"emptyOmit":true,"zero":{"zero":3},"both":"both"}` {
		t.Fatalf("populated RawMessage fields = %s, %v", populatedJSON, err)
	}
	type zeroRaw struct {
		Value json.RawMessage `json:",omitzero"`
	}
	if _, err := json.Marshal(zeroRaw{Value: json.RawMessage{}}); err == nil {
		t.Fatal("non-nil empty RawMessage with omitzero unexpectedly marshaled")
	}
}

func gooseMapperTimeFixtureSource() []byte {
	return []byte("package example\n" +
		"import (\nclock \"time\"\npayloadjson \"encoding/json\"\n)\n" +
		"type Audit struct {\n" +
		"When clock.Time `json:\"when\"`\n" +
		"OptionalTime *clock.Time `json:\"optionalTime\"`\n" +
		"History []clock.Time `json:\"history\"`\n" +
		"ByName map[string]clock.Time `json:\"byName\"`\n" +
		"Fixed [2]clock.Time `json:\"fixed\"`\n" +
		"RawPayload payloadjson.RawMessage `json:\"rawPayload\"`\n" +
		"RawPayloadOmitEmpty payloadjson.RawMessage `json:\"rawPayloadOmitEmpty,omitempty\"`\n" +
		"RawPayloadOmitZero payloadjson.RawMessage `json:\"rawPayloadOmitZero,omitzero\"`\n" +
		"RawPayloadBoth payloadjson.RawMessage `json:\"rawPayloadBoth,omitempty,omitzero\"`\n" +
		"OptionalRawPayload *payloadjson.RawMessage `json:\"optionalRawPayload,omitempty\"`\n" +
		"RawPayloads []payloadjson.RawMessage `json:\"rawPayloads\"`\n" +
		"FixedRawPayloads [2]payloadjson.RawMessage `json:\"fixedRawPayloads\"`\n" +
		"RawPayloadByName map[string]payloadjson.RawMessage `json:\"rawPayloadByName\"`\n" +
		"}\n")
}

const gooseMapperTimeFixtureMain = `fn main() {
    let created = X::Timestamp { UnixSeconds: 1709258584, Nanoseconds: 123456789 };
    let before_epoch = X::Timestamp { UnixSeconds: -1, Nanoseconds: 987654321 };
    let raw_nested, raw_nested_valid = X::AnyFromJsonExact("{\"decimal\":1.2300e-4,\"integer\":9007199254740993}");
    let raw_sequence, raw_sequence_valid = X::AnyFromJsonExact("[null,{\"signedZero\":-0}]");
    assert(raw_nested_valid && raw_sequence_valid);
    var raw_values_builder = X::AnyArrayBegin();
    assert(X::AnyArrayAppend(raw_values_builder, raw_nested));
    assert(X::AnyArrayAppend(raw_values_builder, raw_sequence));
    let raw_values = X::AnyArrayFinish(raw_values_builder);
    var raw_map_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(raw_map_builder, "nested", raw_nested));
    assert(X::AnyMapAppendString(raw_map_builder, "sequence", raw_sequence));
    let raw_by_name = X::AnyMapFinish(raw_map_builder);
    var history: X::Timestamp[>..] = [];
    history.push(created);
    history.push(before_epoch);
    var by_name_builder = X::AnyMapBegin();
    let by_name_timestamp = X::AnyTimestamp(created);
    assert(X::AnyMapAppendString(by_name_builder, "primary", by_name_timestamp));
    let by_name = X::AnyMapFinish(by_name_builder);
    var source = AuditRecord {
        When: created,
        hasOptionalTime: true,
        OptionalTime: before_epoch,
        isNilHistory: false,
        Fixed: [created, before_epoch],
        isNilRawPayload: false,
        isNilRawPayloadOmitEmpty: false,
        isNilRawPayloadOmitZero: false,
        isNilRawPayloadBoth: false,
        History: copy(history),
        ByName: copy(by_name),
        RawPayload: "{\"decimal\":1.2300e-4,\"integer\":9007199254740993}",
        RawPayloadOmitEmpty: "true",
        RawPayloadOmitZero: "{\"zero\":3}",
        RawPayloadBoth: "\"both\"",
        RawPayloads: copy(raw_values),
        FixedRawPayloads: copy(raw_values),
        RawPayloadByName: copy(raw_by_name),
        ..
    };

    let value = AuditRecordToAny(source);
    assert(X::AnyIsValid(value));
    let encoded_when, when_found = X::AnyMapGetString(value, "when");
    let encoded_time = X::AnyMessagePack(encoded_when);
    assert(when_found && encoded_time == "\xD7\xFF\x1D\x6F\x34\x54\x65\xE1\x37\x58");
    let when_json, when_json_valid = X::AnyToJson(encoded_when);
    assert(when_json_valid && when_json == "\"2024-03-01T02:03:04.123456789Z\"");
    let encoded_history, history_found = X::AnyMapGetString(value, "history");
    let history_count, history_valid = X::AnyArrayLen(encoded_history);
    assert(history_found && history_valid && history_count == 2);
    let encoded_fixed, fixed_found = X::AnyMapGetString(value, "fixed");
    let fixed_count, fixed_valid = X::AnyArrayLen(encoded_fixed);
    assert(fixed_found && fixed_valid && fixed_count == 2);
    let encoded_optional, optional_found = X::AnyMapGetString(value, "optionalTime");
    assert(optional_found && X::AnyKind(encoded_optional) == X::AnyKindExtension);
    let encoded_raw, raw_found = X::AnyMapGetString(value, "rawPayload");
    let encoded_raw_text, encoded_raw_valid = X::AnyToJson(encoded_raw);
    assert(raw_found && encoded_raw_valid && encoded_raw_text == source.RawPayload);
    let raw_omit_empty, raw_omit_empty_found = X::AnyMapGetString(value, "rawPayloadOmitEmpty");
    let raw_omit_empty_text, raw_omit_empty_valid = X::AnyToJson(raw_omit_empty);
    let raw_omit_zero, raw_omit_zero_found = X::AnyMapGetString(value, "rawPayloadOmitZero");
    let raw_omit_zero_text, raw_omit_zero_valid = X::AnyToJson(raw_omit_zero);
    let raw_both, raw_both_found = X::AnyMapGetString(value, "rawPayloadBoth");
    let raw_both_text, raw_both_valid = X::AnyToJson(raw_both);
    let _, optional_raw_found = X::AnyMapGetString(value, "optionalRawPayload");
    assert(raw_omit_empty_found && raw_omit_empty_valid && raw_omit_empty_text == "true");
    assert(raw_omit_zero_found && raw_omit_zero_valid && raw_omit_zero_text == "{\"zero\":3}");
    assert(raw_both_found && raw_both_valid && raw_both_text == "\"both\"");
    assert(!optional_raw_found);
    let encoded_raw_values, raw_values_found = X::AnyMapGetString(value, "rawPayloads");
    let encoded_raw_values_text, encoded_raw_values_valid = X::AnyToJson(encoded_raw_values);
    assert(raw_values_found && encoded_raw_values_valid && encoded_raw_values_text == "[{\"decimal\":1.2300e-4,\"integer\":9007199254740993},[null,{\"signedZero\":-0}]]");
    let encoded_fixed_raw, fixed_raw_found = X::AnyMapGetString(value, "fixedRawPayloads");
    let encoded_fixed_raw_text, encoded_fixed_raw_valid = X::AnyToJson(encoded_fixed_raw);
    assert(fixed_raw_found && encoded_fixed_raw_valid && encoded_fixed_raw_text == encoded_raw_values_text);
    let encoded_raw_map, raw_map_found = X::AnyMapGetString(value, "rawPayloadByName");
    let encoded_raw_map_text, encoded_raw_map_valid = X::AnyToJson(encoded_raw_map);
    assert(raw_map_found && encoded_raw_map_valid && encoded_raw_map_text == "{\"nested\":{\"decimal\":1.2300e-4,\"integer\":9007199254740993},\"sequence\":[null,{\"signedZero\":-0}]}");
    let nested_json, nested_json_valid = X::AnyToJson(value);
    let nested_json5, nested_json5_valid = X::AnyToJson5(value);
    let nested_yaml, nested_yaml_valid = X::AnyToYaml(value);
    assert(nested_json_valid && find(nested_json, "\"primary\":\"2024-03-01T02:03:04.123456789Z\"") >= 0);
    assert(nested_json5_valid && find(nested_json5, "\"primary\":\"2024-03-01T02:03:04.123456789Z\"") >= 0);
    assert(nested_yaml_valid && find(nested_yaml, "2024-03-01T02:03:04.123456789Z") >= 0);
    let zero_time_any = X::AnyTimestamp(X::Timestamp { .. });
    let zero_time_json, zero_time_json_valid = X::AnyToJson(zero_time_any);
    assert(zero_time_json_valid && zero_time_json == "\"0001-01-01T00:00:00Z\"");

    var decoded = AuditRecord { .. };
    assert(AuditRecordFromAny(value, decoded));
    assert(decoded.When.UnixSeconds == created.UnixSeconds && decoded.When.Nanoseconds == created.Nanoseconds);
    assert(decoded.hasOptionalTime && decoded.OptionalTime.UnixSeconds == -1 && decoded.OptionalTime.Nanoseconds == 987654321);
    assert(decoded.History.len == 2 && decoded.History[1].UnixSeconds == -1 && decoded.History[1].Nanoseconds == 987654321);
    assert(decoded.Fixed[0].UnixSeconds == created.UnixSeconds && decoded.Fixed[0].Nanoseconds == 123456789);
    assert(decoded.Fixed[1].UnixSeconds == -1 && decoded.Fixed[1].Nanoseconds == 987654321);
    assert(decoded.RawPayload == source.RawPayload);
    let decoded_raw_values_text, decoded_raw_values_valid = X::AnyToJson(decoded.RawPayloads);
    let decoded_fixed_raw_text, decoded_fixed_raw_valid = X::AnyToJson(decoded.FixedRawPayloads);
    let decoded_raw_map_text, decoded_raw_map_valid = X::AnyToJson(decoded.RawPayloadByName);
    assert(decoded_raw_values_valid && decoded_raw_values_text == encoded_raw_values_text);
    assert(decoded_fixed_raw_valid && decoded_fixed_raw_text == encoded_fixed_raw_text);
    assert(decoded_raw_map_valid && decoded_raw_map_text == encoded_raw_map_text);
    let decoded_by_name, decoded_by_name_found = X::AnyMapGetString(decoded.ByName, "primary");
    let decoded_by_name_time, decoded_by_name_valid = X::ToTime(decoded_by_name);
    assert(decoded_by_name_found && decoded_by_name_valid);
    assert(decoded_by_name_time.UnixSeconds == created.UnixSeconds && decoded_by_name_time.Nanoseconds == created.Nanoseconds);

    let json_time_patch, json_time_valid = X::AnyMapFromJson("{\"when\":\"2024-03-01T02:33:04.123456789+00:30\"}");
    assert(json_time_valid && AuditRecordFromAny(json_time_patch, decoded));
    assert(decoded.When.UnixSeconds == created.UnixSeconds && decoded.When.Nanoseconds == created.Nanoseconds);
    let null_pointer_patch, null_pointer_valid = X::AnyMapFromJson("{\"optionalTime\":null}");
    assert(null_pointer_valid && AuditRecordFromAny(null_pointer_patch, decoded));
    assert(!decoded.hasOptionalTime);
    let raw_null_patch, raw_null_valid = X::AnyMapFromJson("{\"rawPayload\":null}");
    assert(raw_null_valid && AuditRecordFromAny(raw_null_patch, decoded));
    assert(!decoded.isNilRawPayload && decoded.RawPayload == "null");
    let raw_null_pointer_patch, raw_null_pointer_valid = X::AnyMapFromJson("{\"optionalRawPayload\":null}");
    assert(raw_null_pointer_valid && AuditRecordFromAny(raw_null_pointer_patch, decoded));
    assert(!decoded.hasOptionalRawPayload && decoded.isNilOptionalRawPayload);
    let invalid_time_patch, invalid_time_valid = X::AnyMapFromJson("{\"when\":\"2024-02-30T00:00:00Z\"}");
    assert(invalid_time_valid && !AuditRecordFromAny(invalid_time_patch, decoded));
    assert(decoded.When.UnixSeconds == created.UnixSeconds && decoded.When.Nanoseconds == created.Nanoseconds);
    var invalid_raw_source = AuditRecord { .. };
    invalid_raw_source.RawPayload = "{\"bad\":]";
    invalid_raw_source.isNilRawPayload = false;
    let invalid_raw_any = AuditRecordToAny(invalid_raw_source);
    assert(!X::AnyIsValid(invalid_raw_any));
    var empty_raw_source = AuditRecord { .. };
    empty_raw_source.RawPayload = [];
    empty_raw_source.isNilRawPayload = false;
    let empty_raw_any = AuditRecordToAny(empty_raw_source);
    assert(!X::AnyIsValid(empty_raw_any));
    var omitted_empty_raw_source = AuditRecord { .. };
    omitted_empty_raw_source.RawPayloadOmitEmpty = [];
    omitted_empty_raw_source.isNilRawPayloadOmitEmpty = false;
    omitted_empty_raw_source.RawPayloadBoth = [];
    omitted_empty_raw_source.isNilRawPayloadBoth = false;
    let omitted_empty_raw_any = AuditRecordToAny(omitted_empty_raw_source);
    assert(X::AnyIsValid(omitted_empty_raw_any));
    let _, omitted_empty_raw_found = X::AnyMapGetString(omitted_empty_raw_any, "rawPayloadOmitEmpty");
    let _, omitted_both_raw_found = X::AnyMapGetString(omitted_empty_raw_any, "rawPayloadBoth");
    assert(!omitted_empty_raw_found && !omitted_both_raw_found);
    var zero_empty_raw_source = AuditRecord { .. };
    zero_empty_raw_source.RawPayloadOmitZero = [];
    zero_empty_raw_source.isNilRawPayloadOmitZero = false;
    let zero_empty_raw_any = AuditRecordToAny(zero_empty_raw_source);
    assert(!X::AnyIsValid(zero_empty_raw_any));
    var pointer_nil_raw_source = AuditRecord { .. };
    pointer_nil_raw_source.hasOptionalRawPayload = true;
    let pointer_nil_raw_any = AuditRecordToAny(pointer_nil_raw_source);
    let pointer_nil_raw, pointer_nil_raw_found = X::AnyMapGetString(pointer_nil_raw_any, "optionalRawPayload");
    assert(pointer_nil_raw_found && X::AnyIsNull(pointer_nil_raw));
    var zero_raw_source = AuditRecord { .. };
    let zero_raw_any = AuditRecordToAny(zero_raw_source);
    let zero_raw_value, zero_raw_found = X::AnyMapGetString(zero_raw_any, "rawPayload");
    assert(zero_raw_found && X::AnyIsNull(zero_raw_value));
    print("Gotro Goose time mapper tests: ok");
}`

func TestGenerateGooseStructMapperSourceTimeDuration(t *testing.T) {
	source := []byte("package example\n" +
		"import clock \"time\"\n" +
		"type RetryPolicy struct {\n" +
		"Timeout clock.Duration `json:\"timeout\"`\n" +
		"Optional *clock.Duration `json:\"optional\"`\n" +
		"Steps []clock.Duration `json:\"steps\"`\n" +
		"ByName map[string]clock.Duration `json:\"byName\"`\n" +
		"}\n")
	generated, err := GenerateGooseStructMapperSource(source, GooseStructMapperOptions{TypeName: "RetryPolicy"})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource: %v", err)
	}
	for _, want := range []string{
		"Timeout:",
		"Optional:",
		"Steps:",
		"ByName:",
		"i64[>..]",
		"X::Any   = X::AnyNull()",
		"X::AnyInt(value.Timeout)",
		"X::AnyAsInt(item_0)",
		"X::AnyInt(element_",
	} {
		if !strings.Contains(generated, want) {
			t.Errorf("generated mapper missing %q:\n%s", want, generated)
		}
	}
}

const gooseMapperCollectionsFixtureMain = `fn main() {
    var zero_value = AccountRecord { .. };
    zero_value.Amount = "0";
    zero_value.FixedAmounts = A::NewStringList();
    A::StringListPush(zero_value.FixedAmounts, "0");
    A::StringListPush(zero_value.FixedAmounts, "0");
    let zero_value_any = AccountRecordToAny(zero_value);
    assert(X::AnyIsValid(zero_value_any));
    let zero_empty_scores, zero_empty_scores_found = X::AnyMapGetString(zero_value_any, "emptyScores");
    let zero_empty_names, zero_empty_names_found = X::AnyMapGetString(zero_value_any, "emptyNames");
    let zero_empty_score_count, zero_empty_scores_valid = X::AnyArrayLen(zero_empty_scores);
    let zero_empty_name_count, zero_empty_names_valid = X::AnyArrayLen(zero_empty_names);
    assert(zero_empty_scores_found && zero_empty_scores_valid && zero_empty_score_count == 0);
    assert(zero_empty_names_found && zero_empty_names_valid && zero_empty_name_count == 0);
    let zero_amount, zero_amount_found = X::AnyMapGetString(zero_value_any, "amount");
    let zero_amount_text, zero_amount_valid = X::AnyAsJsonNumber(zero_amount);
    assert(zero_amount_found && zero_amount_valid && zero_amount_text == "0");
    var zero_roundtrip = AccountRecord { .. };
    assert(AccountRecordFromAny(zero_value_any, zero_roundtrip));
    let zero_roundtrip_any = AccountRecordToAny(zero_roundtrip);
    let roundtrip_empty_scores, roundtrip_empty_scores_found = X::AnyMapGetString(zero_roundtrip_any, "emptyScores");
    let roundtrip_empty_count, roundtrip_empty_valid = X::AnyArrayLen(roundtrip_empty_scores);
    assert(roundtrip_empty_scores_found && roundtrip_empty_valid && roundtrip_empty_count == 0);
    let bad_empty_scores, bad_empty_scores_valid = X::AnyMapFromJson("{\"emptyScores\":[1]}");
    assert(bad_empty_scores_valid && !AccountRecordFromAny(bad_empty_scores, zero_roundtrip));
    let bad_empty_score_value, bad_empty_score_found = X::AnyMapGetString(bad_empty_scores, "emptyScores");
    var invalid_empty_score_record = AccountRecord { .. };
    invalid_empty_score_record.EmptyScores = copy(bad_empty_score_value);
    let invalid_empty_score_any = AccountRecordToAny(invalid_empty_score_record);
    assert(bad_empty_score_found && !X::AnyIsValid(invalid_empty_score_any));
    let bad_empty_names, bad_empty_names_valid = X::AnyMapFromJson("{\"emptyNames\":[\"unexpected\"]}");
    assert(bad_empty_names_valid && !AccountRecordFromAny(bad_empty_names, zero_roundtrip));
    let bad_empty_name_value, bad_empty_name_found = X::AnyMapGetString(bad_empty_names, "emptyNames");
    var invalid_empty_name_record = AccountRecord { .. };
    invalid_empty_name_record.EmptyNames = copy(bad_empty_name_value);
    let invalid_empty_name_any = AccountRecordToAny(invalid_empty_name_record);
    assert(bad_empty_name_found && !X::AnyIsValid(invalid_empty_name_any));
    let zero_fixed_names, zero_fixed_names_found = X::AnyMapGetString(zero_value_any, "fixedNames");
    let zero_fixed_count, zero_fixed_valid = X::AnyArrayLen(zero_fixed_names);
    let zero_fixed_name_0, zero_fixed_name_0_valid = X::AnyArrayAt(zero_fixed_names, 0);
    let zero_fixed_name_1, zero_fixed_name_1_valid = X::AnyArrayAt(zero_fixed_names, 1);
    assert(zero_fixed_names_found && zero_fixed_valid && zero_fixed_count == 2);
    assert(zero_fixed_name_0_valid && zero_fixed_name_1_valid);
    let zero_fixed_name_0_text, zero_fixed_name_0_text_valid = X::AnyAsString(zero_fixed_name_0);
    let zero_fixed_name_1_text, zero_fixed_name_1_text_valid = X::AnyAsString(zero_fixed_name_1);
    assert(zero_fixed_name_0_text_valid && zero_fixed_name_1_text_valid);
    assert(zero_fixed_name_0_text == "" && zero_fixed_name_1_text == "");
    let zero_fixed_contacts, zero_fixed_contacts_found = X::AnyMapGetString(zero_value_any, "fixedContacts");
    let zero_fixed_contact_count, zero_fixed_contacts_valid = X::AnyArrayLen(zero_fixed_contacts);
    let zero_fixed_contact, zero_fixed_contact_valid = X::AnyArrayAt(zero_fixed_contacts, 0);
    assert(zero_fixed_contacts_found && zero_fixed_contacts_valid && zero_fixed_contact_count == 2);
    assert(zero_fixed_contact_valid && X::AnyMapGetStringValue(zero_fixed_contact, "city") == "");
    let zero_fixed_score_groups, zero_fixed_score_groups_found = X::AnyMapGetString(zero_value_any, "fixedScoreGroups");
    let zero_fixed_group_count, zero_fixed_score_groups_valid = X::AnyArrayLen(zero_fixed_score_groups);
    let zero_fixed_group, zero_fixed_group_valid = X::AnyArrayAt(zero_fixed_score_groups, 0);
    assert(zero_fixed_score_groups_found && zero_fixed_score_groups_valid && zero_fixed_group_count == 2);
    assert(zero_fixed_group_valid && X::AnyIsNull(zero_fixed_group));
    let zero_fixed_matrix, zero_fixed_matrix_found = X::AnyMapGetString(zero_value_any, "fixedMatrix");
    let zero_fixed_row, zero_fixed_row_valid = X::AnyArrayAt(zero_fixed_matrix, 0);
    let zero_fixed_cell, zero_fixed_cell_valid = X::AnyArrayAt(zero_fixed_row, 1);
    let zero_fixed_cell_value, zero_fixed_cell_ok = X::AnyAsInt(zero_fixed_cell);
    assert(zero_fixed_matrix_found && zero_fixed_row_valid && zero_fixed_cell_valid && zero_fixed_cell_ok);
    assert(zero_fixed_cell_value == 0);
    let zero_contact_grid, zero_contact_grid_found = X::AnyMapGetString(zero_value_any, "fixedContactGrid");
    let zero_contact_grid_row, zero_contact_grid_row_valid = X::AnyArrayAt(zero_contact_grid, 0);
    let zero_contact_grid_cell, zero_contact_grid_cell_valid = X::AnyArrayAt(zero_contact_grid_row, 1);
    assert(zero_contact_grid_found && zero_contact_grid_row_valid && zero_contact_grid_cell_valid);
    assert(X::AnyMapGetStringValue(zero_contact_grid_cell, "city") == "");
    let zero_fixed_tag_groups, zero_fixed_tag_groups_found = X::AnyMapGetString(zero_value_any, "fixedTagGroups");
    let zero_fixed_tags, zero_fixed_tags_valid = X::AnyArrayAt(zero_fixed_tag_groups, 0);
    let zero_fixed_score_maps, zero_fixed_score_maps_found = X::AnyMapGetString(zero_value_any, "fixedScoreMaps");
    let zero_fixed_score_map, zero_fixed_score_map_valid = X::AnyArrayAt(zero_fixed_score_maps, 0);
    assert(zero_fixed_tag_groups_found && zero_fixed_tags_valid && X::AnyIsNull(zero_fixed_tags));
    assert(zero_fixed_score_maps_found && zero_fixed_score_map_valid && X::AnyIsNull(zero_fixed_score_map));

    var source = AccountRecord { .. };
    source.Profile.City = "Jakarta";
    source.Timeout = 5000000000;
    source.hasOptionalTimeout = true;
    source.OptionalTimeout = 250000000;
    source.Amount = "123456789012345678901234567890.123456789e+321";
    A::StringListPush(source.Numbers, "0.0000000000000000001");
    A::StringListPush(source.Numbers, "-98765432109876543210.0123456789e-123");
    source.isNilNumbers = false;
    source.FixedAmounts = A::NewStringList();
    A::StringListPush(source.FixedAmounts, "1.2300e-4");
    A::StringListPush(source.FixedAmounts, "-0");
    let source_number_map, source_number_map_valid = X::AnyFromJsonExact("{\"large\":123456789012345678901234567890,\"ratio\":1.2300e-4}");
    assert(source_number_map_valid);
    source.NumberByName = copy(source_number_map);
    source.hasOptionalAmount = true;
    source.OptionalAmount = "1.2300e-4";
    source.Intervals.push(100000000);
    source.Intervals.push(250000000);
    source.isNilIntervals = false;
    var timeout_map_builder = X::AnyMapBegin();
    let short_timeout = X::AnyInt(1000000);
    let long_timeout = X::AnyInt(3000000000);
    assert(X::AnyMapAppendString(timeout_map_builder, "short", short_timeout));
    assert(X::AnyMapAppendString(timeout_map_builder, "long", long_timeout));
    source.Timeouts = X::AnyMapFinish(timeout_map_builder);
    assert(X::AnyIsNull(source.Contacts));
    var contacts_builder = X::AnyArrayBegin();
    var bandung_address = AccountRecord_Address { .. };
    bandung_address.City = "Bandung";
    var surabaya_address = AccountRecord_Address { .. };
    surabaya_address.City = "Surabaya";
    let bandung = AccountRecord_AddressToAny(bandung_address);
    let surabaya = AccountRecord_AddressToAny(surabaya_address);
    assert(X::AnyArrayAppend(contacts_builder, bandung));
    assert(X::AnyArrayAppend(contacts_builder, surabaya));
    source.Contacts = X::AnyArrayFinish(contacts_builder);
    let fixed_composite_values, fixed_composite_values_valid = X::AnyMapFromJson(
        "{\"fixedContacts\":[{\"city\":\"Oslo\"},{\"city\":\"Kyoto\"}],\"fixedContactGrid\":[[{\"city\":\"Paris\"},{\"city\":\"Seoul\"}],[{\"city\":\"Lima\"},{\"city\":\"Tokyo\"}]],\"fixedScoreGroups\":[[-32768,32767],[]],\"fixedMatrix\":[[1,2,3],[4,5,6]],\"fixedTagGroups\":[[\"jazz\",\"rock\"],[\"gospel\"]],\"fixedScoreMaps\":[{\"practice\":[7,8]},{\"show\":[9]}]}",
    );
    assert(fixed_composite_values_valid);
    let fixed_contacts_value, fixed_contacts_value_found = X::AnyMapGetString(fixed_composite_values, "fixedContacts");
    let fixed_score_groups_value, fixed_score_groups_value_found = X::AnyMapGetString(fixed_composite_values, "fixedScoreGroups");
    let fixed_matrix_value, fixed_matrix_value_found = X::AnyMapGetString(fixed_composite_values, "fixedMatrix");
    let fixed_contact_grid_value, fixed_contact_grid_value_found = X::AnyMapGetString(fixed_composite_values, "fixedContactGrid");
    let fixed_tag_groups_value, fixed_tag_groups_value_found = X::AnyMapGetString(fixed_composite_values, "fixedTagGroups");
    let fixed_score_maps_value, fixed_score_maps_value_found = X::AnyMapGetString(fixed_composite_values, "fixedScoreMaps");
    assert(fixed_contacts_value_found && fixed_score_groups_value_found && fixed_matrix_value_found && fixed_contact_grid_value_found);
    assert(fixed_tag_groups_value_found && fixed_score_maps_value_found);
    source.FixedContacts = copy(fixed_contacts_value);
    source.FixedScoreGroups = copy(fixed_score_groups_value);
    source.FixedMatrix = copy(fixed_matrix_value);
    source.FixedContactGrid = copy(fixed_contact_grid_value);
    source.FixedTagGroups = copy(fixed_tag_groups_value);
    source.FixedScoreMaps = copy(fixed_score_maps_value);
    let source_fixed_contact_count, source_fixed_contacts_valid = X::AnyArrayLen(source.FixedContacts);
    let source_fixed_group_count, source_fixed_groups_valid = X::AnyArrayLen(source.FixedScoreGroups);
    let source_fixed_matrix_count, source_fixed_matrix_valid = X::AnyArrayLen(source.FixedMatrix);
    let source_contact_grid_count, source_contact_grid_valid = X::AnyArrayLen(source.FixedContactGrid);
    let source_fixed_contact, source_fixed_contact_valid = X::AnyArrayAt(source.FixedContacts, 0);
    assert(source_fixed_contact_valid && X::AnyMapGetStringValue(source_fixed_contact, "city") == "Oslo");
    assert(source_fixed_contacts_valid && source_fixed_contact_count == 2);
    assert(source_fixed_groups_valid && source_fixed_group_count == 2);
    assert(source_fixed_matrix_valid && source_fixed_matrix_count == 2);
    assert(source_contact_grid_valid && source_contact_grid_count == 2);
    var invalid_fixed_composite_source = AccountRecord { .. };
    invalid_fixed_composite_source.FixedContacts = X::AnyEmptyArray();
    let invalid_fixed_composite = AccountRecordToAny(invalid_fixed_composite_source);
    assert(!X::AnyIsValid(invalid_fixed_composite));
    var invalid_fixed_contact_source = AccountRecord { .. };
    let invalid_fixed_contact_values, invalid_fixed_contact_values_valid = X::AnyMapFromJson("{\"fixedContacts\":[{\"city\":1},{\"city\":\"Kyoto\"}]}");
    let invalid_fixed_contact_value, invalid_fixed_contact_found = X::AnyMapGetString(invalid_fixed_contact_values, "fixedContacts");
    assert(invalid_fixed_contact_values_valid && invalid_fixed_contact_found);
    invalid_fixed_contact_source.FixedContacts = copy(invalid_fixed_contact_value);
    let invalid_fixed_contact = AccountRecordToAny(invalid_fixed_contact_source);
    assert(!X::AnyIsValid(invalid_fixed_contact));
    var invalid_fixed_group_source = AccountRecord { .. };
    let invalid_fixed_group_values, invalid_fixed_group_values_valid = X::AnyMapFromJson("{\"fixedScoreGroups\":[[-32768,32768],[]]}");
    let invalid_fixed_group_value, invalid_fixed_group_found = X::AnyMapGetString(invalid_fixed_group_values, "fixedScoreGroups");
    assert(invalid_fixed_group_values_valid && invalid_fixed_group_found);
    invalid_fixed_group_source.FixedScoreGroups = copy(invalid_fixed_group_value);
    let invalid_fixed_group = AccountRecordToAny(invalid_fixed_group_source);
    assert(!X::AnyIsValid(invalid_fixed_group));
    var invalid_fixed_matrix_source = AccountRecord { .. };
    let invalid_fixed_matrix_values, invalid_fixed_matrix_values_valid = X::AnyMapFromJson("{\"fixedMatrix\":[[1,2],[3,4,5]]}");
    let invalid_fixed_matrix_value, invalid_fixed_matrix_found = X::AnyMapGetString(invalid_fixed_matrix_values, "fixedMatrix");
    assert(invalid_fixed_matrix_values_valid && invalid_fixed_matrix_found);
    invalid_fixed_matrix_source.FixedMatrix = copy(invalid_fixed_matrix_value);
    let invalid_fixed_matrix = AccountRecordToAny(invalid_fixed_matrix_source);
    assert(!X::AnyIsValid(invalid_fixed_matrix));
    var invalid_fixed_score_map_source = AccountRecord { .. };
    let invalid_fixed_score_map_values, invalid_fixed_score_map_values_valid = X::AnyMapFromJson("{\"fixedScoreMaps\":[{\"practice\":[32768]},{}]}");
    let invalid_fixed_score_map_value, invalid_fixed_score_map_found = X::AnyMapGetString(invalid_fixed_score_map_values, "fixedScoreMaps");
    assert(invalid_fixed_score_map_values_valid && invalid_fixed_score_map_found);
    invalid_fixed_score_map_source.FixedScoreMaps = copy(invalid_fixed_score_map_value);
    let invalid_fixed_score_map = AccountRecordToAny(invalid_fixed_score_map_source);
    assert(!X::AnyIsValid(invalid_fixed_score_map));
    var invalid_fixed_tag_source = AccountRecord { .. };
    let invalid_fixed_tag_values, invalid_fixed_tag_values_valid = X::AnyMapFromJson("{\"fixedTagGroups\":[[\"ok\",1],[]]}");
    let invalid_fixed_tag_value, invalid_fixed_tag_found = X::AnyMapGetString(invalid_fixed_tag_values, "fixedTagGroups");
    assert(invalid_fixed_tag_values_valid && invalid_fixed_tag_found);
    invalid_fixed_tag_source.FixedTagGroups = copy(invalid_fixed_tag_value);
    let invalid_fixed_tag = AccountRecordToAny(invalid_fixed_tag_source);
    assert(!X::AnyIsValid(invalid_fixed_tag));
    source.Tags = A::NewStringList();
    A::StringListPush(source.Tags, "music");
    A::StringListPush(source.Tags, "code");
    source.isNilTags = false;
    source.Scores.push(-7);
    source.Scores.push(12);
    source.isNilScores = false;
    source.FixedScores[0] = -32768;
    source.FixedScores[1] = 12;
    source.FixedScores[2] = 32767;
    source.FixedBytes[0] = 0;
    source.FixedBytes[1] = 1;
    source.FixedBytes[2] = 128;
    source.FixedBytes[3] = 255;
    source.FixedFlags[0] = true;
    source.FixedFlags[1] = false;
    source.FixedRates[0] = -1.25;
    source.FixedRates[1] = 2.5;
    source.FixedNames = A::NewStringList();
    A::StringListPush(source.FixedNames, "primary");
    A::StringListPush(source.FixedNames, "alternate");
    source.hasOptionalCodes = true;
    source.OptionalCodes[0] = 0;
    source.OptionalCodes[1] = 65535;
    source.hasOptionalNames = true;
    source.OptionalNames = A::NewStringList();
    A::StringListPush(source.OptionalNames, "first");
    A::StringListPush(source.OptionalNames, "second");
    var flags_builder = X::AnyMapBegin();
    let enabled_flag = X::AnyBool(true);
    let beta_flag = X::AnyBool(false);
    assert(X::AnyMapAppendString(flags_builder, "enabled", enabled_flag));
    assert(X::AnyMapAppendString(flags_builder, "beta", beta_flag));
    source.Flags = X::AnyMapFinish(flags_builder);
    var aliases_builder = X::AnyMapBegin();
    var aliases = X::AnyArrayBegin();
    let alias_kyz = X::AnyString("kyz");
    let alias_kokizzu = X::AnyString("kokizzu");
    assert(X::AnyArrayAppend(aliases, alias_kyz));
    assert(X::AnyArrayAppend(aliases, alias_kokizzu));
    let artist_aliases = X::AnyArrayFinish(aliases);
    assert(X::AnyMapAppendString(aliases_builder, "artist", artist_aliases));
    source.Aliases = X::AnyMapFinish(aliases_builder);
    var score_groups_builder = X::AnyMapBegin();
    var scores_for_jazz = X::AnyArrayBegin();
    let jazz_first_score = X::AnyInt(-12);
    let jazz_last_score = X::AnyInt(32767);
    assert(X::AnyArrayAppend(scores_for_jazz, jazz_first_score));
    assert(X::AnyArrayAppend(scores_for_jazz, jazz_last_score));
    let jazz_score_values = X::AnyArrayFinish(scores_for_jazz);
    assert(X::AnyMapAppendString(score_groups_builder, "jazz", jazz_score_values));
    source.ScoreGroups = X::AnyMapFinish(score_groups_builder);
    var nested_scores_builder = X::AnyMapBegin();
    var nested_runs = X::AnyArrayBegin();
    var first_run = X::AnyArrayBegin();
    let first_run_low = X::AnyInt(-32768);
    let first_run_high = X::AnyInt(12);
    assert(X::AnyArrayAppend(first_run, first_run_low));
    assert(X::AnyArrayAppend(first_run, first_run_high));
    let first_run_value = X::AnyArrayFinish(first_run);
    assert(X::AnyArrayAppend(nested_runs, first_run_value));
    var second_run = X::AnyArrayBegin();
    let second_run_high = X::AnyInt(32767);
    assert(X::AnyArrayAppend(second_run, second_run_high));
    let second_run_value = X::AnyArrayFinish(second_run);
    assert(X::AnyArrayAppend(nested_runs, second_run_value));
    let nested_runs_value = X::AnyArrayFinish(nested_runs);
    assert(X::AnyMapAppendString(nested_scores_builder, "practice", nested_runs_value));
    source.NestedScores = X::AnyMapFinish(nested_scores_builder);
    let fixed_collection_values, fixed_collection_values_valid = X::AnyMapFromJson(
        "{\"pairs\":[[-32768,32767]],\"scoresByName\":{\"practice\":[0,12]},\"namesByLabel\":{\"primary\":[\"first\",\"second\"]}}",
    );
    assert(fixed_collection_values_valid);
    let fixed_score_pairs, fixed_score_pairs_found = X::AnyMapGetString(fixed_collection_values, "pairs");
    let fixed_scores_by_name, fixed_scores_by_name_found = X::AnyMapGetString(fixed_collection_values, "scoresByName");
    let fixed_names_by_label, fixed_names_by_label_found = X::AnyMapGetString(fixed_collection_values, "namesByLabel");
    assert(fixed_score_pairs_found && fixed_scores_by_name_found && fixed_names_by_label_found);
    source.FixedScorePairs = copy(fixed_score_pairs);
    source.FixedScoresByName = copy(fixed_scores_by_name);
    source.FixedNamesByLabel = copy(fixed_names_by_label);
    var labels_builder = X::AnyMapBegin();
    let primary_label = X::AnyString("music");
    assert(X::AnyMapAppendString(labels_builder, "primary", primary_label));
    source.Labels = X::AnyMapFinish(labels_builder);
    source.hasNickname = true;
    source.Nickname = "Kyz";

    let value = AccountRecordToAny(source);
    assert(X::AnyKind(value) == X::AnyKindMap);
    let fixed_names, fixed_names_found = X::AnyMapGetString(value, "fixedNames");
    let fixed_names_count, fixed_names_valid = X::AnyArrayLen(fixed_names);
    let fixed_name_0, fixed_name_0_valid = X::AnyArrayAt(fixed_names, 0);
    let fixed_name_1, fixed_name_1_valid = X::AnyArrayAt(fixed_names, 1);
    let fixed_name_0_value, fixed_name_0_string = X::AnyAsString(fixed_name_0);
    let fixed_name_1_value, fixed_name_1_string = X::AnyAsString(fixed_name_1);
    assert(fixed_names_found && fixed_names_valid && fixed_names_count == 2);
    assert(fixed_name_0_valid && fixed_name_1_valid && fixed_name_0_string && fixed_name_1_string);
    assert(fixed_name_0_value == "primary" && fixed_name_1_value == "alternate");
    let fixed_contacts, fixed_contacts_found = X::AnyMapGetString(value, "fixedContacts");
    let fixed_contact_count, fixed_contacts_valid = X::AnyArrayLen(fixed_contacts);
    let fixed_contact, fixed_contact_valid = X::AnyArrayAt(fixed_contacts, 0);
    let fixed_contact_city = X::AnyMapGetStringValue(fixed_contact, "city");
    assert(fixed_contacts_found && fixed_contacts_valid && fixed_contact_count == 2);
    assert(fixed_contact_valid && fixed_contact_city == "Oslo");
    let fixed_score_groups, fixed_score_groups_found = X::AnyMapGetString(value, "fixedScoreGroups");
    let fixed_group_count, fixed_score_groups_valid = X::AnyArrayLen(fixed_score_groups);
    let fixed_group, fixed_group_valid = X::AnyArrayAt(fixed_score_groups, 0);
    let fixed_group_size, fixed_group_size_valid = X::AnyArrayLen(fixed_group);
    let fixed_group_high_any, fixed_group_high_valid = X::AnyArrayAt(fixed_group, 1);
    let fixed_group_high, fixed_group_high_ok = X::AnyAsInt(fixed_group_high_any);
    assert(fixed_score_groups_found && fixed_score_groups_valid && fixed_group_count == 2);
    assert(fixed_group_valid && fixed_group_size_valid && fixed_group_size == 2);
    assert(fixed_group_high_valid && fixed_group_high_ok && fixed_group_high == 32767);
    let fixed_matrix, fixed_matrix_found = X::AnyMapGetString(value, "fixedMatrix");
    let fixed_matrix_row, fixed_matrix_row_valid = X::AnyArrayAt(fixed_matrix, 1);
    let fixed_matrix_cell, fixed_matrix_cell_valid = X::AnyArrayAt(fixed_matrix_row, 2);
    let fixed_matrix_cell_value, fixed_matrix_cell_ok = X::AnyAsInt(fixed_matrix_cell);
    assert(fixed_matrix_found && fixed_matrix_row_valid && fixed_matrix_cell_valid && fixed_matrix_cell_ok);
    assert(fixed_matrix_cell_value == 6);
    let fixed_contact_grid, fixed_contact_grid_found = X::AnyMapGetString(value, "fixedContactGrid");
    let fixed_contact_grid_row, fixed_contact_grid_row_valid = X::AnyArrayAt(fixed_contact_grid, 1);
    let fixed_contact_grid_cell, fixed_contact_grid_cell_valid = X::AnyArrayAt(fixed_contact_grid_row, 1);
    assert(fixed_contact_grid_found && fixed_contact_grid_row_valid && fixed_contact_grid_cell_valid);
    assert(X::AnyMapGetStringValue(fixed_contact_grid_cell, "city") == "Tokyo");
    let fixed_tag_groups, fixed_tag_groups_found = X::AnyMapGetString(value, "fixedTagGroups");
    let fixed_tags, fixed_tags_valid = X::AnyArrayAt(fixed_tag_groups, 0);
    let fixed_tag, fixed_tag_valid = X::AnyArrayAt(fixed_tags, 1);
    let fixed_tag_value, fixed_tag_ok = X::AnyAsString(fixed_tag);
    assert(fixed_tag_groups_found && fixed_tags_valid && fixed_tag_valid && fixed_tag_ok && fixed_tag_value == "rock");
    let fixed_score_maps, fixed_score_maps_found = X::AnyMapGetString(value, "fixedScoreMaps");
    let fixed_score_map, fixed_score_map_valid = X::AnyArrayAt(fixed_score_maps, 1);
    let show_scores, show_scores_found = X::AnyMapGetString(fixed_score_map, "show");
    let show_score, show_score_valid = X::AnyArrayAt(show_scores, 0);
    let show_score_value, show_score_ok = X::AnyAsInt(show_score);
    assert(fixed_score_maps_found && fixed_score_map_valid && show_scores_found && show_score_valid && show_score_ok);
    assert(show_score_value == 9);
    let optional_names, optional_names_found = X::AnyMapGetString(value, "optionalNames");
    let optional_names_count, optional_names_valid = X::AnyArrayLen(optional_names);
    assert(optional_names_found && optional_names_valid && optional_names_count == 2);
    var invalid_fixed_names_source = source;
    invalid_fixed_names_source.FixedNames = A::NewStringList();
    A::StringListPush(invalid_fixed_names_source.FixedNames, "wrong length");
    let invalid_fixed_names = AccountRecordToAny(invalid_fixed_names_source);
    assert(!X::AnyIsValid(invalid_fixed_names));
    let profile, profile_found = X::AnyMapGetString(value, "profile");
    assert(profile_found && X::AnyMapGetStringValue(profile, "city") == "Jakarta");
    let timeout, timeout_found = X::AnyMapGetString(value, "timeout");
    let timeout_ns, timeout_valid = X::AnyAsInt(timeout);
    assert(timeout_found && timeout_valid && timeout_ns == 5000000000);
    let intervals, intervals_found = X::AnyMapGetString(value, "intervals");
    let interval_count, intervals_valid = X::AnyArrayLen(intervals);
    assert(intervals_found && intervals_valid && interval_count == 2);
    let contacts, contacts_found = X::AnyMapGetString(value, "contacts");
    let contact_count, contacts_valid = X::AnyArrayLen(contacts);
    assert(contacts_found && contacts_valid && contact_count == 2);
    let first_contact, first_contact_valid = X::AnyArrayAt(contacts, 0);
    let second_contact, second_contact_valid = X::AnyArrayAt(contacts, 1);
    assert(first_contact_valid && second_contact_valid);
    assert(X::AnyMapGetStringValue(first_contact, "city") == "Bandung");
    assert(X::AnyMapGetStringValue(second_contact, "city") == "Surabaya");
    let tags, tags_found = X::AnyMapGetString(value, "tags");
    let tag_count, tags_valid = X::AnyArrayLen(tags);
    assert(tags_found && tags_valid && tag_count == 2);
    let first_tag, first_tag_valid = X::AnyArrayAt(tags, 0);
    assert(first_tag_valid && X::ToS(first_tag) == "music");
    let scores, scores_found = X::AnyMapGetString(value, "scores");
    let score_count, scores_valid = X::AnyArrayLen(scores);
    assert(scores_found && scores_valid && score_count == 2);
    let fixed_scores, fixed_scores_found = X::AnyMapGetString(value, "fixedScores");
    let fixed_score_count, fixed_scores_valid = X::AnyArrayLen(fixed_scores);
    let fixed_score_0_any, fixed_score_0_valid = X::AnyArrayAt(fixed_scores, 0);
    let fixed_score_1_any, fixed_score_1_valid = X::AnyArrayAt(fixed_scores, 1);
    let fixed_score_2_any, fixed_score_2_valid = X::AnyArrayAt(fixed_scores, 2);
    let fixed_score_0, fixed_score_0_ok = X::AnyAsInt(fixed_score_0_any);
    let fixed_score_1, fixed_score_1_ok = X::AnyAsInt(fixed_score_1_any);
    let fixed_score_2, fixed_score_2_ok = X::AnyAsInt(fixed_score_2_any);
    assert(fixed_scores_found && fixed_scores_valid && fixed_score_count == 3);
    assert(fixed_score_0_valid && fixed_score_1_valid && fixed_score_2_valid);
    assert(fixed_score_0_ok && fixed_score_1_ok && fixed_score_2_ok);
    assert(fixed_score_0 == -32768 && fixed_score_1 == 12 && fixed_score_2 == 32767);
    let fixed_bytes, fixed_bytes_found = X::AnyMapGetString(value, "fixedBytes");
    let fixed_byte_count, fixed_bytes_valid = X::AnyArrayLen(fixed_bytes);
    let fixed_byte_3_any, fixed_byte_3_valid = X::AnyArrayAt(fixed_bytes, 3);
    let fixed_byte_3, fixed_byte_3_ok = X::AnyAsUInt(fixed_byte_3_any);
    assert(fixed_bytes_found && fixed_bytes_valid && fixed_byte_count == 4);
    assert(fixed_byte_3_valid && fixed_byte_3_ok && fixed_byte_3 == 255);
    let fixed_flags, fixed_flags_found = X::AnyMapGetString(value, "fixedFlags");
    let fixed_flag_count, fixed_flags_valid = X::AnyArrayLen(fixed_flags);
    let fixed_flag_0_any, fixed_flag_0_valid = X::AnyArrayAt(fixed_flags, 0);
    let fixed_flag_1_any, fixed_flag_1_valid = X::AnyArrayAt(fixed_flags, 1);
    let fixed_flag_0, fixed_flag_0_ok = X::AnyAsBool(fixed_flag_0_any);
    let fixed_flag_1, fixed_flag_1_ok = X::AnyAsBool(fixed_flag_1_any);
    assert(fixed_flags_found && fixed_flags_valid && fixed_flag_count == 2);
    assert(fixed_flag_0_valid && fixed_flag_1_valid && fixed_flag_0_ok && fixed_flag_1_ok);
    assert(fixed_flag_0 && !fixed_flag_1);
    let fixed_rates, fixed_rates_found = X::AnyMapGetString(value, "fixedRates");
    let fixed_rate_count, fixed_rates_valid = X::AnyArrayLen(fixed_rates);
    let fixed_rate_0_any, fixed_rate_0_valid = X::AnyArrayAt(fixed_rates, 0);
    let fixed_rate_1_any, fixed_rate_1_valid = X::AnyArrayAt(fixed_rates, 1);
    let fixed_rate_0, fixed_rate_0_ok = X::AnyAsFloat(fixed_rate_0_any);
    let fixed_rate_1, fixed_rate_1_ok = X::AnyAsFloat(fixed_rate_1_any);
    assert(fixed_rates_found && fixed_rates_valid && fixed_rate_count == 2);
    assert(fixed_rate_0_valid && fixed_rate_1_valid && fixed_rate_0_ok && fixed_rate_1_ok);
    assert(fixed_rate_0 == -1.25 && fixed_rate_1 == 2.5);
    let optional_codes, optional_codes_found = X::AnyMapGetString(value, "optionalCodes");
    let optional_code_count, optional_codes_valid = X::AnyArrayLen(optional_codes);
    let optional_code_1_any, optional_code_1_valid = X::AnyArrayAt(optional_codes, 1);
    let optional_code_1, optional_code_1_ok = X::AnyAsUInt(optional_code_1_any);
    assert(optional_codes_found && optional_codes_valid && optional_code_count == 2);
    assert(optional_code_1_valid && optional_code_1_ok && optional_code_1 == 65535);
    let flags, flags_found = X::AnyMapGetString(value, "flags");
    assert(flags_found && X::AnyMapGetBoolValue(flags, "enabled"));
    assert(!X::AnyMapGetBoolValue(flags, "beta"));
    let aliases, aliases_found = X::AnyMapGetString(value, "aliases");
    let artist_aliases, artist_aliases_found = X::AnyMapGetString(aliases, "artist");
    let alias_count, alias_count_valid = X::AnyArrayLen(artist_aliases);
    let first_alias, first_alias_valid = X::AnyArrayAt(artist_aliases, 0);
    let second_alias, second_alias_valid = X::AnyArrayAt(artist_aliases, 1);
    assert(aliases_found && artist_aliases_found && alias_count_valid && alias_count == 2);
    assert(first_alias_valid && second_alias_valid);
    assert(X::ToS(first_alias) == "kyz" && X::ToS(second_alias) == "kokizzu");
    let score_groups, score_groups_found = X::AnyMapGetString(value, "scoreGroups");
    let jazz_scores, jazz_scores_found = X::AnyMapGetString(score_groups, "jazz");
    let jazz_count, jazz_count_valid = X::AnyArrayLen(jazz_scores);
    let jazz_first_any, jazz_first_valid = X::AnyArrayAt(jazz_scores, 0);
    let jazz_last_any, jazz_last_valid = X::AnyArrayAt(jazz_scores, 1);
    let jazz_first, jazz_first_ok = X::AnyAsInt(jazz_first_any);
    let jazz_last, jazz_last_ok = X::AnyAsInt(jazz_last_any);
    assert(score_groups_found && jazz_scores_found && jazz_count_valid && jazz_count == 2);
    assert(jazz_first_valid && jazz_last_valid && jazz_first_ok && jazz_last_ok);
    assert(jazz_first == -12 && jazz_last == 32767);
    let labels, labels_found = X::AnyMapGetString(value, "labels");
    assert(labels_found && X::AnyMapGetStringValue(labels, "primary") == "music");
    assert(X::AnyMapGetStringValue(value, "nickname") == "Kyz");
    let encoded_amount, encoded_amount_found = X::AnyMapGetString(value, "amount");
    let encoded_amount_text, encoded_amount_valid = X::AnyAsJsonNumber(encoded_amount);
    let encoded_numbers, encoded_numbers_found = X::AnyMapGetString(value, "numbers");
    let encoded_number_count, encoded_numbers_valid = X::AnyArrayLen(encoded_numbers);
    let encoded_number_0, encoded_number_0_valid = X::AnyArrayAt(encoded_numbers, 0);
    let encoded_number_1, encoded_number_1_valid = X::AnyArrayAt(encoded_numbers, 1);
    let encoded_number_0_text, encoded_number_0_ok = X::AnyAsJsonNumber(encoded_number_0);
    let encoded_number_1_text, encoded_number_1_ok = X::AnyAsJsonNumber(encoded_number_1);
    let encoded_fixed_amounts, encoded_fixed_amounts_found = X::AnyMapGetString(value, "fixedAmounts");
    let encoded_fixed_amount_0, encoded_fixed_amount_0_valid = X::AnyArrayAt(encoded_fixed_amounts, 0);
    let encoded_fixed_amount_1, encoded_fixed_amount_1_valid = X::AnyArrayAt(encoded_fixed_amounts, 1);
    let encoded_fixed_amount_0_text, encoded_fixed_amount_0_ok = X::AnyAsJsonNumber(encoded_fixed_amount_0);
    let encoded_fixed_amount_1_text, encoded_fixed_amount_1_ok = X::AnyAsJsonNumber(encoded_fixed_amount_1);
    let encoded_number_map, encoded_number_map_found = X::AnyMapGetString(value, "numberByName");
    let encoded_map_large, encoded_map_large_found = X::AnyMapGetString(encoded_number_map, "large");
    let encoded_map_large_text, encoded_map_large_valid = X::AnyAsJsonNumber(encoded_map_large);
    let encoded_map_ratio, encoded_map_ratio_found = X::AnyMapGetString(encoded_number_map, "ratio");
    let encoded_map_ratio_text, encoded_map_ratio_valid = X::AnyAsJsonNumber(encoded_map_ratio);
    let encoded_optional_amount, encoded_optional_found = X::AnyMapGetString(value, "optionalAmount");
    let encoded_optional_amount_text, encoded_optional_valid = X::AnyAsJsonNumber(encoded_optional_amount);
    assert(encoded_amount_found && encoded_amount_valid && encoded_amount_text == "123456789012345678901234567890.123456789e+321");
    assert(encoded_numbers_found && encoded_numbers_valid && encoded_number_count == 2);
    assert(encoded_number_0_valid && encoded_number_1_valid && encoded_number_0_ok && encoded_number_1_ok);
    assert(encoded_number_0_text == "0.0000000000000000001");
    assert(encoded_number_1_text == "-98765432109876543210.0123456789e-123");
    assert(encoded_fixed_amounts_found && encoded_fixed_amount_0_valid && encoded_fixed_amount_1_valid);
    assert(encoded_fixed_amount_0_ok && encoded_fixed_amount_1_ok);
    assert(encoded_fixed_amount_0_text == "1.2300e-4" && encoded_fixed_amount_1_text == "-0");
    assert(encoded_number_map_found && encoded_map_large_found && encoded_map_large_valid);
    assert(encoded_map_large_text == "123456789012345678901234567890");
    assert(encoded_map_ratio_found && encoded_map_ratio_valid && encoded_map_ratio_text == "1.2300e-4");
    assert(encoded_optional_found && encoded_optional_valid && encoded_optional_amount_text == "1.2300e-4");

    var decoded = AccountRecord { .. };
    assert(AccountRecordFromAny(value, decoded));
    assert(decoded.Profile.City == "Jakarta");
    assert(decoded.Timeout == 5000000000);
    assert(decoded.hasOptionalTimeout && decoded.OptionalTimeout == 250000000);
    assert(decoded.Amount == "123456789012345678901234567890.123456789e+321");
    assert(A::StringListLen(decoded.Numbers) == 2);
    assert(A::StringListAt(decoded.Numbers, 0) == "0.0000000000000000001");
    assert(A::StringListAt(decoded.Numbers, 1) == "-98765432109876543210.0123456789e-123");
    assert(A::StringListLen(decoded.FixedAmounts) == 2);
    assert(A::StringListAt(decoded.FixedAmounts, 0) == "1.2300e-4");
    assert(A::StringListAt(decoded.FixedAmounts, 1) == "-0");
    let decoded_map_large, decoded_map_large_found = X::AnyMapGetString(decoded.NumberByName, "large");
    let decoded_map_large_text, decoded_map_large_valid = X::AnyAsJsonNumber(decoded_map_large);
    let decoded_map_ratio, decoded_map_ratio_found = X::AnyMapGetString(decoded.NumberByName, "ratio");
    let decoded_map_ratio_text, decoded_map_ratio_valid = X::AnyAsJsonNumber(decoded_map_ratio);
    assert(decoded_map_large_found && decoded_map_large_valid && decoded_map_large_text == "123456789012345678901234567890");
    assert(decoded_map_ratio_found && decoded_map_ratio_valid && decoded_map_ratio_text == "1.2300e-4");
    assert(decoded.hasOptionalAmount && decoded.OptionalAmount == "1.2300e-4");
    assert(decoded.Intervals.len == 2 && decoded.Intervals[0] == 100000000 && decoded.Intervals[1] == 250000000);
    let short_timeout_any, short_timeout_found = X::AnyMapGetString(decoded.Timeouts, "short");
    let short_timeout_ns, short_timeout_valid = X::AnyAsInt(short_timeout_any);
    assert(short_timeout_found && short_timeout_valid && short_timeout_ns == 1000000);
    let decoded_contact_count, decoded_contacts_valid = X::AnyArrayLen(decoded.Contacts);
    assert(decoded_contacts_valid && decoded_contact_count == 2);
    let decoded_contact, decoded_contact_valid = X::AnyArrayAt(decoded.Contacts, 0);
    let decoded_contact_two, decoded_contact_two_valid = X::AnyArrayAt(decoded.Contacts, 1);
    assert(decoded_contact_valid && decoded_contact_two_valid);
    assert(X::AnyMapGetStringValue(decoded_contact, "city") == "Bandung");
    assert(X::AnyMapGetStringValue(decoded_contact_two, "city") == "Surabaya");
    assert(A::StringListLen(decoded.Tags) == 2);
    assert(A::StringListAt(decoded.Tags, 0) == "music" && A::StringListAt(decoded.Tags, 1) == "code");
    assert(decoded.Scores.len == 2 && decoded.Scores[0] == -7 && decoded.Scores[1] == 12);
    assert(decoded.FixedScores[0] == -32768 && decoded.FixedScores[1] == 12 && decoded.FixedScores[2] == 32767);
    assert(decoded.FixedBytes[0] == 0 && decoded.FixedBytes[1] == 1 && decoded.FixedBytes[2] == 128 && decoded.FixedBytes[3] == 255);
    assert(decoded.FixedFlags[0] && !decoded.FixedFlags[1]);
    assert(decoded.FixedRates[0] == -1.25 && decoded.FixedRates[1] == 2.5);
    let decoded_fixed_contacts_count, decoded_fixed_contacts_valid = X::AnyArrayLen(decoded.FixedContacts);
    let decoded_fixed_contact, decoded_fixed_contact_valid = X::AnyArrayAt(decoded.FixedContacts, 1);
    assert(decoded_fixed_contacts_valid && decoded_fixed_contacts_count == 2 && decoded_fixed_contact_valid);
    assert(X::AnyMapGetStringValue(decoded_fixed_contact, "city") == "Kyoto");
    let decoded_fixed_groups_count, decoded_fixed_groups_valid = X::AnyArrayLen(decoded.FixedScoreGroups);
    let decoded_fixed_group, decoded_fixed_group_valid = X::AnyArrayAt(decoded.FixedScoreGroups, 0);
    let decoded_fixed_group_high_any, decoded_fixed_group_high_valid = X::AnyArrayAt(decoded_fixed_group, 1);
    let decoded_fixed_group_high, decoded_fixed_group_high_ok = X::AnyAsInt(decoded_fixed_group_high_any);
    assert(decoded_fixed_groups_valid && decoded_fixed_groups_count == 2 && decoded_fixed_group_valid);
    assert(decoded_fixed_group_high_valid && decoded_fixed_group_high_ok && decoded_fixed_group_high == 32767);
    let decoded_fixed_matrix_row, decoded_fixed_matrix_row_valid = X::AnyArrayAt(decoded.FixedMatrix, 1);
    let decoded_fixed_matrix_cell, decoded_fixed_matrix_cell_valid = X::AnyArrayAt(decoded_fixed_matrix_row, 2);
    let decoded_fixed_matrix_cell_value, decoded_fixed_matrix_cell_ok = X::AnyAsInt(decoded_fixed_matrix_cell);
    assert(decoded_fixed_matrix_row_valid && decoded_fixed_matrix_cell_valid && decoded_fixed_matrix_cell_ok);
    assert(decoded_fixed_matrix_cell_value == 6);
    let decoded_contact_grid_row, decoded_contact_grid_row_valid = X::AnyArrayAt(decoded.FixedContactGrid, 1);
    let decoded_contact_grid_cell, decoded_contact_grid_cell_valid = X::AnyArrayAt(decoded_contact_grid_row, 1);
    assert(decoded_contact_grid_row_valid && decoded_contact_grid_cell_valid);
    assert(X::AnyMapGetStringValue(decoded_contact_grid_cell, "city") == "Tokyo");
    let decoded_fixed_tags, decoded_fixed_tags_valid = X::AnyArrayAt(decoded.FixedTagGroups, 0);
    let decoded_fixed_tag, decoded_fixed_tag_valid = X::AnyArrayAt(decoded_fixed_tags, 1);
    let decoded_fixed_tag_value, decoded_fixed_tag_ok = X::AnyAsString(decoded_fixed_tag);
    assert(decoded_fixed_tags_valid && decoded_fixed_tag_valid && decoded_fixed_tag_ok && decoded_fixed_tag_value == "rock");
    let decoded_fixed_score_map, decoded_fixed_score_map_valid = X::AnyArrayAt(decoded.FixedScoreMaps, 1);
    let decoded_show_scores, decoded_show_scores_found = X::AnyMapGetString(decoded_fixed_score_map, "show");
    let decoded_show_score, decoded_show_score_valid = X::AnyArrayAt(decoded_show_scores, 0);
    let decoded_show_score_value, decoded_show_score_ok = X::AnyAsInt(decoded_show_score);
    assert(decoded_fixed_score_map_valid && decoded_show_scores_found && decoded_show_score_valid && decoded_show_score_ok);
    assert(decoded_show_score_value == 9);
    let null_fixed_elements, null_fixed_elements_valid = X::AnyMapFromJson(
        "{\"fixedContacts\":[null,{\"city\":\"Kyoto\"}],\"fixedContactGrid\":[null,[null,{\"city\":\"Tokyo\"}]],\"fixedScoreGroups\":[null,[1]],\"fixedTagGroups\":[null,[\"ok\"]],\"fixedScoreMaps\":[null,{\"show\":[3]}]}",
    );
    var null_element_record = AccountRecord { .. };
    assert(null_fixed_elements_valid && AccountRecordFromAny(null_fixed_elements, null_element_record));
    let normalized_zero_contact, normalized_zero_contact_valid = X::AnyArrayAt(null_element_record.FixedContacts, 0);
    assert(normalized_zero_contact_valid && !X::AnyIsNull(normalized_zero_contact));
    assert(X::AnyMapGetStringValue(normalized_zero_contact, "city") == "");
    let normalized_zero_grid_row, normalized_zero_grid_row_valid = X::AnyArrayAt(null_element_record.FixedContactGrid, 0);
    let normalized_zero_grid_cell, normalized_zero_grid_cell_valid = X::AnyArrayAt(normalized_zero_grid_row, 0);
    assert(normalized_zero_grid_row_valid && normalized_zero_grid_cell_valid);
    assert(X::AnyMapGetStringValue(normalized_zero_grid_cell, "city") == "");
    let preserved_nil_tags, preserved_nil_tags_valid = X::AnyArrayAt(null_element_record.FixedTagGroups, 0);
    let preserved_nil_score_map, preserved_nil_score_map_valid = X::AnyArrayAt(null_element_record.FixedScoreMaps, 0);
    assert(preserved_nil_tags_valid && X::AnyIsNull(preserved_nil_tags));
    assert(preserved_nil_score_map_valid && X::AnyIsNull(preserved_nil_score_map));
    let preserved_nil_group, preserved_nil_group_valid = X::AnyArrayAt(null_element_record.FixedScoreGroups, 0);
    assert(preserved_nil_group_valid && X::AnyIsNull(preserved_nil_group));
    assert(A::StringListLen(decoded.FixedNames) == 2);
    assert(A::StringListAt(decoded.FixedNames, 0) == "primary" && A::StringListAt(decoded.FixedNames, 1) == "alternate");
    let decoded_value = AccountRecordToAny(decoded);
    assert(X::AnyKind(decoded_value) == X::AnyKindMap);
    assert(decoded.hasOptionalCodes && decoded.OptionalCodes[0] == 0 && decoded.OptionalCodes[1] == 65535);
    assert(decoded.hasOptionalNames && A::StringListLen(decoded.OptionalNames) == 2);
    assert(A::StringListAt(decoded.OptionalNames, 0) == "first" && A::StringListAt(decoded.OptionalNames, 1) == "second");
    assert(X::AnyMapGetBoolValue(decoded.Flags, "enabled") && !X::AnyMapGetBoolValue(decoded.Flags, "beta"));
    let decoded_aliases, decoded_aliases_found = X::AnyMapGetString(decoded.Aliases, "artist");
    let decoded_alias_count, decoded_alias_count_valid = X::AnyArrayLen(decoded_aliases);
    let decoded_first_alias, decoded_first_alias_valid = X::AnyArrayAt(decoded_aliases, 0);
    let decoded_second_alias, decoded_second_alias_valid = X::AnyArrayAt(decoded_aliases, 1);
    assert(decoded_aliases_found && decoded_alias_count_valid && decoded_alias_count == 2);
    assert(decoded_first_alias_valid && decoded_second_alias_valid);
    assert(X::ToS(decoded_first_alias) == "kyz" && X::ToS(decoded_second_alias) == "kokizzu");
    let decoded_jazz_scores, decoded_jazz_scores_found = X::AnyMapGetString(decoded.ScoreGroups, "jazz");
    let decoded_jazz_count, decoded_jazz_count_valid = X::AnyArrayLen(decoded_jazz_scores);
    let decoded_jazz_first_any, decoded_jazz_first_valid = X::AnyArrayAt(decoded_jazz_scores, 0);
    let decoded_jazz_last_any, decoded_jazz_last_valid = X::AnyArrayAt(decoded_jazz_scores, 1);
    let decoded_jazz_first, decoded_jazz_first_ok = X::AnyAsInt(decoded_jazz_first_any);
    let decoded_jazz_last, decoded_jazz_last_ok = X::AnyAsInt(decoded_jazz_last_any);
    assert(decoded_jazz_scores_found && decoded_jazz_count_valid && decoded_jazz_count == 2);
    assert(decoded_jazz_first_valid && decoded_jazz_last_valid && decoded_jazz_first_ok && decoded_jazz_last_ok);
    assert(decoded_jazz_first == -12 && decoded_jazz_last == 32767);
    let decoded_nested_runs, decoded_nested_found = X::AnyMapGetString(decoded.NestedScores, "practice");
    let decoded_nested_count, decoded_nested_valid = X::AnyArrayLen(decoded_nested_runs);
    let decoded_first_run, decoded_first_run_valid = X::AnyArrayAt(decoded_nested_runs, 0);
    let decoded_first_run_count, decoded_first_run_count_valid = X::AnyArrayLen(decoded_first_run);
    let decoded_nested_score, decoded_nested_score_valid = X::AnyArrayAt(decoded_first_run, 0);
    let decoded_nested_score_i16, decoded_nested_score_ok = X::AnyAsInt(decoded_nested_score);
    assert(decoded_nested_found && decoded_nested_valid && decoded_nested_count == 2);
    assert(decoded_first_run_valid && decoded_first_run_count_valid && decoded_first_run_count == 2);
    assert(decoded_nested_score_valid && decoded_nested_score_ok && decoded_nested_score_i16 == -32768);
    let decoded_fixed_pair, decoded_fixed_pair_valid = X::AnyArrayAt(decoded.FixedScorePairs, 0);
    let decoded_fixed_pair_count, decoded_fixed_pair_count_valid = X::AnyArrayLen(decoded_fixed_pair);
    let decoded_fixed_pair_score, decoded_fixed_pair_score_valid = X::AnyArrayAt(decoded_fixed_pair, 0);
    let decoded_fixed_pair_score_i16, decoded_fixed_pair_score_ok = X::AnyAsInt(decoded_fixed_pair_score);
    assert(decoded_fixed_pair_valid && decoded_fixed_pair_count_valid && decoded_fixed_pair_count == 2);
    assert(decoded_fixed_pair_score_valid && decoded_fixed_pair_score_ok && decoded_fixed_pair_score_i16 == -32768);
    let decoded_fixed_scores, decoded_fixed_scores_found = X::AnyMapGetString(decoded.FixedScoresByName, "practice");
    let decoded_named_score, decoded_named_score_valid = X::AnyArrayAt(decoded_fixed_scores, 1);
    let decoded_named_score_i16, decoded_named_score_ok = X::AnyAsInt(decoded_named_score);
    assert(decoded_fixed_scores_found && decoded_named_score_valid && decoded_named_score_ok && decoded_named_score_i16 == 12);
    let decoded_fixed_names, decoded_fixed_names_found = X::AnyMapGetString(decoded.FixedNamesByLabel, "primary");
    let decoded_fixed_name, decoded_fixed_name_valid = X::AnyArrayAt(decoded_fixed_names, 1);
    let decoded_fixed_name_text, decoded_fixed_name_ok = X::AnyAsString(decoded_fixed_name);
    assert(decoded_fixed_names_found && decoded_fixed_name_valid && decoded_fixed_name_ok && decoded_fixed_name_text == "second");
    assert(X::AnyMapGetStringValue(decoded.Labels, "primary") == "music");
    assert(decoded.hasNickname && decoded.Nickname == "Kyz");

    var invalid_json_number_source = AccountRecord { .. };
    invalid_json_number_source.Amount = "01";
    let invalid_json_number = AccountRecordToAny(invalid_json_number_source);
    assert(!X::AnyIsValid(invalid_json_number));
    let invalid_json_number_patch, invalid_json_number_patch_valid = X::AnyMapFromJson("{\"amount\":\"01\"}");
    assert(invalid_json_number_patch_valid && !AccountRecordFromAny(invalid_json_number_patch, decoded));
    assert(decoded.Amount == "123456789012345678901234567890.123456789e+321");
    let invalid_json_number_map_patch, invalid_json_number_map_valid = X::AnyMapFromJson("{\"numberByName\":{\"bad\":\"01\"}}");
    assert(invalid_json_number_map_valid && !AccountRecordFromAny(invalid_json_number_map_patch, decoded));

    let null_patch, null_valid = X::AnyMapFromJson("{\"nickname\":null}");
    assert(null_valid && AccountRecordFromAny(null_patch, decoded));
    assert(!decoded.hasNickname);
    let null_timeout_patch, null_timeout_valid = X::AnyMapFromJson("{\"optionalTimeout\":null}");
    assert(null_timeout_valid && AccountRecordFromAny(null_timeout_patch, decoded));
    assert(!decoded.hasOptionalTimeout);

    let bad_patch, bad_valid = X::AnyMapFromJson("{\"scores\":[\"bad\"]}");
    assert(bad_valid && !AccountRecordFromAny(bad_patch, decoded));
    assert(decoded.Scores.len == 2 && decoded.Scores[0] == -7 && decoded.Profile.City == "Jakarta");
    let bad_fixed_length, bad_fixed_length_valid = X::AnyMapFromJson("{\"fixedScores\":[1,2]}");
    assert(bad_fixed_length_valid && !AccountRecordFromAny(bad_fixed_length, decoded));
    assert(decoded.FixedScores[0] == -32768 && decoded.FixedScores[1] == 12 && decoded.FixedScores[2] == 32767);
    let bad_fixed_score, bad_fixed_score_valid = X::AnyMapFromJson("{\"fixedScores\":[1,2,32768]}");
    assert(bad_fixed_score_valid && !AccountRecordFromAny(bad_fixed_score, decoded));
    assert(decoded.FixedScores[0] == -32768 && decoded.FixedScores[1] == 12 && decoded.FixedScores[2] == 32767);
    let bad_fixed_byte, bad_fixed_byte_valid = X::AnyMapFromJson("{\"fixedBytes\":[0,1,256,3]}");
    assert(bad_fixed_byte_valid && !AccountRecordFromAny(bad_fixed_byte, decoded));
    assert(decoded.FixedBytes[0] == 0 && decoded.FixedBytes[1] == 1 && decoded.FixedBytes[2] == 128 && decoded.FixedBytes[3] == 255);
    let bad_fixed_name_length, bad_fixed_name_length_valid = X::AnyMapFromJson("{\"fixedNames\":[\"only one\"]}");
    assert(bad_fixed_name_length_valid && !AccountRecordFromAny(bad_fixed_name_length, decoded));
    assert(A::StringListLen(decoded.FixedNames) == 2 && A::StringListAt(decoded.FixedNames, 0) == "primary");
    let bad_fixed_name_type, bad_fixed_name_type_valid = X::AnyMapFromJson("{\"fixedNames\":[\"valid\",1]}");
    assert(bad_fixed_name_type_valid && !AccountRecordFromAny(bad_fixed_name_type, decoded));
    assert(A::StringListLen(decoded.FixedNames) == 2 && A::StringListAt(decoded.FixedNames, 1) == "alternate");
    let null_codes_patch, null_codes_valid = X::AnyMapFromJson("{\"optionalCodes\":null}");
    assert(null_codes_valid && AccountRecordFromAny(null_codes_patch, decoded));
    assert(!decoded.hasOptionalCodes);
    let null_names_patch, null_names_valid = X::AnyMapFromJson("{\"optionalNames\":null}");
    assert(null_names_valid && AccountRecordFromAny(null_names_patch, decoded));
    assert(!decoded.hasOptionalNames);
    let bad_duration, bad_duration_valid = X::AnyMapFromJson("{\"timeout\":\"bad\"}");
    assert(bad_duration_valid && !AccountRecordFromAny(bad_duration, decoded));
    assert(decoded.Timeout == 5000000000 && decoded.Profile.City == "Jakarta");
    let bad_map, bad_map_valid = X::AnyMapFromJson("{\"flags\":{\"enabled\":\"bad\"}}");
    assert(bad_map_valid && !AccountRecordFromAny(bad_map, decoded));
    assert(X::AnyMapGetBoolValue(decoded.Flags, "enabled") && decoded.Profile.City == "Jakarta");
    let bad_alias, bad_alias_valid = X::AnyMapFromJson("{\"aliases\":{\"artist\":[\"ok\",1]}}");
    assert(bad_alias_valid && !AccountRecordFromAny(bad_alias, decoded));
    let retained_aliases, retained_aliases_found = X::AnyMapGetString(decoded.Aliases, "artist");
    let retained_alias, retained_alias_valid = X::AnyArrayAt(retained_aliases, 0);
    assert(retained_aliases_found && retained_alias_valid && X::ToS(retained_alias) == "kyz");
    let bad_score_group, bad_score_group_valid = X::AnyMapFromJson("{\"scoreGroups\":{\"jazz\":[0,32768]}}");
    assert(bad_score_group_valid && !AccountRecordFromAny(bad_score_group, decoded));
    let bad_nested_score, bad_nested_score_valid = X::AnyMapFromJson("{\"nestedScores\":{\"practice\":[[32768]]}}");
    assert(bad_nested_score_valid && !AccountRecordFromAny(bad_nested_score, decoded));
    let bad_fixed_pair_length, bad_fixed_pair_length_valid = X::AnyMapFromJson("{\"fixedScorePairs\":[[1]]}");
    assert(bad_fixed_pair_length_valid && !AccountRecordFromAny(bad_fixed_pair_length, decoded));
    let bad_fixed_pair_score, bad_fixed_pair_score_valid = X::AnyMapFromJson("{\"fixedScorePairs\":[[0,32768]]}");
    assert(bad_fixed_pair_score_valid && !AccountRecordFromAny(bad_fixed_pair_score, decoded));
    let bad_fixed_map_score, bad_fixed_map_score_valid = X::AnyMapFromJson("{\"fixedScoresByName\":{\"practice\":[0,32768]}}");
    assert(bad_fixed_map_score_valid && !AccountRecordFromAny(bad_fixed_map_score, decoded));
    let bad_fixed_map_name_length, bad_fixed_map_name_length_valid = X::AnyMapFromJson("{\"fixedNamesByLabel\":{\"primary\":[\"one\"]}}");
    assert(bad_fixed_map_name_length_valid && !AccountRecordFromAny(bad_fixed_map_name_length, decoded));
    let retained_nested_runs, retained_nested_found = X::AnyMapGetString(decoded.NestedScores, "practice");
    let retained_first_run, retained_first_run_valid = X::AnyArrayAt(retained_nested_runs, 0);
    let retained_first_score, retained_first_score_valid = X::AnyArrayAt(retained_first_run, 0);
    let retained_first_score_i16, retained_first_score_ok = X::AnyAsInt(retained_first_score);
    assert(retained_nested_found && retained_first_run_valid && retained_first_score_valid);
    assert(retained_first_score_ok && retained_first_score_i16 == -32768);
    let nullable_nested_scores, nullable_nested_scores_valid = X::AnyMapFromJson("{\"nestedScores\":{\"practice\":[[-32768,12]],\"rests\":[null]}}");
    assert(nullable_nested_scores_valid && AccountRecordFromAny(nullable_nested_scores, decoded));
    let rests, rests_found = X::AnyMapGetString(decoded.NestedScores, "rests");
    let nil_run, nil_run_valid = X::AnyArrayAt(rests, 0);
    assert(rests_found && nil_run_valid && X::AnyIsNull(nil_run));
    let null_fixed_collection_values, null_fixed_collection_values_valid = X::AnyMapFromJson(
        "{\"fixedScorePairs\":[null],\"fixedScoresByName\":{\"rest\":null},\"fixedNamesByLabel\":{\"rest\":null}}",
    );
    assert(null_fixed_collection_values_valid && AccountRecordFromAny(null_fixed_collection_values, decoded));
    let null_fixed_pair, null_fixed_pair_valid = X::AnyArrayAt(decoded.FixedScorePairs, 0);
    assert(null_fixed_pair_valid && X::AnyIsNull(null_fixed_pair));
    let null_fixed_score, null_fixed_score_found = X::AnyMapGetString(decoded.FixedScoresByName, "rest");
    let null_fixed_name, null_fixed_name_found = X::AnyMapGetString(decoded.FixedNamesByLabel, "rest");
    assert(null_fixed_score_found && null_fixed_name_found);
    assert(X::AnyIsNull(null_fixed_score) && X::AnyIsNull(null_fixed_name));
    let retained_scores, retained_scores_found = X::AnyMapGetString(decoded.ScoreGroups, "jazz");
    let retained_score, retained_score_valid = X::AnyArrayAt(retained_scores, 1);
    let retained_score_i64, retained_score_i64_valid = X::AnyAsInt(retained_score);
    assert(retained_scores_found && retained_score_valid && retained_score_i64_valid && retained_score_i64 == 32767);
    let bad_contact, bad_contact_valid = X::AnyMapFromJson("{\"contacts\":[{\"city\":1}]}");
    assert(bad_contact_valid && !AccountRecordFromAny(bad_contact, decoded));
    let retained_contact_count, retained_contacts_valid = X::AnyArrayLen(decoded.Contacts);
    let retained_contact, retained_contact_valid = X::AnyArrayAt(decoded.Contacts, 0);
    assert(retained_contacts_valid && retained_contact_count == 2 && retained_contact_valid);
    assert(X::AnyMapGetStringValue(retained_contact, "city") == "Bandung");
    let bad_fixed_contacts_length, bad_fixed_contacts_length_valid = X::AnyMapFromJson("{\"fixedContacts\":[{\"city\":\"one\"}]}");
    assert(bad_fixed_contacts_length_valid && !AccountRecordFromAny(bad_fixed_contacts_length, decoded));
    let bad_fixed_contact_field, bad_fixed_contact_field_valid = X::AnyMapFromJson("{\"fixedContacts\":[{\"city\":1},{\"city\":\"ok\"}]}");
    assert(bad_fixed_contact_field_valid && !AccountRecordFromAny(bad_fixed_contact_field, decoded));
    let retained_fixed_contact, retained_fixed_contact_valid = X::AnyArrayAt(decoded.FixedContacts, 0);
    assert(retained_fixed_contact_valid && X::AnyMapGetStringValue(retained_fixed_contact, "city") == "Oslo");
    let bad_fixed_groups_length, bad_fixed_groups_length_valid = X::AnyMapFromJson("{\"fixedScoreGroups\":[[1]]}");
    assert(bad_fixed_groups_length_valid && !AccountRecordFromAny(bad_fixed_groups_length, decoded));
    let bad_fixed_group_score, bad_fixed_group_score_valid = X::AnyMapFromJson("{\"fixedScoreGroups\":[[-32768,32768],[]]}");
    assert(bad_fixed_group_score_valid && !AccountRecordFromAny(bad_fixed_group_score, decoded));
    let bad_fixed_matrix_length, bad_fixed_matrix_length_valid = X::AnyMapFromJson("{\"fixedMatrix\":[[1,2],[3,4,5]]}");
    assert(bad_fixed_matrix_length_valid && !AccountRecordFromAny(bad_fixed_matrix_length, decoded));
    let bad_fixed_grid_length, bad_fixed_grid_length_valid = X::AnyMapFromJson("{\"fixedContactGrid\":[[{\"city\":\"one\"}],[{\"city\":\"two\"},{\"city\":\"three\"}]]}");
    assert(bad_fixed_grid_length_valid && !AccountRecordFromAny(bad_fixed_grid_length, decoded));
    let bad_fixed_score_map, bad_fixed_score_map_valid = X::AnyMapFromJson("{\"fixedScoreMaps\":[{\"practice\":[32768]},{}]}");
    assert(bad_fixed_score_map_valid && !AccountRecordFromAny(bad_fixed_score_map, decoded));
    let bad_fixed_tag, bad_fixed_tag_valid = X::AnyMapFromJson("{\"fixedTagGroups\":[[\"ok\",1],[]]}");
    assert(bad_fixed_tag_valid && !AccountRecordFromAny(bad_fixed_tag, decoded));
    let retained_fixed_matrix_row, retained_fixed_matrix_row_valid = X::AnyArrayAt(decoded.FixedMatrix, 1);
    let retained_fixed_matrix_cell, retained_fixed_matrix_cell_valid = X::AnyArrayAt(retained_fixed_matrix_row, 2);
    let retained_fixed_matrix_cell_value, retained_fixed_matrix_cell_ok = X::AnyAsInt(retained_fixed_matrix_cell);
    assert(retained_fixed_matrix_row_valid && retained_fixed_matrix_cell_valid && retained_fixed_matrix_cell_ok);
    assert(retained_fixed_matrix_cell_value == 6);
    let null_fixed_composites, null_fixed_composites_valid = X::AnyMapFromJson("{\"fixedContacts\":null,\"fixedScoreGroups\":null}");
    assert(null_fixed_composites_valid && AccountRecordFromAny(null_fixed_composites, decoded));
    let retained_fixed_group, retained_fixed_group_valid = X::AnyArrayAt(decoded.FixedScoreGroups, 0);
    let retained_fixed_group_high_any, retained_fixed_group_high_valid = X::AnyArrayAt(retained_fixed_group, 1);
    let retained_fixed_group_high, retained_fixed_group_high_ok = X::AnyAsInt(retained_fixed_group_high_any);
    assert(retained_fixed_group_valid && retained_fixed_group_high_valid && retained_fixed_group_high_ok);
    assert(retained_fixed_group_high == 32767);
    let null_contacts, null_contacts_valid = X::AnyMapFromJson("{\"contacts\":null}");
    assert(null_contacts_valid && AccountRecordFromAny(null_contacts, decoded));
    assert(X::AnyIsNull(decoded.Contacts));
    let null_scores, null_scores_valid = X::AnyMapFromJson("{\"scores\":null}");
    assert(null_scores_valid && AccountRecordFromAny(null_scores, decoded));
    assert(decoded.Scores.len == 0);
    let null_map_patch, null_map_valid = X::AnyMapFromJson("{\"flags\":null}");
    assert(null_map_valid && AccountRecordFromAny(null_map_patch, decoded));
    assert(X::AnyKind(decoded.Flags) == X::AnyKindNil);
    let nullable_pointer_patch, nullable_pointer_valid = X::AnyMapFromJson(
        "{\"nullableScores\":[null,0,12],\"nullableContacts\":[null,{\"city\":\"Bandung\"}],\"nullableNames\":{\"empty\":\"\",\"missing\":null},\"nullableScoreGroups\":{\"scores\":[null,0,12],\"none\":null},\"fixedNullableScores\":[null,7]}",
    );
    assert(nullable_pointer_valid && AccountRecordFromAny(nullable_pointer_patch, decoded));
    let nullable_scores_count, nullable_scores_ok = X::AnyArrayLen(decoded.NullableScores);
    let nullable_score_nil, nullable_score_nil_ok = X::AnyArrayAt(decoded.NullableScores, 0);
    let nullable_score_zero, nullable_score_zero_ok = X::AnyArrayAt(decoded.NullableScores, 1);
    let nullable_score_zero_value, nullable_score_zero_value_ok = X::AnyAsInt(nullable_score_zero);
    assert(nullable_scores_ok && nullable_scores_count == 3);
    assert(nullable_score_nil_ok && X::AnyIsNull(nullable_score_nil));
    assert(nullable_score_zero_ok && nullable_score_zero_value_ok && nullable_score_zero_value == 0);
    let nullable_contacts_count, nullable_contacts_ok = X::AnyArrayLen(decoded.NullableContacts);
    let nullable_contact_nil, nullable_contact_nil_ok = X::AnyArrayAt(decoded.NullableContacts, 0);
    let nullable_contact_value, nullable_contact_value_ok = X::AnyArrayAt(decoded.NullableContacts, 1);
    assert(nullable_contacts_ok && nullable_contacts_count == 2);
    assert(nullable_contact_nil_ok && X::AnyIsNull(nullable_contact_nil));
    assert(nullable_contact_value_ok && X::AnyMapGetStringValue(nullable_contact_value, "city") == "Bandung");
    let nullable_empty_name, nullable_empty_name_found = X::AnyMapGetString(decoded.NullableNames, "empty");
    let nullable_missing_name, nullable_missing_name_found = X::AnyMapGetString(decoded.NullableNames, "missing");
    let nullable_empty_name_text, nullable_empty_name_ok = X::AnyAsString(nullable_empty_name);
    assert(nullable_empty_name_found && nullable_empty_name_ok && nullable_empty_name_text == "");
    assert(nullable_missing_name_found && X::AnyIsNull(nullable_missing_name));
    let nullable_group, nullable_group_found = X::AnyMapGetString(decoded.NullableScoreGroups, "scores");
    let nullable_group_nil, nullable_group_nil_ok = X::AnyArrayAt(nullable_group, 0);
    let nullable_group_zero, nullable_group_zero_ok = X::AnyArrayAt(nullable_group, 1);
    let nullable_group_zero_value, nullable_group_zero_value_ok = X::AnyAsInt(nullable_group_zero);
    let nullable_empty_group, nullable_empty_group_found = X::AnyMapGetString(decoded.NullableScoreGroups, "none");
    assert(nullable_group_found && nullable_group_nil_ok && X::AnyIsNull(nullable_group_nil));
    assert(nullable_group_zero_ok && nullable_group_zero_value_ok && nullable_group_zero_value == 0);
    assert(nullable_empty_group_found && X::AnyIsNull(nullable_empty_group));
    let fixed_nullable_count, fixed_nullable_ok = X::AnyArrayLen(decoded.FixedNullableScores);
    let fixed_nullable_nil, fixed_nullable_nil_ok = X::AnyArrayAt(decoded.FixedNullableScores, 0);
    let fixed_nullable_value, fixed_nullable_value_ok = X::AnyArrayAt(decoded.FixedNullableScores, 1);
    let fixed_nullable_value_i64, fixed_nullable_value_valid = X::AnyAsInt(fixed_nullable_value);
    assert(fixed_nullable_ok && fixed_nullable_count == 2);
    assert(fixed_nullable_nil_ok && X::AnyIsNull(fixed_nullable_nil));
    assert(fixed_nullable_value_ok && fixed_nullable_value_valid && fixed_nullable_value_i64 == 7);
    let nullable_roundtrip_any = AccountRecordToAny(decoded);
    assert(X::AnyIsValid(nullable_roundtrip_any));
    var nullable_roundtrip = AccountRecord { .. };
    assert(AccountRecordFromAny(nullable_roundtrip_any, nullable_roundtrip));
    let nullable_roundtrip_nil, nullable_roundtrip_nil_ok = X::AnyArrayAt(nullable_roundtrip.NullableScores, 0);
    let nullable_roundtrip_zero, nullable_roundtrip_zero_ok = X::AnyArrayAt(nullable_roundtrip.NullableScores, 1);
    let nullable_roundtrip_zero_value, nullable_roundtrip_zero_value_ok = X::AnyAsInt(nullable_roundtrip_zero);
    let nullable_roundtrip_name, nullable_roundtrip_name_found = X::AnyMapGetString(nullable_roundtrip.NullableNames, "missing");
    assert(nullable_roundtrip_nil_ok && X::AnyIsNull(nullable_roundtrip_nil));
    assert(nullable_roundtrip_zero_ok && nullable_roundtrip_zero_value_ok && nullable_roundtrip_zero_value == 0);
    assert(nullable_roundtrip_name_found && X::AnyIsNull(nullable_roundtrip_name));
    let bad_nullable_score, bad_nullable_score_valid = X::AnyMapFromJson("{\"nullableScores\":[null,32768]}");
    let bad_nullable_contact, bad_nullable_contact_valid = X::AnyMapFromJson("{\"nullableContacts\":[false]}");
    let bad_nullable_name, bad_nullable_name_valid = X::AnyMapFromJson("{\"nullableNames\":{\"bad\":1}}");
    let bad_nullable_group, bad_nullable_group_valid = X::AnyMapFromJson("{\"nullableScoreGroups\":{\"bad\":[true]}}");
    let bad_fixed_nullable, bad_fixed_nullable_valid = X::AnyMapFromJson("{\"fixedNullableScores\":[null]}");
    let bad_fixed_nullable_score, bad_fixed_nullable_score_valid = X::AnyMapFromJson("{\"fixedNullableScores\":[null,32768]}");
    assert(bad_nullable_score_valid && !AccountRecordFromAny(bad_nullable_score, decoded));
    assert(bad_nullable_contact_valid && !AccountRecordFromAny(bad_nullable_contact, decoded));
    assert(bad_nullable_name_valid && !AccountRecordFromAny(bad_nullable_name, decoded));
    assert(bad_nullable_group_valid && !AccountRecordFromAny(bad_nullable_group, decoded));
    assert(bad_fixed_nullable_valid && !AccountRecordFromAny(bad_fixed_nullable, decoded));
    assert(bad_fixed_nullable_score_valid && !AccountRecordFromAny(bad_fixed_nullable_score, decoded));
    var invalid_nullable_score_source = AccountRecord { .. };
    let invalid_nullable_score_array, invalid_nullable_score_found = X::AnyMapGetString(bad_nullable_score, "nullableScores");
    assert(invalid_nullable_score_found);
    invalid_nullable_score_source.NullableScores = copy(invalid_nullable_score_array);
    let invalid_nullable_score_any = AccountRecordToAny(invalid_nullable_score_source);
    assert(!X::AnyIsValid(invalid_nullable_score_any));
    var invalid_nullable_name_source = AccountRecord { .. };
    let invalid_nullable_name_map, invalid_nullable_name_found = X::AnyMapGetString(bad_nullable_name, "nullableNames");
    assert(invalid_nullable_name_found);
    invalid_nullable_name_source.NullableNames = copy(invalid_nullable_name_map);
    let invalid_nullable_name_any = AccountRecordToAny(invalid_nullable_name_source);
    assert(!X::AnyIsValid(invalid_nullable_name_any));
    print("Gotro Goose nested mapper tests: ok");
}`

func TestUpdateGooseStructMapperFixtures(t *testing.T) {
	if os.Getenv("UPDATE_GOOSE_MAPPER_FIXTURES") != "1" {
		t.Skip("set UPDATE_GOOSE_MAPPER_FIXTURES=1 through the Makefile target to regenerate fixtures")
	}
	generated, err := GenerateGooseStructMapperSource(gooseMapperFixtureSource(), GooseStructMapperOptions{
		TypeName:      "Account",
		GooseTypeName: "AccountRecord",
	})
	if err != nil {
		t.Fatal(err)
	}
	if err := updateGooseMapperFixture("StructMapper_test.goose", generated, ""); err != nil {
		t.Fatal(err)
	}
	generated, err = GenerateGooseStructMapperSource(gooseMapperCollectionsFixtureSource(), GooseStructMapperOptions{
		TypeName:      "Account",
		GooseTypeName: "AccountRecord",
	})
	if err != nil {
		t.Fatal(err)
	}
	if err := updateGooseMapperFixture("StructMapperCollections_test.goose", generated, gooseMapperCollectionsFixtureMain); err != nil {
		t.Fatal(err)
	}
	generated, err = GenerateGooseStructMapperSource(gooseMapperTimeFixtureSource(), GooseStructMapperOptions{
		TypeName:      "Audit",
		GooseTypeName: "AuditRecord",
	})
	if err != nil {
		t.Fatal(err)
	}
	if err := updateGooseMapperFixture("StructMapperTime_test.goose", generated, gooseMapperTimeFixtureMain); err != nil {
		t.Fatal(err)
	}
	generated, err = GenerateGooseStructMapperSource(gooseMapperStringOptionFixtureSource(), GooseStructMapperOptions{
		TypeName:      "StringOptions",
		GooseTypeName: "StringOptionRecord",
	})
	if err != nil {
		t.Fatal(err)
	}
	if err := updateGooseMapperFixture("StructMapperStringOption_test.goose", generated, gooseMapperStringOptionFixtureMain); err != nil {
		t.Fatal(err)
	}
	generated, err = GenerateGooseStructMapperSource(gooseMapperOmitZeroFixtureSource(), GooseStructMapperOptions{
		TypeName:       "OmitZeroOptions",
		GooseTypeName:  "OmitZeroRecord",
		PackageSources: [][]byte{},
	})
	if err != nil {
		t.Fatal(err)
	}
	if err := updateGooseMapperFixture("StructMapperOmitZero_test.goose", generated, gooseMapperOmitZeroFixtureMain); err != nil {
		t.Fatal(err)
	}
	generated, err = GenerateGooseStructMapperSource(gooseMapperOmitZeroStructFixtureSource(), GooseStructMapperOptions{
		TypeName:       "Wanted",
		GooseTypeName:  "Wanted",
		PackageSources: [][]byte{},
	})
	if err != nil {
		t.Fatal(err)
	}
	if err := updateGooseMapperFixture("StructMapperOmitZeroStruct_test.goose", generated, gooseMapperOmitZeroStructFixtureMain); err != nil {
		t.Fatal(err)
	}
	generated, err = GenerateGooseStructMapperSource(gooseMapperOmitZeroArrayFixtureSource(), GooseStructMapperOptions{
		TypeName:       "Wanted",
		GooseTypeName:  "Wanted",
		PackageSources: [][]byte{},
	})
	if err != nil {
		t.Fatal(err)
	}
	if err := updateGooseMapperFixture("StructMapperOmitZeroArray_test.goose", generated, gooseMapperOmitZeroArrayFixtureMain); err != nil {
		t.Fatal(err)
	}
	generated, err = GenerateGooseStructMapperSource(gooseMapperMessagePackFixtureSource(), GooseStructMapperOptions{
		TypeName:      "TtReply",
		GooseTypeName: "TtReplyRecord",
		TagName:       "msgpack",
	})
	if err != nil {
		t.Fatal(err)
	}
	if err := updateGooseMapperFixture("StructMapperMsgpack_test.goose", generated, gooseMapperMessagePackFixtureMain); err != nil {
		t.Fatal(err)
	}
	generated, err = GenerateGooseStructMapperSource(gooseMapperMessagePackFixtureSource(), GooseStructMapperOptions{
		TypeName:               "TtReply",
		GooseTypeName:          "TtReplyRecord",
		TagName:                "msgpack",
		GenerateCryptoAdapters: true,
	})
	if err != nil {
		t.Fatal(err)
	}
	if err := updateGooseMapperFixture("StructMapperCrypto_test.goose", generated, gooseMapperCryptoFixtureMain); err != nil {
		t.Fatal(err)
	}
}

func updateGooseMapperFixture(path, generated, newMain string) error {
	if newMain == "" {
		fixture, err := os.ReadFile(path)
		if err != nil {
			return err
		}
		mainStart := bytes.Index(fixture, []byte("fn main() {"))
		if mainStart < 0 {
			return fmt.Errorf("fixture %s has no main function", path)
		}
		newMain = string(fixture[mainStart:])
	}
	return os.WriteFile(path, []byte(generated+newMain), 0644)
}

const gooseMapperStringOptionFixtureMain = `fn main() {
    var source = StringOptionRecord { .. };
    source.Flag = true;
    source.Signed = -42;
    source.Unsigned = 18446744073709551615;
    source.Ratio = 1e-7;
    source.WideRatio = 1e-7;
    source.Text = "<abc>";
    source.Number = "1.20";
    source.Optional = 7;
    source.hasOptional = true;
    source.Omit = 9;
    source.Values.push(1);
    source.Values.push(2);
    source.isNilValues = false;

    let encoded = StringOptionRecordToAny(source);
    assert(X::AnyIsValid(encoded));
    let flag_any, flag_found = X::AnyMapGetString(encoded, "Flag");
    let flag_text, flag_valid = X::AnyAsString(flag_any);
    let signed_any, signed_found = X::AnyMapGetString(encoded, "Signed");
    let signed_text, signed_valid = X::AnyAsString(signed_any);
    let unsigned_any, unsigned_found = X::AnyMapGetString(encoded, "Unsigned");
    let unsigned_text, unsigned_valid = X::AnyAsString(unsigned_any);
    let ratio_any, ratio_found = X::AnyMapGetString(encoded, "Ratio");
    let ratio_text, ratio_valid = X::AnyAsString(ratio_any);
    let wide_ratio_any, wide_ratio_found = X::AnyMapGetString(encoded, "WideRatio");
    let wide_ratio_text, wide_ratio_valid = X::AnyAsString(wide_ratio_any);
    let text_any, text_found = X::AnyMapGetString(encoded, "Text");
    let text_text, text_valid = X::AnyAsString(text_any);
    let number_any, number_found = X::AnyMapGetString(encoded, "Number");
    let number_text, number_valid = X::AnyAsString(number_any);
    let omit_any, omit_found = X::AnyMapGetString(encoded, "omit");
    let omit_text, omit_valid = X::AnyAsString(omit_any);
    let values_any, values_found = X::AnyMapGetString(encoded, "Values");
    let values_count, values_valid = X::AnyArrayLen(values_any);
    assert(flag_found && flag_valid && flag_text == "true");
    assert(signed_found && signed_valid && signed_text == "-42");
    assert(unsigned_found && unsigned_valid && unsigned_text == "18446744073709551615");
    assert(ratio_found && ratio_valid && ratio_text == "1e-7");
    assert(wide_ratio_found && wide_ratio_valid && wide_ratio_text == "1e-7");
    assert(text_found && text_valid && text_text == "\"\\u003cabc\\u003e\"");
    assert(number_found && number_valid && number_text == "1.20");
    assert(omit_found && omit_valid && omit_text == "9");
    assert(values_found && values_valid && values_count == 2);

    var zero_source = StringOptionRecord { .. };
    let zero_any = StringOptionRecordToAny(zero_source);
    let zero_omit, zero_omit_found = X::AnyMapGetString(zero_any, "omit");
    let zero_number, zero_number_found = X::AnyMapGetString(zero_any, "Number");
    let zero_number_text, zero_number_valid = X::AnyAsString(zero_number);
    assert(!zero_omit_found);
    assert(zero_number_found && zero_number_valid && zero_number_text == "0");

    let input, input_valid = X::AnyMapFromJson(
        "{\"Flag\":\"false\",\"Signed\":\"-42\",\"Unsigned\":\"18446744073709551615\",\"Ratio\":\"1.25\",\"WideRatio\":\"1e-7\",\"Text\":\"\\\"\\\\u003cdecoded\\\\u003e\\\"\",\"Number\":\"1.20\",\"Optional\":\"7\",\"omit\":\"9\",\"Values\":[1,2]}",
    );
    var decoded = StringOptionRecord { .. };
    assert(input_valid && StringOptionRecordFromAny(input, decoded));
    assert(!decoded.Flag && decoded.Signed == -42);
    assert(decoded.Unsigned == 18446744073709551615 && decoded.Ratio == 1.25 && decoded.WideRatio == 1e-7);
    assert(decoded.Text == "<decoded>" && decoded.Number == "1.20");
    assert(decoded.hasOptional && decoded.Optional == 7 && decoded.Omit == 9);
    assert(decoded.Values.len == 2 && decoded.Values[1] == 2);

    let leading_zero_input, leading_zero_valid = X::AnyMapFromJson(
        "{\"Signed\":\"00042\",\"Ratio\":\"01.25\"}",
    );
    var leading_zero = StringOptionRecord { .. };
    assert(leading_zero_valid && StringOptionRecordFromAny(leading_zero_input, leading_zero));
    assert(leading_zero.Signed == 42 && leading_zero.Ratio == 1.25);

    let null_input, null_valid = X::AnyMapFromJson("{\"Flag\":null,\"Optional\":null}");
    var null_target = StringOptionRecord { .. };
    null_target.Flag = true;
    null_target.Optional = 12;
    null_target.hasOptional = true;
    assert(null_valid && StringOptionRecordFromAny(null_input, null_target));
    assert(null_target.Flag && !null_target.hasOptional);

    let quoted_null_input, quoted_null_valid = X::AnyMapFromJson(
        "{\"Flag\":\"null\",\"Signed\":\"null\",\"Unsigned\":\"null\",\"Ratio\":\"null\",\"WideRatio\":\"null\",\"Text\":\"null\",\"Number\":\"null\",\"Optional\":\"null\"}",
    );
    var quoted_null_target = StringOptionRecord { .. };
    quoted_null_target.Flag = true;
    quoted_null_target.Signed = 42;
    quoted_null_target.Unsigned = 43;
    quoted_null_target.Ratio = 1.5;
    quoted_null_target.WideRatio = 2.5;
    quoted_null_target.Text = "keep";
    quoted_null_target.Number = "3.25";
    quoted_null_target.Optional = 13;
    quoted_null_target.hasOptional = true;
    assert(quoted_null_valid && StringOptionRecordFromAny(quoted_null_input, quoted_null_target));
    assert(quoted_null_target.Flag && quoted_null_target.Signed == 42 && quoted_null_target.Unsigned == 43);
    assert(quoted_null_target.Ratio == 1.5 && quoted_null_target.WideRatio == 2.5);
    assert(quoted_null_target.Text == "keep" && quoted_null_target.Number == "3.25");
    assert(!quoted_null_target.hasOptional);

    let bad_integer, bad_integer_valid = X::AnyMapFromJson("{\"Signed\":\"1.0\"}");
    let bad_bool, bad_bool_valid = X::AnyMapFromJson("{\"Flag\":\"True\"}");
    let bad_text, bad_text_valid = X::AnyMapFromJson("{\"Text\":\"plain\"}");
    let bad_text_whitespace, bad_text_whitespace_valid = X::AnyMapFromJson("{\"Text\":\" \\\"quoted\\\" \"}");
    let bad_number, bad_number_valid = X::AnyMapFromJson("{\"Number\":\"01\"}");
    let overflow_float, overflow_float_valid = X::AnyMapFromJson("{\"Ratio\":\"3.5e38\"}");
    let overflow_wide_float, overflow_wide_float_valid = X::AnyMapFromJson("{\"WideRatio\":\"1e400\"}");
    let unwrapped_integer, unwrapped_integer_valid = X::AnyMapFromJson("{\"Signed\":42}");
    var preserved = StringOptionRecord { .. };
    preserved.Signed = 77;
    assert(bad_integer_valid && !StringOptionRecordFromAny(bad_integer, preserved));
    assert(bad_bool_valid && !StringOptionRecordFromAny(bad_bool, preserved));
    assert(bad_text_valid && !StringOptionRecordFromAny(bad_text, preserved));
    assert(bad_text_whitespace_valid && !StringOptionRecordFromAny(bad_text_whitespace, preserved));
    assert(bad_number_valid && !StringOptionRecordFromAny(bad_number, preserved));
    assert(overflow_float_valid && !StringOptionRecordFromAny(overflow_float, preserved));
    assert(overflow_wide_float_valid && !StringOptionRecordFromAny(overflow_wide_float, preserved));
    assert(unwrapped_integer_valid && !StringOptionRecordFromAny(unwrapped_integer, preserved));
    assert(preserved.Signed == 77);
    print("Gotro Goose JSON string-tag mapper tests: ok");
}`

const gooseMapperOmitZeroFixtureMain = `fn main() {
    var zero_source = OmitZeroRecord { .. };
    let zero_any = OmitZeroRecordToAny(zero_source);
    let zero_json, zero_valid = X::AnyToJson(zero_any);
    assert(zero_valid && zero_json == "{\"PlainChildren\":null,\"PlainInts\":null}");
    var zero_decoded = OmitZeroRecord { .. };
    assert(OmitZeroRecordFromAny(zero_any, zero_decoded));
    let zero_round_trip = OmitZeroRecordToAny(zero_decoded);
    let zero_round_trip_json, zero_round_trip_valid = X::AnyToJson(zero_round_trip);
    assert(zero_round_trip_valid && zero_round_trip_json == zero_json);

    var empty_source = OmitZeroRecord { .. };
    let empty_array = X::AnyEmptyArray();
    empty_source.Children = copy(empty_array);
    empty_source.Rows = copy(empty_array);
    empty_source.RowsBoth = copy(empty_array);
    empty_source.PlainInts = [];
    empty_source.isNilPlainInts = false;
    empty_source.Ints = [];
    empty_source.isNilInts = false;
    empty_source.Texts = A::NewStringList();
    empty_source.isNilTexts = false;
    empty_source.Numbers = A::NewStringList();
    empty_source.isNilNumbers = false;
    empty_source.Bytes = [];
    empty_source.isNilBytes = false;
    empty_source.BothInts = [];
    empty_source.isNilBothInts = false;
    empty_source.OptionalInts = [];
    empty_source.hasOptionalInts = true;
    empty_source.isNilOptionalInts = false;
    let empty_any = OmitZeroRecordToAny(empty_source);
    let empty_json, empty_valid = X::AnyToJson(empty_any);
    assert(empty_valid && empty_json == "{\"Bytes\":\"\",\"Children\":[],\"Ints\":[],\"Numbers\":[],\"OptionalInts\":[],\"PlainChildren\":null,\"PlainInts\":[],\"Rows\":[],\"Texts\":[]}");
    var empty_decoded = OmitZeroRecord { .. };
    assert(OmitZeroRecordFromAny(empty_any, empty_decoded));
    let empty_round_trip = OmitZeroRecordToAny(empty_decoded);
    let empty_round_trip_json, empty_round_trip_valid = X::AnyToJson(empty_round_trip);
    assert(empty_round_trip_valid && empty_round_trip_json == empty_json);

    var source = OmitZeroRecord { .. };
    source.Flag = true;
    source.Count = 9;
    source.Unsigned = 10;
    source.Ratio = 1.5;
    source.SmallRatio = 0.25;
    source.Name = "active";
    source.Number = "0";
    source.Optional = 0;
    source.hasOptional = true;
    source.Moment = X::Timestamp { UnixSeconds: 1, Nanoseconds: 0 };
    source.NamedCount = 11;
    source.Flags[0] = true;
    source.Counts[0] = 1;
    source.Counts[2] = -2;
    source.Unsigneds[1] = 9;
    source.Ratios[0] = 0.25;
    source.Instants[1] = X::Timestamp { UnixSeconds: 1, Nanoseconds: 0 };
    source.Named[1] = true;
    let plain_children, plain_children_valid = X::AnyFromJson("[{\"Value\":1}]");
    assert(plain_children_valid);
    source.PlainChildren = copy(plain_children);
    let children, children_valid = X::AnyFromJson("[{\"Value\":3}]");
    assert(children_valid);
    source.Children = copy(children);
    source.PlainInts = [1];
    source.isNilPlainInts = false;
    source.Ints = [2];
    source.isNilInts = false;
    source.Texts = A::NewStringList();
    A::StringListPush(source.Texts, "x");
    source.isNilTexts = false;
    source.Numbers = A::NewStringList();
    A::StringListPush(source.Numbers, "3");
    source.isNilNumbers = false;
    source.Bytes = "\x00\x01";
    source.isNilBytes = false;
    source.BothInts = [4];
    source.isNilBothInts = false;
    source.OptionalInts = [5];
    source.hasOptionalInts = true;
    source.isNilOptionalInts = false;
    let rows, rows_valid = X::AnyFromJson("[{\"count\":4}]");
    assert(rows_valid);
    source.Rows = copy(rows);
    let rows_both, rows_both_valid = X::AnyFromJson("[{\"both\":5}]");
    assert(rows_both_valid);
    source.RowsBoth = copy(rows_both);
    source.Names = A::NewStringList();
    A::StringListPush(source.Names, "");
    A::StringListPush(source.Names, "active");
    source.NumberPair = A::NewStringList();
    A::StringListPush(source.NumberPair, "0");
    A::StringListPush(source.NumberPair, "1");
    let empty_map, map_valid = X::AnyMapFromJson("{}");
    assert(map_valid);
    source.Labels = copy(empty_map);
    source.Both = copy(empty_map);
    source.NamedLabels = copy(empty_map);
    let encoded = OmitZeroRecordToAny(source);
    let encoded_json, encoded_valid = X::AnyToJson(encoded);
    assert(encoded_valid);
    assert(encoded_json == "{\"BothInts\":[4],\"Bytes\":\"AAE=\",\"Children\":[{\"Value\":3}],\"Count\":9,\"Counts\":[1,0,-2],\"Flag\":true,\"Flags\":[true,false],\"Instants\":[\"0001-01-01T00:00:00Z\",\"1970-01-01T00:00:01Z\"],\"Ints\":[2],\"Labels\":{},\"Moment\":\"1970-01-01T00:00:01Z\",\"Name\":\"active\",\"Named\":[false,true],\"NamedCount\":11,\"NamedLabels\":{},\"Names\":[\"\",\"active\"],\"Number\":0,\"NumberPair\":[0,1],\"Numbers\":[3],\"Optional\":0,\"OptionalInts\":[5],\"PlainChildren\":[{\"Value\":1}],\"PlainInts\":[1],\"Ratio\":1.5,\"Ratios\":[0.25,0],\"Rows\":[{\"count\":4}],\"RowsBoth\":[{\"both\":5}],\"SmallRatio\":0.25,\"Texts\":[\"x\"],\"Unsigned\":10,\"Unsigneds\":[0,9]}");

    var decoded = OmitZeroRecord { .. };
    assert(OmitZeroRecordFromAny(encoded, decoded));
    let decoded_any = OmitZeroRecordToAny(decoded);
    let decoded_json, decoded_valid = X::AnyToJson(decoded_any);
    assert(decoded_valid && decoded_json == encoded_json);

    var nil_pointer_source = OmitZeroRecord { .. };
    nil_pointer_source.hasOptionalInts = true;
    nil_pointer_source.isNilOptionalInts = true;
    let nil_pointer_any = OmitZeroRecordToAny(nil_pointer_source);
    let nil_pointer_json, nil_pointer_valid = X::AnyToJson(nil_pointer_any);
    assert(nil_pointer_valid && nil_pointer_json == "{\"OptionalInts\":null,\"PlainChildren\":null,\"PlainInts\":null}");
    var nil_pointer_decoded = OmitZeroRecord { .. };
    assert(OmitZeroRecordFromAny(nil_pointer_any, nil_pointer_decoded));
    assert(!nil_pointer_decoded.hasOptionalInts && nil_pointer_decoded.isNilOptionalInts);

    var pointer_chain_null_source = OmitZeroRecord { .. };
    pointer_chain_null_source.hasOptionalChain = true;
    pointer_chain_null_source.isNilOptionalChain = true;
    pointer_chain_null_source.hasZeroChain = true;
    pointer_chain_null_source.isNilZeroChain = true;
    pointer_chain_null_source.hasBothChain = true;
    pointer_chain_null_source.isNilBothChain = true;
    let pointer_chain_null_any = OmitZeroRecordToAny(pointer_chain_null_source);
    let pointer_chain_null_json, pointer_chain_null_valid = X::AnyToJson(pointer_chain_null_any);
    assert(pointer_chain_null_valid && pointer_chain_null_json == "{\"BothChain\":null,\"OptionalChain\":null,\"PlainChildren\":null,\"PlainInts\":null,\"ZeroChain\":null}");
    var pointer_chain_null_decoded = OmitZeroRecord { .. };
    assert(OmitZeroRecordFromAny(pointer_chain_null_any, pointer_chain_null_decoded));
    assert(!pointer_chain_null_decoded.hasOptionalChain && pointer_chain_null_decoded.isNilOptionalChain);
    assert(!pointer_chain_null_decoded.hasZeroChain && pointer_chain_null_decoded.isNilZeroChain);
    assert(!pointer_chain_null_decoded.hasBothChain && pointer_chain_null_decoded.isNilBothChain);

    var pointer_chain_values = OmitZeroRecord { .. };
    pointer_chain_values.hasOptionalChain = true;
    pointer_chain_values.isNilOptionalChain = false;
    pointer_chain_values.OptionalChain = 7;
    pointer_chain_values.hasZeroChain = true;
    pointer_chain_values.isNilZeroChain = false;
    pointer_chain_values.ZeroChain = 0;
    pointer_chain_values.hasBothChain = true;
    pointer_chain_values.isNilBothChain = false;
    pointer_chain_values.BothChain = 5;
    let pointer_chain_values_any = OmitZeroRecordToAny(pointer_chain_values);
    let pointer_chain_values_json, pointer_chain_values_valid = X::AnyToJson(pointer_chain_values_any);
    assert(pointer_chain_values_valid && pointer_chain_values_json == "{\"BothChain\":5,\"OptionalChain\":7,\"PlainChildren\":null,\"PlainInts\":null,\"ZeroChain\":0}");
    var pointer_chain_values_decoded = OmitZeroRecord { .. };
    assert(OmitZeroRecordFromAny(pointer_chain_values_any, pointer_chain_values_decoded));
    assert(pointer_chain_values_decoded.hasOptionalChain && !pointer_chain_values_decoded.isNilOptionalChain && pointer_chain_values_decoded.OptionalChain == 7);
    assert(pointer_chain_values_decoded.hasZeroChain && !pointer_chain_values_decoded.isNilZeroChain && pointer_chain_values_decoded.ZeroChain == 0);
    assert(pointer_chain_values_decoded.hasBothChain && !pointer_chain_values_decoded.isNilBothChain && pointer_chain_values_decoded.BothChain == 5);

    let invalid_pointer_chain, invalid_pointer_chain_valid = X::AnyFromJson("{\"OptionalChain\":\"not an integer\"}");
    var preserved_pointer_chain = OmitZeroRecord { .. };
    preserved_pointer_chain.hasOptionalChain = true;
    preserved_pointer_chain.isNilOptionalChain = false;
    preserved_pointer_chain.OptionalChain = 91;
    assert(invalid_pointer_chain_valid && !OmitZeroRecordFromAny(invalid_pointer_chain, preserved_pointer_chain));
    assert(preserved_pointer_chain.hasOptionalChain && !preserved_pointer_chain.isNilOptionalChain && preserved_pointer_chain.OptionalChain == 91);

    let bytes_input, bytes_input_valid = X::AnyFromJson("{\"Bytes\":\"AAE=\"}");
    var bytes_decoded = OmitZeroRecord { .. };
    assert(bytes_input_valid && OmitZeroRecordFromAny(bytes_input, bytes_decoded));
    assert(!bytes_decoded.isNilBytes && bytes_decoded.Bytes.len == 2);
    assert(bytes_decoded.Bytes[0] == 0 && bytes_decoded.Bytes[1] == 1);
    let bytes_round_trip = OmitZeroRecordToAny(bytes_decoded);
    let bytes_round_trip_json, bytes_round_trip_valid = X::AnyToJson(bytes_round_trip);
    assert(bytes_round_trip_valid && bytes_round_trip_json == "{\"Bytes\":\"AAE=\",\"PlainChildren\":null,\"PlainInts\":null}");

    let empty_bytes_input, empty_bytes_valid = X::AnyFromJson("{\"Bytes\":\"\"}");
    var empty_bytes_decoded = OmitZeroRecord { .. };
    assert(empty_bytes_valid && OmitZeroRecordFromAny(empty_bytes_input, empty_bytes_decoded));
    assert(!empty_bytes_decoded.isNilBytes && empty_bytes_decoded.Bytes.len == 0);
    let empty_bytes_round_trip = OmitZeroRecordToAny(empty_bytes_decoded);
    let empty_bytes_round_trip_json, empty_bytes_round_trip_json_valid = X::AnyToJson(empty_bytes_round_trip);
    assert(empty_bytes_round_trip_json_valid && empty_bytes_round_trip_json == "{\"Bytes\":\"\",\"PlainChildren\":null,\"PlainInts\":null}");

    let invalid_bytes_input, invalid_bytes_valid = X::AnyFromJson("{\"Bytes\":\"not base64!\"}");
    var preserved_bytes = OmitZeroRecord { .. };
    preserved_bytes.Bytes = "A";
    preserved_bytes.isNilBytes = false;
    assert(invalid_bytes_valid && !OmitZeroRecordFromAny(invalid_bytes_input, preserved_bytes));
    assert(!preserved_bytes.isNilBytes && preserved_bytes.Bytes.len == 1 && preserved_bytes.Bytes[0] == 65);
    print("Goose struct mapper omitzero tests: ok");
}`

func TestGenerateGooseStructMapperSourceRejectsUnsupportedInput(t *testing.T) {
	tests := []struct {
		name      string
		source    string
		typeName  string
		gooseName string
		wantError string
	}{
		{name: "missing type", source: "package p\ntype Other struct { A int }", typeName: "Wanted", wantError: "was not found"},
		{name: "non-struct", source: "package p\ntype Wanted int", typeName: "Wanted", wantError: "not a struct"},
		{name: "generic", source: "package p\ntype Wanted[T any] struct { A T }", typeName: "Wanted", wantError: "generic types"},
		{name: "fixed array with non-literal length", source: "package p\nconst count = 2\ntype Wanted struct { A [count]int }", typeName: "Wanted", wantError: "fixed-size arrays require a non-negative integer literal length"},
		{name: "fixed array of unsupported elements", source: "package p\ntype Wanted struct { A [2]Unknown }", typeName: "Wanted", wantError: "unsupported Go field type Unknown"},
		{name: "unsupported map key", source: "package p\ntype Wanted struct { A map[float64]string }", typeName: "Wanted", wantError: "map keys must be string, signed integer, or unsigned integer"},
		{name: "recursive struct", source: "package p\ntype Wanted struct { Child *Wanted }", typeName: "Wanted", wantError: "recursive struct"},
		{name: "duplicate json key", source: "package p\ntype Wanted struct { A int `json:\"same\"`; B string `json:\"same\"` }", typeName: "Wanted", wantError: "duplicate map key"},
		{name: "bad syntax", source: "package p\ntype Wanted struct {", typeName: "Wanted", wantError: "parse Go mapper source"},
		{name: "invalid Goose name", source: "package p\ntype Wanted struct { A int }", typeName: "Wanted", gooseName: "not-valid", wantError: "Goose type name"},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			_, err := GenerateGooseStructMapperSource([]byte(test.source), GooseStructMapperOptions{
				TypeName:      test.typeName,
				GooseTypeName: test.gooseName,
			})
			if err == nil || !strings.Contains(err.Error(), test.wantError) {
				t.Fatalf("error = %v, want substring %q", err, test.wantError)
			}
		})
	}
}
