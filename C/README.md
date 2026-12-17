# C
--
    import "github.com/kokizzu/gotro/C"


## Usage

Each classifier accepts either a byte or a rune in Go; the Goose versions
accept `u8` bytes or `i32` code points.

#### func  IsAlpha

```go
func IsAlpha[T charOrRune](ch T) bool
```
IsAlpha check whether the character is a letter or not

    C.IsAlpha('a') // true
    C.IsAlpha('Z') // true

#### func  IsDigit

```go
func IsDigit[T charOrRune](ch T) bool
```
IsDigit check whether the character is a digit or not

    C.IsDigit('9') // true

#### func  IsIdent

```go
func IsIdent[T charOrRune](ch T) bool
```
IsIdent check whether the character is a valid identifier suffix alphanumeric
(letter/underscore/numeral)

    C.IsIdent('9')

#### func  IsIdentStart

```go
func IsIdentStart[T charOrRune](ch T) bool
```
IsIdentStart check whether the character is a valid identifier prefix
(letter/underscore)

    C.IsIdentStart('-') // false
    C.IsIdentStart('_') // true

#### func  IsValidFilename

```go
func IsValidFilename[T charOrRune](ch T) bool
```
IsValidFilename check whether the character is a safe file-name characters
(alphanumeric/comma/full-stop/dash)

    C.IsValidFilename(' ') // output bool(true)
