package Pg

import (
	"database/sql"
	"strings"
	"testing"

	"github.com/jmoiron/sqlx"
	"github.com/kokizzu/gotro/M"
)

func runQueryParamsOracle(t *testing.T, name string, filter M.SX, order []string, offset, limit int64) ([]string, *QueryParams) {
	t.Helper()
	capture := &queryCapture{}
	db := sqlx.NewDb(sql.OpenDB(queryConnector{capture: capture}), "query-params-oracle")
	t.Cleanup(func() { _ = db.Close() })

	model := &TableModel{
		CacheName: "query-params-oracle-" + name,
		WithAs:    "model_cte AS (SELECT 1)",
		Joins:     "LEFT JOIN groups g ON g.id=x1.group_id",
		Fields: []FieldModel{
			{Key: "id"},
			{Key: "name", Type: "text"},
			{Key: "score", Type: "integer"},
			{Key: "active", Type: "bool"},
			{Key: "json_data", Type: "json"},
			{Key: "filled", GridType: "filled"},
			{Key: "is_deleted"},
			{Key: "price", Type: "float"},
			{Key: "price2", Type: "float2"},
			{Key: "event_date", Type: "date"},
			{Key: "plain_rank", Type: "integer", NotDataCol: true},
			{Key: "custom_name", Type: "text", CustomQuery: "LOWER(x1.name)"},
			{Key: "separator", Type: "separator"},
		},
	}
	queryParams := &QueryParams{
		Offset: offset,
		Limit:  limit,
		Order:  order,
		Filter: filter,
		Model:  model,
		WithAs: "WITH request_cte AS (SELECT 1)",
		Where:  " AND x1.tenant_id=9",
		Select: model.Select(),
		RamKey: "records",
		From:   "FROM records x1",
		Join:   "INNER JOIN requests r ON r.id=x1.request_id",
	}
	queryParams.SearchQuery_ByConn(&RDBMS{Adapter: db})
	return capture.queries, queryParams
}

func TestQueryParamsSQLOracle(t *testing.T) {
	queries, queryParams := runQueryParamsOracle(t, "numeric", M.SX{"score": ">=10"}, []string{"-score", "+name", "-unknown"}, -3, 3000)
	if len(queries) != 2 {
		t.Fatalf("captured %d SQL queries, want count and data queries", len(queries))
	}
	if queryParams.Limit != ROWS_MAX_LIMIT || queryParams.Offset != 0 || queryParams.Count != 7 {
		t.Fatalf("pagination after search = limit %d, offset %d, count %d", queryParams.Limit, queryParams.Offset, queryParams.Count)
	}
	if queryParams.RamKey != "records:-3:3000" || queryParams.OrderBy != "3 DESC, 2" {
		t.Fatalf("search state = ram key %q, order %q", queryParams.RamKey, queryParams.OrderBy)
	}
	if !strings.Contains(queries[0], "AND ((((x1.data->>'score')::BIGINT>=10))) ") {
		t.Fatalf("count query is missing the numeric filter: %q", queries[0])
	}
	if !strings.Contains(queries[1], "ORDER BY 3 DESC, 2, x1.id\nLIMIT 2000") {
		t.Fatalf("data query has incorrect ordering or limit: %q", queries[1])
	}

	filterCases := []struct {
		name   string
		filter M.SX
		want   string
	}{
		{name: "text", filter: M.SX{"name": "a%"}, want: "ILIKE '%a\\%%'"},
		{name: "boolean", filter: M.SX{"active": "true"}, want: "(x1.data->>'active') = 'true'"},
		{name: "boolean-false", filter: M.SX{"active": "false"}, want: "(x1.data->>'active') <> 'true'"},
		{name: "native-bool", filter: M.SX{"active": true}, want: "(x1.data->>'active') = 'true'"},
		{name: "json", filter: M.SX{"json_data": `a"b%`}, want: `ILIKE '%a"b\%%'`},
		{name: "filled", filter: M.SX{"filled": "true"}, want: "COALESCE((x1.data->>'filled'),'') <> ''"},
		{name: "empty", filter: M.SX{"filled": "false"}, want: "COALESCE((x1.data->>'filled'),'') = ''"},
		{name: "is-deleted", filter: M.SX{"is_deleted": "true"}, want: "x1.is_deleted = true"},
		{name: "integer-id", filter: M.SX{"id": ">10"}, want: "x1.id::BIGINT>10"},
		{name: "native-integer", filter: M.SX{"score": int64(10)}, want: "::BIGINT=10"},
		{name: "float", filter: M.SX{"price": "<1.5"}, want: "::FLOAT<1.5"},
		{name: "native-float", filter: M.SX{"price": 1.25}, want: "::FLOAT=1.25"},
		{name: "float2", filter: M.SX{"price2": "<2.5"}, want: "::FLOAT<2.5"},
		{name: "date", filter: M.SX{"event_date": "2026"}, want: "::FLOAT=2026"},
		{name: "base-column", filter: M.SX{"plain_rank": ">0"}, want: "(x1.plain_rank)::BIGINT>0"},
		{name: "custom-query", filter: M.SX{"custom_name": "A"}, want: "(LOWER(x1.name)) ILIKE '%A%'"},
	}
	for _, tc := range filterCases {
		t.Run(tc.name, func(t *testing.T) {
			gotQueries, _ := runQueryParamsOracle(t, tc.name, tc.filter, nil, 0, 10)
			if len(gotQueries) != 2 || !strings.Contains(gotQueries[0], tc.want) {
				t.Fatalf("count query %q does not contain %q", gotQueries, tc.want)
			}
		})
	}
	queries, _ = runQueryParamsOracle(t, "compound-numeric", M.SX{"score": ">=10 <20|30"}, nil, 0, 10)
	compound := `((x1.data->>'score')::BIGINT>=10) AND ((x1.data->>'score')::BIGINT<20)) OR (((x1.data->>'score')::BIGINT=30)`
	if !strings.Contains(queries[0], compound) {
		t.Fatalf("compound numeric filter has incorrect AND/OR grouping: %q", queries[0])
	}
	queries, _ = runQueryParamsOracle(t, "separator", M.SX{"separator": "ignored"}, nil, 0, 10)
	if strings.Contains(queries[0], "separator") {
		t.Fatalf("separator filter should be ignored: %q", queries[0])
	}
	queries, queryParams = runQueryParamsOracle(t, "offset-correction", nil, nil, 10, 0)
	if queryParams.Limit != 1 || queryParams.Offset != 7 || !strings.Contains(queries[1], "LIMIT 1 OFFSET 7") {
		t.Fatalf("zero limit / out-of-range offset correction = limit %d, offset %d, query %q", queryParams.Limit, queryParams.Offset, queries[1])
	}
}
