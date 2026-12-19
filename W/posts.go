package W

import (
	"github.com/kokizzu/gotro/L"
	"github.com/kokizzu/gotro/M"
	"github.com/kokizzu/gotro/S"
	"github.com/valyala/fasthttp"
)

type Posts struct {
	*fasthttp.Args
	M.SS
}

func (p *Posts) GetBool(key string) bool {
	val := p.SS[key]
	return !(val == `` || val == `0` || val == `f` || val == `false`)
}

func (p *Posts) GetJsonMap(key string) M.SX {
	return S.JsonToMap(p.GetStr(key))
}

func (p *Posts) IsSet(key string) bool {
	_, ok := p.SS[key]
	return ok
}

func (p *Posts) GetJsonStrArr(key string) []string {
	return S.JsonToStrArr(p.GetStr(key))
}

func (p *Posts) GetJsonObjArr(key string) []map[string]interface{} {
	return S.JsonToObjArr(p.GetStr(key))
}

func (p *Posts) GetJsonIntArr(key string) []int64 {
	return S.JsonToIntArr(p.GetStr(key))
}

func (p *Posts) FromContext(ctx *Context) {
	p.Args = ctx.RequestCtx.PostArgs()
	p.SS = M.SS{}
	for k, v := range p.Args.All() {
		p.SS[string(k)] = string(v)
	}
	mf, err := ctx.RequestCtx.MultipartForm()
	if err == nil {
		//L.Print(`Multipart Post Data: ` + I.ToStr(len(mf.Value)) + ` keys`)
		for k, v := range mf.Value {
			p.SS[k] = v[0]
			//L.Print(`* ` + k + `: ` + S.IfElse(len(v[0]) < 128, v[0], `length=`+I.ToStr(len(v[0]))) + S.If(len(v) > 1, ` [warning: array form ignored: `+I.ToStr(len(v))+`]`))
		}
	} else {
		if err.Error() != `request Content-Type has bad boundary or is not multipart/form-data` {
			L.Print(`Error Parsing Post Data: ` + err.Error())
		}
	}
}

// String and NewlineString redact password values before applying display limits.
func (p *Posts) String() string {
	return p.SS.PrettyFunc(` | `, func(key, val string) string {
		return formatPostValue(key, val, 64)
	})
}
func (p *Posts) NewlineString() string {
	return p.SS.PrettyFunc("\n\t", func(key, val string) string {
		return formatPostValue(key, val, 4096)
	})
}

func formatPostValue(key, val string, maxBytes int) string {
	if key == `pass` || key == `password` {
		return S.Repeat(`*`, len(val))
	}
	if len(val) > maxBytes {
		return val[:maxBytes] + `...`
	}
	return val
}
