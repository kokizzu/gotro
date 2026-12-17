package Pg

import "testing"

func TestFieldModelSqlColumnOracle(t *testing.T) {
	cases := []struct {
		name  string
		field FieldModel
		want  string
	}{
		{name: "system id custom expression", field: FieldModel{Key: "id", CustomQuery: "MAX(x1.id)"}, want: "(MAX(x1.id))"},
		{name: "audit actor ignores custom expression", field: FieldModel{Key: "created_by", CustomQuery: "ignored"}, want: "x1.created_by"},
		{name: "timestamp epoch", field: FieldModel{Key: "created_at", Type: "datetime"}, want: "(EXTRACT(EPOCH FROM x1.created_at))::FLOAT"},
		{name: "typed data integer", field: FieldModel{Key: "score", Type: "integer"}, want: "(x1.data->>'score')::BIGINT"},
		{name: "typed base float", field: FieldModel{Key: "score", Type: "float2", NotDataCol: true}, want: "(x1.score)::FLOAT"},
		{name: "boolean", field: FieldModel{Key: "active", Type: "bool"}, want: "COALESCE(x1.data->>'active' = 'true',false)"},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if got := tc.field.SqlColumn(); got != tc.want {
				t.Fatalf("SqlColumn() = %q, want %q", got, tc.want)
			}
		})
	}
}

func TestTableModelSqlOracle(t *testing.T) {
	tm := TableModel{
		CacheName: "goose-model-select-oracle",
		WithAs:    "active AS (SELECT 1)",
		Joins:     "LEFT JOIN groups g ON g.id=x1.group_id",
		Fields: []FieldModel{
			{Key: "id"},
			{Key: "name", Type: "text"},
			{Key: "created_at"},
			{Key: "wind_speed"},
			{Key: "password"},
			{Key: "hidden", Hide: true},
			{Key: "score", Type: "integer", NotDataCol: true, CustomQuery: "COALESCE(x1.score, 0)"},
		},
	}
	wantSelect := "x1.id::TEXT \"id\"\n, x1.data->>'name' \"name\"\n, EXTRACT(EPOCH FROM x1.created_at) \"created_at\"\n, x1.wind_speed * 1.94384 \"wind_speed\"\n, (COALESCE(x1.score, 0))::BIGINT \"score\""
	if got := tm.Select(); got != wantSelect {
		t.Fatalf("Select() = %q, want %q", got, wantSelect)
	}
	for key, wantPos := range map[string]int{"id": 1, "name": 2, "created_at": 3, "wind_speed": 4, "score": 5, "password": 0, "hidden": 0} {
		if got := tm.FieldModel_ByKey(key).SqlColPos; got != wantPos {
			t.Errorf("field %q SqlColPos = %d, want %d", key, got, wantPos)
		}
	}
	if got := tm.FieldModel_ByKey("created_at"); got.Type != "datetime" || got.Label != "Created At" || got.CustomQuery != "" {
		t.Errorf("created_at field after Select() = %#v", got)
	}
	wantQuery := "records:1\nWITH active AS (SELECT 1)\nSELECT " + wantSelect + "\nFROM records x1\nLEFT JOIN groups g ON g.id=x1.group_id\n"
	if got := tm.Query("records", "records:1"); got != wantQuery {
		t.Fatalf("Query() = %q, want %q", got, wantQuery)
	}
	if got := tm.JoinStr(); got != tm.Joins {
		t.Fatalf("JoinStr() = %q, want %q", got, tm.Joins)
	}

	noJoin := TableModel{CacheName: "goose-model-nojoin-oracle", Fields: []FieldModel{
		{Key: "id"}, {Key: "name"}, {Key: "created_at"}, {Key: "custom", CustomQuery: "x1.custom_value"},
	}}
	wantNoJoin := "x1.id::TEXT \"id\"\n, x1.data->>'name' \"name\"\n, EXTRACT(EPOCH FROM x1.created_at) \"created_at\""
	if got := noJoin.SelectNoJoin(); got != wantNoJoin {
		t.Fatalf("SelectNoJoin() = %q, want %q", got, wantNoJoin)
	}
}

func TestTableModelFormGridOracle(t *testing.T) {
	tm := TableModel{CacheName: "goose-model-form-grid-oracle", Fields: []FieldModel{
		{Key: "id"},
		{Key: "name", Label: "Name", HtmlLabel: "HTML Name", FormLabel: "Form Name", GridLabel: "Grid Name", FormTooltip: "Name hint", Type: "text", FormType: "email", GridType: "cell", HtmlSubType: "select:roles", Required: true},
		{Key: "created_at"},
		{Key: "hidden", Hide: true},
	}}
	tm.Select()
	form := tm.FormFields()
	if len(form) != 1 || form[0]["key"] != "name" || form[0]["label"] != "Form Name" || form[0]["type"] != "email" || form[0]["tooltip"] != "Name hint" || form[0]["required"] != true || form[0]["sub_type"] != "select:roles" {
		t.Fatalf("FormFields() = %#v", form)
	}
	grid := tm.GridFields()
	if len(grid) != 2 || grid[0]["key"] != "name" || grid[0]["label"] != "Grid Name" || grid[0]["type"] != "cell" || grid[0]["footer"] != "" || grid[0]["sub_type"] != "select:roles" {
		t.Fatalf("GridFields() name field = %#v", grid)
	}
	if grid[1]["key"] != "created_at" || grid[1]["label"] != "Created At" || grid[1]["type"] != "datetime" {
		t.Fatalf("GridFields() created_at field = %#v", grid[1])
	}
}
