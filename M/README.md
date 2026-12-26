# M
--
    import "github.com/kokizzu/gotro/M"


## Usage

#### func  FastestCopyStruct

```go
func FastestCopyStruct(s, d any)
```
FastestCopyStruct target can be struct or map

#### func  FastestMapToStruct

```go
func FastestMapToStruct(m any, s any)
```
FastestMapToStruct only for exact match of field name and map key

#### func  FastestStructToMap

```go
func FastestStructToMap(s any) (m map[string]any)
```
FastestStructToMap using struct's field name as map key

#### func  SSKeysStartedWith

```go
func SSKeysStartedWith(m SS, prefix string) []string
```
SSKeysStartedWith retrieve all keys started with

#### func  ToJson

```go
func ToJson(hash map[string]any) string
```
ToJson convert map[string]any to json

    m :=  map[string]any{`buah`:123,`angka`:`dia`}
    M.ToJson(m) // {"angka":"dia","buah":123}

#### func  ToMsgp

```go
func ToMsgp(hash map[string]any) []byte
```
ToMsgp convert map[string]any to json

    m :=  map[string]any{`buah`:123,`angka`:`dia`}
    M.ToMsgp(m) // []byte{0x82, 0xa5, 0x61, 0x6e, 0x67, 0x6b, 0x61, 0xa3, 0x64, 0x69, 0x61, 0xa5, 0x62, 0x75, 0x61, 0x68, 0xcd, 0x7b}

#### type FieldTag

```go
type FieldTag string
```


```go
const (
	RawFieldName   FieldTag = ``
	SnakeFieldName FieldTag = `SNAKE`
	CamelFieldName FieldTag = `CAMEL`
	AllFieldName   FieldTag = `ALL`
)
```

#### type IAX

```go
type IAX map[int64][]any
```

IAX map with int64 key and array of any value

#### type IB

```go
type IB map[int64]bool
```

IB map with int64 key and bool value

#### func (IB) Keys

```go
func (hash IB) Keys() []int64
```
Keys get array of int64 keys

    m :=  M.IB{1:true,2:false}
    m.Keys() // []int64{1, 2}

get all integer keys

#### func (IB) KeysConcat

```go
func (hash IB) KeysConcat(with string) string
```
KeysConcat get concatenated integer keys

    m := M.IB{1: true, 2: false, 3:true, 5:false}
    m.KeysConcat(`,`) // `1,2,3,5`

#### type II

```go
type II map[int64]int64
```

II map with int64 key and int64 value

#### func (II) Keys

```go
func (hash II) Keys() []int64
```
Keys get array of int64 keys

    m :=  M.II{1:1,2:3}
    m.Keys() // []int64{1, 2}

#### func (II) KeysConcat

```go
func (hash II) KeysConcat(with string) string
```
KeysConcat get concatenated integer keys

    m := M.II{1: 2, 2: 567, 3:6, 5:45}
    m.KeysConcat(`,`) // `1,2,3,5`

#### type IS

```go
type IS map[int64]string
```

IS map with int64 key and string value

#### type IX

```go
type IX map[int64]any
```

IX map with int64 key and any value

#### func (IX) Keys

```go
func (hash IX) Keys() []int64
```
Keys get array of int64 keys

    m :=  M.IX{1:1,2:`DIA`}
    m.Keys()) // []int64{1, 2}

#### func (IX) ToSX

```go
func (hash IX) ToSX() SX
```
ToSX convert keys to string

    m :=  M.IX{1:1,2:`DUA`}
    m.ToSX() // M.SX{"1": int(1),"2": "DUA"}

convert integer keys to string keys

#### type SAX

```go
type SAX map[string][]any
```

SAX map with string key and array of any value

#### type SB

```go
type SB map[string]bool
```

SB map with string key and bool value

#### func (SB) IntoJson

```go
func (hash SB) IntoJson() (string, bool)
```
IntoJson convert to json string with check

#### func (SB) IntoJsonPretty

```go
func (hash SB) IntoJsonPretty() (string, bool)
```
convert to pretty json string with check

#### func (SB) IntoMsgp

```go
func (hash SB) IntoMsgp() ([]byte, bool)
```
IntoMsgp convert to msgpack string with check

#### func (SB) KeysConcat

```go
func (hash SB) KeysConcat(with string) string
```
KeysConcat get concatenated string keys

    m := M.SB{`tes`:true,`coba`:true,`lah`:true}
    m.KeysConcat(`,`) // `coba,lah,tes`

#### func (SB) SortedKeys

```go
func (hash SB) SortedKeys() []string
```
SortedKeys get sorted keys

    m := M.SS{`tes`:true,`coba`:false,`lah`:false}
    m.SortedKeys() // []string{`coba`,`lah`,`tes`}

#### func (SB) ToJson

```go
func (hash SB) ToJson() string
```
ToJson convert to json string, silently print error if failed

#### func (SB) ToJsonPretty

```go
func (hash SB) ToJsonPretty() string
```
ToJsonPretty convert to pretty json string, silently print error if failed

#### func (SB) ToMsgp

```go
func (hash SB) ToMsgp() []byte
```
ToMsgp convert to msgpack string, silently print error if failed

#### type SF

```go
type SF map[string]float64
```

SF map with string key and float64 value

#### type SI

```go
type SI map[string]int64
```

SI map with string key and int64 value

#### type SS

```go
type SS map[string]string
```

SS map with string key and string value

#### func (SS) GetFloat

```go
func (hash SS) GetFloat(key string) float64
```
GetFloat get float64 type from map

#### func (SS) GetInt

```go
func (hash SS) GetInt(key string) int64
```
GetInt get int64 from from map

#### func (SS) GetStr

```go
func (hash SS) GetStr(key string) string
```
GetStr get string type from map

#### func (SS) GetUint

```go
func (hash SS) GetUint(key string) uint64
```
GetUint get uint from map

#### func (SS) Keys

```go
func (hash SS) Keys() []string
```
Keys get array of string keys

    m :=  M.SS{`satu`:`1`,`dua`:`2`}
    m.Keys() // []string{"satu", "dua"}

#### func (SS) KeysConcat

```go
func (hash SS) KeysConcat(with string) string
```
KeysConcat get concatenated string keys

    m := M.SS{`tes`:`tes`,`coba`:`saja`,`lah`:`lah`}
    m.KeysConcat(`,`) // `coba,lah,tes`

#### func (SS) Merge

```go
func (hash SS) Merge(src SS)
```
Merge merge from another map

#### func (SS) Pretty

```go
func (hash SS) Pretty(sep string) string
```
Pretty get pretty printed values

#### func (SS) PrettyFunc

```go
func (hash SS) PrettyFunc(sep string, fun func(string, string) string) string
```
PrettyFunc get pretty printed values with filter values

#### func (SS) SortedKeys

```go
func (hash SS) SortedKeys() []string
```
SortedKeys get sorted keys

    m := M.SS{`tes`:`tes`,`coba`:`saja`,`lah`:`lah`}
    m.SortedKeys() // []string{`coba`,`lah`,`tes`}

#### func (SS) ToJson

```go
func (hash SS) ToJson() string
```
ToJson convert to json string, silently print error if failed

#### func (SS) ToMsgp

```go
func (hash SS) ToMsgp() []byte
```
ToMsgp convert to msgpack string, silently print error if failed

#### func (SS) ToScylla

```go
func (hash SS) ToScylla() string
```
ToScylla converts to a Scylla map<text,text> literal with keys sorted lexicographically.

#### type SX

```go
type SX map[string]any
```

SX map with string key and any value

#### func  FromStruct

```go
func FromStruct(srcStructPtr any) SX
```
FromStruct convert any struct to map

#### func (*SX) FromJson

```go
func (hash *SX) FromJson(str string) (ok bool)
```
FromJson converts JSON into the map, merging object fields without replacing
keys that are absent. A JSON `null` root succeeds and leaves the receiver map
unchanged. Invalid JSON returns false without partially mutating the map.

#### func (SX) GetAX

```go
func (json SX) GetAX(key string) []any
```
GetAX get array of anything value from map

    m :=  M.SX{`tes`:[]any{123,`buah`}}
    m.GetAX(`tes`) // []interface {}{int(123),"buah"}

#### func (SX) GetBool

```go
func (json SX) GetBool(key string) bool
```
GetBool get bool type from map (empty string, 0, `f`, `false` are false, other
non empty are considered truthy value) m :=
M.SX{`test`:234.345,`coba`:`buah`,`angka`:float64(123),`salah`:123}

    m.GetBool(`test`)  // bool(true)
    m.GetBool(`coba`)  // bool(true)
    m.GetBool(`angka`) // bool(true)
    m.GetBool(`salah`) // bool(false)

For a Goose dynamic map, a valid MessagePack timestamp extension is truthy, as
Go's `time.Time.String()` value is nonempty.

#### func (SX) GetFloat

```go
func (json SX) GetFloat(key string) float64
```
GetFloat get float64 type from map

    m := M.SX{`test`:234.345,`coba`:`buah`,`dia`:true,`angka`:23435}
    m.GetFloat(`test`)  // float64(234.345)
    m.GetFloat(`dia`)   // int64(1)
    m.GetFloat(`coba`)  // 0
    m.GetFloat(`angka`) // 0

#### func (SX) GetInt

```go
func (json SX) GetInt(key string) int64
```
GetInt get int64 type from map

    m := M.SX{`test`:234.345,`coba`:`buah`,`dia`:true,`angka`:int64(23435)}
    m.GetInt(`test`))  // int64(234)
    m.GetInt(`dia`))   // int64(1)
    m.GetInt(`coba`))  // int64(0)
    m.GetInt(`angka`)) // int64(23435)

#### func (SX) GetIntArr

```go
func (json SX) GetIntArr(key string) []int64
```
GetIntArr get array int64 value from map

    m :=  M.SX{`tes`:[]int64{123,234}}
    m.GetIntArr(`tes`)) // []int64{123, 234}

#### func (SX) GetMIB

```go
func (json SX) GetMIB(key string) IB
```
GetMIB projects boolean values from integer-keyed or decimal-string-keyed maps.

    m := M.SX{`tes`:map[string]any{`-1`:true, `bad`:false}}
    m.GetMIB(`tes`) // M.IB{-1:true}

#### func (SX) GetMSB

```go
func (json SX) GetMSB(key string) SB
```
GetMSB get map string bool value from map

    m := M.SX{`tes`:M.SB{`1`:true,`2`:false}}
    m.GetMSB(`tes`) // M.SB{"1":true, "2":false}

#### func (SX) GetMSF

```go
func (json SX) GetMSF(key string) SF
```
GetMSF get map string float64 value from map

    m := M.SX{`tes`:M.SF{`satu`:32.45,`2`:12}}
    m.GetMSF(`tes`) // M.SF{"satu":32.45, "2":12}

#### func (SX) GetMSI

```go
func (json SX) GetMSI(key string) SI
```
GetMSI get map string int64 value from map

    m := M.SX{`tes`:M.SF{`satu`:32,`2`:12}}
    m.GetMSI(`tes`) // M.SF{"satu":32, "2":12}

#### func (SX) GetMSX

```go
func (json SX) GetMSX(key string) SX
```
GetMSX get map string anything value from map

    m :=  M.SX{`tes`:M.SX{`satu`:234.345,`dua`:`huruf`,`tiga`:123}}
    m.GetMSX(`tes`) // M.SX{"tiga": int(123),"satu": float64(234.345),"dua":  "huruf"}

#### func (SX) GetStr

```go
func (json SX) GetStr(key string) string
```
GetStr get string type from map
Unsigned integers are formatted as unsigned decimal text across the full
`uint64` range.
For a Goose dynamic map, MessagePack timestamp extensions are formatted in UTC
using Go's `time.Time.String()` layout; Go location names and monotonic readings
are not part of the timestamp value. Other extension types still return an
empty string.

    m := M.SX{`test`:234.345,`coba`:`buah`,`angka`:int64(123)}
    m.GetStr(`test`)  // `234.345`
    m.GetStr(`coba`)  // `buah`
    m.GetStr(`angka`) // `123`

#### func (SX) GetUint

```go
func (json SX) GetUint(key string) uint64
```
GetUint get uint type from map

    m := M.SX{`test`:234.345,`coba`:`buah`,`dia`:true,`angka`:int64(23435)}
    m.GetInt(`test`))  // int64(234)
    m.GetInt(`dia`))   // int64(1)
    m.GetInt(`coba`))  // int64(0)
    m.GetInt(`angka`)) // int64(23435)

#### func (SX) IntoJson

```go
func (hash SX) IntoJson() (string, bool)
```
IntoJson convert to json string with check

#### func (SX) IntoJsonPretty

```go
func (hash SX) IntoJsonPretty() (string, bool)
```
IntoJsonPretty convert to pretty json string with check

#### func (SX) IntoMsgp

```go
func (hash SX) IntoMsgp() ([]byte, bool)
```
IntoMsgp convert to msgpack string with check

#### func (SX) Keys

```go
func (hash SX) Keys() []string
```
Keys get array of string keys

    m :=  M.SS{`satu`:`1`,`dua`:`2`}
    m.Keys() // []string{"satu", "dua"}

#### func (SX) Pretty

```go
func (hash SX) Pretty(sep string) string
```
Pretty get pretty printed values

#### func (SX) PrettyFunc

```go
func (hash SX) PrettyFunc(sep string, fun func(string, any) string) string
```
PrettyFunc prints sorted keys using a caller-supplied value formatter.
The separator is appended after each entry.

#### func (SX) Set

```go
func (hash SX) Set(key string, val any)
```
Set set key with any value

#### func (SX) SortedKeys

```go
func (hash SX) SortedKeys() []string
```
SortedKeys get sorted keys

    m := M.SX{`tes`:1,`coba`:12.4,`lah`:false}
    m.SortedKeys() // []string{`coba`,`lah`,`tes`}

#### func (SX) ToJson

```go
func (hash SX) ToJson() string
```
ToJson convert to json string, silently print error if failed

#### func (SX) ToJsonPretty

```go
func (hash SX) ToJsonPretty() string
```
ToJsonPretty convert to pretty json string, silently print error if failed

#### func (SX) ToMsgp

```go
func (hash SX) ToMsgp() []byte
```
ToMsgp convert to msgpack string, silently print error if failed

#### func (SX) ToStruct

```go
func (m SX) ToStruct(targetStructPtr any)
```
ToStruct convert to struct

#### type StructMapper

```go
type StructMapper struct {
	StructName string
	Offset2key map[uintptr]string
	Key2offset map[string]uintptr
}
```


#### func  ParseStruct

```go
func ParseStruct(s any, tag FieldTag) (sm *StructMapper)
```
ParseStruct convert struct to structMapper

#### func  StructMap

```go
func StructMap(structPtr any) *StructMapper
```
StructMap get or create a struct mapper

#### func (*StructMapper) MapToStruct

```go
func (sm *StructMapper) MapToStruct(m SX, s any)
```

#### func (*StructMapper) StructToMap

```go
func (sm *StructMapper) StructToMap(s any) (m SX)
```

## Goose map support

Go's `M.SX` stores arbitrary runtime values in `map[string]any`. Goose's
`dictionary<K, V>` has one fixed value type, while `X::Any` stores an explicit
dynamic value. Because `X::Any` uses resizable storage, the current Goose
compiler does not allow it as a dictionary value type. For the behavior of
`IX.ToSX`, represent the integer-keyed dynamic map as `X::Any` and call
`M::ToSX`; it converts signed and in-range unsigned integer keys to decimal
strings and preserves each dynamic value. `M/M.goose` provides typed
dictionary helpers, `X::Any` scalar/nested getter and encoder overloads, and
JSON tree projections; it cannot inspect arbitrary runtime Go types.
Go's `M.GenerateGooseStructMapperSource` is a separate generation-time path: it
reads selected Go struct declarations and emits explicit Goose records and
converters, without runtime reflection in Goose. Its supported tags and field
shapes, including `omitempty` and `omitzero` limits, are documented in the
[Goose port guide](../GOOSE.md#go-apis-without-a-direct-goose-counterpart).

For mixed JSON objects and nested values, parse once with `S::JsonParseTree`.
`M::JsonTreeGetNode` and `M::JsonTreeGetArrayNode` return nodes borrowing that
tree; use the `S::JsonTree*` readers while keeping the tree alive. The
`JsonTreeGetMSI`, `JsonTreeGetMSF`, `JsonTreeGetMSB`, and `JsonTreeGetMIB`
helpers project objects into typed dictionaries and skip members with
incompatible value types. `JsonTreeGetIntArr` projects JSON arrays to `i64`,
truncating fractional numbers toward zero and parsing numeric strings through
the same integer-then-float paths as `SX.GetIntArr`. `M::GetIntArr` provides the
same projection for arrays inside an explicit `X::Any` map, including signed,
unsigned, and floating-point values. Both preserve the existing behavior where
an integer string is appended twice. Other elements are skipped, and a missing
or non-array value produces an empty array. Neither path reflects over arbitrary
Go runtime slice types.

For fully heterogeneous values, `X::AnyFromJson` and the packed
`X::AnyArrayFromJson` provide MessagePack-backed dynamic values and arrays,
with map and array access through `X::AnyMapGetString` and `X::AnyArrayAt`.
These packed helpers preserve integer tags. `X::AnyDynamicArrayFromJson` and
`X::AnyDynamicArrayFromMsgp` instead match Go's dynamic array readers: JSON
numbers are `Float64`, nil roots are preserved as `AnyNull`, and MessagePack
reads the first value. `M::ToJson` and `M::ToMsgp` also accept `X::Any` when it
is null or a map whose top-level keys are strings.
`M::FromJson` merges object fields into an explicit dynamic map, leaves the
receiver unchanged for a JSON `null` root, and decodes JSON numbers, including
nested numbers, as `Float64` like Go's `SX.FromJson`; standalone
`X::AnyFromJson` continues to preserve integer tags.
`M::ToJsonPretty` provides the indented JSON form, while `M::IntoJson`,
`M::IntoMsgp`, and `M::IntoJsonPretty` provide checked variants; all return an
explicit success flag and reject other root shapes or key types. JSON methods
also return failure for unsupported nested values, while MessagePack preserves
valid extensions. Nested values retain their complete `X::Any` representation.
`M::Pretty(value, separator)` mirrors `SX.Pretty` for explicit dynamic maps:
it sorts string keys, formats scalar values, byte slices, arrays, and nested
maps like Go's `%+v`, then appends the separator after each entry. Nested maps
can use homogeneous bool, signed integer, unsigned integer, float, or string
keys, sorted within their MessagePack key type. Mixed key kinds (including
float32 with float64), duplicate encoded keys, and non-scalar key types are
rejected because `X::Any` does not retain enough Go reflection type identity
to reproduce `fmt` ordering for heterogeneous interface-key maps. A null root
produces an empty string. It returns `(text, ok)` and rejects non-map roots and
unknown or malformed MessagePack extensions rather than silently printing a
different representation. Standard MessagePack timestamp extensions are
formatted like UTC Go `time.Time` values, with fractional seconds trimmed to
their meaningful precision.
`M::GetInt`, `GetUint`, `GetFloat`, `GetStr`, and `GetBool` also read supported
scalar values from `X::Any` maps using X's conversions; missing or unsupported
values return their zero value. `GetStr` preserves the full unsigned decimal
range. Numeric string getters use Go-compatible `strconv` parsing; integer and
unsigned getters fall back to float parsing when integer parsing fails. `GetUint`
parses decimal strings across the full `uint64` range before that fallback.
Binary values return zero from numeric getters, matching Go's unsupported
`[]byte` inputs.
`M::GetIntArr` projects a dynamic array from
such a map with Go-compatible numeric and string coercions. `M::PrettyFunc`
also accepts an explicit `X::Any` map and invokes a caller formatter for each
sorted root key/value pair. Use a generated struct mapper or a hand-written
adapter to format records and nullable pointers, and implement Stringer-style
text in that callback; Goose does not introspect Go runtime types.
`M::Keys` and `M::SortedKeys` also accept explicit `X::Any` maps, returning
owned `A::StringList` values plus a success flag. They accept null as empty,
require string keys, collapse duplicate encoded keys, and return bytewise-sorted
unique keys; `Keys` is deterministic where Go's map order is unspecified.
Typed dictionaries also have generic `Keys` and `SortedKeys` overloads that
preserve the key type, matching Go's `SS`, `SX`, `IX`, `II`, and `IB` methods.
Typed string-key results contain borrowed views into dictionary keys, so keep
the source dictionary alive and unchanged while using them; dynamic `X::Any`
map results own their string keys.
`M::Set` inserts or replaces a value in an explicit string-keyed `X::Any` map
and returns success; invalid roots, mixed/non-string keys, and invalid values
are rejected without mutation.

`M::GetMSI`, `GetMSF`, and `GetMSB` project nested maps from `X::Any`; they
return a success flag for the nested map shape and skip incompatible members.
Pass a caller-owned byte backing buffer to the string-keyed projections and
keep it alive while using the returned dictionaries. `GetMSI` accepts signed
integer members and converts string members with `S.ToI`; `GetMSF` accepts
Float64 members, skips preserved Float32 members like Go's `map[string]any`
projection, and converts string members with `S.ToF`. Invalid strings are
retained with value zero, matching Go `SX`. `GetMSB` accepts booleans.
`GetMIB` projects boolean values with integer or decimal-string keys. `GetMSX`
returns a checked nested map (null becomes an empty map), and `GetAX` copies a
nested array to a caller-owned packed `X::AnyArray`; null clears it
successfully, while a missing or incompatible value clears the output and
returns false.
