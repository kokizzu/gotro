package main

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"mime"
	"net/http"
	"net/url"
	"reflect"
	"strconv"
	"strings"

	"github.com/gofiber/fiber/v2"
	"github.com/kokizzu/gotro/W2/breeze/v2/domain"
	breeze "github.com/nelthaarion/breeze/v2"
)

func webApiBreezeV2TraceContext(*breeze.Context) context.Context {
	return context.Background()
}

func webApiHandleBreezeV2Error(ctx *breeze.Context, err error) error {
	ctx.Status(http.StatusBadRequest)
	return ctx.JSON(map[string]string{"error": err.Error()})
}

func webApiParseBreezeV2Input(ctx *breeze.Context, _ *domain.RequestCommon, in any, _ string) error {
	if err := applyValues(in, ctx.Req.Query, "query"); err != nil {
		return err
	}
	contentType, _, _ := mime.ParseMediaType(headerValue(ctx.Req.Header, "Content-Type"))
	switch contentType {
	case "application/json":
		if len(ctx.Req.Body) > 0 {
			if err := json.Unmarshal(ctx.Req.Body, in); err != nil {
				return err
			}
		}
	case "application/x-www-form-urlencoded":
		form, err := url.ParseQuery(string(ctx.Req.Body))
		if err != nil {
			return err
		}
		if err := applyValues(in, form, "form"); err != nil {
			return err
		}
	case "multipart/form-data":
		files, fields, err := ctx.ParseMultipart(1 << 20)
		if err != nil {
			return err
		}
		if err := applyValues(in, fields, "form"); err != nil {
			return err
		}
		if filesForField := files["file"]; len(filesForField) > 0 {
			file := filesForField[0]
			setUpload(in, file.Filename, file.ContentType, file.Content)
		}
	default:
		if len(ctx.Req.Body) > 0 && ctx.Req.Body[0] == '{' {
			if err := json.Unmarshal(ctx.Req.Body, in); err != nil {
				return err
			}
		}
	}
	return nil
}

func webApiParseInput(ctx *fiber.Ctx, _ *domain.RequestCommon, in any, _ string) error {
	if err := applyValues(in, valuesFromMap(ctx.Queries()), "query"); err != nil {
		return err
	}
	body := ctx.Body()
	contentType, _, _ := mime.ParseMediaType(ctx.Get(fiber.HeaderContentType))
	switch contentType {
	case fiber.MIMEApplicationJSON:
		if len(body) > 0 {
			if err := json.Unmarshal(body, in); err != nil {
				return err
			}
		}
	case fiber.MIMEApplicationForm:
		form, err := url.ParseQuery(string(body))
		if err != nil {
			return err
		}
		if err := applyValues(in, form, "form"); err != nil {
			return err
		}
	case fiber.MIMEMultipartForm:
		form, err := ctx.MultipartForm()
		if err != nil {
			return err
		}
		fields := make(url.Values, len(form.Value))
		for key, values := range form.Value {
			fields[key] = values
		}
		if err := applyValues(in, fields, "form"); err != nil {
			return err
		}
		if files := form.File["file"]; len(files) > 0 {
			file, err := files[0].Open()
			if err != nil {
				return err
			}
			defer file.Close()
			content, err := io.ReadAll(file)
			if err != nil {
				return err
			}
			setUpload(in, files[0].Filename, files[0].Header.Get(fiber.HeaderContentType), content)
		}
	default:
		if len(body) > 0 && body[0] == '{' {
			if err := json.Unmarshal(body, in); err != nil {
				return err
			}
		}
	}
	return nil
}

func valuesFromMap(values map[string]string) url.Values {
	result := make(url.Values, len(values))
	for key, value := range values {
		result.Set(key, value)
	}
	return result
}

func setUpload(in any, name, contentType string, body []byte) {
	rv := reflect.ValueOf(in)
	if rv.Kind() != reflect.Pointer || rv.IsNil() {
		return
	}
	setEmbeddedField(rv.Elem(), "UploadName", reflect.ValueOf(name))
	setEmbeddedField(rv.Elem(), "UploadType", reflect.ValueOf(contentType))
	setEmbeddedField(rv.Elem(), "UploadSize", reflect.ValueOf(int64(len(body))))
	setEmbeddedField(rv.Elem(), "UploadBody", reflect.ValueOf(string(body)))
}

func setEmbeddedField(value reflect.Value, name string, data reflect.Value) {
	if value.Kind() != reflect.Struct {
		return
	}
	for idx := 0; idx < value.NumField(); idx++ {
		field := value.Field(idx)
		if value.Type().Field(idx).Name == name && field.CanSet() && field.Type() == data.Type() {
			field.Set(data)
			return
		}
		if value.Type().Field(idx).Anonymous {
			setEmbeddedField(field, name, data)
		}
	}
}

func applyValues(target any, values url.Values, tagName string) error {
	rv := reflect.ValueOf(target)
	if rv.Kind() != reflect.Pointer || rv.IsNil() {
		return errors.New("input must be a non-nil pointer")
	}
	return applyStructValues(rv.Elem(), values, tagName)
}

func applyStructValues(value reflect.Value, values url.Values, tagName string) error {
	if value.Kind() != reflect.Struct {
		return nil
	}
	typeOf := value.Type()
	for idx := 0; idx < value.NumField(); idx++ {
		field := value.Field(idx)
		fieldType := typeOf.Field(idx)
		if fieldType.Anonymous {
			if err := applyStructValues(field, values, tagName); err != nil {
				return err
			}
			continue
		}
		if !field.CanSet() {
			continue
		}
		name := fieldType.Tag.Get(tagName)
		name = strings.Split(name, ",")[0]
		if name == "" {
			name = strings.ToLower(fieldType.Name[:1]) + fieldType.Name[1:]
		}
		if name == "-" {
			continue
		}
		items, exists := values[name]
		if !exists || len(items) == 0 {
			continue
		}
		if err := setStringValue(field, items[len(items)-1]); err != nil {
			return fmt.Errorf("field %s: %w", fieldType.Name, err)
		}
	}
	return nil
}

func setStringValue(field reflect.Value, value string) error {
	switch field.Kind() {
	case reflect.String:
		field.SetString(value)
	case reflect.Int, reflect.Int8, reflect.Int16, reflect.Int32, reflect.Int64:
		parsed, err := strconv.ParseInt(value, 10, field.Type().Bits())
		if err != nil {
			return err
		}
		field.SetInt(parsed)
	case reflect.Uint, reflect.Uint8, reflect.Uint16, reflect.Uint32, reflect.Uint64:
		parsed, err := strconv.ParseUint(value, 10, field.Type().Bits())
		if err != nil {
			return err
		}
		field.SetUint(parsed)
	case reflect.Bool:
		parsed, err := strconv.ParseBool(value)
		if err != nil {
			return err
		}
		field.SetBool(parsed)
	default:
		return fmt.Errorf("unsupported field kind %s", field.Kind())
	}
	return nil
}

func headerValue(headers map[string]string, name string) string {
	for key, value := range headers {
		if strings.EqualFold(key, name) {
			return value
		}
	}
	return ""
}
