package Z_test

import (
	"bytes"
	"io"
	"math"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"text/template"
	"time"

	"github.com/stretchr/testify/assert"

	"github.com/kokizzu/gotro/A"
	"github.com/kokizzu/gotro/L"
	"github.com/kokizzu/gotro/M"
	"github.com/kokizzu/gotro/Z"
)

const exampleZ = `hi my name #{name}, my age #{age}`

var exampleMap = M.SX{
	`name`: `Tzuyu`,
	`age`:  21,
}

const exampleGo = `hi my name {{.Name}}, my age {{.Age}}`

var exampleStruct = struct {
	Name string
	Age  int
}{
	Name: `Tzuyu`,
	Age:  21,
}

func expectExampleRendered(res string) {
	const expect = `hi my name Tzuyu, my age 21`
	if expect != res {
		panic(`value not equal: ` + res)
	}
}

func Test_Patterns(t *testing.T) {
	patterns := []string{
		`hi my name /*!name*/, my age /*!age*/`,
		`hi my name /*! name*/, my age /*! age*/`,
		`hi my name /*!name */, my age /*!age */`,
		`hi my name /*! name */, my age /*! age */`,
		`hi my name [/*name*/], my age [/*age*/]`,
		`hi my name [/* name*/], my age [/* age*/]`,
		`hi my name [/*name */], my age [/*age */]`,
		`hi my name [/* name */], my age [/* age */]`,
		`hi my name {/*name*/}, my age {/*age*/}`,
		`hi my name {/* name*/}, my age {/* age*/}`,
		`hi my name {/*name */}, my age {/*age */}`,
		`hi my name {/* name */}, my age {/* age */}`,
		`hi my name #{name}, my age #{age}`,
		`hi my name #{ name}, my age #{ age}`,
		`hi my name #{name }, my age #{age }`,
		`hi my name #{ name }, my age #{ age }`,
	}
	for _, pattern := range patterns {
		t.Run(pattern, func(t *testing.T) {
			res := Z.FromString(pattern, true).Str(exampleMap)
			expectExampleRendered(res)
		})
	}
}

func Test_Template(t *testing.T) {
	const autoReload = true
	const printDebug = true
	const fileName = `dummy.html`
	tc, err := Z.ParseFile(autoReload, printDebug, fileName)
	if L.IsError(err, `filed Z.ParseFile: `+fileName) {
		t.Fail()
	}
	buff := bytes.Buffer{}
	tc.Render(&buff, M.SX{
		`title`:   `this is a title`,
		`aString`: `this is a string`,
		`anArray`: A.X{1, `b`, `c`, 4},
		`aMap`: M.SX{
			`a`: 1,
			`b`: `test`,
			`c`: `something`,
		},
	})
	assert.Equal(t, `<html>
<head>
	<title>this is a title</title>
</head>
<body>
<script>
  const a = 'this is a string';
  const b = [1,"b","c",4];
  const c = {"a":1,"b":"test","c":"something"};
</script>
</body>
</html>
`, buff.String())
}

func Test_TemplateString(t *testing.T) {
	const printDebug = true
	res := bytes.Buffer{}
	Z.FromString(exampleZ, printDebug).Render(&res, exampleMap)
	expectExampleRendered(res.String())
	str := Z.FromString(`i like #{char}`).Str(M.SX{
		`char`: `Rem`,
	})
	assert.Equal(t, `i like Rem`, str)
}

func TestTemplateScalarWidths(t *testing.T) {
	cases := []struct {
		name  string
		value any
		want  string
	}{
		{name: `int8`, value: int8(-8), want: `-8`},
		{name: `int16`, value: int16(-16), want: `-16`},
		{name: `int32`, value: int32(-32), want: `-32`},
		{name: `uint8`, value: uint8(8), want: `8`},
		{name: `uint16`, value: uint16(16), want: `16`},
		{name: `uint32`, value: uint32(32), want: `32`},
		{name: `float32`, value: float32(1.25), want: `1.25`},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			got := Z.FromString(`#{value}`).Str(M.SX{`value`: tc.value})
			assert.Equal(t, tc.want, got)
		})
	}
}

func BenchmarkParseRenderZTemplate(b *testing.B) {
	for i := 0; i < b.N; i++ {
		res := Z.FromString(exampleZ, false).Str(exampleMap)
		expectExampleRendered(res)
	}
}

func BenchmarkParseRenderGoTemplate(b *testing.B) {
	for i := 0; i < b.N; i++ {
		t := template.New("test")
		t, _ = t.Parse(exampleGo)
		res := &bytes.Buffer{}
		_ = t.Execute(res, exampleStruct)
		expectExampleRendered(res.String())
	}
}

func BenchmarkRenderZTemplate(b *testing.B) {
	tc := Z.FromString(exampleZ, false)
	res := &bytes.Buffer{}
	for i := 0; i < b.N; i++ {
		tc.Render(res, exampleMap)
		expectExampleRendered(res.String())
		res.Reset()
	}
}

func BenchmarkRenderGoTemplate(b *testing.B) {
	res := &bytes.Buffer{}
	t := template.New("test")
	t, _ = t.Parse(exampleGo)
	for i := 0; i < b.N; i++ {
		_ = t.Execute(res, exampleStruct)
		expectExampleRendered(res.String())
		res.Reset()
	}
}

func TestFalsePositive(t *testing.T) {
	dummy2 := L.ReadFile(`dummy2.txt`)
	dummy2expect := L.ReadFile(`dummy2.rendered`)
	rendered := Z.FromString(dummy2).Str(M.SX{})
	assert.Equal(t, dummy2expect, rendered)
}

func Test_TemplateHelpers(t *testing.T) {
	tc := Z.FromString(`hello #{name}`)
	assert.Equal(t, [][]byte{[]byte(`hello `), []byte{}}, tc.Parts)
	buf := tc.ByteBuffer(M.SX{`name`: `A`})
	assert.Equal(t, `hello A`, buf.String())
	tc.Print() // coverage for debug print helper
}

func Test_PatternsWithSpacePrefix(t *testing.T) {
	patterns := []string{
		`hi { /* name */ } and [ /* age */ ]`,
	}
	for _, pattern := range patterns {
		t.Run(pattern, func(t *testing.T) {
			res := Z.FromString(pattern).Str(M.SX{`name`: `A`, `age`: 21})
			assert.Equal(t, `hi A and 21`, res)
		})
	}
}

func Test_RenderMissingAndUnusedParam(t *testing.T) {
	tc := Z.FromString(`x #{known} y #{missing}`, true)
	var buf bytes.Buffer
	tc.Render(&buf, M.SX{
		`known`: `K`,
		`extra`: `E`,
	})
	assert.Equal(t, `x K y missing`, buf.String())
}

func TestUnicodeWhitespaceAroundKey(t *testing.T) {
	tc := Z.FromString("unicode=#{\u00a0name\u3000}")
	assert.Equal(t, "unicode=A", tc.Str(M.SX{`name`: `A`}))
}

func TestMarkerLengthAndEmptyKeyBoundaries(t *testing.T) {
	key31 := strings.Repeat(`x`, 31)
	key32 := strings.Repeat(`x`, 32)
	assert.Equal(t, `value`, Z.FromString(`#{`+key31+`}`).Str(M.SX{key31: `value`}))
	assert.Equal(t, `#{`+key32+`}`, Z.FromString(`#{`+key32+`}`).Str(M.SX{key32: `value`}))
	emptyKeyValues := M.SX{``: `empty-key`}
	assert.Equal(t, `#{}`, Z.FromString(`#{}`).Str(emptyKeyValues))
	assert.Equal(t, `aempty-keyb`, Z.FromString(`a#{}b`).Str(emptyKeyValues))
}

func TestTemplateValueConversionEdges(t *testing.T) {
	var nilAnySlice []any
	var nilStringMap map[string]any
	var nilIntMap map[int64]any
	cases := []struct {
		name  string
		value any
		want  string
	}{
		{name: `nil`, value: nil, want: ``},
		{name: `typed nil any slice`, value: nilAnySlice, want: `null`},
		{name: `typed nil string map`, value: nilStringMap, want: `null`},
		{name: `typed nil signed integer map`, value: nilIntMap, want: `{}`},
		{name: `boolean`, value: false, want: `false`},
		{name: `raw bytes`, value: []byte("raw \x00\xff"), want: "raw \x00\xff"},
		{name: `wide unsigned`, value: ^uint64(0), want: `18446744073709551615`},
		{name: `float32`, value: float32(0.1), want: `0.10000000149011612`},
		{name: `NaN`, value: math.NaN(), want: `NaN`},
		{name: `positive infinity`, value: math.Inf(1), want: `+Inf`},
		{name: `negative infinity`, value: math.Inf(-1), want: `-Inf`},
		{name: `UTC time`, value: time.Date(2024, time.March, 1, 2, 3, 4, 123456789, time.UTC), want: `2024-03-01 02:03:04.123456789 +0000 UTC`},
		{name: `array`, value: []any{int64(-2), `text`, nil}, want: `[-2,"text",null]`},
		{name: `typed integer slice`, value: []int{2, 3}, want: `[2,3]`},
		{name: `string map`, value: map[string]any{`x`: uint64(7)}, want: `{"x":7}`},
		{name: `typed string map`, value: map[string]int{`x`: 7}, want: `{"x":7}`},
		{name: `bytes in JSON map`, value: map[string]any{`bytes`: []byte("\x00\xff")}, want: `{"bytes":"AP8="}`},
		{name: `bytes in JSON slice`, value: []any{[]byte("\x00\xff")}, want: `["AP8="]`},
		{name: `integer map`, value: map[int64]any{1: `value`}, want: `{1:"value"}`},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			got := Z.FromString(`#{value}`).Str(M.SX{`value`: tc.value})
			assert.Equal(t, tc.want, got)
		})
	}
}

func TestFromStringIsInMemory(t *testing.T) {
	chain := Z.FromString(`hello #{name}`)
	assert.True(t, chain.InMemory)
	chain.AutoRefresh = true
	assert.Equal(t, `hello A`, chain.Str(M.SX{`name`: `A`}))

	reloaded, err := chain.Reload()
	assert.NoError(t, err)
	assert.Equal(t, `hello A`, reloaded.Str(M.SX{`name`: `A`}))
}

func Test_ReloadBranches(t *testing.T) {
	t.Run(`in memory`, func(t *testing.T) {
		tc := Z.FromString(`x #{a}`)
		tc.InMemory = true
		nt, err := tc.Reload()
		assert.NoError(t, err)
		assert.Equal(t, tc, nt)
	})

	t.Run(`file not found`, func(t *testing.T) {
		tc := &Z.TemplateChain{Filename: filepath.Join(t.TempDir(), `missing.html`)}
		nt, err := tc.Reload()
		assert.Error(t, err)
		assert.True(t, len(nt.Parts) == 1)
		assert.True(t, strings.Contains(string(nt.Parts[0]), `failed to stat the template`))
	})

	t.Run(`unchanged and modified`, func(t *testing.T) {
		tmpDir := t.TempDir()
		path := filepath.Join(tmpDir, `x.html`)
		assert.NoError(t, os.WriteFile(path, []byte(`hello #{name}`), 0644))

		tc, err := Z.ParseFile(false, false, path)
		assert.NoError(t, err)
		assert.Equal(t, `hello A`, tc.Str(M.SX{`name`: `A`}))

		nt1, err := tc.Reload()
		assert.NoError(t, err)
		assert.Equal(t, tc, nt1) // unchanged branch returns original pointer

		// Force modtime change so Reload takes modified path branch.
		assert.NoError(t, os.WriteFile(path, []byte(`bye #{name}`), 0644))
		future := time.Now().Add(2 * time.Second)
		assert.NoError(t, os.Chtimes(path, future, future))

		nt2, err := tc.Reload()
		assert.NoError(t, err)
		assert.NotEqual(t, tc, nt2)
		assert.Equal(t, `bye B`, nt2.Str(M.SX{`name`: `B`}))
	})
}

func TestAutoRefreshKeepsLastGoodTemplateWhenFileIsRemoved(t *testing.T) {
	path := filepath.Join(t.TempDir(), `auto-refresh.html`)
	assert.NoError(t, os.WriteFile(path, []byte(`good #{name}`), 0644))

	tc, err := Z.ParseFile(true, false, path)
	assert.NoError(t, err)
	assert.Equal(t, `good A`, tc.Str(M.SX{`name`: `A`}))

	assert.NoError(t, os.Remove(path))
	assert.Equal(t, `good B`, tc.Str(M.SX{`name`: `B`}))
}

func TestFromStringDebugFilenameUsesCaller(t *testing.T) {
	tc := Z.FromString(`hello #{name}`, true)
	assert.True(t, strings.Contains(tc.Filename, `ZTemplate_test.go`))
}

func TestParseTemplateUpdatesExistingChain(t *testing.T) {
	tc := Z.FromString(`before`)
	tc.ParseTemplate([]byte(`after #{name}`))
	assert.Equal(t, `after A`, tc.Str(M.SX{`name`: `A`}))
}

type zRenderWriter struct {
	bytes.Buffer
	chunks  []string
	shortAt int
}

func (w *zRenderWriter) Write(data []byte) (int, error) {
	w.chunks = append(w.chunks, string(data))
	if len(w.chunks) == w.shortAt && len(data) > 2 {
		_, _ = w.Buffer.Write(data[:2])
		return 2, io.ErrShortWrite
	}
	return w.Buffer.Write(data)
}

func TestRenderWritesOrderedChunksAndContinuesAfterShortWrite(t *testing.T) {
	chain := Z.FromString(`#{name} / #{missing}`)
	writer := &zRenderWriter{shortAt: 4}
	chain.Render(writer, M.SX{`name`: `Tzuyu`})

	assert.Equal(t, []string{"", "Tzuyu", " / ", "missing", ""}, writer.chunks)
	assert.Equal(t, "Tzuyu / mi", writer.String())
}
