# X
--
    import "github.com/kokizzu/gotro/X"


## Usage

#### func  ArrToIntArr

```go
func ArrToIntArr(any_arr []any) []int64
```
ArrToIntArr Convert array of any data type to array of int64

    var m4 []any
    m4 = []any{1}     // // tipe array
    L.ParentDescribe(X.ArrToIntArr(m4)) // []int64{1}

#### func  ArrToStrArr

```go
func ArrToStrArr(any_arr []any) []string
```
ArrToStrArr convert array of any data type to array of string

    var m4 []any
    m4 = []any{1}     // // tipe array
    L.ParentDescribe(X.ArrToStrArr(m4)) // []string{"1"}

#### func  FromMsgp

```go
func FromMsgp(byt []byte, v any) bool
```
FromMsgp convert Msgpack bytes to anything

ok := X.FromMsgp(`\x81\xa1A\x01`, &struct{ A int }{})

Goose `X::FromMsgp` accepts `X::Any`, scalar booleans, signed/unsigned integer
widths, Float32/64, resizable byte buffers, `X::AnyArray`, `A::MSX`, and native
dictionaries with string, boolean, Float32/Float64, or signed/unsigned integer
keys and scalar or string values plus fixed arrays of those values. Top-level
fixed-array destinations also support any compile-time extent, including nested
fixed arrays.
Narrow integer conversions match Go's MessagePack decoder, including truncating
casts; decoding consumes the first value and ignores trailing bytes. Goose
cannot currently store a resizable typed slice as a native dictionary value;
use `X::AnyMapFromMsgp` for variable-length array values.
Goose has no reflection-based struct destination. A resizable `u8` buffer
accepts both MessagePack string and binary values. MessagePack nil zeros scalar
destinations and clears byte-buffer/array destinations; those slice-like Goose
types cannot distinguish nil from empty, while `A::MSX` and `X::Any` retain
explicit null state. Nil native-map roots clear the Goose dictionary, which
also cannot distinguish nil from empty. For native dictionaries, successful
entries merge into the existing map and duplicate keys keep the last value;
entries decoded before a malformed later pair remain, matching Go's decoder.
Inline resizable byte-buffer results from `ToMsgp` and `AnyToMsgp` can be
decoded directly into another resizable `u8` buffer.
`X::MsgpNestedSlicesFlatLen<T>(source)` reports the required element count for
one nested slice level. After preparing caller-owned storage, pass its fixed
view to `X::FromMsgpNestedSlices(source, rows, backing)`. This replaces `rows`
with fixed-size views into flat `backing` storage without storing resizable
arrays as array elements. The complete root, row shapes, and scalar values are
validated before `rows` is changed; nil inner rows become empty views, and
trailing bytes are ignored. Clear any existing row views before resizing their
backing storage for reuse.
For native dictionaries with typed-slice values, `X::MsgpSliceMapFlatLen<K, T>`
validates and counts the scalar storage required. `X::FromMsgpSliceMap` then
merges decoded entries into a `dictionary<K, const T[:]>`, storing fixed views
into caller-owned backing and advancing a caller-maintained used-element count.
This preserves existing entries and last-duplicate-wins behavior without
putting a resizable array in a dictionary slot. Prepare enough backing before
the call; malformed input or insufficient storage leaves the map and used count
unchanged. Nil maps clear the destination. String keys and slice elements
borrow from the MessagePack input, so keep it alive and unchanged.
Fixed-array decoding preserves existing tail elements when the encoded array
is shorter, rejects an overlong top-level array without changing the
destination, and leaves the destination intact for MessagePack nil.
String keys and values are views into the source buffer, so keep that buffer
alive and unchanged while the dictionary uses them. Like Go, scalar destinations
reset to zero on decode failure; incompatible root types leave existing
byte-buffer and array destinations unchanged. For `A::MSX`, direct `FromMsgp`
converts string, binary, and nil map keys to Go strings and keeps the last
duplicate; lower-level `MSXFromMsgp` remains strict and rejects duplicate or
non-string keys.

#### func  ToAF

```go
func ToAF(x any) []float64
```
ToAF convert to []float64

#### func  ToAX

```go
func ToAX(x any) A.X
```
ToAX convert to []any

Goose exposes `X::ToAX(value: X::Any&, out: X::AnyArray&) -> bool` for the
explicit dynamic representation. It copies a valid MessagePack array into
`out`; null produces an empty array, and invalid or non-array values clear
`out` and return `false`.

#### Goose checked object-array decoding

`X::JsonAsObjArr` and `X::MsgpAsObjArr` are checked aliases for the owned
decoders below. `X::JsonToObjArr` and `X::MsgpToObjArr` return an empty array
when decoding or shape validation fails, matching Go's unchecked `To` helpers;
valid null roots remain `AnyNull`.

`X::AnyObjectArrayFromJson` and `X::AnyObjectArrayFromMsgp` return an owned
`X::Any` plus a validity flag for `[]map[string]any`-shaped inputs. They accept
a null root and null elements, and reject non-object elements. The object-array
JSON decoder converts numbers to `Float64`, matching Go's JSON-to-`any`
behavior; generic `X::AnyFromJson` keeps its integer-preserving contract.
MessagePack `AnyMapGetString` lookups accept string, binary, and nil keys and
return the last matching duplicate. The MessagePack decoder reads the first
value, owns its bytes, and uses the tree validator's 64-level/one-million-node
bounds.
`S::JsonAsObjArrTree` and `S::MsgpAsObjArrTree` remain available when callers
want borrowed tree values instead.

Generated JSON struct mappers use an internal case-insensitive map lookup to
match `encoding/json` and preserve input order. Exact names for sibling fields
can be excluded so one key never populates two case-colliding fields; an
ambiguous folded key follows Go's first resolved field order.
MessagePack-tag mappers keep exact lookup.

#### Goose Go-compatible dynamic-array decoding

`X::JsonAsArr` and `X::MsgpAsArr` are checked-name aliases; `X::JsonToArr` and
`X::MsgpToArr` return an empty array when decoding fails. Null roots remain
`AnyNull` in both forms.

`X::AnyDynamicArrayFromJson` and `X::AnyDynamicArrayFromMsgp` return an owned
`X::Any` array plus a validity flag; null roots are returned as `AnyNull`.
JSON numbers become `Float64`, matching Go's `[]any` JSON decoder. The
MessagePack decoder accepts nil roots and ignores bytes after the first value.
It uses the MessagePack tree's 64-level and one-million-node bounds. The packed
`X::AnyArrayFromJson/Msgp` APIs preserve exact integer values and require the
complete input, and now accept JSON `null` and MessagePack `nil` as a nil packed
array. `A::XSetNull` and `A::XIsNull` expose that state; `A::XClear` resets it to
a non-nil empty array, and pushing an item also makes the array non-nil. The
packed encoder emits `null`/`nil` for that state and `[]`/an empty-array marker
for an empty array. `X::ToAX(AnyNull())` keeps Go's existing empty-result
behavior.

#### Goose checked map decoding

`X::JsonAsMap` and `X::MsgpAsMap` are checked-name aliases; `X::JsonToMap` and
`X::MsgpToMap` return an empty map when decoding fails. Null roots remain
`AnyNull` in both forms.

`X::AnyStringMapFromJson` and `X::AnyStringMapFromMsgp` return an owned map
plus a validity flag, matching Go's `S.JsonAsMap` and `S.MsgpAsMap` input
contracts. JSON numbers use `Float64` and JSON `null` returns `AnyNull`.
MessagePack nil roots are accepted, only the first encoded value is read, and
string, binary, and nil keys use Go-compatible conversion with last-duplicate
lookup. The generic `X::AnyMapFromJson/Msgp` functions retain their prior exact
number, heterogeneous-key, and strict-input behavior.

`X::AnyKind` reports MessagePack Float32 and Float64 values as the same float
kind. `X::AnyIsFloat32` checks whether a value retains the Float32 wire width,
for projections that need to preserve Go's concrete numeric type behavior.

#### func  ToArr

```go
func ToArr(x any) []any
```
ToArr convert any data type to array of any

    var m3 any
    m3 = []any{1}   // tipe array
    L.ParentDescribe(X.ToArr(m3)) // []interface {}{int(1),}

#### func  ToBool

```go
func ToBool(any any) bool
```
ToBool convert any data type to bool

    var m any
    m = `123`
    L.ParentDescribe(X.ToBool(m)) // bool(true)

Goose scalar converters also accept the narrow signed and unsigned integer
types and `float32`, matching Go's `ToBool`, `ToByte`, `ToF`, `ToI`, `ToS`, and
`ToU` conversions. Numeric text uses Go-compatible floating syntax for the
fallback conversions, including hexadecimal floats, digit separators, and
`Inf`/`Infinity`/`NaN`; invalid and range-overflow values use the same zero
fallback as Go.

#### func  ToByte

```go
func ToByte(x any) byte
```
ToByte convert any data type to int8

    var m any
    m = `123`
    L.ParentDescribe(X.ToByte(m)) // byte(123)

#### func  ToF

```go
func ToF(x any) float64
```
ToF Convert any data type to float64

    var m any
    m = `123.5`
    L.ParentDescribe(X.ToF(m)) // float64(123.5)

#### func  ToI

```go
func ToI(x any) int64
```
ToI convert any data type to int64

    var m any
    m = `123`
    L.ParentDescribe(X.ToI(m)) // int64(123)

#### func  ToJson

```go
func ToJson(any any) string
```
ToJson convert to standard json text

Goose provides `X::AnyToJson` for explicit `X::Any` values. It matches Go's
compact JSON key ordering, escaping, binary-to-base64 conversion, and invalid
UTF-8 replacement for supported values; unsupported keys, non-finite floats,
and non-timestamp MessagePack extensions return `valid = false`; the standard
timestamp extension is emitted as an RFC3339 JSON string. `X::AnyFromJson` also
keeps the final value for duplicate object keys and replaces invalid UTF-8 with
U+FFFD, matching Go's JSON decoder. The scalar `X::ToJson(u8[:])` overload uses
the same Go-compatible string escaping, including HTML characters, Unicode
separators, and invalid UTF-8 replacement. It preserves integer tokens in the
signed and unsigned 64-bit ranges, including values above 2^53 that Go's default
interface decoding to `float64` may round; larger integer tokens are rejected.
Scalar Goose overloads also cover signed and unsigned integers through 64 bits,
Float32/Float64, booleans, and strings. They preserve the full `uint64` range
and use Go's shortest Float32 JSON representation. `X::ToJson` overloads also
accept primitive typed slices with Go-compatible JSON array formatting, plus
`A::StringList`; empty slices encode as `[]`. Float64 non-finite values produce
an empty result, while Float32 follows Go's current typed-slice fallback
formatting. Goose cannot distinguish nil slices from empty slices, so use
`X::AnyNull` when JSON `null` is required. Native dictionaries with string,
signed-integer, or unsigned-integer keys accept supported scalar and string
values or nested slices/fixed arrays; compact JSON, JSON5, and pretty JSON keep
Go's array formatting and float widths. Byte slices use an explicit
`X::AnyBinary` value to preserve Go's base64 JSON encoding. Fixed byte arrays
also use an explicit `X::Any` array because their native overload is ambiguous
with a string slice. Integer keys are quoted as JSON and sorted by their
rendered text; non-finite dictionary values leave an empty result, matching
Go's marshal error-return path.
`X::ToJsonPretty` accepts the same scalar types and emits the same text for a
scalar value, matching Go's `json.MarshalIndent` behavior. It also accepts the
same native typed slices, `A::StringList`, and native typed dictionaries, and
emits Go-compatible two-space indentation with lexically sorted rendered keys.
Goose cannot distinguish a nil slice from an empty slice, so use `X::AnyNull`
for JSON `null`. Float32 slices retain Go's current non-finite text output;
Float64 non-finite slices return an empty result. Raw `u8[:]` remains a JSON
string, while `X::AnyBinary` provides base64 JSON for byte data.

#### func  ToJson5

```go
func ToJson5(x any) string
```
ToJson5 convert to json5

Goose provides `X::ToJson5` and `X::AnyToJson5` for explicit `X::Any` values,
checked overloads for `X::AnyArray` and `A::MSX`, and checked native dictionary
overloads with string, signed-integer, or unsigned-integer keys and scalar,
string, or nested slice/fixed-array values. These preserve Go's quoted JSON
fallback and sorted key text;
the `dictionary<i64, bool>` overload retains Go `M.IB`'s bare integer keys, and
`dictionary<const u8[:], i64>` retains Go `M.SI`'s single-quoted keys. A
non-finite float value returns `valid = false`. Arrays and string-keyed dynamic
maps use compact JSON; signed integer keys in `X::Any` maps remain bare and
unsigned keys are quoted. `AnyMapAppend` and `AnyMapAppendInt` preserve positive
signed-key intent with MessagePack's signed integer markers. Direct scalar
`X::ToJson5` overloads accept strings, signed/unsigned integers through 64 bits,
Float32/64, and bool; Float32 widens to Float64 before formatting, matching Go.
Direct typed-slice overloads cover signed and unsigned integers, Float32/64,
bool, and string arrays through `A::StringList`. Non-finite Float64 arrays
return `valid = false`; Float32 arrays preserve Go's existing typed-slice
formatting, including its NaN text behavior. Goose slices cannot distinguish
nil from empty, so empty slices encode as `[]` while Go encodes nil slices as
`null`.
For externally supplied MessagePack, the marker is the only available
signedness information. The original Go static map type and reflection-based
structs are unavailable; mixed or unsupported map keys and MessagePack
extensions return `valid = false`.

#### func  ToJsonPretty

```go
func ToJsonPretty(any any) string
```
ToJsonPretty convert to beautiful json text

    m:= []interface {}{true,`1`,23,`wabcd`}
    L.Print(K.ToJsonPretty(m))
    // [
    //   true,
    //   "1",
    //   23,
    //   "wabcd"
    // ]

Goose also provides `X::ToJsonPretty` as an alias of `X::AnyToJsonPretty` for
explicitly represented `X::Any` values. It sorts object keys by their JSON text
and matches Go's default HTML-safe JSON escaping. Reflection-based struct
conversion is unavailable; invalid UTF-8 bytes are replaced as in Go, while
non-finite floats, unsupported map keys, and MessagePack extensions return
`valid = false`.

#### func  ToMSS

```go
func ToMSS(x any) M.SS
```
ToMSS convert to map[string]string

Goose exposes `X::ToMSS(value: X::Any&, backing: u8[>..]&) ->
dictionary<const u8[:], const u8[:]>, bool`. Null becomes an empty dictionary;
other inputs must be a map whose keys and values are all strings. The caller
keeps `backing` alive while using the returned dictionary because its key and
value slices refer to that storage. Since Goose's dictionary type is statically
string-to-string, there is no runtime cast to `M.SS`.

#### func  ToMSX

```go
func ToMSX(x any) M.SX
```
ToMSX convert to map[string]any

Goose exposes `X::ToMSX(value: X::Any&) -> X::Any, bool`. It accepts null as an
empty map or a valid map with string keys, preserving each explicitly
represented value. Invalid values and non-string keys return `false`.

#### func  ToMsgp

```go
func ToMsgp(v any) (res []byte)
```
ToMsgp convert anything to Msgpack bytes

    msgpStr := X.ToMsgp(struct{ A int }{A: 1})

Goose `X::ToMsgp` accepts strings, booleans, each signed and unsigned integer
width, Float32/64, `X::Any`, `X::AnyArray`, and `A::MSX` directly. Its integer
overloads preserve the same MessagePack markers as Go's values of those static
widths. It also accepts native dictionaries with string, boolean, Float32/64,
and signed/unsigned integer keys and supported scalar/string values or nested
slices/fixed arrays of those values. Array elements retain their static
MessagePack markers. Map entry ordering is not a stable parity contract because
Go maps are unordered. Goose's `u8[:]` overload encodes a string; use
`X::AnyBinary` for Go `[]byte` binary encoding and `X::AnyNull` for a nil typed
slice, since Goose slices do not retain nil versus empty state.

#### func  ToS

```go
func ToS(x any) string
```
ToS convert any data type to string

The Goose `M::GetStr(X::Any&, key)` path formats standard MessagePack timestamp
extensions with the UTC `time.Time.String()` layout used by Go's `SX.GetStr`.
The timestamp value does not retain a Go location name or monotonic reading;
other extension types remain unsupported by the map string getter.

    var m any
    m = `123`
    L.ParentDescribe(X.ToS(m)) // `123`

#### func  ToTime

```go
func ToTime(x any) time.Time
```
ToTime convert any to time

Go `ToTime` accepts RFC3339 timestamps in addition to the legacy date/time
layouts and normalizes RFC3339 offsets to UTC. The Goose port exposes
`X::ToTime(X::Any&) -> X::Timestamp, bool`. Its
nanosecond UTC instant covers null, `YYYY-MM-DD`, `YYYY-MM-DD HH:MM:SS`,
fractional seconds with one through six digits, RFC3339 timestamps with up to
nine fractional digits and numeric UTC offsets, binary forms of the legacy
layouts, and standard MessagePack timestamp extensions. `X::AnyTimestamp`
encodes a `Timestamp` as canonical MessagePack timestamp32, timestamp64, or
timestamp96. JSON, JSON5, and YAML helpers render that extension as a quoted
RFC3339 UTC string; other extension types remain unsupported by those helpers.
Numeric calendar fields in legacy layouts follow Go's `time.Date` normalization.
Unsupported dynamic kinds and malformed values return `false`; Go's location
name and monotonic clock reading are not retained.

#### func  ToU

```go
func ToU(x any) uint64
```
ToU convert any data type to uint

Goose `X::ToU` trims surrounding Unicode whitespace and preserves exact
unsigned integer text. It also accepts decimal/exponent text and rejects bare
negative integer text instead of wrapping it to a large unsigned value.

    var m any
    m = `123`
    L.ParentDescribe(X.ToI(m)) // uint(123)

#### func  ToYaml

```go
func ToYaml(any any) string
```
ToYaml convert to yaml text

Go's `X.ToYaml(any)` also accepts reflected structs. Goose provides
`X::AnyToYaml` for values explicitly represented by `X::Any`: nulls, booleans,
numbers, strings, byte slices, arrays, and maps with boolean, numeric, or string
keys. It sorts map keys by their formatted text like Go's YAML
encoder. Goose has no reflection-based struct conversion here; invalid values,
MessagePack extensions, nil keys, and maps with binary or compound keys return
`valid = false`. The pinned Go YAML encoder panics on a nil interface map key.

`X::ToYaml` also accepts scalar strings, booleans, signed and unsigned integer
widths, and Float32/64 directly, plus native dictionaries with string, boolean,
Float32/64, or signed/unsigned integer keys. Dictionary values can be supported
scalars and strings, or nested slices/fixed arrays of those values; empty arrays
remain `[]` (as do nil Go slices), and non-finite floats use Go-compatible YAML
spellings. Float32 and Float64 array elements use Go's typed-map number
formatting. Native typed slices also serialize directly, including nested slices
and fixed-array views such as `fixed[..]`; empty slices serialize as `[]`.
Dictionary keys use Go-compatible quoting and text order.
Checked overloads for `X::AnyArray`, `A::MSX`, and packed `A::StringList` return
the same YAML text as Go for supported values.
For packed `A::X` and `A::MSX`, nil roots render as `[]`, matching Go's YAML
marshaler; nil map entries in `A::MSX` render as `{}`. JSON and MessagePack
continue to preserve those null states.
Its `u8[:]` overload represents a string; use `X::AnyBinary` with
`X::AnyToYaml` when the value should match Go's `[]byte` YAML sequence behavior.
A fixed `u8[N]` value is ambiguous with a string slice in the native overload;
build an `X::Any` array with `AnyArrayBegin`/`AnyArrayAppend` for a numeric byte
array.
Goose still has no reflection-based struct conversion.
