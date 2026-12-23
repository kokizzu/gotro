
# ZTemplate

a simple javascript syntax-friendly template engine (it means in the javascript editor/IDE, it wont show a lexical/syntax error or wrong syntax highlighting, the autocomplete will still works). You can use [svelte-mpa](//github.com/kokizzu/svelte-mpa) if you need reactivity on each page.

## Syntax

There's 4 tags:
- `/*! mapKey */` -- for HTML or CSS
- `#{mapKey}` -- for HTML, or if quoted can be used for Javascript string
- `[/* mapKey */]` -- for Javascript array
- `{/* mapKey */}` -- for Javascript object

You can switch around, it doesn't matter, but it would be better to use each differently so the frontend guy (if not yourself) knows what's the type.

## Template Example

```html
<html>
<head>
	<title>/*! title */</title>
</head>
<body>
<script>
  const a = +'#{ aNumber }';
  const b = [/* anArray */];
  const c = {/* aMap */};
  const d = '#{aString}';
</script>
</body>
</html>
```

## Usage Example

```go
const autoReload = true
const printDebug = true
const fileName = `dummy.html`
tc, err := ParseFile(autoReload, printDebug, fileName)
if L.IsError(err, `filed Z.ParseFile: `+fileName) {
	return err
}
buff := bytes.Buffer{}
tc.Render(&buff,M.SX{
	`title`: `this is a title`,
	`aNumber`: 123,
	`anArray`: A.X{1,`b`,`c`,4}, // == []any
	`aMap`: M.SX{ // == map[string]any
		`a`:1,
		`b`:`test`,
		`c`:`something`,
	},
	`aString`: `ayaya`,
})
// buff.String() will contain the output below
```

## Example Output

```html
<html>
<head>
	<title>this is a title</title>
</head>
<body>
<script>
  const a = +'123';
  const b = [1,"b","c",4];
  const c = {"a":1,"b":"test","c":"something"};
  const d = 'ayaya';
</script>
</body>
</html>
```

## Example from string

note that it's preferable for `FromString` to be reused (declared as global or cached) so it doesn't have to parse the template again and again.

```go
const printDebug = true
res := bytes.Buffer{}
FromString(`hi my name #{name}, my age #{age}`,printDebug).Render(&res,M.SX{
	`name`: `Tzuyu`,
	`age`: 21,
})
res.String() == `hi my name Tzuyu, my age 21`
str := FromString(`i like #{char}`).Str(M.SX{
	`char`: `Rem`,
})
str == `i like Rem`
```

`FromString` creates an in-memory chain, so `Reload` and auto-refresh keep using
the supplied template source instead of treating it as a filename.

### Goose writer callback

Goose also provides `RenderTo(chain, values) { piece => ... }`, the streaming
counterpart to Go's `TemplateChain.Render(io.Writer)`. The callback receives
each literal and placeholder value in order, including empty literal pieces,
and returns `TemplateWriterResult { written, has_error }`. Consume each piece
synchronously or copy it before retaining it. `RenderTo` returns the total
number of bytes accepted and whether any callback reported an error or short
write. It continues sending later pieces after either condition, so the caller
can finish its output policy and inspect the aggregate result.

### Goose template-chain state

Goose exposes `Parts(chain)` and `Keys(chain)` as read-only snapshots of the
corresponding Go fields. Their byte slices borrow the cached template source
and remain valid until the chain is reparsed or refreshed. `Filename(chain)`,
`ModTime(chain)` (as `T::Timestamp`), `AutoRefresh(chain)`,
`PrintDebug(chain)`, and `InMemory(chain)` expose the remaining chain state;
the three boolean fields also have matching `Set*` functions. Use
`ParseTemplate` to replace template content so the cached offsets stay valid.

## How Fast is it?

Because of limited set of feature compared to Go's standard text/template.

```shell
# ~12x faster compared to text/template for parsing and rendering
BenchmarkParseRenderZTemplate-32   1697598   742.1 ns/op
BenchmarkParseRenderGoTemplate-32   152878  9237   ns/op

# ~4.8x faster compared to text/template for rendering only
BenchmarkRenderZTemplate-32        8543964   139.4 ns/op
BenchmarkRenderGoTemplate-32       1736002   678.9 ns/op
```

### File auto-refresh comparison

On 2026-12-14, an AMD Ryzen 9 5950X (Linux amd64) run of
`make benchmark-z-template` measured Go, Goose JIT, and compiled Goose on the
same 32-placeholder template and expected output. Go uses five 300 ms benchmark
runs; each Goose mode uses three processes with five samples of 100,000 renders.
Setup and output checks are outside the timed loops. Median time per render:

| Implementation | In memory | File, refresh off | File, auto-refresh on |
| --- | ---: | ---: | ---: |
| Go | 8.828 µs | 8.553 µs | 13.491 µs |
| Goose JIT | 4.479 µs | 4.688 µs | 6.290 µs |
| Goose compiled | 0.738 µs | 0.691 µs | 2.047 µs |

Both implementations check the file modification time on every auto-refresh
render and read/reparse only after it changes: Go calls `Reload`, while Goose
stats through its platform file-time helper and updates the cached offsets in
place. The file stayed unchanged, so these runs measure the time check, not a
file reload. Go uses `M.SX`; Goose uses a homogeneous string dictionary, so
container representations differ. The host load average was 31 during this
run, with Ollama and ffmpeg active; treat these as loaded-machine reference
measurements rather than idle-system baselines. The benchmark target now runs
both Goose modes; the earlier table omitted compiled Goose because the runner
only invoked `goose run`.

If a file disappears or cannot be read during auto-refresh, both implementations
keep rendering the last successfully loaded template. An explicit `Reload` or
initial `ParseFile` failure returns a diagnostic template and a failure result.
In-memory debug labels use the call site, and missing/unused template keys are
reported as grouped lists.

## Performance Optimization Tips

- build/load the template once (`Z.ParseFile` or `Z.FromString`), call `.Render` multiple times
- preallocate `bytes.Buffer` so it won't need to resize, eg. using [valyala/bytebufferpool](//github.com/valyala/bytebufferpool) or `sync.Pool`
- for static values, use another caching library like `bigcache` so no need to call `.Render` again and again, the render itself is fast `O(n)` where `n` is the bytes, but the serialization to JSON string might be slow.
