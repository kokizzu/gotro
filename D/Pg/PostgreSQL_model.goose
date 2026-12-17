import std;
import A from "../../A";
import S from "../../S";
import X from "../../X";

namespace Pg;

// FieldModel is the typed Goose form of Go's PostgreSQL field metadata.
root struct FieldModel {
    Label:       u8[>..] = [],
    HtmlLabel:   u8[>..] = [],
    FormLabel:   u8[>..] = [],
    GridLabel:   u8[>..] = [],
    GridFooter:  u8[>..] = [],
    FormTooltip: u8[>..] = [],
    Key:         u8[>..] = [],
    Type:        u8[>..] = [],
    SqlType:     u8[>..] = [],
    FormType:    u8[>..] = [],
    GridType:    u8[>..] = [],
    HtmlSubType: u8[>..] = [],
    CustomQuery: u8[>..] = [],
    Default:     u8[>..] = [],
    Min:         u8[>..] = [],
    Max:         u8[>..] = [],
    Hide:        bool    = false,
    SqlHide:     bool    = false,
    HtmlHide:    bool    = false,
    FormHide:    bool    = false,
    GridHide:    bool    = false,
    Required:    bool    = false,
    SqlColPos:   i64     = 0,
    NotDataCol:  bool    = false,
}

// TableModel stores table metadata and a per-instance SELECT cache. Goose root
// arrays are separately owned, so callers pass the packed fields array to the
// TableModel helpers rather than nesting one in this record.
root struct TableModel {
    CacheName:             u8[>..] = [],
    Joins:                 u8[>..] = [],
    WithAs:                u8[>..] = [],
    SelectCached:          bool    = false,
    SelectCacheText:       u8[>..] = [],
    SelectNoJoinCached:    bool    = false,
    SelectNoJoinCacheText: u8[>..] = [],
}

fn field_model_copy(source: const FieldModel&, destination: FieldModel&) {
    destination.Label = copy(source.Label);
    destination.HtmlLabel = copy(source.HtmlLabel);
    destination.FormLabel = copy(source.FormLabel);
    destination.GridLabel = copy(source.GridLabel);
    destination.GridFooter = copy(source.GridFooter);
    destination.FormTooltip = copy(source.FormTooltip);
    destination.Key = copy(source.Key);
    destination.Type = copy(source.Type);
    destination.SqlType = copy(source.SqlType);
    destination.FormType = copy(source.FormType);
    destination.GridType = copy(source.GridType);
    destination.HtmlSubType = copy(source.HtmlSubType);
    destination.CustomQuery = copy(source.CustomQuery);
    destination.Default = copy(source.Default);
    destination.Min = copy(source.Min);
    destination.Max = copy(source.Max);
    destination.Hide = source.Hide;
    destination.SqlHide = source.SqlHide;
    destination.HtmlHide = source.HtmlHide;
    destination.FormHide = source.FormHide;
    destination.GridHide = source.GridHide;
    destination.Required = source.Required;
    destination.SqlColPos = source.SqlColPos;
    destination.NotDataCol = source.NotDataCol;
}

fn model_map_append_string(builder: X::AnyMapBuilder&, key: const u8[:], value: const u8[:]) -> bool {
    let item = X::AnyString(value);
    return X::AnyMapAppendString(builder, key, item);
}

fn model_map_append_bool(builder: X::AnyMapBuilder&, key: const u8[:], value: bool) -> bool {
    let item = X::AnyBool(value);
    return X::AnyMapAppendString(builder, key, item);
}

fn model_map_append_int(builder: X::AnyMapBuilder&, key: const u8[:], value: i64) -> bool {
    let item = X::AnyInt(value);
    return X::AnyMapAppendString(builder, key, item);
}

fn model_coalesce3(first: const u8[:], second: const u8[:], third: const u8[:]) -> u8[>..] {
    if first.len > 0 { return str(first); }
    if second.len > 0 { return str(second); }
    return str(third);
}

fn model_coalesce4(first: const u8[:], second: const u8[:], third: const u8[:], fourth: const u8[:]) -> u8[>..] {
    if first.len > 0 { return str(first); }
    if second.len > 0 { return str(second); }
    if third.len > 0 { return str(third); }
    return str(fourth);
}

fn field_model_to_any(field: const FieldModel&) -> X::Any, bool {
    var builder = X::AnyMapBegin();
    if !model_map_append_string(builder, "label", field.Label) { return X::AnyInvalid(), false; }
    if !model_map_append_string(builder, "html_label", field.HtmlLabel) { return X::AnyInvalid(), false; }
    if !model_map_append_string(builder, "form_label", field.FormLabel) { return X::AnyInvalid(), false; }
    if !model_map_append_string(builder, "grid_label", field.GridLabel) { return X::AnyInvalid(), false; }
    if !model_map_append_string(builder, "grid_footer", field.GridFooter) { return X::AnyInvalid(), false; }
    if !model_map_append_string(builder, "form_tooltip", field.FormTooltip) { return X::AnyInvalid(), false; }
    if !model_map_append_string(builder, "key", field.Key) { return X::AnyInvalid(), false; }
    if !model_map_append_string(builder, "type", field.Type) { return X::AnyInvalid(), false; }
    if !model_map_append_string(builder, "sql_type", field.SqlType) { return X::AnyInvalid(), false; }
    if !model_map_append_string(builder, "form_type", field.FormType) { return X::AnyInvalid(), false; }
    if !model_map_append_string(builder, "grid_type", field.GridType) { return X::AnyInvalid(), false; }
    if !model_map_append_string(builder, "html_sub_type", field.HtmlSubType) { return X::AnyInvalid(), false; }
    if !model_map_append_string(builder, "custom_query", field.CustomQuery) { return X::AnyInvalid(), false; }
    if !model_map_append_string(builder, "default", field.Default) { return X::AnyInvalid(), false; }
    if !model_map_append_string(builder, "min", field.Min) { return X::AnyInvalid(), false; }
    if !model_map_append_string(builder, "max", field.Max) { return X::AnyInvalid(), false; }
    if !model_map_append_bool(builder, "hide", field.Hide) { return X::AnyInvalid(), false; }
    if !model_map_append_bool(builder, "sql_hide", field.SqlHide) { return X::AnyInvalid(), false; }
    if !model_map_append_bool(builder, "html_hide", field.HtmlHide) { return X::AnyInvalid(), false; }
    if !model_map_append_bool(builder, "form_hide", field.FormHide) { return X::AnyInvalid(), false; }
    if !model_map_append_bool(builder, "grid_hide", field.GridHide) { return X::AnyInvalid(), false; }
    if !model_map_append_bool(builder, "required", field.Required) { return X::AnyInvalid(), false; }
    if !model_map_append_int(builder, "sql_col_pos", field.SqlColPos) { return X::AnyInvalid(), false; }
    if !model_map_append_bool(builder, "not_data_col", field.NotDataCol) { return X::AnyInvalid(), false; }
    return X::AnyMapFinish(builder), true;
}

fn field_model_from_any(value: X::Any&, field: FieldModel&) -> bool {
    if X::AnyKind(value) != X::AnyKindMap { return false; }
    let key, key_found = X::AnyMapGetString(value, "key");
    if !key_found || X::AnyKind(key) != X::AnyKindString { return false; }
    field.Label = X::AnyMapGetStringValue(value, "label");
    field.HtmlLabel = X::AnyMapGetStringValue(value, "html_label");
    field.FormLabel = X::AnyMapGetStringValue(value, "form_label");
    field.GridLabel = X::AnyMapGetStringValue(value, "grid_label");
    field.GridFooter = X::AnyMapGetStringValue(value, "grid_footer");
    field.FormTooltip = X::AnyMapGetStringValue(value, "form_tooltip");
    field.Key = X::AnyMapGetStringValue(value, "key");
    field.Type = X::AnyMapGetStringValue(value, "type");
    field.SqlType = X::AnyMapGetStringValue(value, "sql_type");
    field.FormType = X::AnyMapGetStringValue(value, "form_type");
    field.GridType = X::AnyMapGetStringValue(value, "grid_type");
    field.HtmlSubType = X::AnyMapGetStringValue(value, "html_sub_type");
    field.CustomQuery = X::AnyMapGetStringValue(value, "custom_query");
    field.Default = X::AnyMapGetStringValue(value, "default");
    field.Min = X::AnyMapGetStringValue(value, "min");
    field.Max = X::AnyMapGetStringValue(value, "max");
    field.Hide = X::AnyMapGetBoolValue(value, "hide");
    field.SqlHide = X::AnyMapGetBoolValue(value, "sql_hide");
    field.HtmlHide = X::AnyMapGetBoolValue(value, "html_hide");
    field.FormHide = X::AnyMapGetBoolValue(value, "form_hide");
    field.GridHide = X::AnyMapGetBoolValue(value, "grid_hide");
    field.Required = X::AnyMapGetBoolValue(value, "required");
    field.SqlColPos = X::AnyMapGetIntValue(value, "sql_col_pos");
    field.NotDataCol = X::AnyMapGetBoolValue(value, "not_data_col");
    return true;
}

fn TableModelInit(model: TableModel&, cache_name: const u8[:], joins: const u8[:], with_as: const u8[:]) {
    model.CacheName = str(cache_name);
    model.Joins = str(joins);
    model.WithAs = str(with_as);
    model.SelectCached = false;
    model.SelectCacheText.clear();
    model.SelectNoJoinCached = false;
    model.SelectNoJoinCacheText.clear();
}

fn TableModelAppendField(model: TableModel&, fields: X::AnyArray&, field: const FieldModel&) -> bool {
    let value, valid = field_model_to_any(field);
    if !valid || !X::AnyArrayPush(fields, value) { return false; }
    model.SelectCached = false;
    model.SelectCacheText.clear();
    model.SelectNoJoinCached = false;
    model.SelectNoJoinCacheText.clear();
    return true;
}

fn TableModelFieldCount(fields: X::AnyArray&) -> i64 {
    return X::AnyArrayLen(fields);
}

fn TableModelFieldAt(fields: X::AnyArray&, index: i64, field: FieldModel&) -> bool {
    let value, found = X::AnyArrayAt(fields, index);
    if !found { return false; }
    return field_model_from_any(value, field);
}

fn TableModelFieldSet(model: TableModel&, fields: X::AnyArray&, index: i64, field: const FieldModel&) -> bool {
    let value, valid = field_model_to_any(field);
    if !valid || !X::AnyArraySet(fields, index, value) { return false; }
    model.SelectCached = false;
    model.SelectCacheText.clear();
    model.SelectNoJoinCached = false;
    model.SelectNoJoinCacheText.clear();
    return true;
}

fn TableModelFieldByKey(fields: X::AnyArray&, key: const u8[:], field: FieldModel&) -> bool {
    var found = false;
    for index in TableModelFieldCount(fields) {
        let current, current_found = X::AnyArrayAt(fields, index);
        if !current_found { return false; }
        if X::AnyMapGetStringValue(current, "key") == key {
            if !field_model_from_any(current, field) { return false; }
            found = true;
        }
    }
    return found;
}

fn FieldModelSqlColumn(field: FieldModel&) -> u8[>..] {
    var query: u8[>..] = [];
    if field.Key == "id" || field.Key == "is_deleted" || field.Key == "unique_id" {
        if field.CustomQuery.len == 0 { return str("x1.", field.Key); }
        return str("(", field.CustomQuery, ")");
    }
    if field.Key == "created_by" || field.Key == "deleted_by" || field.Key == "restored_by" || field.Key == "updated_by" {
        return str("x1.", field.Key);
    }
    if field.Key == "modified_at" || field.Key == "created_at" || field.Key == "deleted_at" || field.Key == "restored_at" || field.Key == "updated_at" {
        field.CustomQuery = str("EXTRACT(EPOCH FROM x1.", field.Key, ")");
        query = str(field.CustomQuery);
    } else if field.CustomQuery.len > 0 {
        query = str(field.CustomQuery);
    } else if field.NotDataCol {
        query = str("x1.", field.Key);
    } else {
        query = str("x1.data->>", S::Z(field.Key));
    }
    let type_name = S::IfEmpty(field.SqlType, field.Type);
    if type_name == "epoch" {
        let epoch_query = str("EXTRACT(EPOCH FROM ", query, ")::FLOAT");
        return epoch_query;
    }
    if type_name == "float2" || type_name == "float" || type_name == "datetime" || type_name == "date" {
        var cast: u8[>..] = [];
        cast.push('(');
        cast.append(query);
        cast.append(")::FLOAT");
        return cast;
    }
    if type_name == "int" || type_name == "integer" || type_name == "bigint" {
        var cast: u8[>..] = [];
        cast.push('(');
        cast.append(query);
        cast.append(")::BIGINT");
        return cast;
    }
    if type_name == "bool" {
        var cast: u8[>..] = [];
        cast.append("COALESCE(");
        cast.append(query);
        cast.append(" = 'true',false)");
        return cast;
    }
    return query;
}

fn TableModelJoinStr(model: TableModel&) -> u8[>..] { return str(model.Joins); }

fn TableModelQuery(model: TableModel&, fields: X::AnyArray&, table: const u8[:], ram_key: const u8[:]) -> u8[>..] {
    var query: u8[>..] = [];
    query.append(ram_key);
    query.push('\n');
    if model.WithAs.len > 0 { query.append("WITH "); }
    query.append(model.WithAs);
    query.append("\nSELECT ");
    query.append(TableModelSelect(model, fields));
    query.append("\nFROM ");
    query.append(table);
    query.append(" x1\n");
    query.append(model.Joins);
    query.push('\n');
    return query;
}

fn table_model_append_select(output: u8[>..]&, query: const u8[:], position: i64&) {
    if position > 1 { output.append("\n, "); }
    output.append(query);
    position++;
}

fn TableModelSelect(model: TableModel&, fields: X::AnyArray&) -> u8[>..] {
    if model.SelectCached { return str(model.SelectCacheText); }
    var output:   u8[>..] = [];
    var position: i64     = 1;
    for index in TableModelFieldCount(fields) {
        var field = FieldModel { .. };
        if !TableModelFieldAt(fields, index, field) { return []; }
        if field.Hide || field.SqlHide { continue; }
        if field.Key == "password" { continue; }
        if field.Key == "id" {
            table_model_append_select(output, str("x1.id::TEXT ", S::ZZ("id")), position);
            field.SqlColPos = position - 1;
            if !TableModelFieldSet(model, fields, index, field) { return []; }
            continue;
        }
        if field.Key == "wind_speed" || field.Key == "wind_speed_average" || field.Key == "wind_gust" {
            table_model_append_select(output, str("x1.", field.Key, " * 1.94384 ", S::ZZ(field.Key)), position);
            field.SqlColPos = position - 1;
            if !TableModelFieldSet(model, fields, index, field) { return []; }
            continue;
        }
        var sql_field = FieldModel { .. };
        field_model_copy(field, sql_field);
        if field.Key == "created_at" || field.Key == "modified_at" || field.Key == "updated_at" || field.Key == "deleted_at" || field.Key == "restored_at" {
            field.Type = "datetime";
            field.Label = S::ToTitle(S::Replace(field.Key, "_", " "));
        }
        if field.Key == "created_by" || field.Key == "deleted_by" || field.Key == "updated_by" || field.Key == "restored_by" {
            field.Label = S::ToTitle(S::Replace(field.Key, "_", " "));
        }
        let column = FieldModelSqlColumn(sql_field);
        table_model_append_select(output, str(column, " ", S::ZZ(field.Key)), position);
        field.SqlColPos = position - 1;
        if !TableModelFieldSet(model, fields, index, field) { return []; }
    }
    model.SelectCacheText = copy(output);
    model.SelectCached = true;
    return output;
}

fn TableModelSelectNoJoin(model: TableModel&, fields: X::AnyArray&) -> u8[>..] {
    if model.SelectNoJoinCached { return str(model.SelectNoJoinCacheText); }
    var output:   u8[>..] = [];
    var position: i64     = 1;
    for index in TableModelFieldCount(fields) {
        var field = FieldModel { .. };
        if !TableModelFieldAt(fields, index, field) { return []; }
        if field.Hide || field.SqlHide || field.Key == "password" { continue; }
        if field.Key == "id" {
            table_model_append_select(output, str("x1.id::TEXT ", S::ZZ("id")), position);
            field.SqlColPos = position - 1;
            if !TableModelFieldSet(model, fields, index, field) { return []; }
            continue;
        }
        var sql_field = FieldModel { .. };
        field_model_copy(field, sql_field);
        if field.Key == "created_at" || field.Key == "modified_at" || field.Key == "updated_at" || field.Key == "deleted_at" || field.Key == "restored_at" {
            field.Label = S::ToTitle(S::Replace(field.Key, "_", " "));
            field.Type = "datetime";
        }
        if sql_field.CustomQuery.len > 0 {
            if field.Type != sql_field.Type || field.Label != sql_field.Label {
                field.SqlColPos = sql_field.SqlColPos;
                if !TableModelFieldSet(model, fields, index, field) { return []; }
            }
            continue;
        }
        let column = FieldModelSqlColumn(sql_field);
        table_model_append_select(output, str(column, " ", S::ZZ(field.Key)), position);
        field.SqlColPos = position - 1;
        if !TableModelFieldSet(model, fields, index, field) { return []; }
    }
    model.SelectNoJoinCacheText = copy(output);
    model.SelectNoJoinCached = true;
    return output;
}

fn table_model_field_is_form_system_field(key: const u8[:]) -> bool {
    return key == "id" || key == "is_deleted" || key == "modified_at" || key == "unique_id" ||
        key == "created_at" || key == "updated_at" || key == "deleted_at" || key == "restored_at";
}

fn table_model_field_is_grid_system_field(key: const u8[:]) -> bool {
    return key == "id" || key == "is_deleted" || key == "modified_at";
}

fn TableModelFormFields(fields: X::AnyArray&, result: X::AnyArray&) -> bool {
    A::XClear(result);
    for index in TableModelFieldCount(fields) {
        var field = FieldModel { .. };
        if !TableModelFieldAt(fields, index, field) { return false; }
        if table_model_field_is_form_system_field(field.Key) || field.Hide || field.HtmlHide || field.FormHide { continue; }
        var builder = X::AnyMapBegin();
        if !model_map_append_string(builder, "key", field.Key) { return false; }
        if !model_map_append_string(builder, "label", model_coalesce3(field.FormLabel, field.HtmlLabel, field.Label)) { return false; }
        if !model_map_append_string(builder, "type", model_coalesce3(field.FormType, field.HtmlLabel, field.Type)) { return false; }
        if !model_map_append_string(builder, "tooltip", model_coalesce4(field.FormTooltip, field.FormLabel, field.HtmlLabel, field.Label)) { return false; }
        if field.Required && !model_map_append_bool(builder, "required", true) { return false; }
        if field.HtmlSubType.len > 0 && !model_map_append_string(builder, "sub_type", field.HtmlSubType) { return false; }
        let item = X::AnyMapFinish(builder);
        if !X::AnyArrayPush(result, item) { return false; }
    }
    return true;
}

fn TableModelGridFields(fields: X::AnyArray&, result: X::AnyArray&) -> bool {
    A::XClear(result);
    for index in TableModelFieldCount(fields) {
        var field = FieldModel { .. };
        if !TableModelFieldAt(fields, index, field) { return false; }
        if table_model_field_is_grid_system_field(field.Key) || field.Hide || field.HtmlHide || field.GridHide { continue; }
        if field.Key == "created_at" || field.Key == "updated_at" || field.Key == "deleted_at" || field.Key == "restored_at" {
            field.GridType = "datetime";
        }
        var builder = X::AnyMapBegin();
        if !model_map_append_string(builder, "key", field.Key) { return false; }
        if !model_map_append_string(builder, "label", model_coalesce3(field.GridLabel, field.HtmlLabel, field.Label)) { return false; }
        if !model_map_append_string(builder, "type", S::IfEmpty(field.GridType, field.Type)) { return false; }
        if field.GridFooter.len == 0 && !model_map_append_string(builder, "footer", field.GridFooter) { return false; }
        if field.HtmlSubType.len > 0 && !model_map_append_string(builder, "sub_type", field.HtmlSubType) { return false; }
        let item = X::AnyMapFinish(builder);
        if !X::AnyArrayPush(result, item) { return false; }
    }
    return true;
}
