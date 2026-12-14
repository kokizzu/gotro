package W2

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"mime"
	"net/http"
	"strconv"
	"strings"

	graphql "github.com/gql-go/graphql"
)

const defaultGraphqlHTTPMaxBodyBytes int64 = 1 << 20
const defaultGraphqlHTTPMaxNestingDepth = 64

// GraphqlRequest is the JSON request body accepted by GraphqlHTTPHandler.
type GraphqlRequest struct {
	Query         string                     `json:"query"`
	OperationName string                     `json:"operationName,omitempty"`
	Variables     map[string]any             `json:"variables,omitempty"`
	Extensions    map[string]json.RawMessage `json:"extensions,omitempty"`
}

// GraphqlAuthorizeFunc must explicitly allow each request before GraphQL
// parsing, validation, or resolver execution begins. Request-scoped identity
// can be read from ctx and remains available to every field resolver.
type GraphqlAuthorizeFunc func(ctx context.Context, request GraphqlRequest) error

// GraphqlHTTPHandlerOptions configures a JSON POST endpoint for a GraphQL
// schema. Authorization is required; use an allow-all callback for a
// deliberately public endpoint.
type GraphqlHTTPHandlerOptions struct {
	Schema       graphql.Schema
	Authorize    GraphqlAuthorizeFunc
	MaxBodyBytes int64
	MaxDepth     int
}

// NewGraphqlHTTPHandler parses, validates, and executes GraphQL POST requests
// with gql-go/graphql. The handler supports query and mutation operations;
// subscriptions need a streaming transport and are not served here.
func NewGraphqlHTTPHandler(options GraphqlHTTPHandlerOptions) (http.Handler, error) {
	if options.Schema.QueryType() == nil {
		return nil, errors.New("GraphQL schema must define a query type")
	}
	if options.Authorize == nil {
		return nil, errors.New("GraphQL authorization hook is required")
	}
	if options.MaxBodyBytes < 0 {
		return nil, errors.New("GraphQL maximum body size cannot be negative")
	}
	if options.MaxDepth < 0 {
		return nil, errors.New("GraphQL maximum nesting depth cannot be negative")
	}
	if options.MaxBodyBytes == 0 {
		options.MaxBodyBytes = defaultGraphqlHTTPMaxBodyBytes
	}
	if options.MaxDepth == 0 {
		options.MaxDepth = defaultGraphqlHTTPMaxNestingDepth
	}

	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost {
			w.Header().Set("Allow", http.MethodPost)
			writeGraphqlHTTPJSON(w, http.StatusMethodNotAllowed, graphqlHTTPErrorEnvelope{
				Errors: []graphqlHTTPError{{Message: "method not allowed"}},
			})
			return
		}
		mediaType, _, err := mime.ParseMediaType(r.Header.Get("Content-Type"))
		if err != nil || !strings.EqualFold(mediaType, "application/json") {
			writeGraphqlHTTPJSON(w, http.StatusUnsupportedMediaType, graphqlHTTPErrorEnvelope{
				Errors: []graphqlHTTPError{{Message: "content type must be application/json"}},
			})
			return
		}

		request, status, err := decodeGraphqlHTTPRequest(w, r, options.MaxBodyBytes)
		if err != nil {
			message := "invalid GraphQL request"
			if status == http.StatusRequestEntityTooLarge {
				message = "GraphQL request body is too large"
			}
			writeGraphqlHTTPJSON(w, status, graphqlHTTPErrorEnvelope{
				Errors: []graphqlHTTPError{{Message: message}},
			})
			return
		}
		if graphqlQueryExceedsMaxNestingDepth(request.Query, options.MaxDepth) {
			writeGraphqlHTTPJSON(w, http.StatusBadRequest, graphqlHTTPErrorEnvelope{
				Errors: []graphqlHTTPError{{Message: "GraphQL query nesting is too deep"}},
			})
			return
		}

		if err := options.Authorize(r.Context(), request); err != nil {
			writeGraphqlHTTPJSON(w, http.StatusForbidden, graphqlHTTPErrorEnvelope{
				Errors: []graphqlHTTPError{{Message: "forbidden"}},
			})
			return
		}

		result := graphql.Do(graphql.Params{
			Schema:         options.Schema,
			RequestString:  request.Query,
			VariableValues: normalizeGraphqlVariableNumbers(request.Variables),
			OperationName:  request.OperationName,
			Context:        r.Context(),
		})
		writeGraphqlHTTPJSON(w, http.StatusOK, result)
	}), nil
}

func graphqlQueryExceedsMaxNestingDepth(query string, maximum int) bool {
	depth := 0
	for position := 0; position < len(query); {
		switch query[position] {
		case '#':
			for position < len(query) && query[position] != '\n' && query[position] != '\r' {
				position++
			}
		case '"':
			if strings.HasPrefix(query[position:], `"""`) {
				position += 3
				for position < len(query) {
					if query[position] == '\\' && strings.HasPrefix(query[position+1:], `"""`) {
						position += 4
						continue
					}
					if strings.HasPrefix(query[position:], `"""`) {
						position += 3
						break
					}
					position++
				}
				continue
			}
			position++
			for position < len(query) {
				if query[position] == '\\' {
					position += 2
					continue
				}
				if query[position] == '"' {
					position++
					break
				}
				position++
			}
		case '{', '[', '(':
			depth++
			if depth > maximum {
				return true
			}
			position++
		case '}', ']', ')':
			if depth > 0 {
				depth--
			}
			position++
		default:
			position++
		}
	}
	return false
}

func normalizeGraphqlVariableNumbers(value map[string]any) map[string]any {
	if value == nil {
		return nil
	}
	result := make(map[string]any, len(value))
	for key, item := range value {
		result[key] = normalizeGraphqlJSONValue(item)
	}
	return result
}

func normalizeGraphqlJSONValue(value any) any {
	switch value := value.(type) {
	case json.Number:
		if integer, err := value.Int64(); err == nil {
			return integer
		}
		if unsigned, err := strconv.ParseUint(string(value), 10, 64); err == nil {
			return unsigned
		}
		if floating, err := value.Float64(); err == nil {
			return floating
		}
		return string(value)
	case []any:
		result := make([]any, len(value))
		for index, item := range value {
			result[index] = normalizeGraphqlJSONValue(item)
		}
		return result
	case map[string]any:
		result := make(map[string]any, len(value))
		for key, item := range value {
			result[key] = normalizeGraphqlJSONValue(item)
		}
		return result
	default:
		return value
	}
}

type graphqlHTTPError struct {
	Message string `json:"message"`
}

type graphqlHTTPErrorEnvelope struct {
	Errors []graphqlHTTPError `json:"errors"`
}

func decodeGraphqlHTTPRequest(
	w http.ResponseWriter,
	r *http.Request,
	maxBodyBytes int64,
) (GraphqlRequest, int, error) {
	decoder := json.NewDecoder(http.MaxBytesReader(w, r.Body, maxBodyBytes))
	decoder.UseNumber()
	decoder.DisallowUnknownFields()

	var request GraphqlRequest
	if err := decoder.Decode(&request); err != nil {
		var maxBytesError *http.MaxBytesError
		if errors.As(err, &maxBytesError) {
			return GraphqlRequest{}, http.StatusRequestEntityTooLarge, err
		}
		return GraphqlRequest{}, http.StatusBadRequest, err
	}
	var trailing any
	if err := decoder.Decode(&trailing); err != io.EOF {
		if err == nil {
			return GraphqlRequest{}, http.StatusBadRequest, errors.New("multiple JSON values")
		}
		var maxBytesError *http.MaxBytesError
		if errors.As(err, &maxBytesError) {
			return GraphqlRequest{}, http.StatusRequestEntityTooLarge, err
		}
		return GraphqlRequest{}, http.StatusBadRequest, err
	}
	if strings.TrimSpace(request.Query) == "" {
		return GraphqlRequest{}, http.StatusBadRequest, errors.New("query is required")
	}
	return request, http.StatusOK, nil
}

func writeGraphqlHTTPJSON(w http.ResponseWriter, status int, value any) {
	body, err := json.Marshal(value)
	if err != nil {
		status = http.StatusInternalServerError
		body = []byte(`{"errors":[{"message":"internal server error"}]}`)
	}
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.Header().Set("Cache-Control", "no-store")
	w.WriteHeader(status)
	_, _ = w.Write(body)
}
