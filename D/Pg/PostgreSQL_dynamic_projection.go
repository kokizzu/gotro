package Pg

import (
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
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

func postgresDynamicJSONChecked(queryer postgresQueryer, query string, params ...any) (any, bool, error) {
	text, found, err := postgresFirstTextChecked(queryer, query, params...)
	if err != nil {
		return nil, false, err
	}
	if !found {
		return nil, false, nil
	}
	decoder := json.NewDecoder(strings.NewReader(text))
	decoder.UseNumber()
	var result any
	if err := decoder.Decode(&result); err != nil {
		return nil, false, nil
	}
	var trailing any
	if err := decoder.Decode(&trailing); err != io.EOF {
		return nil, false, nil
	}
	return result, true, nil
}

func postgresDynamicJSONArray(queryer postgresQueryer, query string, params ...any) ([]any, error) {
	values, valid, err := postgresDynamicJSONArrayChecked(queryer, query, params...)
	if err != nil {
		return nil, err
	}
	if !valid {
		return nil, fmt.Errorf("PostgreSQL dynamic projection is not a valid JSON array")
	}
	return values, nil
}

func postgresDynamicJSONArrayChecked(queryer postgresQueryer, query string, params ...any) ([]any, bool, error) {
	result, valid, err := postgresDynamicJSONChecked(queryer, query, params...)
	if err != nil || !valid {
		return nil, valid, err
	}
	values, ok := result.([]any)
	if !ok {
		return nil, false, nil
	}
	return values, true, nil
}

func postgresDynamicJSONObject(queryer postgresQueryer, query string, params ...any) (map[string]any, error) {
	values, valid, err := postgresDynamicJSONObjectChecked(queryer, query, params...)
	if err != nil {
		return nil, err
	}
	if !valid {
		return nil, fmt.Errorf("PostgreSQL dynamic projection is not a valid JSON object")
	}
	return values, nil
}

func postgresDynamicJSONObjectChecked(queryer postgresQueryer, query string, params ...any) (map[string]any, bool, error) {
	result, valid, err := postgresDynamicJSONChecked(queryer, query, params...)
	if err != nil || !valid {
		return nil, valid, err
	}
	values, ok := result.(map[string]any)
	if !ok {
		return nil, false, nil
	}
	return values, true, nil
}

func postgresDynamicMapArray(queryer postgresQueryer, query string, params ...any) ([]map[string]any, error) {
	values, valid, err := postgresDynamicMapArrayChecked(queryer, query, params...)
	if err != nil {
		return nil, err
	}
	if !valid {
		return nil, fmt.Errorf("PostgreSQL dynamic projection is not a valid array of objects")
	}
	return values, nil
}

func postgresDynamicMapArrayChecked(queryer postgresQueryer, query string, params ...any) ([]map[string]any, bool, error) {
	rows, valid, err := postgresDynamicJSONArrayChecked(queryer, query, params...)
	if err != nil || !valid {
		return nil, valid, err
	}
	result := make([]map[string]any, 0, len(rows))
	for _, row := range rows {
		values, ok := row.(map[string]any)
		if !ok {
			return nil, false, nil
		}
		result = append(result, values)
	}
	return result, true, nil
}

func postgresDynamicArrayMap(queryer postgresQueryer, query string, params ...any) (map[string][]any, error) {
	result, valid, err := postgresDynamicArrayMapChecked(queryer, query, params...)
	if err != nil {
		return nil, err
	}
	if !valid {
		return nil, fmt.Errorf("PostgreSQL dynamic projection is not a valid array map")
	}
	return result, nil
}

func postgresDynamicArrayMapChecked(queryer postgresQueryer, query string, params ...any) (map[string][]any, bool, error) {
	values, valid, err := postgresDynamicJSONObjectChecked(queryer, query, params...)
	if err != nil || !valid {
		return nil, valid, err
	}
	result := make(map[string][]any, len(values))
	for key, value := range values {
		array, ok := value.([]any)
		if !ok {
			return nil, false, nil
		}
		result[key] = array
	}
	return result, true, nil
}

func postgresDynamicMapMap(queryer postgresQueryer, query string, params ...any) (map[string]any, error) {
	result, valid, err := postgresDynamicMapMapChecked(queryer, query, params...)
	if err != nil {
		return nil, err
	}
	if !valid {
		return nil, fmt.Errorf("PostgreSQL dynamic projection is not a valid map of objects")
	}
	return result, nil
}

func postgresDynamicMapMapChecked(queryer postgresQueryer, query string, params ...any) (map[string]any, bool, error) {
	values, valid, err := postgresDynamicJSONObjectChecked(queryer, query, params...)
	if err != nil || !valid {
		return nil, valid, err
	}
	result := make(map[string]any, len(values))
	for key, value := range values {
		row, ok := value.(map[string]any)
		if !ok {
			return nil, false, nil
		}
		result[key] = row
	}
	return result, true, nil
}
