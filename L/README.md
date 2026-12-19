# L
--
    import "github.com/kokizzu/gotro/L"


## Usage

```go
const WebBR = "\n<br/>"
```

```go
var BgRed, BgGreen (func(format string, a ...any) string)
```

```go
var CPU_PERCENT, RAM_PERCENT float64
```

```go
var CPU_STAT2, CPU_STAT4, CPU_STAT5, LAST_STAT7 int64
```

```go
var DEBUG bool
```

```go
var FILE_PATH string
```

```go
var GO_PATH string
```

```go
var GO_ROOT string
```

```go
var IsError = DefaultIsError
```
IsError print error

```go
var LAST_CPU_CALL, LAST_RAM_CALL int64
```

```go
var LOG *logging.Logger
```

```go
var NUM_CPU float64
```

```go
var TIMETRACK_MIN_DURATION float64
```

#### func  CheckIf

```go
func CheckIf(isErr bool, msg string, args ...any) bool
```
CheckIf print error

#### func  CreateDir

```go
func CreateDir(path string) bool
```
CreateDir create directory recursively

#### func  CreateFile

```go
func CreateFile(path string, content string) bool
```
CreateFile create file with specific content

#### func  DefaultIsError

```go
func DefaultIsError(err error, msg string, args ...any) bool
```
DefaultIsError function that prints error with stacktrace

#### func  Describe

```go
func Describe(args ...any)
```
Describe pretty print any variable

#### func  FileEmpty

```go
func FileEmpty(name string) bool
```
FileEmpty reports true for missing or unreadable paths and zero-size files;
directories return false.

#### func  FileExists

```go
func FileExists(name string) bool
```
FileExists check file exists

#### func  LogTrack

```go
func LogTrack(start time.Time, name string) float64
```
LogTrack return elapsed time in ms, show 3nd level, returns in ms

#### func  LogTrackWithMinimum

```go
func LogTrackWithMinimum(start time.Time, name string, minimumMs float64) float64
```
LogTrackWithMinimum returns elapsed milliseconds and logs when they meet the
per-call minimum.

#### func  Panic

```go
func Panic(msg string, args ...any)
```
PanicIf print error message and exit program

#### func  PanicIf

```go
func PanicIf(err error, msg string, args ...any)
```
PanicIf print error message and exit program

#### func  ParentDescribe

```go
func ParentDescribe(args ...any)
```
ParentDescribe describe anything

#### func  PercentCPU

```go
func PercentCPU() float64
```
PercentCPU get CPU usage percentage

    L.PercentCPU()

#### func  PercentCPUFromStat

```go
func PercentCPUFromStat(meter *CpuMeter, stat string) float64
```
PercentCPUFromStat computes busy CPU percentage from an aggregate `/proc/stat` snapshot.

#### func  PercentCPUWithMeter

```go
func PercentCPUWithMeter(meter *CpuMeter) float64
```
PercentCPUWithMeter samples `/proc/stat` with caller-owned one-second cache state.

#### func  PercentRAM

```go
func PercentRAM() float64
```
PercentRAM get RAM usage percentage

    L.PercentRAM()

#### func  PercentRAMCached

```go
func PercentRAMCached(meter *RamMeter) float64
```
PercentRAMCached samples `/proc/meminfo` with caller-owned one-second cache state.

#### func  PercentRAMFromMemInfo

```go
func PercentRAMFromMemInfo(meminfo string) float64
```
PercentRAMFromMemInfo parses `MemTotal` and `MemAvailable` from a snapshot.

#### func  PercentRAMFromMemInfoCached

```go
func PercentRAMFromMemInfoCached(meter *RamMeter, nowSecond int64, meminfo string) float64
```
PercentRAMFromMemInfoCached applies deterministic cache state to a snapshot.

#### func  PipeRunCmd

```go
func PipeRunCmd(cmd string, args ...string) error
```
PipeRunCmd run cmd and pipe to stdout

#### func  PipeRunCmdWithOptions

```go
func PipeRunCmdWithOptions(cmd string, args []string, options CommandOptions) CommandResult
```
PipeRunCmdWithOptions streams child stdout/stderr and returns process status.

#### func  Print

```go
func Print(any ...any)
```
Print replacement for fmt.Println, gives line number

#### func  PrintParent

```go
func PrintParent(any ...any)
```
PrintParent print but show grandparent caller function

#### func  ReadFile

```go
func ReadFile(path string) string
```
ReadFile read file content as string

#### func  ReadFileLines

```go
func ReadFileLines(path string, eachLineFunc func(line string) (exitEarly bool)) (ok bool)
```
ReadFileLines read file content line by line
Each callback receives its trailing newline when present; a final unterminated
line is delivered too. Returns true at EOF or when the callback stops early,
and false if opening or reading the file fails.

#### func  RunCmd

```go
func RunCmd(cmd string, args ...string) (output []byte)
```
RunCmd execute command and return output

#### func  RunCmdWithOptions

```go
func RunCmdWithOptions(cmd string, args []string, options CommandOptions) CommandResult
```
RunCmdWithOptions captures combined output with optional timeout, directory, and environment.

#### func  StackTrace

```go
func StackTrace(start int) string
```
StackTrace get a stacktrace as string

    L.StackTrace(0) // until current function
    L.StackTrace(1) // until function that call this function

#### func  TimeTrack

```go
func TimeTrack(start time.Time, name string) float64
```
TimeTrack return elapsed time in ms, show 1st level, returns in ms

#### func  TimeTrackWithMinimum

```go
func TimeTrackWithMinimum(start time.Time, name string, minimumMs float64) float64
```
TimeTrackWithMinimum returns elapsed milliseconds and logs when they meet the
per-call minimum.

#### func  Trace

```go
func Trace()
```
Trace trace a function call

#### type CpuMeter

```go
type CpuMeter struct{}
```
Caller-owned, zero-value-ready CPU baseline and one-second sample cache.

#### type RamMeter

```go
type RamMeter struct{}
```
Caller-owned, zero-value-ready memory one-second sample cache.

#### type CommandOptions

```go
type CommandOptions struct {
    Timeout time.Duration
    Dir     string
    Env     []string
}
```
`Timeout` uses Go's `time.Duration`; positive values enable a deadline. `Dir`
sets the working directory. `Env` entries override matching inherited variables.

#### type CommandResult

```go
type CommandResult struct {
    Status CommandStatus
    Code   int
    Output []byte
    Err    error
}
```

#### type CommandStatus

```go
type CommandStatus string
```

The `CommandEnded`, `CommandNotStarted`, and `CommandStopped` values distinguish
normal exit, launch failure, and a stopped process. `Code` is the exit code, or
`-1` when the process did not start or was terminated by a signal.

#### type CallInfo

```go
type CallInfo struct {
	PackageName string
	FileName    string
	FuncName    string
	Line        int
}
```


#### func  CallerChain

```go
func CallerChain(skipFrom, skipUntil int) (res []CallInfo)
```
CallerChain return caller chain until specific skipFrom 1 to 2 will return from
parent caller until grandparent

#### func  CallerInfo

```go
func CallerInfo(skip ...int) (caller *CallInfo)
```
CallerInfo return caller info default skip is 1, equal to parent caller

#### func (*CallInfo) String

```go
func (c *CallInfo) String() string
```

## Goose call-site support

Goose `L::CallSite()` captures the call expression's source filename and line;
`CallSiteString` formats it, and `FormatCallSiteMessage` adds a message. Goose
`Print`, `Describe`, `IsError`, `DefaultIsError`, `CheckIf`, `Panic`, `PanicIf`,
`TimeTrack`, and `LogTrack` include the direct call-site location. The
`DefaultIsError` helper uses an explicit boolean in place of Go's `error`,
delegates to `IsError`, and reports the call-site message when true; Goose does
not print an error value or capture a runtime stack trace for this helper.
`PrintParent` and
`ParentDescribe` use their direct call site by default; pass a file and line
explicitly when the parent location is known. These text helpers do not support
Go's variadic `any` formatting. Goose does not expose a runtime stack walk, so
the Go `StackTrace`, `CallerChain`, package name, and function name fields are
not available in this port. `L::Trace(enabled)` uses an explicit flag instead of
Go's package-global `DEBUG` and prints the call-site file and line. Goose's
`TimeTrack` and `LogTrack` retain the 100 ms default; use
`TimeTrackWithMinimum` or `LogTrackWithMinimum` to select a per-call threshold
in milliseconds. Go now exposes the same two per-call helpers; they do not
modify Go's existing `TIMETRACK_MIN_DURATION` package setting. Goose uses
caller-owned `CpuMeter` and `RamMeter` values; Go now provides
`PercentCPUWithMeter`, `PercentRAMCached`, and matching snapshot parsers/cache
helpers. Existing no-argument Go `PercentCPU()` and `PercentRAM()` functions
remain available and retain their package-global one-second result cache.
Both now use the same aggregate CPU delta math and named `MemTotal` /
`MemAvailable` parsing as Goose; the legacy exported CPU counter variables are
still updated as snapshots.

## Goose logger module

The `L/log` Goose module provides caller-owned logging configuration. Create a
`Logger` with a minimum `Level`, then call `ShouldLog`, `FormatRecord`, or `Log`.
`FormatRecord` and `Log` accept a MessagePack-backed `X::Any` array so callers
can log scalar or nested JSON-compatible values explicitly; each value is
rendered as JSON on its own line. Records include the direct Goose call-site by
default, and `NewLogger(level, false)` omits it. Records also include a local
timestamp with millisecond precision by default; pass `false` as the third
`NewLogger` argument to disable it. `Log` writes to stderr and returns false for
filtered records or invalid argument arrays.

Pass `true` as the fourth `NewLogger` argument to enable Go-compatible ANSI
level colors. `DEBUG`, `NOTICE`, `WARNING`, `ERROR`, and `CRITICAL` use cyan,
green, yellow, red, and magenta; `INFO` has no level color. Colors are disabled
by default.

This is a portable caller-owned logger, not a clone of Go's package-global
`go-logging` setup: it does not provide configurable backends, runtime function
names, or variadic arbitrary-Go-value formatting.
