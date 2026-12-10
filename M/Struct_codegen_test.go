package M

import (
	"bytes"
	"os"
	"strings"
	"testing"
)

func gooseMapperFixtureSource() []byte {
	return []byte("package example\n" +
		"type Account struct {\n" +
		"ID uint64 `json:\"id\"`\n" +
		"Small int8 `json:\"small\"`\n" +
		"Active bool `json:\"active\"`\n" +
		"Score float32 `json:\"score\"`\n" +
		"Name string `json:\"displayName,omitempty\"`\n" +
		"Data []byte `json:\"data\"`\n" +
		"private string\n" +
		"Omitted string `json:\"-\"`\n" +
		"}\n")
}

func TestGenerateGooseStructMapperSource(t *testing.T) {
	generated, err := GenerateGooseStructMapperSource(gooseMapperFixtureSource(), GooseStructMapperOptions{
		TypeName:      "Account",
		GooseTypeName: "AccountRecord",
	})
	if err != nil {
		t.Fatalf("GenerateGooseStructMapperSource: %v", err)
	}
	for _, want := range []string{
		"import std;\nimport binary;\nimport dictionary;\nimport os;\nimport base64;\nimport hash from \"github.com/kaitk/goose-hash@v0.0.4\";\nimport json;\nimport A from \"../A\";\nimport B from \"../B\";\nimport F from \"../F\";\nimport I from \"../I\";\nimport S from \"../S\";\nimport X from \"../X\";",
		"root struct AccountRecord {\n    ID:     u64,\n    Small:  i8,\n    Active: bool,\n    Score:  f32,\n    Name:   u8[>..] = [],\n    Data:   u8[>..] = [],",
		`X::AnyMapAppendString(result, "id", item_0)`,
		`X::AnyUInt(value.ID)`,
		`X::AnyBinary(value.Data)`,
		`if decoded_1 < -128 || decoded_1 > 127 { return false; }`,
		`mapped_4 = str(decoded_4);`,
		`var mapped_4 = copy(out.Name);`,
		`if X::AnyKind(value) != X::AnyKindMap { return false; }`,
		`out.ID = mapped_0;`,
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
	if mainStart < 0 || !bytes.Equal(fixture[:mainStart], []byte(generated)) {
		t.Fatalf("compiled Goose mapper fixture is stale; regenerate its generated section\nwant:\n%s\ngot:\n%s", generated, fixture[:max(0, mainStart)])
	}
}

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
		{name: "pointer", source: "package p\ntype Wanted struct { A *int }", typeName: "Wanted", wantError: "unsupported Go field type *int"},
		{name: "map", source: "package p\ntype Wanted struct { A map[string]int }", typeName: "Wanted", wantError: "unsupported Go field type map[string]int"},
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
