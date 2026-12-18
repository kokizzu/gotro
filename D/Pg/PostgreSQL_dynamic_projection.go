package Pg

import (
	"encoding/hex"
	"encoding/json"
	"fmt"
	"strconv"
	"strings"
)

// These SQL projections intentionally mirror the PostgreSQL JSON-tree readers
// in Pg.goose so Go's dynamic result helpers preserve the same nested values.
func postgresDynamicQueryBody(query string) string {
	return strings.TrimRight(query, "; \t\r\n")
}

func postgresJSONRowsQuery(query string) string {
	query = postgresDynamicQueryBody(query)
	return "SELECT COALESCE(jsonb_agg(gotro_data.value ORDER BY gotro_data.ordinal), '[]'::jsonb)::text " +
		"FROM (SELECT row_number() OVER () AS ordinal, to_jsonb(gotro_row) AS value " +
		"FROM (" + query + ") AS gotro_row) AS gotro_data"
}

func postgresJSONArrayRowsQuery(query string) string {
	query = postgresDynamicQueryBody(query)
	return "SELECT COALESCE(jsonb_agg(gotro_data.value ORDER BY gotro_data.ordinal), '[]'::jsonb)::text FROM (" +
		"SELECT row_number() OVER () AS ordinal, " +
		"(SELECT COALESCE(json_agg(gotro_value.value ORDER BY gotro_value.ordinal), '[]'::json) " +
		"FROM json_each(gotro_row.row_json) WITH ORDINALITY AS gotro_value(key, value, ordinal)) AS value " +
		"FROM (SELECT row_to_json(gotro_source)::json AS row_json FROM (" + query +
		") AS gotro_source) AS gotro_row) AS gotro_data"
}

func postgresJSONFirstArrayQuery(query string) string {
	query = postgresDynamicQueryBody(query)
	return "SELECT COALESCE((SELECT (SELECT COALESCE(json_agg(gotro_value.value ORDER BY gotro_value.ordinal), '[]'::json) " +
		"FROM json_each(gotro_row.row_json) WITH ORDINALITY AS gotro_value(key, value, ordinal)) " +
		"FROM (SELECT row_to_json(gotro_source)::json AS row_json FROM (" + query +
		") AS gotro_source LIMIT 1) AS gotro_row), '[]'::json)::text"
}

func postgresJSONFirstMapQuery(query string) string {
	query = postgresDynamicQueryBody(query)
	return "SELECT COALESCE((SELECT to_jsonb(gotro_row) FROM (" + query +
		") AS gotro_row LIMIT 1), '{}'::jsonb)::text"
}

func postgresJSONMapMapQuery(index, query string) string {
	query = postgresDynamicQueryBody(query)
	indexExpression := "convert_from(decode('" + hex.EncodeToString([]byte(index)) + "', 'hex'), 'UTF8')"
	return "SELECT COALESCE(jsonb_object_agg(" +
		"COALESCE(gotro_data.value ->> " + indexExpression + ", ''), gotro_data.value ORDER BY gotro_data.ordinal), " +
		"'{}'::jsonb)::text FROM (" +
		"SELECT row_number() OVER () AS ordinal, to_jsonb(gotro_row) AS value " +
		"FROM (" + query + ") AS gotro_row) AS gotro_data"
}

func postgresJSONIndexedArrayMapQuery(keyIndex, valueStart int64, query string) string {
	query = postgresDynamicQueryBody(query)
	return "SELECT COALESCE(jsonb_object_agg(gotro_data.key, gotro_data.value ORDER BY gotro_data.ordinal), " +
		"'{}'::jsonb)::text FROM (" +
		"SELECT row_number() OVER () AS ordinal, COALESCE(gotro_key.value #>> '{}', '') AS key, " +
		"(SELECT COALESCE(json_agg(gotro_value.value ORDER BY gotro_value.ordinal), '[]'::json) " +
		"FROM json_each(gotro_row.row_json) WITH ORDINALITY AS gotro_value(key, value, ordinal) " +
		"WHERE gotro_value.ordinal >= " + strconv.FormatInt(valueStart, 10) + ") AS value " +
		"FROM (SELECT row_to_json(gotro_source)::json AS row_json FROM (" + query +
		") AS gotro_source) AS gotro_row " +
		"CROSS JOIN LATERAL json_each(gotro_row.row_json) WITH ORDINALITY " +
		"AS gotro_key(key, value, ordinal) " +
		"WHERE gotro_key.ordinal - 1 = " + strconv.FormatInt(keyIndex, 10) +
		") AS gotro_data"
}

func postgresDynamicJSON(queryer postgresQueryer, query string, params ...any) (any, error) {
	text, found, err := postgresFirstTextChecked(queryer, query, params...)
	if err != nil {
		return nil, err
	}
	if !found {
		return nil, fmt.Errorf("PostgreSQL dynamic projection returned no JSON value")
	}
	decoder := json.NewDecoder(strings.NewReader(text))
	decoder.UseNumber()
	var result any
	if err := decoder.Decode(&result); err != nil {
		return nil, fmt.Errorf("decode PostgreSQL dynamic projection JSON: %w", err)
	}
	return result, nil
}

func postgresDynamicJSONArray(queryer postgresQueryer, query string, params ...any) ([]any, error) {
	result, err := postgresDynamicJSON(queryer, query, params...)
	if err != nil {
		return nil, err
	}
	values, ok := result.([]any)
	if !ok {
		return nil, fmt.Errorf("PostgreSQL dynamic projection JSON is %T, want array", result)
	}
	return values, nil
}

func postgresDynamicJSONObject(queryer postgresQueryer, query string, params ...any) (map[string]any, error) {
	result, err := postgresDynamicJSON(queryer, query, params...)
	if err != nil {
		return nil, err
	}
	values, ok := result.(map[string]any)
	if !ok {
		return nil, fmt.Errorf("PostgreSQL dynamic projection JSON is %T, want object", result)
	}
	return values, nil
}

func postgresDynamicMapArray(queryer postgresQueryer, query string, params ...any) ([]map[string]any, error) {
	rows, err := postgresDynamicJSONArray(queryer, query, params...)
	if err != nil {
		return nil, err
	}
	result := make([]map[string]any, 0, len(rows))
	for index, row := range rows {
		values, ok := row.(map[string]any)
		if !ok {
			return nil, fmt.Errorf("PostgreSQL dynamic row %d is %T, want object", index, row)
		}
		result = append(result, values)
	}
	return result, nil
}

func postgresDynamicArrayMap(queryer postgresQueryer, query string, params ...any) (map[string][]any, error) {
	values, err := postgresDynamicJSONObject(queryer, query, params...)
	if err != nil {
		return nil, err
	}
	result := make(map[string][]any, len(values))
	for key, value := range values {
		array, ok := value.([]any)
		if !ok {
			return nil, fmt.Errorf("PostgreSQL dynamic row value %q is %T, want array", key, value)
		}
		result[key] = array
	}
	return result, nil
}

func postgresDynamicMapMap(queryer postgresQueryer, query string, params ...any) (map[string]any, error) {
	values, err := postgresDynamicJSONObject(queryer, query, params...)
	if err != nil {
		return nil, err
	}
	result := make(map[string]any, len(values))
	for key, value := range values {
		row, ok := value.(map[string]any)
		if !ok {
			return nil, fmt.Errorf("PostgreSQL dynamic row value %q is %T, want object", key, value)
		}
		result[key] = row
	}
	return result, nil
}
