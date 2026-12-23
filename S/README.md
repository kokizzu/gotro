# S
--
    import "github.com/kokizzu/gotro/S"


## Usage

#### Goose MessagePack builder

`MsgpAppendArrayHeader`, `MsgpAppendMapHeader`, `MsgpAppendNil`,
`MsgpAppendBool`, `MsgpAppendInt`, `MsgpAppendUInt`, `MsgpAppendFloat64`,
`MsgpAppendString`, `MsgpAppendBinary`, and `MsgpAppendExtension` append one
typed MessagePack value to a caller-owned byte buffer. Compose the headers and
values to encode nested arrays and maps, then read them with `MsgpDecodeTree`.
The builder avoids runtime `any` and reflection; the tree borrows payload bytes
from the encoded source.
`MsgpDecodeTree` requires the single encoded value to consume the full input.
The `MsgpAs*Tree` shape helpers match Go's `msgpack.Unmarshal` and read the
first value, ignoring any following bytes.

`JsonAsMapTree` / `JsonAsArrTree` and `MsgpAsMapTree` / `MsgpAsArrTree` match
the root-shape checks of Go's dynamic map and array readers while retaining
nested values in the corresponding tree. JSON and MessagePack `null`/`nil`
remain valid nil-map or nil-slice values. MessagePack trees borrow their source
bytes, so keep the input buffer alive while reading the result.

`JsonAsObjArrTree` and `MsgpAsObjArrTree` validate arrays of generic objects
while retaining nested values in the tree. They allow null arrays and null
elements like Go's `[]map[string]any` decoders. MessagePack string and binary
keys decode as Go strings, nil keys decode as empty strings, and duplicate
keys use the last value, matching Go's string-keyed map decoder.
For JSON objects, `JsonTreeMember` returns the last occurrence of a duplicate
key, like decoding into a Go map; `JsonTreeEach` still visits every member in
source order.
`JsonTreeNumberTokens` returns original number lexemes in source order,
including large integer tokens and decimal spellings that floating-point
conversion would round. Align them with a depth-first tree traversal to read
exact values alongside nodes.

#### Goose replacements for dynamic Go decoders

Go's `JsonAsMap`, `JsonAsArr`, `JsonAsObjArr`, `JsonToMap`, `JsonToArr`,
`JsonToObjArr` and matching `Msgp*` helpers return Go values containing
`any`. Goose uses explicit owned `X::Any` values for decoded JSON and
MessagePack, and keeps the tree APIs for callers that prefer borrowed values:

| Go helper family | Goose equivalent | Difference |
| --- | --- | --- |
| `JsonAsMap` / `JsonToMap` | `X::JsonAsMap` / `X::JsonToMap` (`AnyStringMapFromJson`) or `JsonAsMapTree` | The owned aliases return `X::Any`, map JSON numbers to `Float64`, and preserve a valid `null` root as `AnyNull`; a `To` alias returns an empty map for invalid input. The tree borrows parsed JSON. Generic `X::AnyMapFromJson` retains exact integer values. |
| `JsonAsArr` / `JsonToArr` | `X::JsonAsArr` / `X::JsonToArr` (`AnyDynamicArrayFromJson`) or `JsonAsArrTree` | The owned aliases match Go's `float64` JSON numbers and preserve a valid null root as `AnyNull`; a `To` alias returns an empty array for invalid input. The tree borrows parsed JSON. Packed `X::AnyArrayFromJson` retains its integer-preserving behavior. |
| `JsonAsObjArr` / `JsonToObjArr` | `X::JsonAsObjArr` / `X::JsonToObjArr` (`AnyObjectArrayFromJson`) or `JsonAsObjArrTree` | Both validate object or null elements. `X::Any` owns nested values, returns a null root as `AnyNull`, and converts JSON numbers to `Float64` like Go; a `To` alias returns an empty array for invalid input. The tree borrows parsed JSON. |
| `MsgpAsMap` / `MsgpToMap` | `X::MsgpAsMap` / `X::MsgpToMap` (`AnyStringMapFromMsgp`) or `MsgpAsMapTree` | The owned aliases read the first value, accept nil roots, and preserve Go's string/binary/nil key conversion and last-duplicate-wins lookup; a `To` alias returns an empty map for invalid input. The tree borrows the source bytes. Generic `X::AnyMapFromMsgp` retains heterogeneous keys. |
| `MsgpAsArr` / `MsgpToArr` | `X::MsgpAsArr` / `X::MsgpToArr` (`AnyDynamicArrayFromMsgp`) or `MsgpAsArrTree` | The owned aliases accept nil roots and read the first value; a `To` alias returns an empty array for invalid input. The tree borrows the source bytes. Packed `X::AnyArrayFromMsgp` retains strict full-input validation. |
| `MsgpAsObjArr` / `MsgpToObjArr` | `X::MsgpAsObjArr` / `X::MsgpToObjArr` (`AnyObjectArrayFromMsgp`) or `MsgpAsObjArrTree` | Both accept string, binary, and nil map keys. `AnyMapGetString` / `MsgpTreeMapValue` return the last matching key after Go-compatible key conversion. `X::Any` owns the first MessagePack value and ignores trailing bytes like Go, with the tree validator's 64-level/one-million-node bounds; a `To` alias returns an empty array for invalid input. The tree borrows its source. |

The Goose `X::...As...` aliases return `(X::Any, bool)` so callers can check
malformed input. The `X::...To...` aliases ignore decode errors and return the
same empty-map or empty-array fallback as Go; valid JSON `null` and MessagePack
`nil` remain `AnyNull`. The `X` namespace owns dynamic values and avoids an
import cycle because `X` already imports `S`. Goose tree functions also return
a success flag, so callers should check it before reading the tree.
Goose's strict JSON tree, typed string-array and string-map readers, plus the
JSON5 string-array reader, replace invalid UTF-8 bytes and unpaired `\uXXXX`
surrogate escapes with U+FFFD, matching Go's JSON string decoding; valid
surrogate pairs decode to their corresponding Unicode character.
Typed JSON array readers also accept `null`, and typed MessagePack array readers
accept `nil`, as valid empty results. Typed JSON and MessagePack map readers
accept `null` and `nil` roots as empty dictionaries. Goose returns empty slices,
lists, and dictionaries because its API does not distinguish a nil collection
from an empty one.
The strict JSON integer-array reader rejects fractions, exponents, and values
outside `i64`; float-array and typed float-map readers reject values that
overflow `f64` while preserving finite subnormal values and negative zero.
`JsonTreeAsFloat` also returns false when a number is outside the finite `f64`
range.
The JSON5 `JsonToIntArr` reader also follows `json5b`'s quoted integer
coercion: decimal strings (including leading zeroes) and signed hexadecimal
strings decode to `i64`; invalid or out-of-range strings yield zero entries.
On valid JSON with element-value type or numeric-range errors, checked typed
array decoders return their zero-valued entries and a false status, matching Go;
malformed JSON returns an empty array. The checked string-map decoder preserves
Go's partial fields for valid objects with wrong-typed values, while malformed
syntax returns an empty map and rolls back bytes it appended to caller storage.
Typed JSON string, integer, and float array readers map `null` elements to their
zero values. Typed JSON map readers do the same for string, integer, unsigned
integer, float, and boolean values, matching Go's `encoding/json` behavior.
Typed MessagePack array and map readers also accept nil scalar values and map
them to the corresponding Go zero value. MessagePack integer coercions also use
Go's 64-bit wrapping conversions, including uint64-to-int64 and negative-to-
uint64 values.
String numeric helpers preserve `strconv`'s saturated integer and infinite
float results on overflow; `As*` helpers return the same values with a false
status for range errors. `AsF` also accepts Go's case-insensitive `Inf`,
`Infinity`, and `NaN` spellings.
`ToTitle` uses full Unicode title and lowercase mappings, including multi-rune
expansions and contextual Greek final sigma, from the pinned `x/text/cases`
data used by Go.

#### Goose password and AES compatibility

`SCrypto::EncryptAESMsgpack` and `SCrypto::DecryptAESMsgpack` use the same
legacy AES-CTR, MessagePack, and base62 envelope as Go's deprecated
`EncryptAES` and `DecryptAES`. The Goose byte-oriented encryptor takes an
already-encoded MessagePack value; build it with the `MsgpAppend*` functions.
`SCrypto::EncryptAES` and `SCrypto::DecryptAES` are the Go-named adapters for
explicit `X::Any` values. The existing `EncryptAESAny` and `DecryptAESAny`
names remain available as aliases. The decrypt adapters return tagged `X::Any` values,
including nested maps and arrays, which callers can inspect through the `X`
API. Decoding into a custom Goose record still requires a caller-specific
mapper. This legacy envelope is not authenticated and does not detect
ciphertext changes.

For new Go data, use `EncryptAESGCM` and `DecryptAESGCM`. They use AES-256-GCM
with a random nonce and an authenticated `gcm1:` version prefix. Supply a
securely generated 32-byte key; these functions intentionally reject short,
long, or empty keys and do not treat passwords as encryption keys. The old
AES-CTR helpers remain available to read existing data, but should not be used
to encrypt new secrets. Goose exposes `EncryptAESGCMMsgpack`, `DecryptAESGCMMsgpack`,
and Go-named `EncryptAESGCM`/`DecryptAESGCM` adapters for explicit `X::Any`
values. Existing `EncryptAESGCMAny` and `DecryptAESGCMAny` names remain aliases.
All use a 32-byte key and an OS-generated 12-byte nonce.
The MessagePack helper accepts one already-encoded value; the `Any` helpers
encode/decode the owned dynamic value type.

`HashPassword` matches Go's SHA-256 plus standard base64 output.
`EncryptPassword` uses the same bcrypt default cost as Go. `CheckPassword`
returns `bool` in Goose; Go returns the underlying bcrypt error. Both expose
`CheckPasswordStatus` to distinguish `Valid`, `Mismatch`, and `InvalidHash`.
`RandomPassword` uses OS entropy and rejection sampling for uniform character
selection in both Go and Goose. Its results are not sequence-compatible with
the older PRNG-based Go implementation.

```go
const MaxStrLenCB63 = 11
```

```go
const WebBR = "\n<br/>"
```

```go
var ModCB63 []uint64
```

#### func  AsF

```go
func AsF(str string) (float64, bool)
```
AsF convert to float64 with check

    S.AsF(`1234.5`) // 1234.5, true
    S.AsF(`1abc`) // 0.0, false

#### func  AsI

```go
func AsI(str string) (int64, bool)
```
AsI convert to int64 with check

    S.AsI(`1234`) // 1234, true
    S.AsI(`1abc`) // 0, false

#### func  AsU

```go
func AsU(str string) (uint, bool)
```
AsU convert to uint with check

    S.AsU(`1234`) // 1234, true
    S.AsU(`1abc`) // 0, false

#### func  AsUint64

```go
func AsUint64(str string) (uint64, bool)
```
AsUint64 parses a base-10 unsigned integer across the full uint64 range.

    S.AsUint64(`18446744073709551615`) // 18446744073709551615, true
    S.AsUint64(`18446744073709551616`) // 18446744073709551615, false

#### func  BT

```go
func BT(str string) string
```
BT add backtick quote in the beginning and the end of string, without escaping.

    S.Q(`coba`) // "`coba`"
    S.Q(`123`)  // "`123`"

#### func  CamelCase

```go
func CamelCase(s string) string
```
CamelCase convert to camelCase

#### func  CharAt

```go
func CharAt(str string, index int) string
```
CharAt get character at specific index, utf-8 safe

    S.CharAt(`Halo 世界`, 5) // `世` // utf-8 example, if characters not shown, it's probably your font/editor/plugin
    S.CharAt(`Halo`, 3) // `o`

#### func  CheckPassword

```go
func CheckPassword(hash string, rawPassword string) error
```
CheckPassword check encrypted password

#### func  CheckPasswordStatus

```go
func CheckPasswordStatus(hash string, rawPassword string) PasswordCheckStatus
```

Returns `PasswordCheckValid`, `PasswordCheckMismatch`, or
`PasswordCheckInvalidHash`. Use `CheckPassword` when the underlying bcrypt
error is needed.

#### func  Coalesce

```go
func Coalesce(strs ...string) string
```
Coalesce coalesce, return first non-empty string

    S.Coalesce(`1`,`2`) // `1`
    S.Coalesce(``,`2`) // `2`
    S.Coalesce(``,``,`3`) // `3`

#### func  ConcatIfNotEmpty

```go
func ConcatIfNotEmpty(str, sep string) string
```
ConcatIfNotEmpty concat if not empty with additional separator

#### func  Contains

```go
func Contains(str, substr string) bool
```
Contains check whether the input string (first arg) contains a certain sub
string (second arg) or not.

    S.Contains(`komputer`,`om`)) // bool(true)
    S.Contains(`komputer`,`opu`)) // bool(false)

#### func  Count

```go
func Count(str, substr string) int
```
Count count how many specific character (first arg) that the string (second arg)
contains

    S.Count(`komputeer`,`e`))// output int(2)

#### func  DecodeCB63

```go
func DecodeCB63(str string) (int64, bool)
```
DecodeCB63 convert custom base-63 encoding to int64

    S.DecodeCB63(`--0`) // 1, true
    S.DecodeCB64(`(*&#$`) // 0, false

#### func  DecodeCB63Int64

```go
func DecodeCB63Int64(str string) (int64, bool)
```
DecodeCB63Int64 is the signed-int64 convenience form of DecodeCB63.
Values above MaxInt64 preserve Go's two's-complement conversion behavior.

#### func  EncodeCB63

```go
func EncodeCB63(id int64, min_len int) string
```
EncodeCB63 convert integer to custom base-63 encoding that lexicographically
correct, positive integer only

    0       -
    1..10   0..9
    11..36  A..Z
    37      _
    38..63  a..z
    S.EncodeCB63(11,1) // `A`
    S.EncodeCB63(1,3) // `--0`

#### func  EncodeCB63Int64

```go
func EncodeCB63Int64(id int64, min_len int64) string
```
EncodeCB63Int64 is the signed-int64 convenience form of EncodeCB63.
Negative values encode as zero.

#### func  EncryptPassword

```go
func EncryptPassword(s string) string
```
EncryptPassword hash password (with salt)

#### func  EndsWith

```go
func EndsWith(str, suffix string) bool
```
EndsWith check whether the input string (first arg) ends with a certain
character (second arg) or not.

    S.EndsWith(`adakah`,`ah`)) // bool(true)
    S.EndsWith(`adakah`,`aka`)) // bool(false)

#### func  Equals

```go
func Equals(strFirst, strSecond string) bool
```
Equals compare two input string (first arg) equal with another input string
(second arg).

    S.Equals(`komputer`,`komputer`)) // bool(true)
    S.Equals(`komputer`,`Komputer`)) // bool(false)

#### func  EqualsIgnoreCase

```go
func EqualsIgnoreCase(strFirst, strSecond string) bool
```
EqualsIgnoreCase compare two input string (first arg) equal with ignoring case
another input string (second arg).
It lowercases each input with `ToLower` and compares the results, matching this
package's established behavior. This differs from Unicode simple folding for
some characters, such as Greek final sigma and long s.

    S.EqualsIgnoreCase(`komputer`,`komputer`)) // bool(true)
    S.EqualsIgnoreCase(`komputer`,`Komputer`)) // bool(true)

#### func EqualsSimpleFold

```go
func EqualsSimpleFold(strFirst, strSecond string) bool
```
EqualsSimpleFold compares strings using Unicode simple case folding, matching
Go's `strings.EqualFold`. It does not expand one character into multiple
characters, so `ß` and `ss` remain different.

    S.EqualsSimpleFold(`Σ`,`ς`) // bool(true)
    S.EqualsSimpleFold(`K`,`k`) // bool(true)

#### func  FirstIsLower

```go
func FirstIsLower(s string) bool
```
FirstIsLower check first character is lowercase

#### func  HashPassword

```go
func HashPassword(pass string) string
```
HashPassword hash password with sha256 (without salt)

#### func  If

```go
func If(b bool, yes string) string
```
If simplified ternary operator (bool ? val : 0), returns second argument, if the
condition (first arg) is true, returns empty string if not

    S.If(true,`a`) // `a`
    S.If(false,`a`) // ``

#### func  IfElse

```go
func IfElse(b bool, yes, no string) string
```
IfElse ternary operator (bool ? val1 : val2), returns second argument if the
condition (first arg) is true, third argument if not

    S.IfElse(true,`a`,`b`) // `a`
    S.IfElse(false,`a`,`b`) // `b`

#### func  IfEmpty

```go
func IfEmpty(str1, str2 string) string
```
IfEmpty coalesce, return first non-empty string

    S.IfEmpty(``,`2`) // `2`
    S.IfEmpty(`1`,`2`) // `1`

#### func  IndexOf

```go
func IndexOf(str, sub string) int
```
IndexOf get first index of S.IndexOf(`abcdcd`,`c) // 2, -1 if not exists

#### func  JsonAsArr

```go
func JsonAsArr(str string) (res []any, ok bool)
```
JsonAsArr convert JSON object to []any with check

    jsonStr := `[1,2,['test'],'a']`
    arr, ok := S.JsonAsArr(jsonStr)

#### func  JsonAsFloatArr

```go
func JsonAsFloatArr(str string) (res []float64, ok bool)
```
JsonAsFloatArr convert JSON object to []float64 with check

    jsonStr := `[1,2,3]`
    arr, ok := S.JsonAsFloatArr(jsonStr)

#### func  JsonAsIntArr

```go
func JsonAsIntArr(str string) (res []int64, ok bool)
```
JsonAsIntArr convert JSON object to []int64 with check

    jsonStr := `[1,2,3]`
    arr, ok := S.JsonAsIntArr(jsonStr)

#### func  JsonAsMap

```go
func JsonAsMap(str string) (res map[string]any, ok bool)
```
JsonAsMap convert JSON object to map[string]any with check

    jsonStr := `{"test":123,"bla":[1,2,3,4]}`
    map1, ok := S.JsonAsMap(jsonStr)

#### func  JsonAsStrArr

```go
func JsonAsStrArr(str string) (res []string, ok bool)
```
JsonAsStrArr convert JSON object to []string with check

    jsonStr := `["a","b","c"]`
    arr, ok := S.JsonAsStrArr(jsonStr)

#### func  JsonToArr

```go
func JsonToArr(str string) (res []any)
```
JsonToArr convert JSON object to []any, silently print and return empty
slice of interface if failed

    jsonStr := `[1,2,['test'],'a']`
    arr := S.JsonToArr(jsonStr)

#### func  JsonToIntArr

```go
func JsonToIntArr(str string) (res []int64)
```
JsonToIntArr convert JSON object to []int64, silently print and return empty
slice of interface if failed

    jsonStr := `[1,2,['test'],'a']`
    arr := S.JsonToArr(jsonStr)

#### func  JsonToMap

```go
func JsonToMap(str string) (res map[string]any)
```
JsonToMap convert JSON object to map[string]any, silently print and
return empty map if failed

    jsonStr := `{"test":123,"bla":[1,2,3,4]}`
    map1 := S.JsonToMap(jsonStr)

#### func  JsonToObjArr

```go
func JsonToObjArr(str string) (res []map[string]any)
```
JsonToObjArr convert JSON object to []map[string]any, silently print and
return empty slice of interface if failed

    jsonStr := `[{"x":"foo"},{"y":"bar"}]`
    arr := S.JsonToObjArr(jsonStr)

#### func  JsonToStrArr

```go
func JsonToStrArr(str string) (res []string)
```
JsonToStrArr convert JSON object to []string, silently print and return empty
slice of interface if failed

    jsonStr := `["123","456",789]`
    arr := S.JsonToStrArr(jsonStr)

#### func  JsonToStrStrMap

```go
func JsonToStrStrMap(str string) (res map[string]string)
```
JsonToStrStrMap convert JSON object to map[string]string, silently print and
return empty map if failed

    jsonStr := `{"test":123,"bla":[1,2,3,4]}`
    map1 := S.JsonToMap(jsonStr)

#### func  LastIndexOf

```go
func LastIndexOf(str, sub string) int
```
LastIndexOf get last index of

    S.LastIndexOf(`abcdcd`,`c`) // 4, -1 if not exists

#### func  Left

```go
func Left(str string, n int) string
```
Left substring at most n characters

#### func  LeftN

```go
func LeftN(str string, n int) string
```
LeftN substring at most n characters

#### func  LeftOf

```go
func LeftOf(str, substr string) string
```
LeftOf substring before first `substr`

#### func  LeftOfLast

```go
func LeftOfLast(str, substr string) string
```
LeftOfLast substring before last `substr`

#### func  LowerFirst

```go
func LowerFirst(s string) string
```
LowerFirst convert to lower only first char

#### func  MergeMailContactEmails

```go
func MergeMailContactEmails(each_name, str_emails string) []string
```
MergeMailContactEmails return formatted array of mail contact <usr@email>

#### func  Mid

```go
func Mid(str string, left int, length int) string
```
Mid substring at set left right n characters

#### func  PadLeft

```go
func PadLeft(s string, padStr string, lenStr int) string
```
PadLeft append padStr to left until length is lenStr

#### func  PadRight

```go
func PadRight(s string, padStr string, lenStr int) string
```
PadRight append padStr to right until length is lenStr

#### func  PascalCase

```go
func PascalCase(s string) string
```
PascalCase convert to PascalCase source: https://github.com/iancoleman/strcase

#### func  Q

```go
func Q(str string) string
```
Q add single quote in the beginning and the end of string, without escaping.

    S.Q(`coba`) // `'coba'`
    S.Q(`123`)  // `'123'`

#### func  QQ

```go
func QQ(str string) string
```
QQ add double quote in the beginning and the end of string, without escaping.

    S.Q(`coba`) // `"coba"`
    S.Q(`123`)  // `"123"`

#### func  RandomCB63

```go
func RandomCB63(len int64) string
```
RandomCB63 returns at least one CB63 chunk; positive `len` gives `len` chunks.
Each chunk is `MaxStrLenCB63` bytes.

#### type CB63Generator

```go
type CB63Generator struct{}
```
CB63Generator stores caller-owned monotonic suffix state. Serialize access to
one generator when calling `RandomCB63WithGenerator`.

#### func InitCB63Generator

```go
func InitCB63Generator(generator *CB63Generator, initialCounter ...int64)
```
InitCB63Generator seeds from the nanosecond clock, or uses one optional
non-negative explicit counter for deterministic sequences.

#### func RandomCB63WithGenerator

```go
func RandomCB63WithGenerator(generator *CB63Generator, count int64) string
```
RandomCB63WithGenerator matches `RandomCB63` chunk and suffix behavior using
caller-owned state. A nil generator falls back to `RandomCB63`.

#### func  RandomPassword

```go
func RandomPassword(strlen int64) string
```
RandomPassword create a random password

#### func  RemoveCharAt

```go
func RemoveCharAt(str string, index int) string
```
RemoveCharAt remove character at specific index, utf-8 safe

    S.RemoveCharAt(`Halo 世界`, 5) // `Halo 界` --> utf-8 example, if characters not shown, it's probably your font/editor/plugin
    S.RemoveCharAt(`Halo`, 3) // `Hal`

#### func  RemoveLastN

```go
func RemoveLastN(str string, n int) string
```
RemoveLastN remove last n character, not UTF-8 friendly

#### func  Repeat

```go
func Repeat(str string, count int) string
```
repeat string

#### func  Replace

```go
func Replace(haystack, needle, gold string) string
```
Replace replace all substring with another substring

    S.Replace(`bisa`,`is`,`us`) // `busa`

#### func  Right

```go
func Right(str string, n int) string
```
Right substring at right most n characters

#### func  RightOf

```go
func RightOf(str, substr string) string
```
RightOf substring after first `substr`

#### func  RightOfLast

```go
func RightOfLast(str, substr string) string
```
RightOfLast substring after last `substr`

#### func  SnakeCase

```go
func SnakeCase(s string) string
```
SnakeCase convert to snake case source: https://github.com/iancoleman/strcase

#### func  Split

```go
func Split(str, sep string) []string
```
Split split a string (first arg) by characters (second arg) into array of
strings (output).

    S.Split(`biiiissssa`,func(ch rune) bool { return ch == `i` }) // output []string{"b", "", "", "", "ssssa"}

#### func  SplitFunc

```go
func SplitFunc(str string, fun func(rune) bool) []string
```
SplitFunc split a string (first arg) based on a function

#### func  SplitN

```go
func SplitN(str string, n int) []string
```
SplitN split to substrings with maximum n characters

#### func  StartsWith

```go
func StartsWith(str, prefix string) bool
```
StartsWith check whether the input string (first arg) starts with a certain
character (second arg) or not.

    S.StartsWith(`adakah`,`ad`) // bool(true)
    S.StartsWith(`adakah`,`bad`) // bool(false)

#### func  ToF

```go
func ToF(str string) float64
```
ToF convert string to float64, returns 0 and silently print error if not valid

    S.ToF(`1234.5`) // 1234.5
    S.ToF(`1a`) // 0.0

#### func  ToI

```go
func ToI(str string) int64
```
ToI convert string to int64, returns 0 and silently print error if not valid

    S.ToI(`1234`) // 1234
    S.ToI(`1a`) // 0

#### func  ToInt

```go
func ToInt(str string) int
```
ToInt convert string to int, returns 0 and silently print error if not valid

    S.ToInt(`1234`) // 1234
    S.ToInt(`1a`) // 0

#### func  ToLower

```go
func ToLower(str string) string
```
ToLower change the characters in string to lowercase

    S.ToLower(`BIsa`) // "bisa"

#### func  ToTitle

```go
func ToTitle(str string) string
```
ToTitle Change first letter for every word to uppercase

    S.ToTitle(`Disa dasi`)) // output "Disa Dasi"

#### func  ToU

```go
func ToU(str string) uint64
```
ToU convert string to uint64, returns 0 and silently print error if not valid

    S.ToU(`1234`) // 1234
    S.ToU(`1a`) // 0

#### func  ToUpper

```go
func ToUpper(str string) string
```
ToUpper change the characters in string to uppercase S.ToUpper(`bisa`) // "BISA"

#### func  Trim

```go
func Trim(str string) string
```
Trim erase spaces from left and right

    S.Trim(` withtrim:  `) // `withtrim:`

#### func  TrimChars

```go
func TrimChars(str, chars string) string
```
TrimChars remove chars from beginning and end

    S.TrimChars(`aoaaffoa`,`ao`) // `ff`

#### func  UZ

```go
func UZ(str string) string
```
UZ replace <, >, and & back, quot and apos to alternative utf8

#### func  UZRAW

```go
func UZRAW(str string) string
```
UZRAW replace <, >, and & back, quot and apos to real html

#### func  UpperFirst

```go
func UpperFirst(s string) string
```
UpperFirst convert to lower only first char

#### func  ValidateEmail

```go
func ValidateEmail(str string) string
```
ValidateEmail return empty string if str is not a valid email

#### func  ValidateFilename

```go
func ValidateFilename(str string) string
```
ValidateFilename validate file name

#### func  ValidateMailContact

```go
func ValidateMailContact(str string) string
```
ValidateMailContact return valid version of mail contact (part before
<usr@email>)

#### func  ValidatePhone

```go
func ValidatePhone(str string) string
```
ValidatePhone remove invalid characters of a phone number

#### func  XSS

```go
func XSS(str string) string
```
XSS replace <, >, ', ", % but without giving single quote

#### func  XXH3

```go
func XXH3(s string) uint64
```
XXH3 fastest 64-bit hash function
https://github.com/jacobmarble/go-checksum-benchmark
https://github.com/Cyan4973/xxHash

#### func  Z

```go
func Z(str string) string
```
Z trim, replace <, >, ', " and gives single quote

    S.Z(`<>'"`) // `&lt;&gt;&apos;&quot;

#### func  ZB

```go
func ZB(b bool) string
```
ZB give ' to boolean value

    S.ZB(true)  // `'true'`
    S.ZB(false) // `'false'`

#### func  ZI

```go
func ZI(num int64) string
```
ZI give ' to int64 value

    S.ZI(23)) // '23'
    S.ZI(03)) // '3'

#### func  ZJ

```go
func ZJ(str string) string
```
ZJ single quote a json string

    hai := `{'test':123,"bla":[1,2,3,4]}`
    S.ZJ(hai) // "{'test':123,\"bla\":[1,2,3,4]}"

#### func  ZJJ

```go
func ZJJ(str string) string
```
ZJJ double quote a json string

    hai := `{'test':123,"bla":[1,2,3,4]}`
    S.ZJJ(hai) // "{'test':123,\"bla\":[1,2,3,4]}"

#### func  ZJLIKE

```go
func ZJLIKE(str string) string
```
ZJLIKE ZLIKE but for json (not replacing double quote)

#### func  ZLIKE

```go
func ZLIKE(str string) string
```
ZLIKE replace <, >, ', ", % and gives single quote and %

    S.ZLIKE(`coba<`))  // output '%coba&lt;%'
    S.ZLIKE(`"coba"`)) // output '%&quot;coba&quot;%'

#### func  ZS

```go
func ZS(str string) string
```
ZS replace <, >, ', " and gives single quote (without trimming)

    S.Z(`<>'"`) // `&lt;&gt;&apos;&quot;

#### func  ZT

```go
func ZT(strs ...string) string
```
ZT trace function, location of the caller code, replacement for ZC

#### func  ZT2

```go
func ZT2() string
```
ZT2 trace function, location of 2nd level caller, parameterless, with newline

#### func  ZU

```go
func ZU(num uint64) string
```
ZU give ' to uint value

    S.ZI(23)) // '23'
    S.ZI(03)) // '3'

#### func  ZZ

```go
func ZZ(str string) string
```
ZZ replace ` and give double quote (for table names)

    S.ZZ(`coba"`) // `"coba&quot;"`
