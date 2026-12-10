package W2

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"reflect"
	"strings"
	"time"
)

const gooseGraphqlPayloadLimit = 16 << 20

// GooseGraphqlResolver is compatible with the shape of a GraphQL field
// resolver after adapting the GraphQL library's ResolveParams to context and
// arguments. It returns the JSON object produced by the Goose route.
type GooseGraphqlResolver func(context.Context, map[string]any) (map[string]any, error)

// GooseGraphqlResolverSpec connects one GraphQL root field to a generated
// Goose JSON route. Path parameters use the same :name syntax as W2 routes.
type GooseGraphqlResolverSpec struct {
	Name string
	Path string
}

// GooseGraphqlHeaderProvider supplies request-scoped headers to the Goose
// route, for example a session or authorization header from GraphQL context.
type GooseGraphqlHeaderProvider func(context.Context, string) (http.Header, error)

// GooseGraphqlResolverOptions configures the HTTP boundary between a GraphQL
// executor and a Goose W2 server. The HTTP client is caller-owned. If omitted,
// the adapter uses a client with a ten-second timeout.
type GooseGraphqlResolverOptions struct {
	BaseURL   string
	ApiPrefix string
	Client    *http.Client
	Headers   GooseGraphqlHeaderProvider
}

// NewGooseGraphqlResolvers creates one resolver per named operation. Each
// resolver POSTs its GraphQL arguments as JSON to the matching Goose route and
// returns that route's JSON object. GraphQL parsing, validation, schema
// execution, and custom wildcard routes remain the selected GraphQL runtime's
// responsibility.
func NewGooseGraphqlResolvers(options GooseGraphqlResolverOptions, specs []GooseGraphqlResolverSpec) (map[string]GooseGraphqlResolver, error) {
	base, err := url.Parse(options.BaseURL)
	if err != nil || (base.Scheme != "http" && base.Scheme != "https") || base.Host == "" || base.User != nil || base.RawQuery != "" || base.Fragment != "" {
		return nil, fmt.Errorf("invalid Goose GraphQL base URL")
	}
	for _, segment := range strings.Split(base.Path, "/") {
		if segment == "." || segment == ".." {
			return nil, fmt.Errorf("invalid Goose GraphQL base URL path")
		}
	}
	if options.ApiPrefix == "" {
		options.ApiPrefix = "/api"
	}
	if strings.ContainsAny(options.ApiPrefix, "?#") || strings.HasPrefix(options.ApiPrefix, "//") || strings.Contains(options.ApiPrefix, "://") {
		return nil, fmt.Errorf("invalid Goose GraphQL API prefix %q", options.ApiPrefix)
	}
	for _, segment := range strings.Split(options.ApiPrefix, "/") {
		if segment == "." || segment == ".." {
			return nil, fmt.Errorf("invalid Goose GraphQL API prefix %q", options.ApiPrefix)
		}
	}
	if options.Client == nil {
		options.Client = &http.Client{
			Timeout: 10 * time.Second,
			CheckRedirect: func(_ *http.Request, _ []*http.Request) error {
				return http.ErrUseLastResponse
			},
		}
	}

	resolvers := make(map[string]GooseGraphqlResolver, len(specs))
	for _, spec := range specs {
		if !validGooseGraphqlName(spec.Name) {
			return nil, fmt.Errorf("invalid Goose GraphQL operation name %q", spec.Name)
		}
		if _, exists := resolvers[spec.Name]; exists {
			return nil, fmt.Errorf("duplicate Goose GraphQL operation %q", spec.Name)
		}
		if spec.Path == "" || gooseGraphqlPathHasInvalidDelimiter(spec.Path) || strings.HasPrefix(spec.Path, "//") || strings.Contains(spec.Path, "://") {
			return nil, fmt.Errorf("invalid Goose GraphQL route path for %q", spec.Name)
		}
		if !strings.HasPrefix(spec.Path, "/") {
			spec.Path = "/" + spec.Path
		}
		for _, segment := range strings.Split(spec.Path, "/") {
			if segment == "." || segment == ".." {
				return nil, fmt.Errorf("invalid Goose GraphQL route path for %q", spec.Name)
			}
		}
		operation := spec
		resolverOptions := options
		resolvers[operation.Name] = func(ctx context.Context, args map[string]any) (map[string]any, error) {
			return callGooseGraphqlRoute(ctx, resolverOptions, operation, args)
		}
	}
	return resolvers, nil
}

func validGooseGraphqlName(name string) bool {
	if name == "" || !((name[0] >= 'A' && name[0] <= 'Z') || (name[0] >= 'a' && name[0] <= 'z') || name[0] == '_') {
		return false
	}
	for i := 1; i < len(name); i++ {
		c := name[i]
		if !((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_') {
			return false
		}
	}
	return true
}

func gooseGraphqlPathHasInvalidDelimiter(path string) bool {
	for index := 0; index < len(path); {
		if path[index] == '#' || path[index] == '?' {
			return true
		}
		if path[index] != ':' {
			index++
			continue
		}
		nameEnd := index + 1
		for nameEnd < len(path) && isGooseGraphqlParamByte(path[nameEnd]) {
			nameEnd++
		}
		if nameEnd == index+1 {
			index++
			continue
		}
		index = nameEnd
		if index < len(path) && path[index] == '<' {
			constraintEnd := index + 1
			escaped := false
			for constraintEnd < len(path) {
				if escaped {
					escaped = false
					constraintEnd++
					continue
				}
				if path[constraintEnd] == '\\' {
					escaped = true
					constraintEnd++
					continue
				}
				if path[constraintEnd] == '>' {
					constraintEnd++
					break
				}
				constraintEnd++
			}
			if constraintEnd > len(path) || path[constraintEnd-1] != '>' {
				return true
			}
			index = constraintEnd
		}
		if index < len(path) && path[index] == '?' {
			index++
		}
	}
	return strings.ContainsAny(path, "\x00\r\n")
}

func callGooseGraphqlRoute(ctx context.Context, options GooseGraphqlResolverOptions, spec GooseGraphqlResolverSpec, args map[string]any) (map[string]any, error) {
	if ctx == nil {
		return nil, fmt.Errorf("Goose GraphQL resolver %q received a nil context", spec.Name)
	}
	path, err := expandGooseGraphqlPath(spec.Path, args)
	if err != nil {
		return nil, fmt.Errorf("Goose GraphQL resolver %q: %w", spec.Name, err)
	}
	base, _ := url.Parse(options.BaseURL) // validated by NewGooseGraphqlResolvers
	prefix := strings.Trim(options.ApiPrefix, "/")
	path = strings.TrimLeft(path, "/")
	joinedPath := strings.TrimRight(base.Path, "/")
	if prefix != "" {
		joinedPath += "/" + prefix
	}
	if path != "" {
		joinedPath += "/" + path
	}
	if joinedPath == "" {
		joinedPath = "/"
	}
	base.Path = joinedPath
	base.RawPath = ""
	base.RawQuery = ""
	base.Fragment = ""

	if args == nil {
		args = map[string]any{}
	}
	body, err := json.Marshal(args)
	if err != nil {
		return nil, fmt.Errorf("Goose GraphQL resolver %q could not encode arguments: %w", spec.Name, err)
	}
	if len(body) > gooseGraphqlPayloadLimit {
		return nil, fmt.Errorf("Goose GraphQL resolver %q arguments exceed %d bytes", spec.Name, gooseGraphqlPayloadLimit)
	}
	request, err := http.NewRequestWithContext(ctx, http.MethodPost, base.String(), bytes.NewReader(body))
	if err != nil {
		return nil, fmt.Errorf("Goose GraphQL resolver %q could not build request: %w", spec.Name, err)
	}
	request.Header.Set("Content-Type", "application/json")
	request.Header.Set("Accept", "application/json")
	if options.Headers != nil {
		headers, headerErr := options.Headers(ctx, spec.Name)
		if headerErr != nil {
			return nil, fmt.Errorf("Goose GraphQL resolver %q could not get request headers: %w", spec.Name, headerErr)
		}
		for key, values := range headers {
			for _, value := range values {
				request.Header.Add(key, value)
			}
		}
		request.Header.Set("Content-Type", "application/json")
		request.Header.Set("Accept", "application/json")
	}

	response, err := options.Client.Do(request)
	if err != nil {
		return nil, fmt.Errorf("Goose GraphQL resolver %q request failed: %w", spec.Name, err)
	}
	defer response.Body.Close()
	if response.StatusCode < http.StatusOK || response.StatusCode >= http.StatusMultipleChoices {
		return nil, fmt.Errorf("Goose GraphQL resolver %q returned HTTP %d", spec.Name, response.StatusCode)
	}
	responseBody, err := io.ReadAll(io.LimitReader(response.Body, gooseGraphqlPayloadLimit+1))
	if err != nil {
		return nil, fmt.Errorf("Goose GraphQL resolver %q could not read response: %w", spec.Name, err)
	}
	if len(responseBody) > gooseGraphqlPayloadLimit {
		return nil, fmt.Errorf("Goose GraphQL resolver %q response exceeds %d bytes", spec.Name, gooseGraphqlPayloadLimit)
	}
	decoder := json.NewDecoder(bytes.NewReader(responseBody))
	decoder.UseNumber()
	var decoded any
	if err := decoder.Decode(&decoded); err != nil {
		return nil, fmt.Errorf("Goose GraphQL resolver %q returned invalid JSON: %w", spec.Name, err)
	}
	var trailing any
	if err := decoder.Decode(&trailing); err != io.EOF {
		return nil, fmt.Errorf("Goose GraphQL resolver %q returned invalid JSON with trailing data", spec.Name)
	}
	result, ok := decoded.(map[string]any)
	if !ok {
		return nil, fmt.Errorf("Goose GraphQL resolver %q must return a JSON object", spec.Name)
	}
	return result, nil
}

func expandGooseGraphqlPath(path string, args map[string]any) (string, error) {
	if gooseGraphqlPathHasWildcard(path) {
		return "", fmt.Errorf("wildcard route %q needs a custom GraphQL resolver", path)
	}
	var output strings.Builder
	for index := 0; index < len(path); {
		if path[index] != ':' {
			output.WriteByte(path[index])
			index++
			continue
		}
		nameStart := index + 1
		nameEnd := nameStart
		for nameEnd < len(path) && isGooseGraphqlParamByte(path[nameEnd]) {
			nameEnd++
		}
		if nameEnd == nameStart {
			output.WriteByte(path[index])
			index++
			continue
		}
		name := path[nameStart:nameEnd]
		index = nameEnd
		if index < len(path) && path[index] == '<' {
			constraintEnd := index + 1
			escaped := false
			for constraintEnd < len(path) {
				if escaped {
					escaped = false
					constraintEnd++
					continue
				}
				if path[constraintEnd] == '\\' {
					escaped = true
					constraintEnd++
					continue
				}
				if path[constraintEnd] == '>' {
					constraintEnd++
					break
				}
				constraintEnd++
			}
			if constraintEnd > len(path) || path[constraintEnd-1] != '>' {
				return "", fmt.Errorf("invalid constraint for route parameter %q", name)
			}
			index = constraintEnd
		}
		optional := index < len(path) && path[index] == '?'
		if optional {
			index++
		}
		value, found := args[name]
		if !found || value == nil {
			if optional {
				continue
			}
			return "", fmt.Errorf("missing path argument %q", name)
		}
		valueText, ok := gooseGraphqlPathValue(value)
		if !ok {
			return "", fmt.Errorf("path argument %q must be a scalar value", name)
		}
		if valueText == "" || valueText == "." || valueText == ".." || strings.ContainsAny(valueText, "/\\\x00\r\n") {
			return "", fmt.Errorf("path argument %q contains an unsafe path segment", name)
		}
		output.WriteString(valueText)
	}
	return output.String(), nil
}

func gooseGraphqlPathHasWildcard(path string) bool {
	constraint := false
	escaped := false
	for i := 0; i < len(path); i++ {
		if escaped {
			escaped = false
			continue
		}
		if constraint && path[i] == '\\' {
			escaped = true
			continue
		}
		if path[i] == '<' {
			constraint = true
			continue
		}
		if path[i] == '>' {
			constraint = false
			continue
		}
		if !constraint && (path[i] == '*' || path[i] == '+') {
			return true
		}
	}
	return false
}

func isGooseGraphqlParamByte(value byte) bool {
	return (value >= 'A' && value <= 'Z') || (value >= 'a' && value <= 'z') || (value >= '0' && value <= '9') || value == '_'
}

func gooseGraphqlPathValue(value any) (string, bool) {
	if value == nil {
		return "", false
	}
	kind := reflect.TypeOf(value).Kind()
	switch kind {
	case reflect.String:
		return fmt.Sprint(value), true
	case reflect.Bool,
		reflect.Int, reflect.Int8, reflect.Int16, reflect.Int32, reflect.Int64,
		reflect.Uint, reflect.Uint8, reflect.Uint16, reflect.Uint32, reflect.Uint64,
		reflect.Float32, reflect.Float64:
		return fmt.Sprint(value), true
	default:
		return "", false
	}
}
