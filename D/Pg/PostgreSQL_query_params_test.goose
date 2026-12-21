import std;
import A from "../../A";
import B from "../../B";
import C from "../../C";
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
import tls from "SorinS/tlsgoose@v0.9.5";
import entropy from "SorinS/entropygoose@v0.9.5";
import bignum from "SorinS/bigmongoose@v0.9.5";
import asn1 from "SorinS/asn1goose@v0.9.5";
import x509 from "SorinS/x509goose@v0.9.5";
import tls.handshake;
import tls.record;
import x509.pool;
import PgTls from "./PgTls";
import Pg from ".";
import .PostgreSQL_model;
import .PostgreSQL_query_params;
import M from "../../M";
import RamCache from "../RamCache";
import os;

fn test_query_params_model(model: Pg::TableModel&, fields: X::AnyArray&) {
    Pg::TableModelInit(model, "query-params-test", "LEFT JOIN groups g ON g.id=x1.group_id", "model_cte AS (SELECT 1)");
    var id = Pg::FieldModel { Key: "id", .. };
    var name = Pg::FieldModel { Key: "name", Type: "text", .. };
    var score = Pg::FieldModel { Key: "score", Type: "integer", .. };
    var active = Pg::FieldModel { Key: "active", Type: "bool", .. };
    var json_data = Pg::FieldModel { Key: "json_data", Type: "json", .. };
    var filled = Pg::FieldModel { Key: "filled", GridType: "filled", .. };
    var is_deleted = Pg::FieldModel { Key: "is_deleted", .. };
    var price = Pg::FieldModel { Key: "price", Type: "float", .. };
    var price2 = Pg::FieldModel { Key: "price2", Type: "float2", .. };
    var event_date = Pg::FieldModel { Key: "event_date", Type: "date", .. };
    var plain_rank = Pg::FieldModel { Key: "plain_rank", Type: "integer", NotDataCol: true, .. };
    var custom_name = Pg::FieldModel { Key: "custom_name", Type: "text", CustomQuery: "LOWER(x1.name)", .. };
    var separator = Pg::FieldModel { Key: "separator", Type: "separator", .. };
    assert(Pg::TableModelAppendField(model, fields, id));
    assert(Pg::TableModelAppendField(model, fields, name));
    assert(Pg::TableModelAppendField(model, fields, score));
    assert(Pg::TableModelAppendField(model, fields, active));
    assert(Pg::TableModelAppendField(model, fields, json_data));
    assert(Pg::TableModelAppendField(model, fields, filled));
    assert(Pg::TableModelAppendField(model, fields, is_deleted));
    assert(Pg::TableModelAppendField(model, fields, price));
    assert(Pg::TableModelAppendField(model, fields, price2));
    assert(Pg::TableModelAppendField(model, fields, event_date));
    assert(Pg::TableModelAppendField(model, fields, plain_rank));
    assert(Pg::TableModelAppendField(model, fields, custom_name));
    assert(Pg::TableModelAppendField(model, fields, separator));
}

fn test_query_params_output_model(model: Pg::TableModel&, fields: X::AnyArray&) {
    Pg::TableModelInit(model, "query-params-msx", "", "");
    var id = Pg::FieldModel { Key: "id", .. };
    var name = Pg::FieldModel {
        Key:         "name", Label: "Name", HtmlLabel: "HTML Name", FormLabel: "Form Name", GridLabel: "Grid Name",
        FormTooltip: "Name hint", Type: "text", FormType: "email", GridType: "cell", HtmlSubType: "select:roles", Required: true, ..
    };
    var created_at = Pg::FieldModel { Key: "created_at", .. };
    var hidden = Pg::FieldModel { Key: "hidden", Hide: true, .. };
    assert(Pg::TableModelAppendField(model, fields, id));
    assert(Pg::TableModelAppendField(model, fields, name));
    assert(Pg::TableModelAppendField(model, fields, created_at));
    assert(Pg::TableModelAppendField(model, fields, hidden));
    assert(Pg::TableModelSelect(model, fields).len > 0);
}

fn test_query_params_filter_any(key: const u8[:], filter_value: X::Any&, expected: const u8[:]) {
    var model = Pg::TableModel { .. };
    var fields: X::AnyArray = X::AnyArray { .. };
    test_query_params_model(model, fields);

    var filter_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(filter_builder, key, filter_value));
    var filters = X::AnyMapFinish(filter_builder);
    var orders: X::AnyArray = X::AnyArray { .. };
    var params = Pg::QueryParams { .. };
    Pg::QueryParamsInitDefault(params);
    params.RamKey = "records";
    params.From = "FROM records x1";
    assert(Pg::QueryParamsPrepareSearch(params, model, fields, filters, orders));
    let count_sql = Pg::QueryParamsCountSQL(params, model);
    assert(S::Contains(count_sql, expected));
}

fn test_query_params_filter(key: const u8[:], value: const u8[:], expected: const u8[:]) {
    var filter_value = X::AnyString(value);
    test_query_params_filter_any(key, filter_value, expected);
}

fn test_query_params_post_field(builder: X::AnyMapBuilder&, key: const u8[:], value: const u8[:]) -> bool {
    if value == "@missing@" { return true; }
    let text = if value == "@empty@" { "" } else { value };
    let item = X::AnyString(text);
    return X::AnyMapAppendString(builder, key, item);
}

fn main() {
    let posts_fixture = L::ReadFile("D/Pg/query_params_posts_parity.tsv");
    assert(posts_fixture.len > 0);
    let posts_lines = S::Split(posts_fixture, "\n");
    var posts_cases = 0;
    for line in posts_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let values = S::Split(line, "|");
        assert(values.len == 11);
        var posts_builder = X::AnyMapBegin();
        assert(test_query_params_post_field(posts_builder, "term", values[1]));
        assert(test_query_params_post_field(posts_builder, "offset", values[2]));
        assert(test_query_params_post_field(posts_builder, "limit", values[3]));
        assert(test_query_params_post_field(posts_builder, "filter", values[4]));
        assert(test_query_params_post_field(posts_builder, "order", values[5]));
        var posts = X::AnyMapFinish(posts_builder);
        var parsed_params = Pg::QueryParams { .. };
        var parsed_filters = X::AnyInvalid();
        var parsed_orders: X::AnyArray = X::AnyArray { .. };
        assert(Pg::QueryParamsFromPostFields(parsed_params, posts, parsed_filters, parsed_orders));
        assert(parsed_params.Term == values[6]);
        assert(parsed_params.Offset == S::ToI(values[7]));
        assert(parsed_params.Limit == S::ToI(values[8]));
        assert(!parsed_params.IsDefault);
        let filter_json, filter_json_ok = X::AnyToJson(parsed_filters);
        let order_json, order_json_ok = X::AnyArrayToJson(parsed_orders);
        assert(filter_json_ok && filter_json == values[9]);
        assert(order_json_ok && order_json == values[10]);
        posts_cases++;
    }
    assert(posts_cases >= 6);

    let response_fixture = L::ReadFile("D/Pg/query_params_response_parity.tsv");
    assert(response_fixture.len > 0);
    let response_lines = S::Split(response_fixture, "\n");
    var response_cases = 0;
    for line in response_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let values = S::Split(line, "|");
        assert(values.len == 8);
        var response_model = Pg::TableModel { .. };
        var response_fields: X::AnyArray = X::AnyArray { .. };
        test_query_params_output_model(response_model, response_fields);
        var response_rows: X::AnyArray = X::AnyArray { .. };
        assert(X::AnyArrayFromJson(response_rows, values[5]));
        var response_map, response_map_valid = X::AnyFromJson(values[6]);
        assert(response_map_valid && X::AnyKind(response_map) == X::AnyKindMap);
        var response_params = Pg::QueryParams { .. };
        response_params.IsDefault = values[1] == "true";
        response_params.Count = S::ToI(values[2]);
        response_params.Offset = S::ToI(values[3]);
        response_params.Limit = S::ToI(values[4]);
        assert(Pg::QueryParamsToAnyMap(response_params, response_fields, response_rows, response_map));
        let response_json, response_json_valid = X::AnyToJson(response_map);
        assert(response_json_valid && response_json == values[7]);

        var response_msx, response_msx_valid = X::AnyFromJson(values[6]);
        assert(response_msx_valid && Pg::QueryParamsToMSX(response_params, response_fields, response_rows, response_msx));
        let response_msx_json, response_msx_json_valid = X::AnyToJson(response_msx);
        assert(response_msx_json_valid && response_msx_json == values[7]);

        var response_ajax, response_ajax_valid = X::AnyFromJson(values[6]);
        assert(response_ajax_valid && Pg::QueryParamsToAjax(response_params, response_fields, response_rows, response_ajax));
        let response_ajax_json, response_ajax_json_valid = X::AnyToJson(response_ajax);
        assert(response_ajax_json_valid && response_ajax_json == values[7]);
        response_cases++;
    }
    assert(response_cases >= 2);

    var model = Pg::TableModel { .. };
    var fields: X::AnyArray = X::AnyArray { .. };
    test_query_params_model(model, fields);

    var params = Pg::QueryParams { .. };
    Pg::QueryParamsInitDefault(params);
    assert(params.Limit == 10 && params.Offset == 0 && params.IsDefault);
    params.Offset = -3;
    params.Limit = 3000;
    params.WithAs = "WITH request_cte AS (SELECT 1)";
    params.Where = " AND x1.tenant_id=9";
    params.Select = Pg::TableModelSelect(model, fields);
    params.RamKey = "records";
    params.From = "FROM records x1";
    params.Join = "INNER JOIN requests r ON r.id=x1.request_id";
    params.OrderBy = "stale order";

    var filter_builder = X::AnyMapBegin();
    var score_filter = X::AnyString(">=10");
    assert(X::AnyMapAppendString(filter_builder, "score", score_filter));
    var filters = X::AnyMapFinish(filter_builder);
    var orders: X::AnyArray = X::AnyArray { .. };
    var order_score = X::AnyString("-score");
    var order_name = X::AnyString("+name");
    var order_unknown = X::AnyString("-unknown");
    assert(X::AnyArrayPush(orders, order_score));
    assert(X::AnyArrayPush(orders, order_name));
    assert(X::AnyArrayPush(orders, order_unknown));
    assert(Pg::QueryParamsPrepareSearch(params, model, fields, filters, orders));
    let count_sql = Pg::QueryParamsCountSQL(params, model);
    assert(count_sql == " -- records:-3:3000_Count\nWITH request_cte AS (SELECT 1), model_cte AS (SELECT 1)\nSELECT COUNT(*)\nFROM records x1 \n\t-- qp.Join\n\tINNER JOIN requests r ON r.id=x1.request_id \n\t-- qp.Model.Joins\nLEFT JOIN groups g ON g.id=x1.group_id\nWHERE 1=1\n AND x1.tenant_id=9 AND ((((x1.data->>'score')::BIGINT>=10))) ");
    assert(params.Limit == 2000 && params.OrderBy == "3 DESC, 2");
    assert(params.RamKey == "records:-3:3000");
    let data_sql = Pg::QueryParamsDataSQL(params, model, 7);
    assert(params.Count == 7 && params.Offset == 0);
    assert(S::Contains(data_sql, "ORDER BY 3 DESC, 2, x1.id\nLIMIT 2000"));
    assert(S::StartsWith(data_sql, " -- records:-3:3000\nWITH request_cte AS (SELECT 1), model_cte AS (SELECT 1)\nSELECT x1.id::TEXT \"id\""));

    test_query_params_filter("name", "a%", "ILIKE '%a\\%%'");
    test_query_params_filter("active", "true", "(x1.data->>'active') = 'true'");
    test_query_params_filter("active", "false", "(x1.data->>'active') <> 'true'");
    var native_bool = X::AnyBool(true);
    test_query_params_filter_any("active", native_bool, "(x1.data->>'active') = 'true'");
    test_query_params_filter("json_data", "a\"b%", "ILIKE '%a\"b\\%%'");
    test_query_params_filter("filled", "true", "COALESCE((x1.data->>'filled'),'') <> ''");
    test_query_params_filter("filled", "false", "COALESCE((x1.data->>'filled'),'') = ''");
    test_query_params_filter("is_deleted", "true", "x1.is_deleted = true");
    test_query_params_filter("id", ">10", "x1.id::BIGINT>10");
    var native_integer = X::AnyInt(10);
    test_query_params_filter_any("score", native_integer, "::BIGINT=10");
    test_query_params_filter("price", "<1.5", "::FLOAT<1.5");
    var native_float = X::AnyFloat(1.25);
    test_query_params_filter_any("price", native_float, "::FLOAT=1.25");
    test_query_params_filter("price2", "<2.5", "::FLOAT<2.5");
    test_query_params_filter("event_date", "2026", "::FLOAT=2026");
    test_query_params_filter("plain_rank", ">0", "(x1.plain_rank)::BIGINT>0");
    test_query_params_filter("custom_name", "A", "(LOWER(x1.name)) ILIKE '%A%'");
    test_query_params_filter(
        "score", ">=10 <20|30",
        "((x1.data->>'score')::BIGINT>=10) AND ((x1.data->>'score')::BIGINT<20)) OR (((x1.data->>'score')::BIGINT=30)",
    );

    var separator_model = Pg::TableModel { .. };
    var separator_fields: X::AnyArray = X::AnyArray { .. };
    test_query_params_model(separator_model, separator_fields);
    var separator_builder = X::AnyMapBegin();
    var separator_value = X::AnyString("ignored");
    assert(X::AnyMapAppendString(separator_builder, "separator", separator_value));
    var separator_filter = X::AnyMapFinish(separator_builder);
    var no_orders: X::AnyArray = X::AnyArray { .. };
    var separator_params = Pg::QueryParams { .. };
    Pg::QueryParamsInitDefault(separator_params);
    separator_params.RamKey = "records";
    separator_params.From = "FROM records x1";
    assert(Pg::QueryParamsPrepareSearch(separator_params, separator_model, separator_fields, separator_filter, no_orders));
    let separator_sql = Pg::QueryParamsCountSQL(separator_params, separator_model);
    assert(!S::Contains(separator_sql, "separator"));

    var page_model = Pg::TableModel { .. };
    var page_fields: X::AnyArray = X::AnyArray { .. };
    test_query_params_model(page_model, page_fields);
    var empty_filter_builder = X::AnyMapBegin();
    var empty_filter = X::AnyMapFinish(empty_filter_builder);
    var empty_orders: X::AnyArray = X::AnyArray { .. };
    var page_params = Pg::QueryParams { .. };
    Pg::QueryParamsInitDefault(page_params);
    page_params.Offset = 10;
    page_params.Limit = 0;
    page_params.RamKey = "records";
    page_params.From = "FROM records x1";
    assert(Pg::QueryParamsPrepareSearch(page_params, page_model, page_fields, empty_filter, empty_orders));
    let page_sql = Pg::QueryParamsDataSQL(page_params, page_model, 7);
    assert(page_params.Limit == 1 && page_params.Offset == 7);
    assert(S::Contains(page_sql, "ORDER BY x1.id, x1.id\nLIMIT 1 OFFSET 7"));
}
