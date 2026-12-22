package domain

import (
	"context"
	"net/http"
	"strings"

	"github.com/gofiber/fiber/v2"
	breeze "github.com/nelthaarion/breeze"
)

func (r *RequestCommon) FromFiberCtx(ctx *fiber.Ctx, tracerCtx context.Context) {
	r.TracerContext = tracerCtx
	r.SessionToken = ctx.Cookies("sid")
}

func (r *RequestCommon) FromBreezeCtx(ctx *breeze.Context, tracerCtx context.Context) {
	r.TracerContext = tracerCtx
	r.SessionToken = cookieValue(requestHeader(ctx.Req.Header, "Cookie"), "sid")
}

func (r *RequestCommon) ToFiberCtx(ctx *fiber.Ctx, out any) error {
	meta := responseMeta(out)
	if meta != nil && meta.StatusCode > 0 {
		ctx.Status(meta.StatusCode)
	}
	if err := ctx.JSON(out); err != nil {
		return err
	}
	applyFiberResponse(ctx, meta)
	return nil
}

func (r *RequestCommon) ToBreezeCtx(ctx *breeze.Context, out any) error {
	meta := responseMeta(out)
	if meta != nil && meta.StatusCode > 0 {
		ctx.Status(meta.StatusCode)
	}
	ctx.JSON(out)
	applyBreezeResponse(ctx, meta)
	return nil
}

func (r *ResponseCommon) ToFiberCtx(ctx *fiber.Ctx, _ *RequestCommon, _ any) {
	if r.StatusCode > 0 {
		ctx.Status(r.StatusCode)
	}
}

func (r *ResponseCommon) ToBreezeCtx(ctx *breeze.Context, _ *RequestCommon, _ any) {
	if r.StatusCode > 0 {
		ctx.Status(r.StatusCode)
	}
}

func responseMeta(value any) *ResponseCommon {
	if value == nil {
		return nil
	}
	if out, ok := value.(interface{ W2ResponseCommon() *ResponseCommon }); ok {
		return out.W2ResponseCommon()
	}
	return nil
}

func applyFiberResponse(ctx *fiber.Ctx, meta *ResponseCommon) {
	if meta == nil {
		return
	}
	if meta.HeaderName != "" {
		ctx.Set(meta.HeaderName, meta.Header)
	}
	if meta.Session != "" {
		ctx.Cookie(&fiber.Cookie{Name: "sid", Value: meta.Session, Path: "/", HTTPOnly: true})
	}
}

func applyBreezeResponse(ctx *breeze.Context, meta *ResponseCommon) {
	if meta == nil {
		return
	}
	if meta.HeaderName != "" {
		ctx.SetHeader(meta.HeaderName, meta.Header)
	}
	if meta.Session != "" {
		ctx.SetHeader("Set-Cookie", (&http.Cookie{Name: "sid", Value: meta.Session, Path: "/", HttpOnly: true}).String())
	}
}

func cookieValue(header, name string) string {
	request := &http.Request{Header: http.Header{"Cookie": []string{header}}}
	cookie, err := request.Cookie(name)
	if err != nil {
		return ""
	}
	return cookie.Value
}

func requestHeader(headers map[string]string, name string) string {
	for key, value := range headers {
		if strings.EqualFold(key, name) {
			return value
		}
	}
	return ""
}
