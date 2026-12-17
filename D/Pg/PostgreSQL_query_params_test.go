package Pg

import (
	"database/sql"
	"encoding/json"
	"os"
	"strconv"
	"strings"
	"testing"

	"github.com/jmoiron/sqlx"
	"github.com/kokizzu/gotro/A"
	"github.com/kokizzu/gotro/M"
	"github.com/kokizzu/gotro/W"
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

func TestQueryParamsPostsSharedParityFixture(t *testing.T) {
	contents, err := os.ReadFile("query_params_posts_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}
	cases := 0
	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 11 {
			t.Fatalf("fixture line %d has %d fields, want 11: %q", lineNumber+1, len(fields), line)
		}
		posts := &W.Posts{SS: M.SS{}}
		for index, key := range []string{"term", "offset", "limit", "filter", "order"} {
			value := fields[index+1]
			if value == "@missing@" {
				continue
			}
			if value == "@empty@" {
				value = ""
			}
			posts.SS[key] = value
		}
		params := NewQueryParams(posts, &TableModel{})
		wantOffset, err := strconv.ParseInt(fields[7], 10, 64)
		if err != nil {
			t.Fatalf("fixture line %d has bad expected offset: %v", lineNumber+1, err)
		}
		wantLimit, err := strconv.ParseInt(fields[8], 10, 64)
		if err != nil {
			t.Fatalf("fixture line %d has bad expected limit: %v", lineNumber+1, err)
		}
		if params.Term != fields[6] || params.Offset != wantOffset || params.Limit != wantLimit {
			t.Errorf("fixture line %d params = (%q, %d, %d), want (%q, %d, %d)", lineNumber+1, params.Term, params.Offset, params.Limit, fields[6], wantOffset, wantLimit)
		}
		if params.IsDefault {
			t.Errorf("fixture line %d non-nil posts marked default", lineNumber+1)
		}
		filterJSON, err := json.Marshal(params.Filter)
		if err != nil {
			t.Fatalf("fixture line %d marshal filter: %v", lineNumber+1, err)
		}
		if string(filterJSON) != fields[9] {
			t.Errorf("fixture line %d filter = %s, want %s", lineNumber+1, filterJSON, fields[9])
		}
		orderJSON, err := json.Marshal(params.Order)
		if err != nil {
			t.Fatalf("fixture line %d marshal order: %v", lineNumber+1, err)
		}
		if string(orderJSON) != fields[10] {
			t.Errorf("fixture line %d order = %s, want %s", lineNumber+1, orderJSON, fields[10])
		}
		cases++
	}
	if cases == 0 {
		t.Fatal("no QueryParams posts parity fixture cases")
	}
	defaults := NewQueryParams(nil, &TableModel{})
	if defaults.Term != "" || defaults.Offset != 0 || defaults.Limit != 10 || !defaults.IsDefault || len(defaults.Order) != 0 {
		t.Fatalf("nil-post defaults = %#v", defaults)
	}
}

func TestQueryParamsToMSXSharedParityFixture(t *testing.T) {
	contents, err := os.ReadFile("query_params_response_parity.tsv")
	if err != nil {
		t.Fatal(err)
	}
	cases := 0
	for lineNumber, line := range strings.Split(string(contents), "\n") {
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Split(line, "|")
		if len(fields) != 8 {
			t.Fatalf("fixture line %d has %d fields, want 8: %q", lineNumber+1, len(fields), line)
		}
		var isDefault bool
		if isDefault, err = strconv.ParseBool(fields[1]); err != nil {
			t.Fatalf("fixture line %d has invalid default flag: %v", lineNumber+1, err)
		}
		parseInt := func(index int) int64 {
			t.Helper()
			value, parseErr := strconv.ParseInt(fields[index], 10, 64)
			if parseErr != nil {
				t.Fatalf("fixture line %d has invalid integer at column %d: %v", lineNumber+1, index+1, parseErr)
			}
			return value
		}
		var rows A.MSX
		if err := json.Unmarshal([]byte(fields[5]), &rows); err != nil {
			t.Fatalf("fixture line %d has invalid rows JSON: %v", lineNumber+1, err)
		}
		var destination M.SX
		if err := json.Unmarshal([]byte(fields[6]), &destination); err != nil {
			t.Fatalf("fixture line %d has invalid seed JSON: %v", lineNumber+1, err)
		}
		model := &TableModel{
			CacheName: "query-params-msx-" + fields[0],
			Fields: []FieldModel{
				{Key: "id"},
				{Key: "name", Label: "Name", HtmlLabel: "HTML Name", FormLabel: "Form Name", GridLabel: "Grid Name", FormTooltip: "Name hint", Type: "text", FormType: "email", GridType: "cell", HtmlSubType: "select:roles", Required: true},
				{Key: "created_at"},
				{Key: "hidden", Hide: true},
			},
		}
		model.Select()
		params := &QueryParams{
			Rows:      rows,
			Count:     parseInt(2),
			Offset:    parseInt(3),
			Limit:     parseInt(4),
			Model:     model,
			IsDefault: isDefault,
		}
		params.ToMSX(destination)
		got, err := json.Marshal(destination)
		if err != nil {
			t.Fatalf("fixture line %d marshal result: %v", lineNumber+1, err)
		}
		var want any
		if err := json.Unmarshal([]byte(fields[7]), &want); err != nil {
			t.Fatalf("fixture line %d has invalid expected JSON: %v", lineNumber+1, err)
		}
		wantJSON, err := json.Marshal(want)
		if err != nil {
			t.Fatalf("fixture line %d marshal expected JSON: %v", lineNumber+1, err)
		}
		if string(got) != string(wantJSON) {
			t.Errorf("fixture line %d result = %s, want %s", lineNumber+1, got, wantJSON)
		}
		cases++
	}
	if cases == 0 {
		t.Fatal("no QueryParams ToMSX parity fixture cases")
	}
}
