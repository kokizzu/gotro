import std;
import A from "../../A";
import B from "../../B";
import dictionary;
import F from "../../F";
import I from "../../I";
import L from "../../L";
import S from "../../S";
import Dummy from "../Dummy";
import T from "../../T";
import X from "../../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import Pg from ".";
import .PostgreSQL_model;
import M from "../../M";
import RamCache from "../RamCache";
import os;

fn main() {
    var id_field = Pg::FieldModel { Key: "id", .. };
    let id_sql = Pg::FieldModelSqlColumn(id_field);
    assert(id_sql == "x1.id");

    var timestamp_field = Pg::FieldModel { Key: "created_at", Type: "datetime", .. };
    let timestamp_sql = Pg::FieldModelSqlColumn(timestamp_field);
    assert(timestamp_sql == "(EXTRACT(EPOCH FROM x1.created_at))::FLOAT");
    assert(timestamp_field.CustomQuery == "EXTRACT(EPOCH FROM x1.created_at)");

    var model = Pg::TableModel { .. };
    var model_fields: X::AnyArray = X::AnyArray { .. };
    Pg::TableModelInit(model, "model-test", "LEFT JOIN groups g ON g.id=x1.group_id", "active AS (SELECT 1)");
    var id_model_field = Pg::FieldModel { Key: "id", .. };
    var name_model_field = Pg::FieldModel { Key: "name", Type: "text", .. };
    var created_model_field = Pg::FieldModel { Key: "created_at", .. };
    var wind_model_field = Pg::FieldModel { Key: "wind_speed", .. };
    var password_model_field = Pg::FieldModel { Key: "password", .. };
    var hidden_model_field = Pg::FieldModel { Key: "hidden", Hide: true, .. };
    var score_model_field = Pg::FieldModel { Key: "score", Type: "integer", NotDataCol: true, CustomQuery: "COALESCE(x1.score, 0)", .. };
    assert(Pg::TableModelAppendField(model, model_fields, id_model_field));
    assert(Pg::TableModelAppendField(model, model_fields, name_model_field));
    assert(Pg::TableModelAppendField(model, model_fields, created_model_field));
    assert(Pg::TableModelAppendField(model, model_fields, wind_model_field));
    assert(Pg::TableModelAppendField(model, model_fields, password_model_field));
    assert(Pg::TableModelAppendField(model, model_fields, hidden_model_field));
    assert(Pg::TableModelAppendField(model, model_fields, score_model_field));
    let want_select = "x1.id::TEXT \"id\"\n, x1.data->>'name' \"name\"\n, EXTRACT(EPOCH FROM x1.created_at) \"created_at\"\n, x1.wind_speed * 1.94384 \"wind_speed\"\n, (COALESCE(x1.score, 0))::BIGINT \"score\"";
    assert(Pg::TableModelSelect(model, model_fields) == want_select);
    assert(Pg::TableModelJoinStr(model) == "LEFT JOIN groups g ON g.id=x1.group_id");
    var created_at: Pg::FieldModel = Pg::FieldModel { .. };
    let found = Pg::TableModelFieldByKey(model_fields, "created_at", created_at);
    assert(found && created_at.SqlColPos == 3 && created_at.Type == "datetime" && created_at.Label == "Created At");
    assert(created_at.CustomQuery == "");
    let query = Pg::TableModelQuery(model, model_fields, "records", "records:1");
    assert(query == str("records:1\nWITH active AS (SELECT 1)\nSELECT ", want_select, "\nFROM records x1\nLEFT JOIN groups g ON g.id=x1.group_id\n"));

    var no_join = Pg::TableModel { .. };
    var no_join_fields: X::AnyArray = X::AnyArray { .. };
    Pg::TableModelInit(no_join, "model-nojoin", "", "");
    var no_join_id = Pg::FieldModel { Key: "id", .. };
    var no_join_name = Pg::FieldModel { Key: "name", .. };
    var no_join_timestamp = Pg::FieldModel { Key: "created_at", .. };
    var no_join_custom = Pg::FieldModel { Key: "custom", CustomQuery: "x1.custom_value", .. };
    assert(Pg::TableModelAppendField(no_join, no_join_fields, no_join_id));
    assert(Pg::TableModelAppendField(no_join, no_join_fields, no_join_name));
    assert(Pg::TableModelAppendField(no_join, no_join_fields, no_join_timestamp));
    assert(Pg::TableModelAppendField(no_join, no_join_fields, no_join_custom));
    assert(Pg::TableModelSelectNoJoin(no_join, no_join_fields) == "x1.id::TEXT \"id\"\n, x1.data->>'name' \"name\"\n, EXTRACT(EPOCH FROM x1.created_at) \"created_at\"");

    var form_grid = Pg::TableModel { .. };
    var form_grid_fields: X::AnyArray = X::AnyArray { .. };
    Pg::TableModelInit(form_grid, "model-form-grid", "", "");
    var form_id = Pg::FieldModel { Key: "id", .. };
    var form_name = Pg::FieldModel {
        Key:         "name", Label: "Name", HtmlLabel: "HTML Name", FormLabel: "Form Name", GridLabel: "Grid Name",
        FormTooltip: "Name hint", Type: "text", FormType: "email", GridType: "cell", HtmlSubType: "select:roles", Required: true, ..
    };
    var form_created_at = Pg::FieldModel { Key: "created_at", .. };
    var form_hidden = Pg::FieldModel { Key: "hidden", Hide: true, .. };
    assert(Pg::TableModelAppendField(form_grid, form_grid_fields, form_id));
    assert(Pg::TableModelAppendField(form_grid, form_grid_fields, form_name));
    assert(Pg::TableModelAppendField(form_grid, form_grid_fields, form_created_at));
    assert(Pg::TableModelAppendField(form_grid, form_grid_fields, form_hidden));
    assert(Pg::TableModelSelect(form_grid, form_grid_fields) != "");
    var form: X::AnyArray = X::AnyArray { .. };
    let form_ok = Pg::TableModelFormFields(form_grid_fields, form);
    let form_count = X::AnyArrayLen(form);
    assert(form_ok && form_count == 1);
    let form_item, form_item_ok = X::AnyArrayAt(form, 0);
    assert(form_item_ok && X::AnyMapGetStringValue(form_item, "key") == "name");
    assert(X::AnyMapGetStringValue(form_item, "label") == "Form Name");
    assert(X::AnyMapGetStringValue(form_item, "type") == "email");
    assert(X::AnyMapGetStringValue(form_item, "tooltip") == "Name hint");
    assert(X::AnyMapGetBoolValue(form_item, "required"));
    assert(X::AnyMapGetStringValue(form_item, "sub_type") == "select:roles");

    var grid: X::AnyArray = X::AnyArray { .. };
    let grid_ok = Pg::TableModelGridFields(form_grid_fields, grid);
    assert(grid_ok && X::AnyArrayLen(grid) == 2);
    let grid_name, grid_name_ok = X::AnyArrayAt(grid, 0);
    assert(grid_name_ok && X::AnyMapGetStringValue(grid_name, "key") == "name");
    assert(X::AnyMapGetStringValue(grid_name, "label") == "Grid Name");
    assert(X::AnyMapGetStringValue(grid_name, "type") == "cell");
    assert(X::AnyMapGetStringValue(grid_name, "footer") == "");
    assert(X::AnyMapGetStringValue(grid_name, "sub_type") == "select:roles");
    let grid_created_at, grid_created_at_ok = X::AnyArrayAt(grid, 1);
    assert(grid_created_at_ok && X::AnyMapGetStringValue(grid_created_at, "key") == "created_at");
    assert(X::AnyMapGetStringValue(grid_created_at, "label") == "Created At");
    assert(X::AnyMapGetStringValue(grid_created_at, "type") == "datetime");

    var cached_model = Pg::TableModel { .. };
    var cached_fields: X::AnyArray = X::AnyArray { .. };
    Pg::TableModelInit(cached_model, "model-cache-invalidation", "", "");
    var cached_name = Pg::FieldModel { Key: "name", Type: "text", .. };
    assert(Pg::TableModelAppendField(cached_model, cached_fields, cached_name));
    assert(Pg::TableModelSelect(cached_model, cached_fields) == "x1.data->>'name' \"name\"");
    var updated_name = Pg::FieldModel { Key: "name", Type: "text", CustomQuery: "UPPER(x1.data->>'name')", .. };
    assert(Pg::TableModelFieldSet(cached_model, cached_fields, 0, updated_name));
    assert(Pg::TableModelSelect(cached_model, cached_fields) == "UPPER(x1.data->>'name') \"name\"");
}
