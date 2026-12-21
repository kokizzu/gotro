import std;
import A from "../../A";
import C from "../../C";
import F from "../../F";
import I from "../../I";
import S from "../../S";
import X from "../../X";
import .PostgreSQL_model;

namespace Pg;

const ROWS_MAX_LIMIT: i64 = 2000;

// QueryParams stores the portable SQL-building state from Go's QueryParams.
// W.Posts parsing, model field storage, and W.Ajax output remain explicit
// caller responsibilities. QueryParamsSearch executes count and page queries,
// returning rows through a caller-owned JSON tree.
root struct QueryParams {
    Term:      u8[>..] = [],
    Offset:    i64     = 0,
    Limit:     i64     = 0,
    Count:     i64     = 0,
    IsDefault: bool    = false,

    WithAs:  u8[>..] = [],
    Where:   u8[>..] = [],
    Select:  u8[>..] = [],
    RamKey:  u8[>..] = [],
    From:    u8[>..] = [],
    Join:    u8[>..] = [],
    OrderBy: u8[>..] = [],
}

// QueryParamsInitDefault matches Go's NewQueryParams(nil, model) defaults.
fn QueryParamsInitDefault(params: QueryParams&) {
    params.Term.clear();
    params.Offset = 0;
    params.Limit = 10;
    params.Count = 0;
    params.IsDefault = true;
    params.WithAs.clear();
    params.Where.clear();
    params.Select.clear();
    params.RamKey.clear();
    params.From.clear();
    params.Join.clear();
    params.OrderBy.clear();
}

fn query_params_empty_filter_map() -> X::Any {
    let builder = X::AnyMapBegin();
    return X::AnyMapFinish(builder);
}

// QueryParamsFromPostFields mirrors NewQueryParams for a non-nil Go W.Posts
// value. The caller passes the owned string map produced by W2's
// RequestPostFields, and receives filters and orders separately because Goose
// root arrays cannot be nested in QueryParams. Malformed or wrong-root filter
// and order JSON become empty containers, matching Go's silent zero values.
// A non-map input is rejected without changing any output.
fn QueryParamsFromPostFields(
    params:      QueryParams&,
    post_fields: X::Any&,
    filters:     X::Any&,
    orders:      X::AnyArray&,
) -> bool {
    let _, fields_valid = X::AnyMapLen(post_fields);
    if !fields_valid { return false; }

    let term = X::AnyMapGetStringValue(post_fields, "term");
    let offset_text = X::AnyMapGetStringValue(post_fields, "offset");
    let limit_text = X::AnyMapGetStringValue(post_fields, "limit");
    let filter_text = X::AnyMapGetStringValue(post_fields, "filter");
    let order_text = X::AnyMapGetStringValue(post_fields, "order");

    var next_filters = query_params_empty_filter_map();
    if filter_text.len > 0 {
        let parsed_filter, parsed_filter_valid = X::AnyFromJson(filter_text);
        if parsed_filter_valid && X::AnyKind(parsed_filter) == X::AnyKindMap {
            next_filters = copy(parsed_filter);
        }
    }

    var next_orders: X::AnyArray = X::AnyArray { .. };
    if order_text.len > 0 {
        let parsed_order, _order_valid = S::Json5AsStrArr(order_text);
        for index in A::StringListLen(parsed_order) {
            let order_item = X::AnyString(A::StringListAt(parsed_order, index));
            if !X::AnyArrayPush(next_orders, order_item) { return false; }
        }
    }

    QueryParamsInitDefault(params);
    params.IsDefault = false;
    params.Term = str(term);
    params.Offset = S::ToI(offset_text);
    params.Limit = S::ToI(limit_text);
    filters = copy(next_filters);
    A::XClear(orders);
    for index in X::AnyArrayLen(next_orders) {
        let order_item, order_valid = X::AnyArrayAt(next_orders, index);
        if !order_valid || !X::AnyArrayPush(orders, order_item) { return false; }
    }
    return true;
}

fn query_params_array_to_any(values: X::AnyArray&) -> X::Any, bool {
    let encoded, encoded_valid = X::AnyArrayToMsgpChecked(values);
    if !encoded_valid { return X::AnyInvalid(), false; }
    return X::AnyFromMsgp(encoded);
}

// QueryParamsToAnyMap mirrors QueryParams.ToMSX using explicit dynamic values.
// rows contains the result maps and fields contains the model's field metadata.
// Existing destination keys are preserved; form_fields and grid_fields are
// refreshed only for default queries, matching Go's ToMSX behavior.
fn QueryParamsToAnyMap(
    params:      QueryParams&,
    fields:      X::AnyArray&,
    rows:        X::AnyArray&,
    destination: X::Any&,
) -> bool {
    let _, destination_valid = X::AnyMapLen(destination);
    if !destination_valid { return false; }

    let rows_value, rows_valid = query_params_array_to_any(rows);
    if !rows_valid { return false; }
    var updated = copy(destination);
    if !X::AnyMapSetString(updated, "rows", rows_value) { return false; }
    var count_value = X::AnyInt(params.Count);
    if !X::AnyMapSetString(updated, "count", count_value) { return false; }
    var offset_value = X::AnyInt(params.Offset);
    if !X::AnyMapSetString(updated, "offset", offset_value) { return false; }
    var limit_value = X::AnyInt(params.Limit);
    if !X::AnyMapSetString(updated, "limit", limit_value) { return false; }

    if params.IsDefault {
        var form_fields: X::AnyArray = X::AnyArray { .. };
        if !TableModelFormFields(fields, form_fields) { return false; }
        let form_value, form_valid = query_params_array_to_any(form_fields);
        if !form_valid || !X::AnyMapSetString(updated, "form_fields", form_value) { return false; }

        var grid_fields: X::AnyArray = X::AnyArray { .. };
        if !TableModelGridFields(fields, grid_fields) { return false; }
        let grid_value, grid_valid = query_params_array_to_any(grid_fields);
        if !grid_valid || !X::AnyMapSetString(updated, "grid_fields", grid_value) { return false; }
    }

    destination = copy(updated);
    return true;
}

// QueryParamsToMSX is the Go-named response adapter for QueryParams.ToMSX.
// Goose stores the heterogeneous destination as an explicit X::Any map and
// takes rows and model fields separately because its root arrays cannot be
// nested in QueryParams.
fn QueryParamsToMSX(
    params:      QueryParams&,
    fields:      X::AnyArray&,
    rows:        X::AnyArray&,
    destination: X::Any&,
) -> bool {
    return QueryParamsToAnyMap(params, fields, rows, destination);
}

// QueryParamsToAjax mirrors QueryParams.ToAjax using Goose's X::Any Ajax map.
fn QueryParamsToAjax(
    params: QueryParams&,
    fields: X::AnyArray&,
    rows:   X::AnyArray&,
    ajax:   X::Any&,
) -> bool {
    return QueryParamsToAnyMap(params, fields, rows, ajax);
}

fn query_params_numeral_suffix(typ: const u8[:], value: const u8[:]) -> u8[>..] {
    if value.len == 0 { return []; }
    var operator: u8[>..] = [];
    var start_parse = 0;
    if C::IsDigit(value[0]) {
        operator = "=";
    } else if value.len > 1 && (value[0] == '<' || value[0] == '>') {
        start_parse = if value[1] == '=' { 2 } else { 1 };
        operator = str(value[0..start_parse]);
    } else {
        return [];
    }
    if typ == "integer" || typ == "int" {
        return str("::BIGINT", operator, I::ToS(S::ToI(value[start_parse..])));
    }
    return str("::FLOAT", operator, F::ToS(S::ToF(value[start_parse..])));
}

fn query_params_filter_criteria(field: FieldModel&, key: const u8[:]) -> u8[>..] {
    if field.CustomQuery.len > 0 { return str("(", field.CustomQuery, ")"); }
    if field.NotDataCol { return str("(x1.", key, ")"); }
    return str("(x1.data->>", S::Z(key), ")");
}

fn query_params_append_or(target: u8[>..]&, part: const u8[:], count: i64&) {
    if count > 0 { target.append(") OR ("); }
    target.append(part);
    count++;
}

fn query_params_append_and(target: u8[>..]&, part: const u8[:], count: i64&) {
    if count > 0 { target.append(") AND ("); }
    target.append(part);
    count++;
}

// QueryParamsPrepareSearch builds WHERE and ORDER BY state and clamps LIMIT.
// filters must be a string-keyed X::Any map and orders a string X::AnyArray.
// It preserves Go's literal SQL formatting for compatibility with existing
// callers; filter keys are accepted only when present in the trusted model.
fn QueryParamsPrepareSearch(
    params:  QueryParams&,
    model:   TableModel&,
    fields:  X::AnyArray&,
    filters: X::Any&,
    orders:  X::AnyArray&,
) -> bool {
    params.RamKey = str(params.RamKey, ":", I::ToS(params.Offset), ":", I::ToS(params.Limit));
    if params.Limit < 1 { params.Limit = 1; }
    else if params.Limit > ROWS_MAX_LIMIT { params.Limit = ROWS_MAX_LIMIT; }

    let filter_count, filters_valid = X::AnyMapLen(filters);
    if !filters_valid { return false; }
    for filter_index in filter_count {
        let filter_key, filter_value, entry_valid = X::AnyMapEntry(filters, filter_index);
        if !entry_valid { return false; }
        if X::AnyKind(filter_key) != X::AnyKindString { continue; }
        let key = X::ToS(filter_key);
        let value_text = X::ToS(filter_value);
        let value_parts = S::Split(value_text, "|");
        var where_add: u8[>..] = [];
        var where_add_count = 0;
        var field = FieldModel { .. };
        let field_found = TableModelFieldByKey(fields, key, field);
        var criteria = query_params_filter_criteria(field, key);

        if key == "is_deleted" && !field.NotDataCol {
            if value_text == "true" || value_text == "false" {
                params.Where = str(params.Where, " AND x1.is_deleted = ", value_text);
            }
            continue;
        }
        if !field_found || field.Key.len == 0 { continue; }

        if field.GridType == "filled" {
            if value_text == "true" || value_text == "false" {
                params.Where = str(
                    params.Where,
                    " AND COALESCE(",
                    criteria,
                    ",'') ",
                    S::IfElse(value_text == "true", "<>", "="),
                    " ''",
                );
            }
            continue;
        }
        if field.Key == "id" {
            field.Type = "int";
            criteria = "x1.id";
        }

        if field.Type == "bool" {
            if value_parts.len != 1 { continue; }
            if value_parts[0] == "true" {
                query_params_append_or(where_add, str(criteria, " = 'true'"), where_add_count);
            } else if value_parts[0] == "false" {
                query_params_append_or(where_add, str(criteria, " <> 'true'"), where_add_count);
            }
        } else if field.Type == "int" || field.Type == "integer" || field.Type == "float" ||
            field.Type == "float2" || field.Type == "date" || field.Type == "datetime" {
            for value_part in value_parts {
                let trimmed_part = S::Trim(value_part);
                if trimmed_part.len == 0 { continue; }
                let comparisons = S::Split(trimmed_part, " ");
                var and_terms: u8[>..] = [];
                var and_count = 0;
                for comparison in comparisons {
                    if comparison.len == 0 { continue; }
                    let suffix = query_params_numeral_suffix(field.Type, comparison);
                    if suffix.len > 0 {
                        query_params_append_and(and_terms, str(criteria, suffix), and_count);
                    }
                }
                if and_count > 0 {
                    var grouped: u8[>..] = [];
                    grouped.push('(');
                    grouped.append(and_terms);
                    grouped.push(')');
                    query_params_append_or(where_add, grouped, where_add_count);
                }
            }
        } else if field.Type == "json" {
            for value_part in value_parts {
                let trimmed_part = S::Trim(value_part);
                if trimmed_part.len > 0 {
                    query_params_append_or(where_add, str(criteria, " ILIKE ", S::ZJLIKE(trimmed_part)), where_add_count);
                }
            }
        } else if field.Type != "separator" {
            for value_part in value_parts {
                let trimmed_part = S::Trim(value_part);
                if trimmed_part.len > 0 {
                    query_params_append_or(where_add, str(criteria, " ILIKE ", S::ZLIKE(trimmed_part)), where_add_count);
                }
            }
        }
        if where_add_count > 0 {
            params.Where = str(params.Where, " AND ((", where_add, ")) ");
        }
    }

    let order_count = X::AnyArrayLen(orders);
    if order_count > 0 { params.OrderBy.clear(); }
    for order_index in order_count {
        let order_value, order_valid = X::AnyArrayAt(orders, order_index);
        if !order_valid { return false; }
        if X::AnyKind(order_value) != X::AnyKindString { continue; }
        let order_text = X::ToS(order_value);
        if S::Trim(order_text).len == 0 { continue; }
        let direction = order_text[0];
        let key = order_text[1..];
        var field = FieldModel { .. };
        if !TableModelFieldByKey(fields, key, field) || field.Key.len == 0 { continue; }
        if params.OrderBy.len > 0 { params.OrderBy.append(", "); }
        if field.SqlColPos > 0 { params.OrderBy.append(I::ToS(field.SqlColPos)); }
        else { params.OrderBy.append(FieldModelSqlColumn(field)); }
        if direction == '-' { params.OrderBy.append(" DESC"); }
    }
    return true;
}

// QueryParamsCountSQL returns the count statement after PrepareSearch.
fn QueryParamsCountSQL(params: QueryParams&, model: TableModel&) -> u8[>..] {
    let with_as = query_params_with_as(params, model);
    var query: u8[>..] = [];
    query.append(" -- ");
    query.append(params.RamKey);
    query.append("_Count\n");
    query.append(with_as);
    query.append("\nSELECT COUNT(*)\n");
    query.append(params.From);
    query.append(" \n\t-- qp.Join\n\t");
    query.append(params.Join);
    query.append(" \n\t-- qp.Model.Joins\n");
    query.append(TableModelJoinStr(model));
    query.append("\nWHERE 1=1\n");
    query.append(params.Where);
    return query;
}

fn query_params_with_as(params: QueryParams&, model: TableModel&) -> u8[>..] {
    var with_as = str(params.WithAs);
    if model.WithAs.len > 0 {
        if with_as.len > 0 {
            let appended = str(with_as, ", ", model.WithAs);
            with_as = copy(appended);
        } else {
            with_as = str("WITH ", model.WithAs);
        }
    }
    return with_as;
}

// QueryParamsDataSQL applies Go's count-based offset correction and returns
// the page query. count is the result from running QueryParamsCountSQL.
fn QueryParamsDataSQL(params: QueryParams&, model: TableModel&, count: i64) -> u8[>..] {
    params.Count = count;
    if params.Limit < 1 { params.Limit = 1; }
    else if params.Limit > ROWS_MAX_LIMIT { params.Limit = ROWS_MAX_LIMIT; }
    if params.Offset < 0 { params.Offset = 0; }
    else if params.Offset >= params.Count { params.Offset = params.Count / params.Limit * params.Limit; }
    let order_by = S::IfEmpty(params.OrderBy, "x1.id");
    var query: u8[>..] = [];
    query.append(" -- ");
    query.append(params.RamKey);
    query.push('\n');
    query.append(query_params_with_as(params, model));
    query.append("\nSELECT ");
    query.append(params.Select);
    query.push('\n');
    query.append(params.From);
    query.append(" \n\t-- qp.Join\n\t");
    query.append(params.Join);
    query.append(" \n\t-- qp.Model.Joins\n");
    query.append(TableModelJoinStr(model));
    query.append("\nWHERE 1=1\n");
    query.append(params.Where);
    query.append("\nORDER BY ");
    query.append(order_by);
    query.append(", x1.id\nLIMIT ");
    query.append(I::ToS(params.Limit));
    if params.Offset > 0 {
        query.append(" OFFSET ");
        query.append(I::ToS(params.Offset));
    }
    return query;
}

// QueryParamsSearch prepares and executes the count and page queries. On
// success params.Count, params.Offset, and params.Limit contain the effective
// pagination values and rows owns a JSON array of row objects. A false result
// with no errors means the count result was absent/invalid or row JSON could
// not be parsed; database errors are returned unchanged.
fn QueryParamsSearch(
    adapter: Adapter&,
    params:  QueryParams&,
    model:   TableModel&,
    fields:  X::AnyArray&,
    filters: X::Any&,
    orders:  X::AnyArray&,
    rows:    S::JsonTree&,
) -> bool, pg::Error[] {
    if !QueryParamsPrepareSearch(params, model, fields, filters, orders) { return false, []; }
    let count, count_valid, count_errors = QInt(adapter, QueryParamsCountSQL(params, model));
    if count_errors.len > 0 { return false, count_errors; }
    if !count_valid { return false, []; }
    let data_sql = QueryParamsDataSQL(params, model, count);
    return QMapArrayTree(adapter, data_sql, rows);
}
