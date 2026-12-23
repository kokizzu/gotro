package Z

// Z-TemplateEngine library

import (
	"bytes"
	"errors"
	"io"
	"os"
	"path/filepath"
	"time"

	"github.com/kpango/fastime"

	"github.com/kokizzu/gotro/I"
	"github.com/kokizzu/gotro/L"
	"github.com/kokizzu/gotro/M"
	"github.com/kokizzu/gotro/S"
	"github.com/kokizzu/gotro/X"
)

// The Z-Template engine syntax are javascript friendly or similar to ruby's string interpolation:
//  [/* test */]
//  {/* test */}
//  /*! test */
//  #{test}

// To use the library what you need to do is create a TemplateChain, call ParseFile to load a template
// call Render function to render to buffer
// call Reload if you want to rescan from file

type TemplateChain struct {
	Parts       [][]byte
	Keys        []string
	Filename    string
	ModTime     time.Time
	AutoRefresh bool
	PrintDebug  bool
	InMemory    bool
}

func (t TemplateChain) Print() {
	for k, v := range t.Parts {
		L.Print(k, string(v))
	}
}

func (t *TemplateChain) Str(values M.SX) string {
	bs := bytes.Buffer{}
	t.Render(&bs, values)
	return bs.String()
}

func (t *TemplateChain) ByteBuffer(values M.SX) *bytes.Buffer {
	bs := bytes.Buffer{}
	t.Render(&bs, values)
	return &bs
}

// Render write to buffer
func (t *TemplateChain) Render(target io.Writer, values M.SX) {
	if t.AutoRefresh {
		nt, err := t.Reload()
		if err == nil {
			*t = *nt
		}
	}
	notFound := M.SB{}
	used := M.SB{}
	for idx, key := range t.Keys {
		_, _ = target.Write(t.Parts[idx])
		val, ok := values[key]
		if !ok {
			_, _ = target.Write([]byte(key))
			notFound[key] = true
		} else {
			_, _ = target.Write([]byte(X.ToS(val)))
		}
		used[key] = true
	}
	if t.PrintDebug {
		var notUsedArr []string
		for key := range values {
			if !used[key] {
				notUsedArr = append(notUsedArr, key)
			}
		}
		if len(notUsedArr) > 0 {
			L.Print(`Unused template parameter on `+t.Filename, notUsedArr)
		}
		var notFoundArr []string
		for key := range notFound {
			notFoundArr = append(notFoundArr, key)
		}
		if len(notFoundArr) > 0 {
			L.Print(`Template parameter not found on `+t.Filename, notFoundArr)
		}
	}
	_, _ = target.Write(t.Parts[len(t.Parts)-1])
}

// Reload reload from file
func (t *TemplateChain) Reload() (*TemplateChain, error) {
	if t.InMemory {
		return t, nil
	}
	dup := TemplateChain{
		Parts:       [][]byte{},
		Keys:        []string{},
		ModTime:     t.ModTime,
		Filename:    t.Filename,
		AutoRefresh: t.AutoRefresh,
		PrintDebug:  t.PrintDebug,
	}
	// check for changes
	info, err := os.Stat(dup.Filename)
	base := filepath.Base(dup.Filename)
	errinfo := `failed to stat the template: ` + base
	//L.Print(t.Filename, err)
	if L.IsError(err, errinfo, dup.Filename) {
		dup.Parts = [][]byte{[]byte(errinfo)}
		L.Print(dup.Filename)
		return &dup, errors.New(errinfo)
	}
	// when not modified
	modTime := info.ModTime()
	if dup.ModTime.Sub(modTime).Nanoseconds() == 0 && modTime.UnixNano() != 0 {
		return t, nil
	}
	// when modified
	dup.ModTime = modTime
	// read the actual file
	bs, err := os.ReadFile(dup.Filename)
	errinfo = `template not found: ` + base
	if L.IsError(err, errinfo, dup.Filename) {
		dup.Parts = [][]byte{[]byte(errinfo)}
		L.Print(dup.Filename)
		return &dup, errors.New(errinfo)
	}
	dup.ParseTemplate(bs)
	return &dup, nil
}

func (t *TemplateChain) ParseTemplate(bs []byte) {
	// clear parts
	t.Parts = [][]byte{}
	t.Keys = []string{}
	//L.Print(`start parsing`, t.Filename)
	// split into Parts and Keys
	start := 0
	p := 0
	key := ``
	for p < len(bs)-3 {
		end := 0
		ch := bs[p]
		// example: var y = '#{key}'
		// example: var y = '#{ key }'
		if ch == '#' {
			// start with #{
			if ch1 := bs[p+1]; ch1 == '{' {
				for z := p + 2; z < min(len(bs), p+2+maxLen); z += 1 {
					// find the }
					if ec := bs[z]; ec == '}' {
						key = string(bs[p+2 : z])
						end = z + 1
						break
					}
				}
			}
		} else if ch == '/' {
			// start with `/*!`
			// example: var y {
			//   /*! key */
			//   /*!key*/
			// }
			if ch1 := bs[p+1]; ch1 == '*' {
				if ch2 := bs[p+2]; ch2 == '!' {
					for z := p + 3; z < min(len(bs)-1, p+3+maxLen); z += 1 {
						// find the `*/`
						if ec := bs[z]; ec == '*' {
							if ec1 := bs[z+1]; ec1 == '/' {
								key = string(bs[p+3 : z])
								end = z + 2
								break
							}
						}
					}
				}
			}
		} else if ch == '{' {
			// start with {
			// example: var y = {/* key */}
			// example: var y = {/* key */ }
			// example: var y = {/*key*/}
			// example: var y = {/*key*/ }
			ch1 := bs[p+1]
			if ch1 == '/' {
				// start with `{/*`
				if ch2 := bs[p+2]; ch2 == '*' {
					for z := p + 3; z < min(len(bs)-2, p+3+maxLen); z += 1 {
						// find the `*/}`
						if ec := bs[z]; ec == '*' {
							if ec1 := bs[z+1]; ec1 == '/' {
								ec2 := bs[z+2]
								if ec2 == '}' {
									key = string(bs[p+3 : z])
									end = z + 3
									break
								} else if ec2 == ' ' {
									if ec3 := bs[z+3]; ec3 == '}' {
										key = string(bs[p+3 : z])
										end = z + 4
										break
									}
								}
							}
						}
					}
				}
				// example: var y = { /* key */ }
				// example: var y = { /* key */}
				// example: var y = { /*key*/ }
				// example: var y = { /*key*/}
			} else if ch1 == ' ' {
				// start with `{ /*`
				if ch2 := bs[p+2]; ch2 == '/' {
					if ch3 := bs[p+3]; ch3 == '*' {
						for z := p + 4; z < min(len(bs)-3, p+4+maxLen); z += 1 {
							// find the `*/ }`
							if ec := bs[z]; ec == '*' {
								if ec1 := bs[z+1]; ec1 == '/' {
									ec2 := bs[z+2]
									if ec2 == ' ' {
										if ec3 := bs[z+3]; ec3 == '}' {
											key = string(bs[p+4 : z])
											end = z + 4
											break
										}
									} else if ec2 == '}' {
										key = string(bs[p+4 : z])
										end = z + 3
										break
									}
								}
							}
						}
					}
				}
			}
		} else if ch == '[' {
			// start with [
			// example: var y = [/* key */]
			// example: var y = [/* key */ ]
			// example: var y = [/*key*/]
			// example: var y = [/*key*/ ]
			ch1 := bs[p+1]
			if ch1 == '/' {
				// start with `[/*`
				if ch2 := bs[p+2]; ch2 == '*' {
					for z := p + 3; z < min(len(bs)-2, p+3+maxLen); z += 1 {
						// find the `*/]`
						if ec := bs[z]; ec == '*' {
							if ec1 := bs[z+1]; ec1 == '/' {
								ec2 := bs[z+2]
								if ec2 == ']' {
									key = string(bs[p+3 : z])
									end = z + 3
									break
								} else if ec2 == ' ' {
									if ec3 := bs[z+3]; ec3 == ']' {
										key = string(bs[p+3 : z])
										end = z + 4
										break
									}
								}
							}
						}
					}
				}
				// example: var y = [ /* key */ ]
				// example: var y = [ /* key */]
				// example: var y = [ /*key*/ ]
				// example: var y = [ /*key*/]
			} else if ch1 == ' ' {
				// start with `[ /*`
				if ch2 := bs[p+2]; ch2 == '/' {
					if ch3 := bs[p+3]; ch3 == '*' {
						for z := p + 4; z < min(len(bs)-3, p+4+maxLen); z += 1 {
							// find the `*/ ]`
							if ec := bs[z]; ec == '*' {
								if ec1 := bs[z+1]; ec1 == '/' {
									ec2 := bs[z+2]
									if ec2 == ' ' {
										if ec3 := bs[z+3]; ec3 == ']' {
											key = string(bs[p+4 : z])
											end = z + 4
											break
										}
									} else if ec2 == ']' {
										key = string(bs[p+4 : z])
										end = z + 3
										break
									}
								}
							}
						}
					}
				}
			}
		}
		if end > 0 {
			//L.Print(`part`, string(bs[start:p]))
			//L.Print(`key`, string(key))
			t.Parts = append(t.Parts, bs[start:p])
			// trim whitespace before and after key
			t.Keys = append(t.Keys, S.Trim(key))
			start = end
			p = end
		} else {
			p += 1
		}
	}
	if len(t.Parts) == 0 {
		//L.Print(`part (all) not shown`, len(bs[:]))
		t.Parts = append(t.Parts, bs[:])
	} else {
		//L.Print(`part`, string(bs[start:]))
		t.Parts = append(t.Parts, bs[start:])
	}
	//L.Print(`end parsing`, t.Filename, len(t.Parts), len(t.Keys), info.Size())
}

const maxLen = 32

func min(i int, i2 int) int {
	if i < i2 {
		return i
	}
	return i2
}

// ParseFile parse a file and cache it
func ParseFile(autoReload, printDebug bool, filename string) (*TemplateChain, error) {
	res := &TemplateChain{}
	res.AutoRefresh = autoReload
	res.PrintDebug = printDebug
	res.Filename = filename
	return res.Reload()
}

// FromString parses template source into an in-memory chain. Reload and auto-refresh
// leave this source unchanged instead of treating the template text as a filename.
func FromString(template string, debugFlags ...bool) *TemplateChain {
	printDebug := false
	if len(debugFlags) == 1 {
		printDebug = debugFlags[0]
	}
	res := &TemplateChain{
		Parts:       [][]byte{},
		Keys:        []string{},
		AutoRefresh: false,
		PrintDebug:  printDebug,
		InMemory:    true,
		ModTime:     fastime.Now(),
	}
	if printDebug {
		// Skip CallerInfo and FromString to record the caller of FromString.
		caller := L.CallerInfo(2)
		res.Filename = caller.FileName + `:` + I.ToStr(caller.Line)
	} else {
		res.Filename = template
	}
	res.ParseTemplate([]byte(template))
	return res
}
