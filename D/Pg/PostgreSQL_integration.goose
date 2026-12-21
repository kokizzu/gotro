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
import PgSession from "./Session";
import .PostgreSQL_model;
import .PostgreSQL_query_params;
import .PostgreSQL_row;
import M from "../../M";
import RamCache from "../RamCache";
import os;
import W2 from "../../W2";
import W2Http from "../../W2/http";

fn pg_transaction_noop(adapter: Pg::Adapter&) -> pg::Error[] {
    assert(Pg::InTransaction(adapter));
    return [];
}

fn pg_transaction_fail(adapter: Pg::Adapter&) -> pg::Error[] {
    assert(Pg::InTransaction(adapter));
    return pg::run() {
        pg::fail(pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, "intentional transaction callback failure");
    };
}

fn pg_row_policy_allow(base: Pg::Base&) -> u8[>..] {
    if Pg::BaseGetStr(base, "name") != "Ada" { return "unexpected base row"; }
    return [];
}

fn pg_row_policy_reject(base: Pg::Base&) -> u8[>..] {
    if Pg::BaseGetStr(base, "name") == "Ada" { return "blocked by test policy"; }
    return [];
}

fn pg_json_row_fixture_callback(
    base: Pg::Base&, callback_error: const u8[:], mutate_data: bool, expected_id: i64,
) -> u8[>..] {
    if expected_id == 42 {
        if base.Id != 42 || Pg::BaseGetStr(base, "name") != "Ada" { return "unexpected loaded JSON row"; }
    } else if expected_id == 404 {
        if base.Id != 0 || Pg::BaseGetStr(base, "name") != "" { return "unexpected missing JSON row"; }
    }
    if mutate_data {
        var added = X::AnyBool(true);
        if !Pg::BaseSetVal(base, "callback_added", added) { return "could not mutate callback row"; }
    }
    return str(callback_error);
}

fn test_postgres_session_expiry_conversion_fixture() {
    let fixture = L::ReadFile("D/Pg/session_expiry_parity.tsv");
    var cases = 0;
    for line in split(fixture, '\n') {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = split(line, '|');
        assert(fields.len == 3);
        let value, valid = X::AnyFromJson(fields[1]);
        let kind = X::AnyKind(value);
        var actual: i64 = 0;
        if kind == X::AnyKindInt || kind == X::AnyKindUInt || kind == X::AnyKindFloat {
            let parsed, parsed_ok = S::AsF(fields[1]);
            if parsed_ok { actual = parsed as! i64; }
        } else {
            actual = X::ToI(value);
        }
        let expected, expected_valid = parse_int(fields[2]);
        assert(valid && expected_valid && actual == expected);
        cases++;
    }
    assert(cases == 7);
}

fn test_postgres_session_getstr_conversion_fixture() {
    let fixture = L::ReadFile("D/Pg/session_getstr_parity.tsv");
    var cases = 0;
    for line in split(fixture, '\n') {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = split(line, '|');
        assert(fields.len == 3);
        let value, valid = X::AnyFromJson(fields[1]);
        let kind = X::AnyKind(value);
        var actual: u8[>..] = [];
        if kind == X::AnyKindInt || kind == X::AnyKindUInt || kind == X::AnyKindFloat {
            let parsed, parsed_ok = S::AsF(fields[1]);
            if parsed_ok { actual = F::ToS(parsed); }
        } else {
            actual = X::ToS(value);
            if kind == X::AnyKindNil || kind == X::AnyKindArray || kind == X::AnyKindMap { actual = []; }
        }
        var expected: u8[>..] = fields[2];
        if expected == "@empty@" { expected = []; }
        assert(valid && actual == expected);
        cases++;
    }
    assert(cases == 12);
}

fn test_postgres_json_row(adapter: Pg::Adapter&) {
    let fixture = L::ReadFile("D/Pg/json_row_parity.tsv");
    var cases = 0;
    for line in split(fixture, '\n') {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = split(line, '|');
        assert(fields.len == 8);
        let id, id_valid = parse_int(fields[2]);
        assert(id_valid);
        let mutate_data = fields[4] == "true";
        let expected_found = fields[5] == "true";
        let expected_valid = fields[6] == "true";
        let response, found, valid, errors = Pg::JsonRow(adapter, fields[1], id) { base =>
            pg_json_row_fixture_callback(base, fields[3], mutate_data, id)
        };
        let response_json, response_json_ok = X::AnyToJson(response);
        assert(response_json_ok && response_json == fields[7]);
        assert(found == expected_found && valid == expected_valid && errors.len == 0);
        if fields[0] == "rejected" || fields[0] == "missing" {
            assert(W2::AjaxHasError(response));
            assert(W2::AjaxLastError(response) == fields[3]);
        }
        cases++;
    }
    assert(cases == 3);
}

fn test_postgres_row_policy(adapter: Pg::Adapter&) {
    var delete_ajax = W2::NewAjax();
    let deleted, delete_errors = Pg::DoDelete2(adapter, "sample_records", 42, 7, delete_ajax) { base =>
        pg_row_policy_allow(base)
    };
    assert(deleted && delete_errors.len == 0 && !W2::AjaxHasError(delete_ajax));

    var rejected_delete_ajax = W2::NewAjax();
    let rejected_delete, rejected_delete_errors = Pg::DoDelete2(
        adapter, "sample_records", 42, 7, rejected_delete_ajax,
    ) { base => pg_row_policy_reject(base) };
    assert(!rejected_delete && rejected_delete_errors.len == 0 && W2::AjaxHasError(rejected_delete_ajax));

    var restore_ajax = W2::NewAjax();
    let restored, restore_errors = Pg::DoRestore2(adapter, "sample_records", 42, 7, restore_ajax) { base =>
        pg_row_policy_allow(base)
    };
    assert(restored && restore_errors.len == 0 && !W2::AjaxHasError(restore_ajax));

    var rejected_restore_ajax = W2::NewAjax();
    let rejected_restore, rejected_restore_errors = Pg::DoRestore2(
        adapter, "sample_records", 42, 7, rejected_restore_ajax,
    ) { base => pg_row_policy_reject(base) };
    assert(!rejected_restore && rejected_restore_errors.len == 0 && W2::AjaxHasError(rejected_restore_ajax));
}

fn test_postgres_array_parameter_bindings(adapter: Pg::Adapter&) {
    let int64_values:   i64[3]  = [0, -7, 9223372036854775807];
    let int32_values:   i32[3]  = [0, -7, 2147483647];
    let float64_values: f64[3]  = [0.0, 1.5, -2.25];
    let float32_values: f32[3]  = [0.0, 1.5, -2.25];
    let bool_values:    bool[2] = [true, false];
    let string_values = A::StringListFrom(["", "NULL", "a,b", "a\"b", "a\\b", " leading "]);
    let byte_values = A::StringListFrom(["", "\x00\x01\xFF"]);
    var params = pg::Params { .. };
    Pg::ParamInt64Array(params, int64_values);
    Pg::ParamInt32Array(params, int32_values);
    Pg::ParamFloat64Array(params, float64_values);
    Pg::ParamFloat32Array(params, float32_values);
    Pg::ParamBoolArray(params, bool_values);
    Pg::ParamStringArray(params, string_values);
    Pg::ParamBytesArray(params, byte_values);

    var rows_seen = 0;
    let row_count, errors = Pg::Query(
        adapter,
        "SELECT $1::bigint[] AS int64_values, $2::integer[] AS int32_values, $3::float8[] AS float64_values, $4::real[] AS float32_values, $5::boolean[] AS bool_values, $6::text[] AS string_values, $7::bytea[] AS byte_values",
        params,
    ) { row =>
        assert(Pg::FieldCount(row) == 7);
        let int64_result, int64_ok = Pg::Int64Array(row, 0);
        assert(int64_ok && int64_result.len == 3);
        assert(int64_result[0] == 0 && int64_result[1] == -7 && int64_result[2] == 9223372036854775807);
        let int32_result, int32_ok = Pg::Int64Array(row, 1);
        assert(int32_ok && int32_result.len == 3);
        assert(int32_result[0] == 0 && int32_result[1] == -7 && int32_result[2] == 2147483647);
        let float64_result, float64_ok = Pg::Float64Array(row, 2);
        assert(float64_ok && float64_result.len == 3);
        assert(float64_result[0] == 0.0 && float64_result[1] == 1.5 && float64_result[2] == -2.25);
        let float32_result, float32_ok = Pg::Float64Array(row, 3);
        assert(float32_ok && float32_result.len == 3);
        assert(float32_result[0] == 0.0 && float32_result[1] == 1.5 && float32_result[2] == -2.25);
        let bool_result, bool_ok = Pg::BoolArray(row, 4);
        assert(bool_ok && bool_result.len == 2 && bool_result[0] && !bool_result[1]);
        let string_result, string_ok = Pg::TextArray(row, 5);
        assert(string_ok && Pg::TextArrayLen(string_result) == 6);
        assert(Pg::TextArrayValue(string_result, 0) == "");
        assert(Pg::TextArrayValue(string_result, 1) == "NULL");
        assert(Pg::TextArrayValue(string_result, 2) == "a,b");
        assert(Pg::TextArrayValue(string_result, 3) == "a\"b");
        assert(Pg::TextArrayValue(string_result, 4) == "a\\b");
        assert(Pg::TextArrayValue(string_result, 5) == " leading ");
        let byte_result, byte_ok = Pg::TextArray(row, 6);
        assert(byte_ok && Pg::TextArrayLen(byte_result) == 2);
        assert(Pg::TextArrayValue(byte_result, 0) == "\\x");
        assert(Pg::TextArrayValue(byte_result, 1) == "\\x0001ff");
        rows_seen++;
    };
    assert(errors.len == 0 && row_count == 1 && rows_seen == 1);
}

fn test_postgres_base_record(adapter: Pg::Adapter&) {
    var base = Pg::Base { .. };
    let found, valid, errors = Pg::QBaseById(adapter, base, "sample_records", 42);
    assert(errors.len == 0 && found && valid);
    assert(base.Id == 42 && base.Table == "sample_records");
    assert(base.UniqueIdValid && Pg::BaseGetUniqueId(base) == "record-key");
    assert(base.CreatedAtValid && base.DeletedAtValid && base.ModifiedAtValid);
    assert(!base.UpdatedAtValid && !base.RestoredAtValid);
    assert(base.CreatedByValid && base.CreatedBy == 11 && base.DeletedByValid && base.DeletedBy == 7);
    assert(!base.UpdatedByValid && !base.RestoredByValid && base.IsDeleted);
    let expected_created_at, expected_created_at_ok = Pg::TimestampTextUnixMicros("2024-01-02 03:04:05.123456+00");
    let expected_deleted_at, expected_deleted_at_ok = Pg::TimestampTextUnixMicros("2024-01-03 00:00:00+00");
    assert(expected_created_at_ok && expected_deleted_at_ok);
    assert(base.CreatedAtUnixMicros == expected_created_at && base.DeletedAtUnixMicros == expected_deleted_at);
    assert(Pg::BaseGetStr(base, "name") == "Ada");

    var unique_base = Pg::Base { .. };
    let unique_found, unique_valid, unique_errors = Pg::QBaseByUnique(adapter, unique_base, "sample_records", "record-key");
    assert(unique_errors.len == 0 && unique_found && unique_valid);
    assert(unique_base.Id == base.Id && Pg::BaseGetStr(unique_base, "name") == "Ada");

    let grace = X::AnyString("Grace");
    assert(Pg::BaseSetVal(base, "name", grace));
    let save_ok, save_errors = Pg::BaseSave(adapter, base, 7);
    assert(save_ok && save_errors.len == 0 && base.Id == 42);
    let delete_ok, delete_errors = Pg::BaseDelete(adapter, base, 7);
    assert(delete_ok && delete_errors.len == 0 && base.IsDeleted);
    let restore_ok, restore_errors = Pg::BaseRestore(adapter, base, 7);
    assert(restore_ok && restore_errors.len == 0 && !base.IsDeleted);
}

fn test_postgres_query_params_search(adapter: Pg::Adapter&) {
    var model = Pg::TableModel { .. };
    Pg::TableModelInit(model, "queryparams-integration", "", "");
    var fields: X::AnyArray = X::AnyArray { .. };
    var id = Pg::FieldModel { Key: "id", .. };
    var name = Pg::FieldModel { Key: "name", Type: "text", .. };
    assert(Pg::TableModelAppendField(model, fields, id));
    assert(Pg::TableModelAppendField(model, fields, name));

    var params = Pg::QueryParams { .. };
    Pg::QueryParamsInitDefault(params);
    params.Offset = 10;
    params.Limit = 2;
    params.Select = Pg::TableModelSelect(model, fields);
    params.RamKey = "queryparams-integration";
    params.From = "FROM records x1";

    var filter_builder = X::AnyMapBegin();
    let name_filter = X::AnyString("Ada");
    assert(X::AnyMapAppendString(filter_builder, "name", name_filter));
    var filters = X::AnyMapFinish(filter_builder);
    var orders: X::AnyArray = X::AnyArray { .. };
    let name_order = X::AnyString("+name");
    assert(X::AnyArrayPush(orders, name_order));
    var rows = S::JsonTree { .. };
    let search_ok, errors = Pg::QueryParamsSearch(adapter, params, model, fields, filters, orders, rows);
    assert(search_ok && errors.len == 0);
    assert(params.Count == 7 && params.Limit == 2 && params.Offset == 6);
    let root = S::JsonTreeRoot(rows);
    assert(S::JsonTreeKind(root) == S::JSON_KIND_ARRAY && S::JsonTreeCount(root) == 2);
    let first = S::JsonTreeElement(root, 0);
    let first_id, first_id_ok = S::JsonTreeAsString(S::JsonTreeMember(first, "id"));
    let first_name, first_name_ok = S::JsonTreeAsString(S::JsonTreeMember(first, "name"));
    assert(first_id_ok && first_id == "42" && first_name_ok && first_name == "Ada");
    let second = S::JsonTreeElement(root, 1);
    let second_id, second_id_ok = S::JsonTreeAsString(S::JsonTreeMember(second, "id"));
    let second_name, second_name_ok = S::JsonTreeAsString(S::JsonTreeMember(second, "name"));
    assert(second_id_ok && second_id == "43" && second_name_ok && second_name == "Grace");
}

fn test_postgres_row_email_uniqueness(adapter: Pg::Adapter&) {
    var data, data_valid = X::AnyFromJson("{\"gmail\":\"old@gmail.com\"}");
    var nondata, nondata_valid = X::AnyMapFromJson("{}");
    var posts, posts_valid = X::AnyMapFromJson("{}");
    var ajax = W2::NewAjax();
    assert(data_valid && nondata_valid && posts_valid);
    var row = Pg::Row { .. };
    assert(Pg::RowInit(row, "users", 9, 0, "", data, nondata, posts, ajax));

    let empty_ok, empty_errors = Pg::RowSetUserEmails(adapter, row, "", "users", "@corp.example");
    assert(empty_ok && empty_errors.len == 0);
    assert(Pg::RowGetStr(row, "gmail") == "old@gmail.com");

    let available_ok, available_errors = Pg::RowSetUserEmails(
        adapter, row, "Ada@corp.example", "users", "@corp.example",
    );
    assert(available_ok && available_errors.len == 0);
    assert(Pg::RowGetStr(row, "office_mail") == "ada@corp.example");
    assert(Pg::RowGetStr(row, "gmail") == "");
    assert(!W2::AjaxHasError(row.Ajax));

    let duplicate_ok, duplicate_errors = Pg::RowSetUserEmails(
        adapter, row, "Ada@corp.example, taken@gmail.com", "users", "@corp.example",
    );
    assert(!duplicate_ok && duplicate_errors.len == 0);
    assert(W2::AjaxHasError(row.Ajax));
}

fn test_postgres_row_lifecycle(adapter: Pg::Adapter&) {
    var insert_data, insert_data_valid = X::AnyMapFromJson("{}");
    var insert_nondata, insert_nondata_valid = X::AnyMapFromJson("{\"rank\":12}");
    var insert_posts, insert_posts_valid = X::AnyMapFromJson("{}");
    var insert_ajax = W2::NewAjax();
    assert(insert_data_valid && insert_nondata_valid && insert_posts_valid);
    var inserted = Pg::Row { .. };
    assert(Pg::RowInit(inserted, "row_records", 0, 7, "", insert_data, insert_nondata, insert_posts, insert_ajax));
    var insert_name = X::AnyString("Inserted");
    Pg::RowSetVal(inserted, "name", insert_name);
    Pg::RowSetUniqueId(inserted, "row-insert");
    let inserted_id, insert_ok, insert_errors = Pg::RowInsert(adapter, inserted);
    assert(insert_ok && insert_errors.len == 0 && inserted_id == 70 && Pg::RowGetId(inserted) == 70);
    assert(X::AnyMapGetStringValue(inserted.Ajax, "id") == "70");

    var null_data, null_data_valid = X::AnyMapFromJson("{}");
    var null_nondata, null_nondata_valid = X::AnyMapFromJson("{\"nullable_value\":null}");
    var null_posts, null_posts_valid = X::AnyMapFromJson("{}");
    var null_ajax = W2::NewAjax();
    assert(null_data_valid && null_nondata_valid && null_posts_valid);
    var null_row = Pg::Row { .. };
    assert(Pg::RowInit(null_row, "row_records", 0, 7, "", null_data, null_nondata, null_posts, null_ajax));
    Pg::RowSetUniqueId(null_row, "row-null");
    let null_insert_id, null_insert_ok, null_insert_errors = Pg::RowInsert(adapter, null_row);
    assert(null_insert_ok && null_insert_errors.len == 0 && null_insert_id == 72);
    var null_update_name = X::AnyString("Updated with null");
    Pg::RowSetVal(null_row, "name", null_update_name);
    let null_update_count, null_update_ok, null_update_errors = Pg::RowUpdate(adapter, null_row);
    assert(null_update_ok && null_update_errors.len == 0 && null_update_count == 1);
    var null_upsert_name = X::AnyString("Upsert with null");
    Pg::RowSetVal(null_row, "name", null_upsert_name);
    let null_upsert_id, null_upsert_ok, null_upsert_errors = Pg::RowUpsert(adapter, null_row);
    assert(null_upsert_ok && null_upsert_errors.len == 0 && null_upsert_id == 72);
    var null_indate_name = X::AnyString("Indate with null");
    Pg::RowSetVal(null_row, "name", null_indate_name);
    let null_indate_id, null_indate_ok, null_indate_errors = Pg::RowIndate(adapter, null_row);
    assert(null_indate_ok && null_indate_errors.len == 0 && null_indate_id == 72);

    var duplicate_data, duplicate_data_valid = X::AnyMapFromJson("{}");
    var duplicate_nondata, duplicate_nondata_valid = X::AnyMapFromJson("{}");
    var duplicate_posts, duplicate_posts_valid = X::AnyMapFromJson("{}");
    var duplicate_ajax = W2::NewAjax();
    assert(duplicate_data_valid && duplicate_nondata_valid && duplicate_posts_valid);
    var duplicate = Pg::Row { .. };
    assert(Pg::RowInit(duplicate, "row_records", 0, 7, "", duplicate_data, duplicate_nondata, duplicate_posts, duplicate_ajax));
    var duplicate_name = X::AnyString("Duplicate");
    Pg::RowSetVal(duplicate, "name", duplicate_name);
    Pg::RowSetUniqueId(duplicate, "row-key");
    let duplicate_id, duplicate_ok, duplicate_errors = Pg::RowInsert(adapter, duplicate);
    assert(!duplicate_ok && duplicate_errors.len == 0 && duplicate_id == 0);
    assert(W2::AjaxHasError(duplicate.Ajax));

    var loaded_data, loaded_data_valid = X::AnyMapFromJson("{}");
    var loaded_nondata, loaded_nondata_valid = X::AnyMapFromJson("{}");
    var loaded_posts, loaded_posts_valid = X::AnyMapFromJson("{}");
    var loaded_ajax = W2::NewAjax();
    assert(loaded_data_valid && loaded_nondata_valid && loaded_posts_valid);
    var loaded = Pg::Row { .. };
    assert(Pg::RowInit(loaded, "row_records", 0, 7, "", loaded_data, loaded_nondata, loaded_posts, loaded_ajax));
    let loaded_by_id, valid_by_id, load_id_errors = Pg::RowLoadById(adapter, loaded, 42);
    assert(loaded_by_id && valid_by_id && load_id_errors.len == 0);
    assert(Pg::RowGetId(loaded) == 42 && Pg::RowGetUniqueId(loaded) == "row-key");
    assert(Pg::RowGetStr(loaded, "name") == "Ada" && loaded.IsDeleted && loaded.Log.len == 0);
    let no_change_count, no_change_ok, no_change_errors = Pg::RowUpdate(adapter, loaded);
    assert(no_change_ok && no_change_errors.len == 0 && no_change_count == 42);

    let loaded_by_unique, valid_by_unique, load_unique_errors = Pg::RowLoadByUnique(adapter, loaded, "row-key");
    assert(loaded_by_unique && valid_by_unique && load_unique_errors.len == 0);
    assert(Pg::RowGetId(loaded) == 42 && Pg::RowGetStr(loaded, "name") == "Ada" && loaded.Log.len == 0);

    var missing_data, missing_data_valid = X::AnyMapFromJson("{}");
    var missing_nondata, missing_nondata_valid = X::AnyMapFromJson("{}");
    var missing_posts, missing_posts_valid = X::AnyMapFromJson("{}");
    var missing_ajax = W2::NewAjax();
    assert(missing_data_valid && missing_nondata_valid && missing_posts_valid);
    var missing = Pg::Row { .. };
    assert(Pg::RowInit(missing, "missing_records", 0, 7, "", missing_data, missing_nondata, missing_posts, missing_ajax));
    let missing_found, missing_valid, missing_errors = Pg::RowLoadByUnique(adapter, missing, "missing-key");
    assert(!missing_found && missing_valid && missing_errors.len == 0);
    assert(Pg::RowGetId(missing) == 0 && Pg::RowGetUniqueId(missing) == "missing-key");
    assert(missing.Log == str("\"unique_id\" = \"missing-key\"", S::WebBR));

    var grace = X::AnyString("Grace");
    Pg::RowSetVal(loaded, "name", grace);
    let updated_count, update_ok, update_errors = Pg::RowUpdate(adapter, loaded);
    assert(update_ok && update_errors.len == 0 && updated_count == 1);
    assert(X::AnyMapGetStringValue(loaded.Ajax, "_updated") == "1");

    let upserted_id, upsert_ok, upsert_errors = Pg::RowUpsert(adapter, loaded);
    assert(upsert_ok && upsert_errors.len == 0 && upserted_id == 42 && Pg::RowGetId(loaded) == 42);

    var upsert_data, upsert_data_valid = X::AnyMapFromJson("{}");
    var upsert_nondata, upsert_nondata_valid = X::AnyMapFromJson("{}");
    var upsert_posts, upsert_posts_valid = X::AnyMapFromJson("{}");
    var upsert_ajax = W2::NewAjax();
    assert(upsert_data_valid && upsert_nondata_valid && upsert_posts_valid);
    var upsert_by_unique = Pg::Row { .. };
    assert(Pg::RowInit(upsert_by_unique, "row_records", 0, 7, "", upsert_data, upsert_nondata, upsert_posts, upsert_ajax));
    Pg::RowSetVal(upsert_by_unique, "name", grace);
    Pg::RowSetUniqueId(upsert_by_unique, "row-key");
    let unique_upsert_id, unique_upsert_ok, unique_upsert_errors = Pg::RowUpsert(adapter, upsert_by_unique);
    assert(unique_upsert_ok && unique_upsert_errors.len == 0 && unique_upsert_id == 42);

    var indate_data, indate_data_valid = X::AnyMapFromJson("{}");
    var indate_nondata, indate_nondata_valid = X::AnyMapFromJson("{}");
    var indate_posts, indate_posts_valid = X::AnyMapFromJson("{}");
    var indate_ajax = W2::NewAjax();
    assert(indate_data_valid && indate_nondata_valid && indate_posts_valid);
    var indate = Pg::Row { .. };
    assert(Pg::RowInit(indate, "row_records", 0, 7, "", indate_data, indate_nondata, indate_posts, indate_ajax));
    var indate_name = X::AnyString("Indate");
    Pg::RowSetVal(indate, "name", indate_name);
    Pg::RowSetUniqueId(indate, "row-indate");
    let indate_id, indate_ok, indate_errors = Pg::RowIndate(adapter, indate);
    assert(indate_ok && indate_errors.len == 0 && indate_id == 71);

    let indate_update_id, indate_update_ok, indate_update_errors = Pg::RowIndate(adapter, loaded);
    assert(indate_update_ok && indate_update_errors.len == 0 && indate_update_id == 42);

    let deleted, delete_errors = Pg::RowDelete(adapter, loaded);
    assert(deleted && delete_errors.len == 0 && loaded.IsDeleted);
    let restored, restore_errors = Pg::RowRestore(adapter, loaded);
    assert(restored && restore_errors.len == 0 && !loaded.IsDeleted);
    let erased_count, erase_errors = Pg::RowPermanentErase(adapter, loaded);
    assert(erase_errors.len == 0 && erased_count == 1);
    assert(Pg::RowGetId(loaded) == 42 && !loaded.IsDeleted);
    assert(ends_with(loaded.Log, str("record 1 permanently erased", S::WebBR)));

    var absent_posts, absent_posts_valid = X::AnyMapFromJson("{}");
    assert(absent_posts_valid);
    var absent = Pg::Row { .. };
    assert(Pg::RowInitEmpty(absent, "row_records", 404, 7, absent_posts));
    let absent_log = str(absent.Log);
    let absent_count, absent_errors = Pg::RowPermanentErase(adapter, absent);
    assert(absent_errors.len == 0 && absent_count == 0);
    assert(Pg::RowGetId(absent) == 404 && !absent.IsDeleted && absent.Log == absent_log);

    var unsaved_posts, unsaved_posts_valid = X::AnyMapFromJson("{}");
    assert(unsaved_posts_valid);
    var unsaved = Pg::Row { .. };
    assert(Pg::RowInitEmpty(unsaved, "row_records", 0, 7, unsaved_posts));
    let unsaved_count, unsaved_errors = Pg::RowPermanentErase(adapter, unsaved);
    assert(unsaved_errors.len == 0 && unsaved_count == 0 && unsaved.Log.len == 0);

    var failed_data, failed_data_valid = X::AnyMapFromJson("{}");
    var failed_nondata, failed_nondata_valid = X::AnyMapFromJson("{}");
    var failed_posts, failed_posts_valid = X::AnyMapFromJson("{}");
    var failed_ajax = W2::NewAjax();
    assert(failed_data_valid && failed_nondata_valid && failed_posts_valid);
    var failed = Pg::Row { .. };
    assert(Pg::RowInit(failed, "row_records", 404, 99, "row-key", failed_data, failed_nondata, failed_posts, failed_ajax));
    Pg::RowSetVal(failed, "name", grace);
    let failed_count, failed_ok, failed_errors = Pg::RowUpdate(adapter, failed);
    assert(!failed_ok && failed_errors.len == 0 && failed_count == 0 && W2::AjaxHasError(failed.Ajax));
}

fn test_postgres_numeric_queries(adapter: Pg::Adapter&) {
    let wide, wide_found, wide_errors = Pg::QNumericChecked(
        adapter,
        "SELECT 12345678901234567890123456789012345678901234567890.0012300::numeric",
    );
    assert(wide_errors.len == 0 && wide_found);
    assert(wide.kind == Pg::PgNumericKindFinite);
    assert(wide.coefficient == "123456789012345678901234567890123456789012345678900012300" && wide.scale == 7);

    let negative_infinity, negative_infinity_found, negative_infinity_errors = Pg::QNumericChecked(
        adapter, "SELECT '-Infinity'::numeric",
    );
    assert(negative_infinity_errors.len == 0 && negative_infinity_found);
    assert(negative_infinity.kind == Pg::PgNumericKindNegativeInfinity);

    let null_numeric, null_found, null_errors = Pg::QNumericChecked(adapter, "SELECT NULL::numeric");
    let missing_numeric, missing_found, missing_errors = Pg::QNumericChecked(
        adapter, "SELECT 1::numeric WHERE FALSE",
    );
    let malformed_numeric, malformed_found, malformed_errors = Pg::QNumericChecked(
        adapter, "SELECT '1.2.3'::text",
    );
    assert(null_errors.len == 0 && !null_found && null_numeric.coefficient.len == 0);
    assert(missing_errors.len == 0 && !missing_found && missing_numeric.coefficient.len == 0);
    assert(malformed_errors.len == 0 && !malformed_found && malformed_numeric.coefficient.len == 0);

    var params = pg::Params { .. };
    pg::param(params, "-9876543210987654321098765432109876543210.012300");
    let bound, bound_found, bound_errors = Pg::QNumericChecked(adapter, "SELECT $1::numeric", params);
    assert(bound_errors.len == 0 && bound_found);
    assert(bound.coefficient == "-9876543210987654321098765432109876543210012300" && bound.scale == 6);

    let first, first_found, first_errors = Pg::QNumericChecked(
        adapter, "SELECT value FROM numeric_samples ORDER BY position",
    );
    assert(first_errors.len == 0 && first_found);
    assert(first.coefficient == "2750" && first.scale == 3);

    let begin_errors = Pg::Begin(adapter);
    assert(begin_errors.len == 0 && Pg::InTransaction(adapter));
    let transactional, transactional_found, transactional_errors = Pg::QNumericChecked(
        adapter, "SELECT 'NaN'::numeric",
    );
    assert(transactional_errors.len == 0 && transactional_found);
    assert(transactional.kind == Pg::PgNumericKindNaN);
    let rollback_errors = Pg::Rollback(adapter);
    assert(rollback_errors.len == 0 && !Pg::InTransaction(adapter));
}

fn main() {
    test_postgres_session_expiry_conversion_fixture();
    test_postgres_session_getstr_conversion_fixture();
    var port_text: u8[>..] = [];
    assert(env("GOTRO_PG_TEST_PORT", port_text));
    var port: i64 = 0;
    for byte in port_text {
        assert(byte >= '0' && byte <= '9');
        port = port * 10 + (byte - '0');
    }
    assert(port > 0 && port < 65536);

    var adapter = Pg::Adapter { .. };
    let url = str("postgres://gotro@127.0.0.1:", port, "/gotro?sslmode=disable");
    let connect_errors = Pg::Connect(adapter, url, 2000);
    assert(connect_errors.len == 0);
    Pg::SetDebug(adapter, true);
    assert(Pg::DebugEnabled(adapter));
    test_postgres_numeric_queries(adapter);
    Pg::SetDebug(adapter, false);
    assert(!Pg::DebugEnabled(adapter));
    test_postgres_array_parameter_bindings(adapter);
    test_postgres_row_policy(adapter);
    test_postgres_base_record(adapter);
    test_postgres_json_row(adapter);
    test_postgres_query_params_search(adapter);
    test_postgres_row_email_uniqueness(adapter);
    test_postgres_row_lifecycle(adapter);

    let session_string, session_string_found, session_string_errors = PgSession::GetStr(adapter, "session_records", "session-key");
    assert(session_string_errors.len == 0 && session_string_found && session_string == "session-value");
    let session_array_string, session_array_string_found, session_array_string_errors = PgSession::GetStr(adapter, "session_records", "session-array-key");
    assert(session_array_string_errors.len == 0 && session_array_string_found && session_array_string == "");
    let session_object_string, session_object_string_found, session_object_string_errors = PgSession::GetStr(adapter, "session_records", "session-object-key");
    assert(session_object_string_errors.len == 0 && session_object_string_found && session_object_string == "");
    let session_null_string, session_null_string_found, session_null_string_errors = PgSession::GetStr(adapter, "session_records", "session-null-key");
    assert(session_null_string_errors.len == 0 && session_null_string_found && session_null_string == "");
    let session_integer, session_integer_found, session_integer_errors = PgSession::GetInt(adapter, "session_records", "session-int-key");
    assert(session_integer_errors.len == 0 && session_integer_found && session_integer == 123);
    let session_boolean_integer, session_boolean_integer_found, session_boolean_integer_errors = PgSession::GetInt(adapter, "session_records", "session-bool-key");
    assert(session_boolean_integer_errors.len == 0 && session_boolean_integer_found && session_boolean_integer == 1);
    let session_json, session_json_found, session_json_errors = PgSession::GetJson(adapter, "session_records", "session-json-key");
    assert(session_json_errors.len == 0 && session_json_found && session_json == "{\"role\": \"member\"}");
    let session_msx, session_msx_found, session_msx_errors = PgSession::GetMSX(adapter, "session_records", "session-json-key");
    assert(session_msx_errors.len == 0 && session_msx_found && X::AnyKind(session_msx) == X::AnyKindMap);
    assert(X::AnyMapGetStringValue(session_msx, "role") == "member");
    let session_msx_array, session_msx_array_found, session_msx_array_errors = PgSession::GetMSX(adapter, "session_records", "session-any-array-key");
    assert(session_msx_array_errors.len == 0 && !session_msx_array_found);
    let session_any, session_any_found, session_any_errors = PgSession::GetAny(adapter, "session_records", "session-any-key");
    let session_any_json, session_any_json_ok = X::AnyToJson(session_any);
    assert(session_any_errors.len == 0 && session_any_found && session_any_json_ok);
    assert(session_any_json == "{\"count\":18446744073709551615,\"role\":\"member\"}");
    let session_any_array, session_any_array_found, session_any_array_errors = PgSession::GetAny(adapter, "session_records", "session-any-array-key");
    let session_any_array_json, session_any_array_json_ok = X::AnyToJson(session_any_array);
    assert(session_any_array_errors.len == 0 && session_any_array_found && session_any_array_json_ok);
    assert(session_any_array_json == "[\"alpha\",18446744073709551615]");
    let session_any_scalar, session_any_scalar_found, session_any_scalar_errors = PgSession::GetAny(adapter, "session_records", "session-int-key");
    let session_any_scalar_json, session_any_scalar_json_ok = X::AnyToJson(session_any_scalar);
    assert(session_any_scalar_errors.len == 0 && session_any_scalar_found && session_any_scalar_json_ok && session_any_scalar_json == "123");
    let session_any_null, session_any_null_found, session_any_null_errors = PgSession::GetAny(adapter, "session_records", "session-null-key");
    let session_any_null_json, session_any_null_json_ok = X::AnyToJson(session_any_null);
    assert(session_any_null_errors.len == 0 && session_any_null_found && session_any_null_json_ok && session_any_null_json == "null");
    let _, missing_any_found, missing_any_errors = PgSession::GetAny(adapter, "session_records", "missing-any-key");
    assert(missing_any_errors.len == 0 && !missing_any_found);
    let session_expiry, session_expiry_found, session_expiry_errors = PgSession::Expiry(adapter, "session_records", "session-expiry-key");
    assert(session_expiry_errors.len == 0 && session_expiry_found && session_expiry == 1900000000 - T::Epoch());
    let session_expiry_bool, session_expiry_bool_found, session_expiry_bool_errors = PgSession::Expiry(adapter, "session_records", "session-expiry-bool-key");
    assert(session_expiry_bool_errors.len == 0 && session_expiry_bool_found && session_expiry_bool == 1 - T::Epoch());
    let session_set_str_id, session_set_str_ok, session_set_str_errors = PgSession::SetStr(adapter, "session_records", "session-set-str", "hello");
    assert(session_set_str_errors.len == 0 && session_set_str_ok && session_set_str_id == 101);
    let session_set_int_id, session_set_int_ok, session_set_int_errors = PgSession::SetInt(adapter, "session_records", "session-set-int", 123);
    assert(session_set_int_errors.len == 0 && session_set_int_ok && session_set_int_id == 102);
    let session_set_json_id, session_set_json_ok, session_set_json_errors = PgSession::SetJson(adapter, "session_records", "session-set-json", "{\"role\":\"member\"}");
    assert(session_set_json_errors.len == 0 && session_set_json_ok && session_set_json_id == 103);
    let session_set_msx, session_set_msx_valid = X::AnyFromJson("{\"role\":\"admin\",\"count\":2}");
    assert(session_set_msx_valid);
    let session_set_msx_id, session_set_msx_ok, session_set_msx_errors = PgSession::SetMSX(adapter, "session_records", "session-set-msx", session_set_msx);
    assert(session_set_msx_errors.len == 0 && session_set_msx_ok && session_set_msx_id > 0);
    let session_set_msx_invalid, session_set_msx_invalid_valid = X::AnyFromJson("42");
    assert(session_set_msx_invalid_valid);
    let session_set_msx_invalid_id, session_set_msx_invalid_ok, session_set_msx_invalid_errors = PgSession::SetMSX(adapter, "session_records", "session-set-msx-invalid", session_set_msx_invalid);
    assert(session_set_msx_invalid_errors.len == 0 && !session_set_msx_invalid_ok && session_set_msx_invalid_id == 0);
    let session_set_msx_nil_value = X::AnyNull();
    let session_set_msx_nil_id, session_set_msx_nil_ok, session_set_msx_nil_errors = PgSession::SetMSX(adapter, "session_records", "session-set-msx-nil", session_set_msx_nil_value);
    assert(session_set_msx_nil_errors.len == 0 && session_set_msx_nil_ok && session_set_msx_nil_id > 0);
    let session_set_any, session_set_any_valid = X::AnyFromJson("{\"name\":\"Ada\",\"nested\":[true,18446744073709551615]}");
    assert(session_set_any_valid);
    let session_set_any_id, session_set_any_ok, session_set_any_errors = PgSession::SetAny(adapter, "session_records", "session-set-any", session_set_any);
    assert(session_set_any_errors.len == 0 && session_set_any_ok && session_set_any_id == 111);
    let session_fade_any_id, session_fade_any_ok, session_fade_any_errors = PgSession::FadeAny(adapter, "session_records", "session-fade-any", session_set_any, 600);
    assert(session_fade_any_errors.len == 0 && session_fade_any_ok && session_fade_any_id == 112);
    let session_array_any, session_array_any_valid = X::AnyFromJson("[false,{\"id\":9223372036854775807}]");
    assert(session_array_any_valid);
    let session_set_any_array_id, session_set_any_array_ok, session_set_any_array_errors = PgSession::SetAny(adapter, "session_records", "session-set-any-array", session_array_any);
    assert(session_set_any_array_errors.len == 0 && session_set_any_array_ok && session_set_any_array_id == 113);
    var session_float_rounding_params = pg::Params { .. };
    pg::param(session_float_rounding_params, "session-float-rounding");
    pg::param(session_float_rounding_params, "{\"value\":0.100000000000000005}");
    let session_float_rounding_count, session_float_rounding_set_errors = Pg::Exec(
        adapter,
        "INSERT INTO session_records (unique_id, data, created_by) VALUES ($1, $2::jsonb, 1)",
        session_float_rounding_params,
    );
    assert(session_float_rounding_set_errors.len == 0 && session_float_rounding_count == 1);
    let session_float_rounding_text, session_float_rounding_found, session_float_rounding_errors = PgSession::GetStr(adapter, "session_records", "session-float-rounding");
    assert(session_float_rounding_errors.len == 0 && session_float_rounding_found && session_float_rounding_text == "0.1");
    var session_number_rounding_params = pg::Params { .. };
    pg::param(session_number_rounding_params, "session-number-rounding");
    pg::param(session_number_rounding_params, "{\"value\":9007199254740993,\"expired_at\":1900000000}");
    let session_number_rounding_count, session_number_rounding_set_errors = Pg::Exec(
        adapter,
        "INSERT INTO session_records (unique_id, data, created_by) VALUES ($1, $2::jsonb, 1)",
        session_number_rounding_params,
    );
    assert(session_number_rounding_set_errors.len == 0 && session_number_rounding_count == 1);
    let session_number_rounding_text, session_number_rounding_text_found, session_number_rounding_text_errors = PgSession::GetStr(adapter, "session_records", "session-number-rounding");
    assert(session_number_rounding_text_errors.len == 0 && session_number_rounding_text_found && session_number_rounding_text == "9007199254740992");
    let session_number_rounding_int, session_number_rounding_int_found, session_number_rounding_int_errors = PgSession::GetInt(adapter, "session_records", "session-number-rounding");
    assert(session_number_rounding_int_errors.len == 0 && session_number_rounding_int_found && session_number_rounding_int == 9007199254740992);
    let session_number_rounding_expiry, session_number_rounding_expiry_found, session_number_rounding_expiry_errors = PgSession::Expiry(adapter, "session_records", "session-number-rounding");
    assert(session_number_rounding_expiry_errors.len == 0 && session_number_rounding_expiry_found && session_number_rounding_expiry == 1900000000 - T::Epoch());
    let unsupported_any = X::AnyExtension(-7, "\x01\x02");
    let unsupported_any_id, unsupported_any_ok, unsupported_any_errors = PgSession::SetAny(adapter, "session_records", "unsupported-any", unsupported_any);
    assert(unsupported_any_errors.len == 0 && !unsupported_any_ok && unsupported_any_id == 0);
    let invalid_session_json_id, invalid_session_json_ok, invalid_session_json_errors = PgSession::SetJson(adapter, "session_records", "invalid-json", "{broken}");
    assert(invalid_session_json_errors.len == 0 && !invalid_session_json_ok && invalid_session_json_id == 0);
    let session_fade_str_id, session_fade_str_ok, session_fade_str_errors = PgSession::FadeStr(adapter, "session_records", "session-fade-str", "short-lived", 600);
    assert(session_fade_str_errors.len == 0 && session_fade_str_ok && session_fade_str_id == 104);
    let session_fade_int_id, session_fade_int_ok, session_fade_int_errors = PgSession::FadeInt(adapter, "session_records", "session-fade-int", 321, 600);
    assert(session_fade_int_errors.len == 0 && session_fade_int_ok && session_fade_int_id == 105);
    let session_fade_json_id, session_fade_json_ok, session_fade_json_errors = PgSession::FadeJson(adapter, "session_records", "session-fade-json", "{\"role\":\"temporary\"}", 600);
    assert(session_fade_json_errors.len == 0 && session_fade_json_ok && session_fade_json_id == 106);
    let session_fade_msx_value, session_fade_msx_valid = X::AnyFromJson("{\"role\":\"temporary\"}");
    assert(session_fade_msx_valid);
    let session_fade_msx_id, session_fade_msx_ok, session_fade_msx_errors = PgSession::FadeMSX(adapter, "session_records", "session-fade-msx", session_fade_msx_value, 600);
    assert(session_fade_msx_errors.len == 0 && session_fade_msx_ok && session_fade_msx_id > 0);
    let session_set_float_id, session_set_float_ok, session_set_float_errors = PgSession::SetFloat(adapter, "session_records", "session-set-float", 1.25);
    assert(session_set_float_errors.len == 0 && session_set_float_ok && session_set_float_id == 107);
    let invalid_float_set_id, invalid_float_set_ok, invalid_float_set_errors = PgSession::SetFloat(adapter, "session_records", "invalid-float", 1e308 * 2.0);
    assert(invalid_float_set_errors.len == 0 && !invalid_float_set_ok && invalid_float_set_id == 0);
    let session_set_bool_id, session_set_bool_ok, session_set_bool_errors = PgSession::SetBool(adapter, "session_records", "session-set-bool", true);
    assert(session_set_bool_errors.len == 0 && session_set_bool_ok && session_set_bool_id == 108);
    let session_fade_float_id, session_fade_float_ok, session_fade_float_errors = PgSession::FadeFloat(adapter, "session_records", "session-fade-float", 2.5, 600);
    assert(session_fade_float_errors.len == 0 && session_fade_float_ok && session_fade_float_id == 109);
    let invalid_float_fade_id, invalid_float_fade_ok, invalid_float_fade_errors = PgSession::FadeFloat(adapter, "session_records", "invalid-float-fade", -1e308 * 2.0, 600);
    assert(invalid_float_fade_errors.len == 0 && !invalid_float_fade_ok && invalid_float_fade_id == 0);
    let session_fade_bool_id, session_fade_bool_ok, session_fade_bool_errors = PgSession::FadeBool(adapter, "session_records", "session-fade-bool", false, 600);
    assert(session_fade_bool_errors.len == 0 && session_fade_bool_ok && session_fade_bool_id == 110);
    let session_deleted, session_delete_errors = PgSession::Del(adapter, "session_records", "session-delete-key");
    assert(session_delete_errors.len == 0 && session_deleted);
    let session_counter, session_counter_found, session_counter_errors = PgSession::Inc(adapter, "session_records", "session-counter");
    assert(session_counter_errors.len == 0 && session_counter_found && session_counter == 8);

    var params = pg::Params { .. };
    let any_int = X::AnyInt(42);
    assert(Pg::ParamAny(params, any_int));
    let any_float = X::AnyFloat(1.25);
    assert(Pg::ParamAny(params, any_float));
    let any_positive_infinity = X::AnyFloat(1e308 * 2.0);
    assert(Pg::ParamAny(params, any_positive_infinity));
    let any_negative_infinity = X::AnyFloat(-1e308 * 2.0);
    assert(Pg::ParamAny(params, any_negative_infinity));
    var zero = 0.0;
    let any_nan = X::AnyFloat(zero / zero);
    assert(Pg::ParamAny(params, any_nan));
    let any_uint = X::AnyUInt(18446744073709551615);
    assert(Pg::ParamAny(params, any_uint));
    var rows_seen = 0;
    var answer = 0;
    var ratio = 0.0;
    var positive_infinity = 0.0;
    var negative_infinity = 0.0;
    var nan = 0.0;
    let sql = "SELECT $1::bigint AS answer, $2::float8 AS ratio, $3::float8 AS positive_infinity, $4::float8 AS negative_infinity, $5::float8 AS nan, 18446744073709551615::numeric AS uint_max, -1::numeric AS negative_uint, 18446744073709551616::numeric AS uint_overflow, NULL::numeric AS null_uint, $6::numeric AS bound_uint64, 9223372036854775807::numeric AS int64_max, -9223372036854775808::numeric AS int64_min, 9223372036854775808::numeric AS int64_overflow, NULL::numeric AS null_int64, DATE '1970-01-01' AS epoch_date, DATE '2024-02-29' AS leap_day, NULL::date AS null_date, 'not-a-date'::text AS invalid_date, '0000-01-01'::text AS year_zero_date, TIMESTAMPTZ '2024-02-29 12:34:56.123456+02:30' AS timestamp_offset, UUID '00112233-4455-6677-8899-aabbccddeeff' AS uuid_value, NULL::uuid AS null_uuid, ARRAY['alpha', 'NULL', NULL, '']::text[] AS text_array, ARRAY[1,-2,3]::bigint[] AS integer_array, ARRAY[true,false]::boolean[] AS boolean_array, ARRAY[1.25::float8,-2.5::float8,'Infinity'::float8,'NaN'::float8]::float8[] AS float_array, 12345678901234567890123456789012345678901234567890.0012300::numeric AS numeric_wide, -9876543210987654321098765432109876543210.012300::numeric AS numeric_negative, NULL::numeric AS numeric_null, 'NaN'::numeric AS numeric_nan, 'Infinity'::numeric AS numeric_positive_infinity, '-Infinity'::numeric AS numeric_negative_infinity";
    var uint_max: u64 = 0;
    var uint_max_ok = false;
    var negative_uint_ok = true;
    var uint_overflow_ok = true;
    var null_uint_ok = true;
    var bound_uint64: u64 = 0;
    var bound_uint64_ok = false;
    var int64_max: i64 = 0;
    var int64_max_ok = false;
    var int64_min: i64 = 0;
    var int64_min_ok = false;
    var int64_overflow_ok = true;
    var null_int64_ok = true;
    var epoch_date: i64 = -1;
    var epoch_date_ok = false;
    var leap_day: i64 = 0;
    var leap_day_ok = false;
    var null_date_ok = true;
    var invalid_date_ok = true;
    var year_zero_date_ok = true;
    var timestamp_offset: i64 = 0;
    var timestamp_offset_ok = false;
    var uuid_bytes: u8[16] = [0; 16];
    var uuid_ok = false;
    var null_uuid_ok = true;
    var text_array = Pg::PgArray { .. };
    var text_array_ok = false;
    var integer_array: i64[>..] = [];
    var integer_array_ok = false;
    var boolean_array: bool[>..] = [];
    var boolean_array_ok = false;
    var float_array: f64[>..] = [];
    var float_array_ok = false;
    var numeric_wide = Pg::PgNumeric { .. };
    var numeric_wide_ok = false;
    var numeric_negative = Pg::PgNumeric { .. };
    var numeric_negative_ok = false;
    var numeric_null_ok = true;
    var numeric_nan = Pg::PgNumeric { .. };
    var numeric_nan_ok = false;
    var numeric_positive_infinity = Pg::PgNumeric { .. };
    var numeric_positive_infinity_ok = false;
    var numeric_negative_infinity = Pg::PgNumeric { .. };
    var numeric_negative_infinity_ok = false;
    let row_count, query_errors = Pg::Query(adapter, sql, params) { row =>
        assert(Pg::FieldCount(row) == 32);
        assert(!Pg::IsNull(row, 0));
        answer = Pg::Int(row, 0);
        ratio = Pg::Float64(row, 1);
        positive_infinity = Pg::Float64(row, 2);
        negative_infinity = Pg::Float64(row, 3);
        nan = Pg::Float64(row, 4);
        uint_max, uint_max_ok = Pg::Uint64(row, 5);
        let _, negative_uint_valid = Pg::Uint64(row, 6);
        let _, uint_overflow_valid = Pg::Uint64(row, 7);
        let _, null_uint_valid = Pg::Uint64(row, 8);
        negative_uint_ok = negative_uint_valid;
        uint_overflow_ok = uint_overflow_valid;
        null_uint_ok = null_uint_valid;
        assert(Pg::IsNull(row, 8));
        bound_uint64, bound_uint64_ok = Pg::Uint64(row, 9);
        int64_max, int64_max_ok = Pg::Int64(row, 10);
        int64_min, int64_min_ok = Pg::Int64(row, 11);
        let _, int64_overflow_valid = Pg::Int64(row, 12);
        let _, null_int64_valid = Pg::Int64(row, 13);
        int64_overflow_ok = int64_overflow_valid;
        null_int64_ok = null_int64_valid;
        assert(Pg::IsNull(row, 13));
        epoch_date, epoch_date_ok = Pg::DateUnix(row, 14);
        leap_day, leap_day_ok = Pg::DateUnix(row, 15);
        let _, null_date_valid = Pg::DateUnix(row, 16);
        let _, invalid_date_valid = Pg::DateUnix(row, 17);
        let _, year_zero_date_valid = Pg::DateUnix(row, 18);
        timestamp_offset, timestamp_offset_ok = Pg::TimestampUnixMicros(row, 19);
        uuid_bytes, uuid_ok = Pg::UuidBytes(row, 20);
        let _, null_uuid_valid = Pg::UuidBytes(row, 21);
        null_uuid_ok = null_uuid_valid;
        text_array, text_array_ok = Pg::TextArray(row, 22);
        integer_array, integer_array_ok = Pg::Int64Array(row, 23);
        boolean_array, boolean_array_ok = Pg::BoolArray(row, 24);
        float_array, float_array_ok = Pg::Float64Array(row, 25);
        numeric_wide, numeric_wide_ok = Pg::Numeric(row, 26);
        numeric_negative, numeric_negative_ok = Pg::Numeric(row, 27);
        let _, numeric_null_valid = Pg::Numeric(row, 28);
        numeric_null_ok = numeric_null_valid;
        assert(Pg::IsNull(row, 28));
        numeric_nan, numeric_nan_ok = Pg::Numeric(row, 29);
        numeric_positive_infinity, numeric_positive_infinity_ok = Pg::Numeric(row, 30);
        numeric_negative_infinity, numeric_negative_infinity_ok = Pg::Numeric(row, 31);
        null_date_ok = null_date_valid;
        invalid_date_ok = invalid_date_valid;
        year_zero_date_ok = year_zero_date_valid;
        assert(Pg::IsNull(row, 16));
        rows_seen++;
    };
    assert(query_errors.len == 0 && row_count == 1 && rows_seen == 1 && answer == 42 && ratio == 1.25);
    assert(uint_max_ok && uint_max == 18446744073709551615);
    assert(!negative_uint_ok && !uint_overflow_ok && !null_uint_ok);
    assert(bound_uint64_ok && bound_uint64 == 18446744073709551615);
    assert(int64_max_ok && int64_max == 9223372036854775807);
    assert(int64_min_ok && int64_min == -9223372036854775808);
    assert(!int64_overflow_ok && !null_int64_ok);
    assert(epoch_date_ok && epoch_date == 0);
    assert(leap_day_ok && leap_day == 1709164800);
    assert(!null_date_ok && !invalid_date_ok && !year_zero_date_ok);
    assert(timestamp_offset_ok && timestamp_offset == 1709201096123456);
    assert(uuid_ok && uuid_bytes[0] == 0x00 && uuid_bytes[1] == 0x11 && uuid_bytes[15] == 0xFF);
    assert(!null_uuid_ok);
    assert(text_array_ok && Pg::TextArrayLen(text_array) == 4);
    assert(Pg::TextArrayValue(text_array, 0) == "alpha");
    assert(Pg::TextArrayValue(text_array, 1) == "NULL" && !Pg::TextArrayIsNull(text_array, 1));
    assert(Pg::TextArrayIsNull(text_array, 2));
    assert(Pg::TextArrayValue(text_array, 3) == "" && !Pg::TextArrayIsNull(text_array, 3));
    assert(integer_array_ok && integer_array.len == 3 && integer_array[0] == 1 && integer_array[1] == -2 && integer_array[2] == 3);
    assert(boolean_array_ok && boolean_array.len == 2 && boolean_array[0] && !boolean_array[1]);
    assert(float_array_ok && float_array.len == 4 && float_array[0] == 1.25 && float_array[1] == -2.5);
    assert(float_array[2] / 2.0 == float_array[2] && float_array[3] != float_array[3]);
    assert(numeric_wide_ok && numeric_wide.coefficient == "123456789012345678901234567890123456789012345678900012300" && numeric_wide.scale == 7);
    assert(numeric_negative_ok && numeric_negative.coefficient == "-9876543210987654321098765432109876543210012300" && numeric_negative.scale == 6);
    assert(numeric_nan_ok && numeric_nan.kind == Pg::PgNumericKindNaN);
    assert(numeric_positive_infinity_ok && numeric_positive_infinity.kind == Pg::PgNumericKindPositiveInfinity);
    assert(numeric_negative_infinity_ok && numeric_negative_infinity.kind == Pg::PgNumericKindNegativeInfinity);
    assert(!numeric_null_ok);
    assert(positive_infinity / 2.0 == positive_infinity);
    assert(negative_infinity / 2.0 == negative_infinity);
    assert(nan != nan);
    assert(!Pg::InTransaction(adapter));

    let first_int, first_int_ok, first_int_errors = Pg::QInt(adapter, "SELECT 42::bigint");
    let null_int, null_int_ok, null_int_errors = Pg::QInt(adapter, "SELECT NULL::bigint");
    let missing_int, missing_int_ok, missing_int_errors = Pg::QInt(adapter, "SELECT 42::bigint WHERE FALSE");
    assert(first_int_errors.len == 0 && first_int_ok && first_int == 42);
    assert(null_int_errors.len == 0 && !null_int_ok && null_int == 0);
    assert(missing_int_errors.len == 0 && !missing_int_ok && missing_int == 0);

    var query_cache = RamCache::Cache { .. };
    assert(RamCache::Init(query_cache, 60, 1));
    let query_cache_answer_key = Pg::query_cache_key("integration-scores", "answer");
    let query_cache_answer_found_key = Pg::query_cache_found_key(query_cache_answer_key);
    assert(RamCache::SetInt(query_cache, query_cache_answer_key, 41));
    assert(RamCache::SetBool(query_cache, query_cache_answer_found_key, true));
    let seeded_query, seeded_query_found, seeded_query_errors = Pg::CQInt(
        query_cache, adapter, "integration-scores", "answer", "SELECT 42::bigint",
    );
    assert(seeded_query_errors.len == 0 && seeded_query_found && seeded_query == 41);
    Pg::DeleteCachedQuery(query_cache, "integration-scores", "answer");
    assert(RamCache::GetValue(query_cache, query_cache_answer_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_answer_found_key).kind == Dummy::ValueKindMissing);
    let deleted_query, deleted_query_found, deleted_query_errors = Pg::CQInt(
        query_cache, adapter, "integration-scores", "answer", "SELECT 42::bigint",
    );
    assert(deleted_query_errors.len == 0 && deleted_query_found && deleted_query == 42);
    let cached_query_hit, cached_query_hit_found, cached_query_hit_errors = Pg::CQInt(
        query_cache, adapter, "integration-scores", "answer", "SELECT 99::bigint",
    );
    assert(cached_query_hit_errors.len == 0 && cached_query_hit_found && cached_query_hit == 42);
    let query_cache_second_key = Pg::query_cache_key("integration-scores", "second");
    let query_cache_second_found_key = Pg::query_cache_found_key(query_cache_second_key);
    assert(RamCache::SetInt(query_cache, query_cache_second_key, 100));
    assert(RamCache::SetBool(query_cache, query_cache_second_found_key, true));
    assert(Pg::InvalidateQueryBucket(query_cache, "integration-scores") == 4);
    assert(RamCache::GetValue(query_cache, query_cache_answer_key).kind == Dummy::ValueKindMissing);
    assert(RamCache::GetValue(query_cache, query_cache_answer_found_key).kind == Dummy::ValueKindMissing);
    let after_bucket_invalidation, after_bucket_invalidation_found, after_bucket_invalidation_errors = Pg::CQInt(
        query_cache, adapter, "integration-scores", "answer", "SELECT 42::bigint",
    );
    assert(after_bucket_invalidation_errors.len == 0 && after_bucket_invalidation_found && after_bucket_invalidation == 42);

    var q_int_params = pg::Params { .. };
    let unsupported_parameter = X::AnyExtension(-7, "\x01\x02");
    assert(!Pg::ParamAny(q_int_params, unsupported_parameter));
    let malformed_timestamp_parameter = X::AnyExtension(-1, "\x01");
    assert(!Pg::ParamAny(q_int_params, malformed_timestamp_parameter));
    var coerced_key_builder = X::AnyMapBegin();
    let non_json_key = X::AnyInt(1);
    let non_json_value = X::AnyString("value");
    assert(X::AnyMapAppend(coerced_key_builder, non_json_key, non_json_value));
    let coerced_key_map = X::AnyMapFinish(coerced_key_builder);
    let coerced_key_json, coerced_key_json_ok = X::AnyToJson(coerced_key_map);
    assert(coerced_key_json_ok && coerced_key_json == "{\"1\":\"value\"}");
    let invalid_parameter = X::Any { .. };
    assert(!Pg::ParamAny(q_int_params, invalid_parameter));
    let q_int_any = X::AnyInt(73);
    assert(Pg::ParamAny(q_int_params, q_int_any));
    let bound_int, bound_int_ok, bound_int_errors = Pg::QInt(adapter, "SELECT $1::bigint", q_int_params);
    assert(bound_int_errors.len == 0 && bound_int_ok && bound_int == 73);

    var null_and_int_params = pg::Params { .. };
    let null_any = X::AnyNull();
    let second_int_any = X::AnyInt(73);
    assert(Pg::ParamAny(null_and_int_params, null_any));
    assert(Pg::ParamAny(null_and_int_params, second_int_any));
    let null_and_int, null_and_int_ok, null_and_int_errors = Pg::QBool(
        adapter, "SELECT $1::text IS NULL AND $2::bigint = 73", null_and_int_params,
    );
    assert(null_and_int_errors.len == 0 && null_and_int_ok && null_and_int);

    let tsv, tsv_errors = Pg::QTsv(
        adapter,
        "value\n",
        "SELECT value FROM text_samples ORDER BY value",
    );
    assert(tsv_errors.len == 0 && tsv == "value\nalpha\t\nbeta\t\n");

    var tsv_params = pg::Params { .. };
    pg::param(tsv_params, "seventy three");
    pg::param(tsv_params, 73);
    let bound_tsv, bound_tsv_errors = Pg::QTsv(
        adapter,
        "text\tinteger\n",
        "SELECT $1::text AS text_value, $2::bigint AS integer_value",
        tsv_params,
    );
    assert(bound_tsv_errors.len == 0 && bound_tsv == "text\tinteger\nseventy three\t73\t\n");

    let null_tsv, null_tsv_errors = Pg::QTsv(
        adapter,
        "first\tsecond\n",
        "SELECT NULL::text AS first_value, 'one'::text AS second_value",
    );
    assert(null_tsv_errors.len == 0 && null_tsv == "first\tsecond\n\tone\t\n");

    let empty_tsv, empty_tsv_errors = Pg::QTsv(
        adapter,
        "header\n",
        "SELECT 'first'::text AS first_value, 'second'::text AS second_value WHERE FALSE",
    );
    assert(empty_tsv_errors.len == 0 && empty_tsv == "header\n");

    let first_text_row, first_text_row_found, first_text_row_valid, first_text_row_errors = Pg::QFirstStrArr(
        adapter,
        "SELECT 17::bigint AS integer_value, 'seventeen'::text AS text_value",
    );
    assert(first_text_row_errors.len == 0 && first_text_row_found && first_text_row_valid);
    assert(A::StringListLen(first_text_row) == 2);
    assert(A::StringListAt(first_text_row, 0) == "17" && A::StringListAt(first_text_row, 1) == "seventeen");

    var first_text_row_params = pg::Params { .. };
    pg::param(first_text_row_params, "seventy three");
    pg::param(first_text_row_params, 73);
    let bound_first_text_row, bound_first_text_row_found, bound_first_text_row_valid, bound_first_text_row_errors = Pg::QFirstStrArr(
        adapter,
        "SELECT $1::text AS text_value, $2::bigint AS integer_value",
        first_text_row_params,
    );
    assert(bound_first_text_row_errors.len == 0 && bound_first_text_row_found && bound_first_text_row_valid);
    assert(A::StringListLen(bound_first_text_row) == 2);
    assert(A::StringListAt(bound_first_text_row, 0) == "seventy three" && A::StringListAt(bound_first_text_row, 1) == "73");

    let null_text_row, null_text_row_found, null_text_row_valid, null_text_row_errors = Pg::QFirstStrArr(
        adapter,
        "SELECT NULL::text AS first_value, 'one'::text AS second_value",
    );
    assert(null_text_row_errors.len == 0 && null_text_row_found && !null_text_row_valid);
    assert(A::StringListLen(null_text_row) == 2);
    assert(A::StringListAt(null_text_row, 0) == "" && A::StringListAt(null_text_row, 1) == "one");

    let missing_text_row, missing_text_row_found, missing_text_row_valid, missing_text_row_errors = Pg::QFirstStrArr(
        adapter,
        "SELECT 'first'::text AS first_value, 'second'::text AS second_value WHERE FALSE",
    );
    assert(missing_text_row_errors.len == 0 && !missing_text_row_found && missing_text_row_valid);
    assert(A::StringListLen(missing_text_row) == 0);

    var insert_scores = dictionary<const u8[:], i64> {};
    insert_scores.insert("score", 42);
    let inserted_score_id, inserted_score_ok, inserted_score_errors = Pg::InsertReturningId(adapter, "scores", insert_scores);
    assert(inserted_score_errors.len == 0 && inserted_score_ok && inserted_score_id == 88);
    var insert_names = dictionary<const u8[:], const u8[:]> {};
    insert_names.insert("name", "Ada");
    let inserted_name_id, inserted_name_ok, inserted_name_errors = Pg::InsertReturningId(adapter, "users", insert_names);
    assert(inserted_name_errors.len == 0 && inserted_name_ok && inserted_name_id == 89);

    var q_float_params = pg::Params { .. };
    let q_float_any = X::AnyFloat(1.25);
    assert(Pg::ParamAny(q_float_params, q_float_any));
    let bound_float, bound_float_ok, bound_float_errors = Pg::QFloat(adapter, "SELECT $1::float8", q_float_params);
    assert(bound_float_errors.len == 0 && bound_float_ok && bound_float == 1.25);

    var q_bool_params = pg::Params { .. };
    let q_bool_any = X::AnyBool(true);
    assert(Pg::ParamAny(q_bool_params, q_bool_any));
    let bound_bool, bound_bool_ok, bound_bool_errors = Pg::QBool(adapter, "SELECT $1::boolean", q_bool_params);
    assert(bound_bool_errors.len == 0 && bound_bool_ok && bound_bool);

    var q_str_params = pg::Params { .. };
    let q_str_any = X::AnyString("owned result");
    assert(Pg::ParamAny(q_str_params, q_str_any));
    let bound_str, bound_str_ok, bound_str_errors = Pg::QStr(adapter, "SELECT $1::text", q_str_params);
    assert(bound_str_errors.len == 0 && bound_str_ok && bound_str == "owned result");

    var q_timestamp_params = pg::Params { .. };
    let q_timestamp_any = X::AnyTimestamp(X::Timestamp { UnixSeconds: 1709210096, Nanoseconds: 123456789 });
    let q_timestamp_bc_any = X::AnyTimestamp(X::Timestamp { UnixSeconds: -62167121755, Nanoseconds: 1000000 });
    assert(Pg::ParamAny(q_timestamp_params, q_timestamp_any));
    assert(Pg::ParamAny(q_timestamp_params, q_timestamp_bc_any));
    let bound_timestamps, bound_timestamps_ok, bound_timestamps_errors = Pg::QBool(
        adapter,
        "SELECT $1::timestamptz IS NOT NULL AND $2::timestamptz IS NOT NULL",
        q_timestamp_params,
    );
    assert(bound_timestamps_errors.len == 0 && bound_timestamps_ok && bound_timestamps);

    var q_bytes_params = pg::Params { .. };
    let q_bytes_any = X::AnyBinary("\x00\x01\x7F\x80\xFF");
    assert(Pg::ParamAny(q_bytes_params, q_bytes_any));
    let bound_bytes_hex, bound_bytes_ok, bound_bytes_errors = Pg::QStr(
        adapter, "SELECT encode($1::bytea, 'hex')", q_bytes_params,
    );
    assert(bound_bytes_errors.len == 0 && bound_bytes_ok && bound_bytes_hex == "00017f80ff");
    var q_empty_bytes_params = pg::Params { .. };
    let q_empty_bytes_any = X::AnyBinary("");
    assert(Pg::ParamAny(q_empty_bytes_params, q_empty_bytes_any));
    let bound_empty_bytes_hex, bound_empty_bytes_ok, bound_empty_bytes_errors = Pg::QStr(
        adapter, "SELECT encode($1::bytea, 'hex')", q_empty_bytes_params,
    );
    assert(bound_empty_bytes_errors.len == 0 && bound_empty_bytes_ok && bound_empty_bytes_hex == "");
    var any_json_object_params = pg::Params { .. };
    let any_json_object, any_json_object_valid = X::AnyFromJson("{\"a\":1,\"z\":18446744073709551615}");
    assert(any_json_object_valid && Pg::ParamAny(any_json_object_params, any_json_object));
    let bound_json_object, bound_json_object_ok, bound_json_object_errors = Pg::QStr(
        adapter, "SELECT $1::jsonb::text AS value", any_json_object_params,
    );
    assert(bound_json_object_errors.len == 0 && bound_json_object_ok);
    assert(bound_json_object == "{\"a\": 1, \"z\": 18446744073709551615}");
    let null_str, null_str_ok, null_str_errors = Pg::QStr(adapter, "SELECT NULL::text");
    assert(null_str_errors.len == 0 && !null_str_ok && null_str.len == 0);

    let counted_rows, counted_rows_ok, counted_rows_errors = Pg::QCount(adapter, "SELECT value FROM int_samples ORDER BY value");
    assert(counted_rows_errors.len == 0 && counted_rows_ok && counted_rows == 3);
    let found_user_id, found_user_id_ok, found_user_id_errors = Pg::QId(adapter, "users", "user-key");
    assert(found_user_id_errors.len == 0 && found_user_id_ok && found_user_id == 7);
    let user_exists, user_exists_ok, user_exists_errors = Pg::QExists(adapter, "users", 7);
    assert(user_exists_errors.len == 0 && user_exists_ok && user_exists);
    let unique_id, unique_id_ok, unique_id_errors = Pg::QUniq(adapter, "users", 7);
    assert(unique_id_errors.len == 0 && unique_id_ok && unique_id == "user-key");

    let table_exists, table_exists_ok, table_exists_errors = Pg::TableExists(adapter, "known_table");
    assert(table_exists_errors.len == 0 && table_exists_ok && table_exists);
    let missing_table, missing_table_ok, missing_table_errors = Pg::TableExists(adapter, "missing_table");
    assert(missing_table_errors.len == 0 && missing_table_ok && !missing_table);
    let injected_name, injected_name_ok, injected_name_errors = Pg::TableExists(adapter, "missing' OR TRUE --");
    assert(injected_name_errors.len == 0 && injected_name_ok && !injected_name);
    let view_exists, view_exists_ok, view_exists_errors = Pg::ViewExists(adapter, "known_view");
    assert(view_exists_errors.len == 0 && view_exists_ok && view_exists);
    let table_as_view, table_as_view_ok, table_as_view_errors = Pg::ViewExists(adapter, "known_table");
    assert(table_as_view_errors.len == 0 && table_as_view_ok && !table_as_view);

    let int_values, int_values_ok, int_values_errors = Pg::QIntArr(adapter, "SELECT 42::bigint");
    assert(int_values_errors.len == 0 && int_values_ok && int_values.len == 1 && int_values[0] == 42);
    let bound_int_values, bound_int_values_ok, bound_int_values_errors = Pg::QIntArr(adapter, "SELECT $1::bigint", q_int_params);
    assert(bound_int_values_errors.len == 0 && bound_int_values_ok && bound_int_values.len == 1 && bound_int_values[0] == 73);
    let int_null_values, int_null_values_ok, int_null_values_errors = Pg::QIntArr(adapter, "SELECT NULL::bigint");
    assert(int_null_values_errors.len == 0 && !int_null_values_ok && int_null_values.len == 1 && int_null_values[0] == 0);
    let no_int_values, no_int_values_ok, no_int_values_errors = Pg::QIntArr(adapter, "SELECT 42::bigint WHERE FALSE");
    assert(no_int_values_errors.len == 0 && no_int_values_ok && no_int_values.len == 0);
    let multi_int_values, multi_int_values_ok, multi_int_values_errors = Pg::QIntArr(adapter, "SELECT value FROM int_samples ORDER BY value");
    assert(multi_int_values_errors.len == 0 && multi_int_values_ok && multi_int_values.len == 3);
    assert(multi_int_values[0] == -3 && multi_int_values[1] == 0 && multi_int_values[2] == 17);
    let cached_int_values, cached_int_values_ok, cached_int_values_errors = Pg::CQIntArr(
        query_cache, adapter, "integration-array-scores", "shared-arrays", "SELECT value FROM int_samples ORDER BY value",
    );
    assert(cached_int_values_errors.len == 0 && cached_int_values_ok && cached_int_values.len == 3);
    assert(cached_int_values[0] == -3 && cached_int_values[1] == 0 && cached_int_values[2] == 17);
    let cached_int_values_hit, cached_int_values_hit_ok, cached_int_values_hit_errors = Pg::CQIntArr(
        query_cache, adapter, "integration-array-scores", "shared-arrays", "SELECT 999::bigint",
    );
    assert(cached_int_values_hit_errors.len == 0 && cached_int_values_hit_ok && cached_int_values_hit.len == 3);
    assert(cached_int_values_hit[0] == -3 && cached_int_values_hit[1] == 0 && cached_int_values_hit[2] == 17);

    let int_counts, int_counts_ok, int_counts_errors = Pg::QIntCountMap(adapter, "SELECT value FROM int_count_samples ORDER BY value");
    assert(int_counts_errors.len == 0 && int_counts_ok && M::SortedKeys(int_counts).len == 2);
    assert(M::GetOr(int_counts, -1, 0) == 1 && M::GetOr(int_counts, 2, 0) == 3);
    let bound_int_counts, bound_int_counts_ok, bound_int_counts_errors = Pg::QIntCountMap(adapter, "SELECT $1::bigint", q_int_params);
    assert(bound_int_counts_errors.len == 0 && bound_int_counts_ok && M::GetOr(bound_int_counts, 73, 0) == 1);
    let null_int_counts, null_int_counts_ok, null_int_counts_errors = Pg::QIntCountMap(adapter, "SELECT NULL::bigint");
    assert(null_int_counts_errors.len == 0 && !null_int_counts_ok && M::GetOr(null_int_counts, 0, 0) == 1);
    let no_int_counts, no_int_counts_ok, no_int_counts_errors = Pg::QIntCountMap(adapter, "SELECT 42::bigint WHERE FALSE");
    assert(no_int_counts_errors.len == 0 && no_int_counts_ok && M::SortedKeys(no_int_counts).len == 0);

    let int_set, int_set_ok, int_set_errors = Pg::QIntBoolMap(adapter, "SELECT value FROM int_samples ORDER BY value");
    assert(int_set_errors.len == 0 && int_set_ok && M::SortedKeys(int_set).len == 3);
    assert(M::GetOr(int_set, -3, false) && M::GetOr(int_set, 0, false) && M::GetOr(int_set, 17, false));
    let bound_int_set, bound_int_set_ok, bound_int_set_errors = Pg::QIntBoolMap(adapter, "SELECT $1::bigint", q_int_params);
    assert(bound_int_set_errors.len == 0 && bound_int_set_ok && M::GetOr(bound_int_set, 73, false));
    let null_int_set, null_int_set_ok, null_int_set_errors = Pg::QIntBoolMap(adapter, "SELECT NULL::bigint");
    assert(null_int_set_errors.len == 0 && !null_int_set_ok && M::GetOr(null_int_set, 0, false));
    let int_set_after_null, int_set_after_null_ok, int_set_after_null_errors = Pg::QIntBoolMap(adapter, "SELECT value FROM int_set_null_samples ORDER BY position");
    assert(int_set_after_null_errors.len == 0 && !int_set_after_null_ok && M::SortedKeys(int_set_after_null).len == 1);
    assert(M::GetOr(int_set_after_null, 17, false) && !M::GetOr(int_set_after_null, 0, false));
    let no_int_set, no_int_set_ok, no_int_set_errors = Pg::QIntBoolMap(adapter, "SELECT 42::bigint WHERE FALSE");
    assert(no_int_set_errors.len == 0 && no_int_set_ok && M::SortedKeys(no_int_set).len == 0);

    let string_values, string_values_ok, string_values_errors = Pg::QStrArr(adapter, "SELECT $1::text", q_str_params);
    assert(string_values_errors.len == 0 && string_values_ok && A::StringListLen(string_values) == 1);
    assert(A::StringListAt(string_values, 0) == "owned result");
    let multi_string_values, multi_string_values_ok, multi_string_values_errors = Pg::QStrArr(adapter, "SELECT value FROM text_samples ORDER BY value");
    assert(multi_string_values_errors.len == 0 && multi_string_values_ok && A::StringListLen(multi_string_values) == 2);
    assert(A::StringListAt(multi_string_values, 0) == "alpha" && A::StringListAt(multi_string_values, 1) == "beta");
    let cached_string_values, cached_string_values_ok, cached_string_values_errors = Pg::CQStrArr(
        query_cache, adapter, "integration-array-scores", "shared-arrays", "SELECT value FROM text_samples ORDER BY value",
    );
    assert(cached_string_values_errors.len == 0 && cached_string_values_ok && A::StringListLen(cached_string_values) == 2);
    assert(A::StringListAt(cached_string_values, 0) == "alpha" && A::StringListAt(cached_string_values, 1) == "beta");
    let cached_string_values_hit, cached_string_values_hit_ok, cached_string_values_hit_errors = Pg::CQStrArr(
        query_cache, adapter, "integration-array-scores", "shared-arrays", "SELECT 'ignored'::text",
    );
    assert(cached_string_values_hit_errors.len == 0 && cached_string_values_hit_ok && A::StringListLen(cached_string_values_hit) == 2);
    assert(A::StringListAt(cached_string_values_hit, 0) == "alpha" && A::StringListAt(cached_string_values_hit, 1) == "beta");
    let cached_int_values_after_string, cached_int_values_after_string_ok, cached_int_values_after_string_errors = Pg::CQIntArr(
        query_cache, adapter, "integration-array-scores", "shared-arrays", "SELECT 999::bigint",
    );
    assert(cached_int_values_after_string_errors.len == 0 && cached_int_values_after_string_ok && cached_int_values_after_string.len == 3);
    assert(cached_int_values_after_string[0] == -3 && cached_int_values_after_string[1] == 0 && cached_int_values_after_string[2] == 17);

    var string_count_storage: u8[>..] = [];
    let string_counts, string_counts_ok, string_counts_errors = Pg::QStrCountMap(adapter, "SELECT value FROM text_count_samples ORDER BY value", string_count_storage);
    assert(string_counts_errors.len == 0 && string_counts_ok && string_count_storage.len > 0 && M::SortedKeys(string_counts).len == 2);
    assert(M::GetOr(string_counts, "alpha", 0) == 2 && M::GetOr(string_counts, "beta", 0) == 2);
    var bound_string_count_storage: u8[>..] = [];
    let bound_string_counts, bound_string_counts_ok, bound_string_counts_errors = Pg::QStrCountMap(adapter, "SELECT $1::text", q_str_params, bound_string_count_storage);
    assert(bound_string_counts_errors.len == 0 && bound_string_counts_ok && bound_string_count_storage.len == 12);
    assert(M::GetOr(bound_string_counts, "owned result", 0) == 1);
    var null_string_count_storage: u8[>..] = [];
    let null_string_counts, null_string_counts_ok, null_string_counts_errors = Pg::QStrCountMap(adapter, "SELECT NULL::text", null_string_count_storage);
    assert(null_string_count_storage.len == 0 && null_string_counts_errors.len == 0 && !null_string_counts_ok && M::GetOr(null_string_counts, "", 0) == 1);
    var no_string_count_storage: u8[>..] = [];
    let no_string_counts, no_string_counts_ok, no_string_counts_errors = Pg::QStrCountMap(adapter, "SELECT NULL::text WHERE FALSE", no_string_count_storage);
    assert(no_string_count_storage.len == 0 && no_string_counts_errors.len == 0 && no_string_counts_ok && M::SortedKeys(no_string_counts).len == 0);

    var string_set_storage: u8[>..] = [];
    let string_set, string_set_ok, string_set_errors = Pg::QStrBoolMap(adapter, "SELECT value FROM text_samples ORDER BY value", string_set_storage);
    assert(string_set_errors.len == 0 && string_set_ok && string_set_storage.len > 0 && M::SortedKeys(string_set).len == 2);
    assert(M::GetOr(string_set, "alpha", false) && M::GetOr(string_set, "beta", false));
    var bound_string_set_storage: u8[>..] = [];
    let bound_string_set, bound_string_set_ok, bound_string_set_errors = Pg::QStrBoolMap(adapter, "SELECT $1::text", q_str_params, bound_string_set_storage);
    assert(bound_string_set_errors.len == 0 && bound_string_set_ok && bound_string_set_storage.len == 12);
    assert(M::GetOr(bound_string_set, "owned result", false));
    var null_string_set_storage: u8[>..] = [];
    let null_string_set, null_string_set_ok, null_string_set_errors = Pg::QStrBoolMap(adapter, "SELECT NULL::text", null_string_set_storage);
    assert(null_string_set_errors.len == 0 && !null_string_set_ok && M::GetOr(null_string_set, "", false));
    var string_set_after_null_storage: u8[>..] = [];
    let string_set_after_null, string_set_after_null_ok, string_set_after_null_errors = Pg::QStrBoolMap(adapter, "SELECT value FROM string_set_null_samples ORDER BY position", string_set_after_null_storage);
    assert(string_set_after_null_errors.len == 0 && !string_set_after_null_ok && M::SortedKeys(string_set_after_null).len == 1);
    assert(M::GetOr(string_set_after_null, "alpha", false) && !M::GetOr(string_set_after_null, "", false));
    var no_string_set_storage: u8[>..] = [];
    let no_string_set, no_string_set_ok, no_string_set_errors = Pg::QStrBoolMap(adapter, "SELECT NULL::text WHERE FALSE", no_string_set_storage);
    assert(no_string_set_errors.len == 0 && no_string_set_ok && M::SortedKeys(no_string_set).len == 0);
    let null_string_values, null_string_values_ok, null_string_values_errors = Pg::QStrArr(adapter, "SELECT NULL::text");
    assert(null_string_values_errors.len == 0 && !null_string_values_ok && A::StringListLen(null_string_values) == 1);
    assert(A::StringListAt(null_string_values, 0) == "");

    let json_int_values, json_int_values_ok, json_int_values_errors = Pg::QJsonIntArr(adapter, "SELECT '[1,2,-3]'::text");
    assert(json_int_values_errors.len == 0 && json_int_values_ok && json_int_values.len == 3);
    assert(json_int_values[0] == 1 && json_int_values[1] == 2 && json_int_values[2] == -3);
    var json_int_params = pg::Params { .. };
    let json_array_any, json_array_any_valid = X::AnyFromJson("[4,5]");
    assert(json_array_any_valid && Pg::ParamAny(json_int_params, json_array_any));
    let bound_json_int_values, bound_json_int_values_ok, bound_json_int_values_errors = Pg::QJsonIntArr(adapter, "SELECT $1::text AS json_values", json_int_params);
    assert(bound_json_int_values_errors.len == 0 && bound_json_int_values_ok && bound_json_int_values.len == 2);
    assert(bound_json_int_values[0] == 4 && bound_json_int_values[1] == 5);
    let null_json_int_values, null_json_int_values_ok, null_json_int_values_errors = Pg::QJsonIntArr(adapter, "SELECT NULL::text");
    assert(null_json_int_values_errors.len == 0 && !null_json_int_values_ok && null_json_int_values.len == 0);
    let invalid_json_int_values, invalid_json_int_values_ok, invalid_json_int_values_errors = Pg::QJsonIntArr(adapter, "SELECT '[1,]'::text");
    assert(invalid_json_int_values_errors.len == 0 && !invalid_json_int_values_ok && invalid_json_int_values.len == 0);
    let no_json_int_values, no_json_int_values_ok, no_json_int_values_errors = Pg::QJsonIntArr(adapter, "SELECT '[7]'::text WHERE FALSE");
    assert(no_json_int_values_errors.len == 0 && !no_json_int_values_ok && no_json_int_values.len == 0);

    let tuple_int, tuple_text, tuple_int_str_ok, tuple_int_str_errors = Pg::QIntStr(adapter, "SELECT 17::bigint AS integer_value, 'seventeen'::text AS text_value");
    assert(tuple_int_str_errors.len == 0 && tuple_int_str_ok && tuple_int == 17 && tuple_text == "seventeen");
    var tuple_int_str_params = pg::Params { .. };
    pg::param(tuple_int_str_params, 73);
    pg::param(tuple_int_str_params, "seventy three");
    let bound_tuple_int, bound_tuple_text, bound_tuple_int_str_ok, bound_tuple_int_str_errors = Pg::QIntStr(adapter, "SELECT $1::bigint AS integer_value, $2::text AS text_value", tuple_int_str_params);
    assert(bound_tuple_int_str_errors.len == 0 && bound_tuple_int_str_ok && bound_tuple_int == 73 && bound_tuple_text == "seventy three");
    let tuple_text_int, tuple_integer, tuple_str_int_ok, tuple_str_int_errors = Pg::QStrInt(adapter, "SELECT 'forty two'::text AS text_value, 42::bigint AS integer_value");
    assert(tuple_str_int_errors.len == 0 && tuple_str_int_ok && tuple_text_int == "forty two" && tuple_integer == 42);
    var tuple_str_int_params = pg::Params { .. };
    pg::param(tuple_str_int_params, "seventy three");
    pg::param(tuple_str_int_params, 73);
    let bound_tuple_text_int, bound_tuple_integer, bound_tuple_str_int_ok, bound_tuple_str_int_errors = Pg::QStrInt(adapter, "SELECT $1::text AS text_value, $2::bigint AS integer_value", tuple_str_int_params);
    assert(bound_tuple_str_int_errors.len == 0 && bound_tuple_str_int_ok && bound_tuple_text_int == "seventy three" && bound_tuple_integer == 73);
    let tuple_first, tuple_second, tuple_str_str_ok, tuple_str_str_errors = Pg::QStrStr(adapter, "SELECT 'first'::text AS first_value, 'second'::text AS second_value");
    assert(tuple_str_str_errors.len == 0 && tuple_str_str_ok && tuple_first == "first" && tuple_second == "second");
    var tuple_str_str_params = pg::Params { .. };
    pg::param(tuple_str_str_params, "alpha");
    pg::param(tuple_str_str_params, "beta");
    let bound_tuple_first, bound_tuple_second, bound_tuple_str_str_ok, bound_tuple_str_str_errors = Pg::QStrStr(adapter, "SELECT $1::text AS first_value, $2::text AS second_value", tuple_str_str_params);
    assert(bound_tuple_str_str_errors.len == 0 && bound_tuple_str_str_ok && bound_tuple_first == "alpha" && bound_tuple_second == "beta");
    let _, _, null_tuple_ok, null_tuple_errors = Pg::QStrInt(adapter, "SELECT NULL::text AS text_value, 9::bigint AS integer_value");
    assert(null_tuple_errors.len == 0 && !null_tuple_ok);
    let _, _, missing_tuple_ok, missing_tuple_errors = Pg::QStrStr(adapter, "SELECT 'first'::text AS first_value, 'second'::text AS second_value WHERE FALSE");
    assert(missing_tuple_errors.len == 0 && !missing_tuple_ok);
    let _, _, extra_column_tuple_ok, extra_column_tuple_errors = Pg::QIntStr(adapter, "SELECT 1::bigint AS integer_value, 'one'::text AS text_value, 2::bigint AS extra_value");
    assert(extra_column_tuple_errors.len == 0 && !extra_column_tuple_ok);

    let int_int_map, int_int_map_ok, int_int_map_errors = Pg::QIntIntMap(adapter, "SELECT key_value, value FROM int_int_map_samples ORDER BY position");
    assert(int_int_map_errors.len == 0 && int_int_map_ok && M::SortedKeys(int_int_map).len == 2);
    assert(M::GetOr(int_int_map, 1, 0) == 3 && M::GetOr(int_int_map, 2, 0) == 4);
    var tuple_int_int_params = pg::Params { .. };
    pg::param(tuple_int_int_params, 73);
    pg::param(tuple_int_int_params, 89);
    let bound_int_int_map, bound_int_int_map_ok, bound_int_int_map_errors = Pg::QIntIntMap(adapter, "SELECT $1::bigint AS integer_key, $2::bigint AS integer_value", tuple_int_int_params);
    assert(bound_int_int_map_errors.len == 0 && bound_int_int_map_ok && M::GetOr(bound_int_int_map, 73, 0) == 89);
    let null_int_int_map, null_int_int_map_ok, null_int_int_map_errors = Pg::QIntIntMap(adapter, "SELECT NULL::bigint AS integer_key, 9::bigint AS integer_value");
    assert(null_int_int_map_errors.len == 0 && !null_int_int_map_ok && M::GetOr(null_int_int_map, 0, 0) == 0);

    var int_text_map_storage: u8[>..] = [];
    let int_text_map, int_text_map_ok, int_text_map_errors = Pg::QIntStrMap(adapter, "SELECT key_value, value FROM int_text_map_samples ORDER BY position", int_text_map_storage);
    assert(int_text_map_errors.len == 0 && int_text_map_ok && int_text_map_storage.len > 0 && M::SortedKeys(int_text_map).len == 1);
    assert(M::GetOr(int_text_map, 7, "") == "last");
    var bound_int_text_map_storage: u8[>..] = [];
    let bound_int_text_map, bound_int_text_map_ok, bound_int_text_map_errors = Pg::QIntStrMap(adapter, "SELECT $1::bigint AS integer_value, $2::text AS text_value", tuple_int_str_params, bound_int_text_map_storage);
    assert(bound_int_text_map_errors.len == 0 && bound_int_text_map_ok && M::GetOr(bound_int_text_map, 73, "") == "seventy three");
    var null_int_text_map_storage: u8[>..] = [];
    let null_int_text_map, null_int_text_map_ok, null_int_text_map_errors = Pg::QIntStrMap(adapter, "SELECT 1::bigint AS integer_key, NULL::text AS text_value", null_int_text_map_storage);
    assert(null_int_text_map_errors.len == 0 && !null_int_text_map_ok && M::GetOr(null_int_text_map, 1, "") == "");

    var text_text_map_storage: u8[>..] = [];
    let text_text_map, text_text_map_ok, text_text_map_errors = Pg::QStrStrMap(adapter, "SELECT key_value, value FROM text_text_map_samples ORDER BY position", text_text_map_storage);
    assert(text_text_map_errors.len == 0 && text_text_map_ok && text_text_map_storage.len > 0 && M::SortedKeys(text_text_map).len == 2);
    assert(M::GetOr(text_text_map, "alpha", "") == "two" && M::GetOr(text_text_map, "beta", "") == "three");
    var cached_text_text_map_storage: u8[>..] = [];
    let cached_text_text_map, cached_text_text_map_ok, cached_text_text_map_errors = Pg::CQStrStrMap(
        query_cache, adapter, "integration-array-scores", "shared-arrays",
        "SELECT key_value, value FROM text_text_map_samples ORDER BY position", cached_text_text_map_storage,
    );
    assert(cached_text_text_map_errors.len == 0 && cached_text_text_map_ok && cached_text_text_map_storage.len > 0);
    assert(M::GetOr(cached_text_text_map, "alpha", "") == "two" && M::GetOr(cached_text_text_map, "beta", "") == "three");
    var cached_text_text_map_hit_storage: u8[>..] = [];
    let cached_text_text_map_hit, cached_text_text_map_hit_ok, cached_text_text_map_hit_errors = Pg::CQStrStrMap(
        query_cache, adapter, "integration-array-scores", "shared-arrays", "SELECT 'ignored', 'query'",
        cached_text_text_map_hit_storage,
    );
    assert(cached_text_text_map_hit_errors.len == 0 && cached_text_text_map_hit_ok && cached_text_text_map_hit_storage.len > 0);
    assert(M::GetOr(cached_text_text_map_hit, "alpha", "") == "two" && M::GetOr(cached_text_text_map_hit, "beta", "") == "three");
    let cached_string_array_after_map, cached_string_array_after_map_ok, cached_string_array_after_map_errors = Pg::CQStrArr(
        query_cache, adapter, "integration-array-scores", "shared-arrays", "SELECT 'ignored'::text",
    );
    assert(cached_string_array_after_map_errors.len == 0 && cached_string_array_after_map_ok && A::StringListLen(cached_string_array_after_map) == 2);
    assert(A::StringListAt(cached_string_array_after_map, 0) == "alpha" && A::StringListAt(cached_string_array_after_map, 1) == "beta");
    var cached_int_text_map_storage: u8[>..] = [];
    let cached_int_text_map, cached_int_text_map_ok, cached_int_text_map_errors = Pg::CQIntStrMap(
        query_cache, adapter, "integration-array-scores", "shared-arrays",
        "SELECT key_value, value FROM int_text_map_samples ORDER BY position", cached_int_text_map_storage,
    );
    assert(cached_int_text_map_errors.len == 0 && cached_int_text_map_ok && cached_int_text_map_storage.len > 0);
    assert(M::GetOr(cached_int_text_map, 7, "") == "last");
    var cached_int_text_map_hit_storage: u8[>..] = [];
    let cached_int_text_map_hit, cached_int_text_map_hit_ok, cached_int_text_map_hit_errors = Pg::CQIntStrMap(
        query_cache, adapter, "integration-array-scores", "shared-arrays",
        "SELECT 99::bigint, 'ignored'::text", cached_int_text_map_hit_storage,
    );
    assert(cached_int_text_map_hit_errors.len == 0 && cached_int_text_map_hit_ok && cached_int_text_map_hit_storage.len > 0);
    assert(M::GetOr(cached_int_text_map_hit, 7, "") == "last");
    let custom_ttl_query, custom_ttl_query_ok, custom_ttl_query_errors = Pg::CTQInt(
        query_cache, adapter, 120, "integration-custom-ttl", "answer", "SELECT 42::bigint",
    );
    assert(custom_ttl_query_errors.len == 0 && custom_ttl_query_ok && custom_ttl_query == 42);
    let custom_ttl_query_hit, custom_ttl_query_hit_ok, custom_ttl_query_hit_errors = Pg::CTQInt(
        query_cache, adapter, 120, "integration-custom-ttl", "answer", "SELECT 99::bigint",
    );
    assert(custom_ttl_query_hit_errors.len == 0 && custom_ttl_query_hit_ok && custom_ttl_query_hit == 42);
    var custom_ttl_int_map_storage: u8[>..] = [];
    let custom_ttl_int_map, custom_ttl_int_map_ok, custom_ttl_int_map_errors = Pg::CTQIntStrMap(
        query_cache, adapter, 120, "integration-custom-ttl", "integer-map",
        "SELECT key_value, value FROM int_text_map_samples ORDER BY position", custom_ttl_int_map_storage,
    );
    assert(custom_ttl_int_map_errors.len == 0 && custom_ttl_int_map_ok && custom_ttl_int_map_storage.len > 0);
    assert(M::GetOr(custom_ttl_int_map, 7, "") == "last");
    var custom_ttl_int_map_hit_storage: u8[>..] = [];
    let custom_ttl_int_map_hit, custom_ttl_int_map_hit_ok, custom_ttl_int_map_hit_errors = Pg::CTQIntStrMap(
        query_cache, adapter, 120, "integration-custom-ttl", "integer-map",
        "SELECT 99::bigint, 'ignored'::text", custom_ttl_int_map_hit_storage,
    );
    assert(custom_ttl_int_map_hit_errors.len == 0 && custom_ttl_int_map_hit_ok && custom_ttl_int_map_hit_storage.len > 0);
    assert(M::GetOr(custom_ttl_int_map_hit, 7, "") == "last");
    var dynamic_rows = S::JsonTree { .. };
    let dynamic_rows_ok, dynamic_rows_errors = Pg::CQMapArrayTree(
        query_cache, adapter, "integration-dynamic", "dynamic-rows",
        "SELECT 7::bigint AS id, 'alpha'::text AS name, true AS active UNION ALL SELECT 8, 'beta', false ORDER BY id",
        dynamic_rows,
    );
    assert(dynamic_rows_errors.len == 0 && dynamic_rows_ok);
    let dynamic_rows_root = S::JsonTreeRoot(dynamic_rows);
    assert(S::JsonTreeKind(dynamic_rows_root) == S::JSON_KIND_ARRAY && S::JsonTreeCount(dynamic_rows_root) == 2);
    let dynamic_row = S::JsonTreeElement(dynamic_rows_root, 0);
    let dynamic_row_id, dynamic_row_id_ok = S::JsonTreeAsInt(S::JsonTreeMember(dynamic_row, "id"));
    let dynamic_row_name, dynamic_row_name_ok = S::JsonTreeAsString(S::JsonTreeMember(dynamic_row, "name"));
    let dynamic_row_active, dynamic_row_active_ok = S::JsonTreeAsBool(S::JsonTreeMember(dynamic_row, "active"));
    assert(dynamic_row_id_ok && dynamic_row_id == 7 && dynamic_row_name_ok && dynamic_row_name == "alpha");
    assert(dynamic_row_active_ok && dynamic_row_active);
    let dynamic_second_row = S::JsonTreeElement(dynamic_rows_root, 1);
    let dynamic_second_row_id, dynamic_second_row_id_ok = S::JsonTreeAsInt(S::JsonTreeMember(dynamic_second_row, "id"));
    let dynamic_second_row_name, dynamic_second_row_name_ok = S::JsonTreeAsString(S::JsonTreeMember(dynamic_second_row, "name"));
    let dynamic_second_row_active, dynamic_second_row_active_ok = S::JsonTreeAsBool(S::JsonTreeMember(dynamic_second_row, "active"));
    assert(dynamic_second_row_id_ok && dynamic_second_row_id == 8 && dynamic_second_row_name_ok && dynamic_second_row_name == "beta");
    assert(dynamic_second_row_active_ok && !dynamic_second_row_active);
    var dynamic_rows_hit = S::JsonTree { .. };
    let dynamic_rows_hit_ok, dynamic_rows_hit_errors = Pg::CQMapArrayTree(
        query_cache, adapter, "integration-dynamic", "dynamic-rows", "SELECT 99::bigint AS id", dynamic_rows_hit,
    );
    assert(dynamic_rows_hit_errors.len == 0 && dynamic_rows_hit_ok);
    let dynamic_rows_hit_root = S::JsonTreeRoot(dynamic_rows_hit);
    assert(S::JsonTreeCount(dynamic_rows_hit_root) == 2);
    let dynamic_rows_hit_first = S::JsonTreeElement(dynamic_rows_hit_root, 0);
    let dynamic_rows_hit_id, dynamic_rows_hit_id_ok = S::JsonTreeAsInt(S::JsonTreeMember(dynamic_rows_hit_first, "id"));
    assert(dynamic_rows_hit_id_ok && dynamic_rows_hit_id == 7);
    var first_dynamic_map = S::JsonTree { .. };
    let first_dynamic_map_ok, first_dynamic_map_errors = Pg::CQFirstMapTree(
        query_cache, adapter, "integration-dynamic", "dynamic-first",
        "SELECT 3.5::double precision AS score, ARRAY['a','b']::text[] AS tags",
        first_dynamic_map,
    );
    assert(first_dynamic_map_errors.len == 0 && first_dynamic_map_ok);
    let first_dynamic_root = S::JsonTreeRoot(first_dynamic_map);
    let first_dynamic_score, first_dynamic_score_ok = S::JsonTreeAsFloat(S::JsonTreeMember(first_dynamic_root, "score"));
    let first_dynamic_tags = S::JsonTreeMember(first_dynamic_root, "tags");
    assert(first_dynamic_score_ok && first_dynamic_score == 3.5 && S::JsonTreeCount(first_dynamic_tags) == 2);
    var string_dynamic_map = S::JsonTree { .. };
    let string_dynamic_map_ok, string_dynamic_map_errors = Pg::CQStrMapMapTree(
        query_cache, adapter, "integration-dynamic", "dynamic-index", "id",
        "SELECT 'alpha'::text AS id, 7::bigint AS count UNION ALL SELECT 'alpha', 8 UNION ALL SELECT 'beta', 9 ORDER BY count",
        string_dynamic_map,
    );
    assert(string_dynamic_map_errors.len == 0 && string_dynamic_map_ok);
    let string_dynamic_root = S::JsonTreeRoot(string_dynamic_map);
    let string_dynamic_alpha = S::JsonTreeMember(string_dynamic_root, "alpha");
    let string_dynamic_beta = S::JsonTreeMember(string_dynamic_root, "beta");
    let alpha_count, alpha_count_ok = S::JsonTreeAsInt(S::JsonTreeMember(string_dynamic_alpha, "count"));
    let beta_count, beta_count_ok = S::JsonTreeAsInt(S::JsonTreeMember(string_dynamic_beta, "count"));
    assert(alpha_count_ok && alpha_count == 8 && beta_count_ok && beta_count == 9);

    var custom_dynamic_rows = S::JsonTree { .. };
    let custom_dynamic_rows_ok, custom_dynamic_rows_errors = Pg::CTQMapArrayTree(
        query_cache, adapter, 120, "integration-custom-ttl", "dynamic-rows",
        "SELECT 7::bigint AS id, 'alpha'::text AS name, true AS active UNION ALL SELECT 8, 'beta', false ORDER BY id",
        custom_dynamic_rows,
    );
    assert(custom_dynamic_rows_errors.len == 0 && custom_dynamic_rows_ok);
    let custom_dynamic_rows_root = S::JsonTreeRoot(custom_dynamic_rows);
    assert(S::JsonTreeCount(custom_dynamic_rows_root) == 2);
    var custom_dynamic_rows_hit = S::JsonTree { .. };
    let custom_dynamic_rows_hit_ok, custom_dynamic_rows_hit_errors = Pg::CTQMapArrayTree(
        query_cache, adapter, 120, "integration-custom-ttl", "dynamic-rows", "SELECT 99::bigint AS id",
        custom_dynamic_rows_hit,
    );
    assert(custom_dynamic_rows_hit_errors.len == 0 && custom_dynamic_rows_hit_ok);
    let custom_dynamic_rows_hit_root = S::JsonTreeRoot(custom_dynamic_rows_hit);
    let custom_dynamic_rows_hit_first = S::JsonTreeElement(custom_dynamic_rows_hit_root, 0);
    let custom_dynamic_rows_hit_id, custom_dynamic_rows_hit_id_ok = S::JsonTreeAsInt(S::JsonTreeMember(custom_dynamic_rows_hit_first, "id"));
    assert(S::JsonTreeCount(custom_dynamic_rows_hit_root) == 2 && custom_dynamic_rows_hit_id_ok && custom_dynamic_rows_hit_id == 7);

    var custom_first_dynamic_map = S::JsonTree { .. };
    let custom_first_dynamic_map_ok, custom_first_dynamic_map_errors = Pg::CTQFirstMapTree(
        query_cache, adapter, 120, "integration-custom-ttl", "dynamic-first",
        "SELECT 3.5::double precision AS score, ARRAY['a','b']::text[] AS tags",
        custom_first_dynamic_map,
    );
    assert(custom_first_dynamic_map_errors.len == 0 && custom_first_dynamic_map_ok);
    let custom_first_dynamic_root = S::JsonTreeRoot(custom_first_dynamic_map);
    let custom_first_dynamic_score, custom_first_dynamic_score_ok = S::JsonTreeAsFloat(S::JsonTreeMember(custom_first_dynamic_root, "score"));
    assert(custom_first_dynamic_score_ok && custom_first_dynamic_score == 3.5);
    var custom_first_dynamic_map_hit = S::JsonTree { .. };
    let custom_first_dynamic_map_hit_ok, custom_first_dynamic_map_hit_errors = Pg::CTQFirstMapTree(
        query_cache, adapter, 120, "integration-custom-ttl", "dynamic-first", "SELECT 99::bigint AS id",
        custom_first_dynamic_map_hit,
    );
    assert(custom_first_dynamic_map_hit_errors.len == 0 && custom_first_dynamic_map_hit_ok);
    let custom_first_dynamic_hit_root = S::JsonTreeRoot(custom_first_dynamic_map_hit);
    let custom_first_dynamic_hit_score, custom_first_dynamic_hit_score_ok = S::JsonTreeAsFloat(S::JsonTreeMember(custom_first_dynamic_hit_root, "score"));
    assert(custom_first_dynamic_hit_score_ok && custom_first_dynamic_hit_score == 3.5);

    var custom_string_dynamic_map = S::JsonTree { .. };
    let custom_string_dynamic_map_ok, custom_string_dynamic_map_errors = Pg::CTQStrMapMapTree(
        query_cache, adapter, 120, "integration-custom-ttl", "dynamic-index", "id",
        "SELECT 'alpha'::text AS id, 7::bigint AS count UNION ALL SELECT 'alpha', 8 UNION ALL SELECT 'beta', 9 ORDER BY count",
        custom_string_dynamic_map,
    );
    assert(custom_string_dynamic_map_errors.len == 0 && custom_string_dynamic_map_ok);
    let custom_string_dynamic_root = S::JsonTreeRoot(custom_string_dynamic_map);
    let custom_string_dynamic_alpha = S::JsonTreeMember(custom_string_dynamic_root, "alpha");
    let custom_string_dynamic_count, custom_string_dynamic_count_ok = S::JsonTreeAsInt(S::JsonTreeMember(custom_string_dynamic_alpha, "count"));
    assert(custom_string_dynamic_count_ok && custom_string_dynamic_count == 8);
    var custom_string_dynamic_map_hit = S::JsonTree { .. };
    let custom_string_dynamic_map_hit_ok, custom_string_dynamic_map_hit_errors = Pg::CTQStrMapMapTree(
        query_cache, adapter, 120, "integration-custom-ttl", "dynamic-index", "id", "SELECT 'ignored'::text AS id",
        custom_string_dynamic_map_hit,
    );
    assert(custom_string_dynamic_map_hit_errors.len == 0 && custom_string_dynamic_map_hit_ok);
    let custom_string_dynamic_hit_root = S::JsonTreeRoot(custom_string_dynamic_map_hit);
    let custom_string_dynamic_hit_alpha = S::JsonTreeMember(custom_string_dynamic_hit_root, "alpha");
    let custom_string_dynamic_hit_count, custom_string_dynamic_hit_count_ok = S::JsonTreeAsInt(S::JsonTreeMember(custom_string_dynamic_hit_alpha, "count"));
    assert(custom_string_dynamic_hit_count_ok && custom_string_dynamic_hit_count == 8);

    var owned_cached_dynamic_rows = X::AnyInvalid();
    let owned_cached_dynamic_rows_ok, owned_cached_dynamic_rows_errors = Pg::CQMapArrayAny(
        query_cache, adapter, "integration-dynamic", "dynamic-rows",
        "SELECT 7::bigint AS id, 'alpha'::text AS name, true AS active UNION ALL SELECT 8, 'beta', false ORDER BY id",
        owned_cached_dynamic_rows,
    );
    let owned_cached_dynamic_rows_len, owned_cached_dynamic_rows_len_ok = X::AnyArrayLen(owned_cached_dynamic_rows);
    assert(owned_cached_dynamic_rows_errors.len == 0 && owned_cached_dynamic_rows_ok);
    assert(owned_cached_dynamic_rows_len_ok && owned_cached_dynamic_rows_len == 2);
    var owned_cached_dynamic_rows_hit = X::AnyInvalid();
    let owned_cached_dynamic_rows_hit_ok, owned_cached_dynamic_rows_hit_errors = Pg::CQMapArrayAny(
        query_cache, adapter, "integration-dynamic", "dynamic-rows", "SELECT 99::bigint AS id", owned_cached_dynamic_rows_hit,
    );
    let owned_cached_dynamic_rows_hit_first, owned_cached_dynamic_rows_hit_first_ok = X::AnyArrayAt(owned_cached_dynamic_rows_hit, 0);
    let owned_cached_dynamic_rows_hit_id, owned_cached_dynamic_rows_hit_id_ok = X::AnyMapGetString(owned_cached_dynamic_rows_hit_first, "id");
    assert(owned_cached_dynamic_rows_hit_errors.len == 0 && owned_cached_dynamic_rows_hit_ok);
    assert(owned_cached_dynamic_rows_hit_first_ok && owned_cached_dynamic_rows_hit_id_ok && X::ToI(owned_cached_dynamic_rows_hit_id) == 7);

    var owned_cached_first_dynamic_map = X::AnyInvalid();
    let owned_cached_first_dynamic_map_ok, owned_cached_first_dynamic_map_errors = Pg::CQFirstMapAny(
        query_cache, adapter, "integration-dynamic", "dynamic-first",
        "SELECT 3.5::double precision AS score, ARRAY['a','b']::text[] AS tags", owned_cached_first_dynamic_map,
    );
    let owned_cached_first_dynamic_score, owned_cached_first_dynamic_score_ok = X::AnyMapGetString(owned_cached_first_dynamic_map, "score");
    assert(owned_cached_first_dynamic_map_errors.len == 0 && owned_cached_first_dynamic_map_ok);
    assert(owned_cached_first_dynamic_score_ok && X::ToF(owned_cached_first_dynamic_score) == 3.5);
    var owned_cached_first_dynamic_map_hit = X::AnyInvalid();
    let owned_cached_first_dynamic_map_hit_ok, owned_cached_first_dynamic_map_hit_errors = Pg::CQFirstMapAny(
        query_cache, adapter, "integration-dynamic", "dynamic-first", "SELECT 'ignored'::text AS name WHERE FALSE",
        owned_cached_first_dynamic_map_hit,
    );
    let owned_cached_first_dynamic_hit_score, owned_cached_first_dynamic_hit_score_ok = X::AnyMapGetString(owned_cached_first_dynamic_map_hit, "score");
    assert(owned_cached_first_dynamic_map_hit_errors.len == 0 && owned_cached_first_dynamic_map_hit_ok);
    assert(owned_cached_first_dynamic_hit_score_ok && X::ToF(owned_cached_first_dynamic_hit_score) == 3.5);

    var owned_cached_string_dynamic_map = X::AnyInvalid();
    let owned_cached_string_dynamic_map_ok, owned_cached_string_dynamic_map_errors = Pg::CQStrMapMapAny(
        query_cache, adapter, "integration-dynamic", "dynamic-index", "id",
        "SELECT 'alpha'::text AS id, 7::bigint AS count UNION ALL SELECT 'alpha', 8 UNION ALL SELECT 'beta', 9 ORDER BY count",
        owned_cached_string_dynamic_map,
    );
    let owned_cached_string_dynamic_alpha, owned_cached_string_dynamic_alpha_ok = X::AnyMapGetString(owned_cached_string_dynamic_map, "alpha");
    let owned_cached_string_dynamic_count, owned_cached_string_dynamic_count_ok = X::AnyMapGetString(owned_cached_string_dynamic_alpha, "count");
    assert(owned_cached_string_dynamic_map_errors.len == 0 && owned_cached_string_dynamic_map_ok);
    assert(owned_cached_string_dynamic_alpha_ok && owned_cached_string_dynamic_count_ok && X::ToI(owned_cached_string_dynamic_count) == 8);
    var owned_cached_string_dynamic_map_hit = X::AnyInvalid();
    let owned_cached_string_dynamic_map_hit_ok, owned_cached_string_dynamic_map_hit_errors = Pg::CQStrMapMapAny(
        query_cache, adapter, "integration-dynamic", "dynamic-index", "id", "SELECT 'ignored'::text AS id",
        owned_cached_string_dynamic_map_hit,
    );
    let owned_cached_string_dynamic_hit_alpha, owned_cached_string_dynamic_hit_alpha_ok = X::AnyMapGetString(owned_cached_string_dynamic_map_hit, "alpha");
    let owned_cached_string_dynamic_hit_count, owned_cached_string_dynamic_hit_count_ok = X::AnyMapGetString(owned_cached_string_dynamic_hit_alpha, "count");
    assert(owned_cached_string_dynamic_map_hit_errors.len == 0 && owned_cached_string_dynamic_map_hit_ok);
    assert(owned_cached_string_dynamic_hit_alpha_ok && owned_cached_string_dynamic_hit_count_ok && X::ToI(owned_cached_string_dynamic_hit_count) == 8);

    var owned_custom_cached_dynamic_rows = X::AnyInvalid();
    let owned_custom_cached_dynamic_rows_ok, owned_custom_cached_dynamic_rows_errors = Pg::CTQMapArrayAny(
        query_cache, adapter, 120, "integration-custom-ttl", "dynamic-rows",
        "SELECT 7::bigint AS id, 'alpha'::text AS name, true AS active UNION ALL SELECT 8, 'beta', false ORDER BY id",
        owned_custom_cached_dynamic_rows,
    );
    var owned_custom_cached_dynamic_rows_hit = X::AnyInvalid();
    let owned_custom_cached_dynamic_rows_hit_ok, owned_custom_cached_dynamic_rows_hit_errors = Pg::CTQMapArrayAny(
        query_cache, adapter, 120, "integration-custom-ttl", "dynamic-rows", "SELECT 99::bigint AS id",
        owned_custom_cached_dynamic_rows_hit,
    );
    let owned_custom_cached_rows_hit_first, owned_custom_cached_rows_hit_first_ok = X::AnyArrayAt(owned_custom_cached_dynamic_rows_hit, 0);
    let owned_custom_cached_rows_hit_id, owned_custom_cached_rows_hit_id_ok = X::AnyMapGetString(owned_custom_cached_rows_hit_first, "id");
    assert(owned_custom_cached_dynamic_rows_errors.len == 0 && owned_custom_cached_dynamic_rows_ok);
    assert(owned_custom_cached_dynamic_rows_hit_errors.len == 0 && owned_custom_cached_dynamic_rows_hit_ok);
    assert(owned_custom_cached_rows_hit_first_ok && owned_custom_cached_rows_hit_id_ok && X::ToI(owned_custom_cached_rows_hit_id) == 7);

    var owned_custom_cached_first_dynamic_map = X::AnyInvalid();
    let owned_custom_cached_first_dynamic_map_ok, owned_custom_cached_first_dynamic_map_errors = Pg::CTQFirstMapAny(
        query_cache, adapter, 120, "integration-custom-ttl", "dynamic-first",
        "SELECT 3.5::double precision AS score, ARRAY['a','b']::text[] AS tags", owned_custom_cached_first_dynamic_map,
    );
    var owned_custom_cached_first_dynamic_map_hit = X::AnyInvalid();
    let owned_custom_cached_first_dynamic_map_hit_ok, owned_custom_cached_first_dynamic_map_hit_errors = Pg::CTQFirstMapAny(
        query_cache, adapter, 120, "integration-custom-ttl", "dynamic-first", "SELECT 99::bigint AS id",
        owned_custom_cached_first_dynamic_map_hit,
    );
    let owned_custom_cached_first_dynamic_hit_score, owned_custom_cached_first_dynamic_hit_score_ok = X::AnyMapGetString(owned_custom_cached_first_dynamic_map_hit, "score");
    assert(owned_custom_cached_first_dynamic_map_errors.len == 0 && owned_custom_cached_first_dynamic_map_ok);
    assert(owned_custom_cached_first_dynamic_map_hit_errors.len == 0 && owned_custom_cached_first_dynamic_map_hit_ok);
    assert(owned_custom_cached_first_dynamic_hit_score_ok && X::ToF(owned_custom_cached_first_dynamic_hit_score) == 3.5);

    var owned_custom_cached_string_dynamic_map = X::AnyInvalid();
    let owned_custom_cached_string_dynamic_map_ok, owned_custom_cached_string_dynamic_map_errors = Pg::CTQStrMapMapAny(
        query_cache, adapter, 120, "integration-custom-ttl", "dynamic-index", "id",
        "SELECT 'alpha'::text AS id, 7::bigint AS count UNION ALL SELECT 'alpha', 8 UNION ALL SELECT 'beta', 9 ORDER BY count",
        owned_custom_cached_string_dynamic_map,
    );
    var owned_custom_cached_string_dynamic_map_hit = X::AnyInvalid();
    let owned_custom_cached_string_dynamic_map_hit_ok, owned_custom_cached_string_dynamic_map_hit_errors = Pg::CTQStrMapMapAny(
        query_cache, adapter, 120, "integration-custom-ttl", "dynamic-index", "id", "SELECT 'ignored'::text AS id",
        owned_custom_cached_string_dynamic_map_hit,
    );
    let owned_custom_cached_string_dynamic_alpha, owned_custom_cached_string_dynamic_alpha_ok = X::AnyMapGetString(owned_custom_cached_string_dynamic_map_hit, "alpha");
    let owned_custom_cached_string_dynamic_count, owned_custom_cached_string_dynamic_count_ok = X::AnyMapGetString(owned_custom_cached_string_dynamic_alpha, "count");
    assert(owned_custom_cached_string_dynamic_map_errors.len == 0 && owned_custom_cached_string_dynamic_map_ok);
    assert(owned_custom_cached_string_dynamic_map_hit_errors.len == 0 && owned_custom_cached_string_dynamic_map_hit_ok);
    assert(owned_custom_cached_string_dynamic_alpha_ok && owned_custom_cached_string_dynamic_count_ok && X::ToI(owned_custom_cached_string_dynamic_count) == 8);

    var plain_dynamic_rows = S::JsonTree { .. };
    let plain_dynamic_rows_ok, plain_dynamic_rows_errors = Pg::QMapArrayTree(
        adapter,
        "SELECT 4::bigint AS id, jsonb_build_object('enabled', true, 'n', 9007199254740993::numeric, 'decimal', 0.100000000000000005::numeric) AS meta UNION ALL SELECT 5, jsonb_build_object('enabled', false, 'n', 9007199254740993::numeric, 'decimal', 0.100000000000000005::numeric) ORDER BY id",
        plain_dynamic_rows,
    );
    let plain_dynamic_rows_root = S::JsonTreeRoot(plain_dynamic_rows);
    assert(plain_dynamic_rows_errors.len == 0 && plain_dynamic_rows_ok);
    assert(S::JsonTreeKind(plain_dynamic_rows_root) == S::JSON_KIND_ARRAY && S::JsonTreeCount(plain_dynamic_rows_root) == 2);
    let plain_dynamic_first_row = S::JsonTreeElement(plain_dynamic_rows_root, 0);
    let plain_dynamic_id, plain_dynamic_id_ok = S::JsonTreeAsInt(S::JsonTreeMember(plain_dynamic_first_row, "id"));
    let plain_dynamic_meta = S::JsonTreeMember(plain_dynamic_first_row, "meta");
    let plain_dynamic_enabled, plain_dynamic_enabled_ok = S::JsonTreeAsBool(S::JsonTreeMember(plain_dynamic_meta, "enabled"));
    let plain_dynamic_exact, plain_dynamic_exact_ok = S::JsonTreeAsInt(S::JsonTreeMember(plain_dynamic_meta, "n"));
    assert(plain_dynamic_id_ok && plain_dynamic_id == 4 && plain_dynamic_enabled_ok && plain_dynamic_enabled);
    assert(plain_dynamic_exact_ok && plain_dynamic_exact == 9007199254740993);

    var owned_dynamic_rows = X::AnyInvalid();
    let owned_dynamic_rows_ok, owned_dynamic_rows_errors = Pg::QMapArrayAny(
        adapter,
        "SELECT 4::bigint AS id, jsonb_build_object('enabled', true, 'n', 9007199254740993::numeric, 'decimal', 0.100000000000000005::numeric) AS meta UNION ALL SELECT 5, jsonb_build_object('enabled', false, 'n', 9007199254740993::numeric, 'decimal', 0.100000000000000005::numeric) ORDER BY id",
        owned_dynamic_rows,
    );
    assert(owned_dynamic_rows_errors.len == 0 && owned_dynamic_rows_ok);
    let owned_dynamic_rows_len, owned_dynamic_rows_len_ok = X::AnyArrayLen(owned_dynamic_rows);
    let owned_dynamic_first, owned_dynamic_first_ok = X::AnyArrayAt(owned_dynamic_rows, 0);
    let owned_dynamic_meta, owned_dynamic_meta_ok = X::AnyMapGetString(owned_dynamic_first, "meta");
    let owned_dynamic_exact, owned_dynamic_exact_ok = X::AnyMapGetString(owned_dynamic_meta, "n");
    let owned_dynamic_decimal, owned_dynamic_decimal_ok = X::AnyMapGetString(owned_dynamic_meta, "decimal");
    let owned_dynamic_enabled, owned_dynamic_enabled_ok = X::AnyMapGetString(owned_dynamic_meta, "enabled");
    assert(owned_dynamic_rows_len_ok && owned_dynamic_rows_len == 2 && owned_dynamic_first_ok);
    assert(owned_dynamic_meta_ok && owned_dynamic_exact_ok);
    assert(X::AnyKind(owned_dynamic_exact) == X::AnyKindInt || X::AnyKind(owned_dynamic_exact) == X::AnyKindUInt);
    assert(X::ToI(owned_dynamic_exact) == 9007199254740993);
    let owned_dynamic_decimal_text, owned_dynamic_decimal_text_ok = X::AnyAsJsonNumber(owned_dynamic_decimal);
    assert(owned_dynamic_decimal_ok && X::AnyKind(owned_dynamic_decimal) == X::AnyKindJsonNumber);
    assert(owned_dynamic_decimal_text_ok && owned_dynamic_decimal_text == "0.100000000000000005");
    assert(owned_dynamic_enabled_ok && X::AnyKind(owned_dynamic_enabled) == X::AnyKindBool && X::ToBool(owned_dynamic_enabled));

    var dynamic_row_params = pg::Params { .. };
    pg::param(dynamic_row_params, 7);
    var bound_dynamic_rows = S::JsonTree { .. };
    let bound_dynamic_rows_ok, bound_dynamic_rows_errors = Pg::QMapArrayTree(
        adapter,
        "SELECT $1::bigint AS id UNION ALL SELECT $1::bigint + 1 ORDER BY id",
        dynamic_row_params,
        bound_dynamic_rows,
    );
    let bound_dynamic_rows_root = S::JsonTreeRoot(bound_dynamic_rows);
    let bound_dynamic_first = S::JsonTreeElement(bound_dynamic_rows_root, 0);
    let bound_dynamic_id, bound_dynamic_id_ok = S::JsonTreeAsInt(S::JsonTreeMember(bound_dynamic_first, "id"));
    assert(bound_dynamic_rows_errors.len == 0 && bound_dynamic_rows_ok && S::JsonTreeCount(bound_dynamic_rows_root) == 2);
    assert(bound_dynamic_id_ok && bound_dynamic_id == 7);

    var owned_bound_dynamic_rows = X::AnyInvalid();
    let owned_bound_dynamic_rows_ok, owned_bound_dynamic_rows_errors = Pg::QMapArrayAny(
        adapter,
        "SELECT $1::bigint AS id UNION ALL SELECT $1::bigint + 1 ORDER BY id",
        dynamic_row_params,
        owned_bound_dynamic_rows,
    );
    let owned_bound_dynamic_rows_len, owned_bound_dynamic_rows_len_ok = X::AnyArrayLen(owned_bound_dynamic_rows);
    let owned_bound_dynamic_first, owned_bound_dynamic_first_ok = X::AnyArrayAt(owned_bound_dynamic_rows, 0);
    let owned_bound_dynamic_id, owned_bound_dynamic_id_ok = X::AnyMapGetString(owned_bound_dynamic_first, "id");
    assert(owned_bound_dynamic_rows_errors.len == 0 && owned_bound_dynamic_rows_ok);
    assert(owned_bound_dynamic_rows_len_ok && owned_bound_dynamic_rows_len == 2 && owned_bound_dynamic_first_ok);
    assert(owned_bound_dynamic_id_ok && X::ToI(owned_bound_dynamic_id) == 7);

    var dynamic_row_arrays = S::JsonTree { .. };
    let dynamic_row_arrays_ok, dynamic_row_arrays_errors = Pg::QArrayTree(
        adapter,
        "SELECT 2::bigint AS id, 'two'::text AS label UNION ALL SELECT 3, 'three' ORDER BY id",
        dynamic_row_arrays,
    );
    let dynamic_row_arrays_root = S::JsonTreeRoot(dynamic_row_arrays);
    let dynamic_row_arrays_first = S::JsonTreeElement(dynamic_row_arrays_root, 0);
    let dynamic_row_arrays_first_id, dynamic_row_arrays_first_id_ok = S::JsonTreeAsInt(S::JsonTreeElement(dynamic_row_arrays_first, 0));
    let dynamic_row_arrays_first_label, dynamic_row_arrays_first_label_ok = S::JsonTreeAsString(S::JsonTreeElement(dynamic_row_arrays_first, 1));
    assert(dynamic_row_arrays_errors.len == 0 && dynamic_row_arrays_ok && S::JsonTreeCount(dynamic_row_arrays_root) == 2);
    assert(S::JsonTreeCount(dynamic_row_arrays_first) == 2);
    assert(dynamic_row_arrays_first_id_ok && dynamic_row_arrays_first_id == 2);
    assert(dynamic_row_arrays_first_label_ok && dynamic_row_arrays_first_label == "two");

    var owned_dynamic_row_arrays = X::AnyInvalid();
    let owned_dynamic_row_arrays_ok, owned_dynamic_row_arrays_errors = Pg::QArrayAny(
        adapter,
        "SELECT 2::bigint AS id, 'two'::text AS label UNION ALL SELECT 3, 'three' ORDER BY id",
        owned_dynamic_row_arrays,
    );
    let owned_dynamic_row_arrays_len, owned_dynamic_row_arrays_len_ok = X::AnyArrayLen(owned_dynamic_row_arrays);
    let owned_dynamic_row_arrays_first, owned_dynamic_row_arrays_first_ok = X::AnyArrayAt(owned_dynamic_row_arrays, 0);
    let owned_dynamic_row_arrays_first_id, owned_dynamic_row_arrays_first_id_ok = X::AnyArrayAt(owned_dynamic_row_arrays_first, 0);
    let owned_dynamic_row_arrays_first_label, owned_dynamic_row_arrays_first_label_ok = X::AnyArrayAt(owned_dynamic_row_arrays_first, 1);
    assert(owned_dynamic_row_arrays_errors.len == 0 && owned_dynamic_row_arrays_ok);
    assert(owned_dynamic_row_arrays_len_ok && owned_dynamic_row_arrays_len == 2 && owned_dynamic_row_arrays_first_ok);
    assert(owned_dynamic_row_arrays_first_id_ok && X::ToI(owned_dynamic_row_arrays_first_id) == 2);
    assert(owned_dynamic_row_arrays_first_label_ok && X::ToS(owned_dynamic_row_arrays_first_label) == "two");

    var first_array_params = pg::Params { .. };
    pg::param(first_array_params, "first-row");
    pg::param(first_array_params, 5);
    var first_dynamic_array = S::JsonTree { .. };
    let first_dynamic_array_ok, first_dynamic_array_errors = Pg::QFirstArrayTree(
        adapter,
        "SELECT $1::text AS name, $2::bigint AS count",
        first_array_params,
        first_dynamic_array,
    );
    let first_dynamic_array_root = S::JsonTreeRoot(first_dynamic_array);
    let first_dynamic_array_name, first_dynamic_array_name_ok = S::JsonTreeAsString(S::JsonTreeElement(first_dynamic_array_root, 0));
    let first_dynamic_array_count, first_dynamic_array_count_ok = S::JsonTreeAsInt(S::JsonTreeElement(first_dynamic_array_root, 1));
    assert(first_dynamic_array_errors.len == 0 && first_dynamic_array_ok && S::JsonTreeCount(first_dynamic_array_root) == 2);
    assert(first_dynamic_array_name_ok && first_dynamic_array_name == "first-row");
    assert(first_dynamic_array_count_ok && first_dynamic_array_count == 5);

    var owned_first_dynamic_array = X::AnyInvalid();
    let owned_first_dynamic_array_ok, owned_first_dynamic_array_errors = Pg::QFirstArrayAny(
        adapter,
        "SELECT $1::text AS name, $2::bigint AS count",
        first_array_params,
        owned_first_dynamic_array,
    );
    let owned_first_dynamic_array_len, owned_first_dynamic_array_len_ok = X::AnyArrayLen(owned_first_dynamic_array);
    let owned_first_dynamic_array_name, owned_first_dynamic_array_name_ok = X::AnyArrayAt(owned_first_dynamic_array, 0);
    let owned_first_dynamic_array_count, owned_first_dynamic_array_count_ok = X::AnyArrayAt(owned_first_dynamic_array, 1);
    assert(owned_first_dynamic_array_errors.len == 0 && owned_first_dynamic_array_ok);
    assert(owned_first_dynamic_array_len_ok && owned_first_dynamic_array_len == 2);
    assert(owned_first_dynamic_array_name_ok && X::ToS(owned_first_dynamic_array_name) == "first-row");
    assert(owned_first_dynamic_array_count_ok && X::ToI(owned_first_dynamic_array_count) == 5);

    var plain_first_dynamic_map = S::JsonTree { .. };
    let plain_first_dynamic_map_ok, plain_first_dynamic_map_errors = Pg::QFirstMapTree(
        adapter, "SELECT 3.5::double precision AS score, ARRAY['a','b']::text[] AS tags", plain_first_dynamic_map,
    );
    let plain_first_dynamic_root = S::JsonTreeRoot(plain_first_dynamic_map);
    let plain_first_dynamic_score, plain_first_dynamic_score_ok = S::JsonTreeAsFloat(S::JsonTreeMember(plain_first_dynamic_root, "score"));
    assert(plain_first_dynamic_map_errors.len == 0 && plain_first_dynamic_map_ok);
    assert(plain_first_dynamic_score_ok && plain_first_dynamic_score == 3.5);
    assert(S::JsonTreeCount(S::JsonTreeMember(plain_first_dynamic_root, "tags")) == 2);

    var owned_first_dynamic_map = X::AnyInvalid();
    let owned_first_dynamic_map_ok, owned_first_dynamic_map_errors = Pg::QFirstMapAny(
        adapter, "SELECT 3.5::double precision AS score, ARRAY['a','b']::text[] AS tags", owned_first_dynamic_map,
    );
    let owned_first_dynamic_score, owned_first_dynamic_score_ok = X::AnyMapGetString(owned_first_dynamic_map, "score");
    let owned_first_dynamic_tags, owned_first_dynamic_tags_ok = X::AnyMapGetString(owned_first_dynamic_map, "tags");
    let owned_first_dynamic_tags_len, owned_first_dynamic_tags_len_ok = X::AnyArrayLen(owned_first_dynamic_tags);
    assert(owned_first_dynamic_map_errors.len == 0 && owned_first_dynamic_map_ok);
    let owned_first_dynamic_score_text, owned_first_dynamic_score_text_ok = X::AnyAsJsonNumber(owned_first_dynamic_score);
    assert(owned_first_dynamic_score_ok && owned_first_dynamic_score_text_ok && X::AnyKind(owned_first_dynamic_score) == X::AnyKindJsonNumber && owned_first_dynamic_score_text == "3.5");
    assert(owned_first_dynamic_tags_ok && owned_first_dynamic_tags_len_ok && owned_first_dynamic_tags_len == 2);

    var first_dynamic_params = pg::Params { .. };
    pg::param(first_dynamic_params, "bound");
    pg::param(first_dynamic_params, true);
    var bound_first_dynamic_map = S::JsonTree { .. };
    let bound_first_dynamic_map_ok, bound_first_dynamic_map_errors = Pg::QFirstMapTree(
        adapter, "SELECT $1::text AS name, $2::boolean AS active", first_dynamic_params, bound_first_dynamic_map,
    );
    let bound_first_dynamic_root = S::JsonTreeRoot(bound_first_dynamic_map);
    let bound_first_dynamic_name, bound_first_dynamic_name_ok = S::JsonTreeAsString(S::JsonTreeMember(bound_first_dynamic_root, "name"));
    let bound_first_dynamic_active, bound_first_dynamic_active_ok = S::JsonTreeAsBool(S::JsonTreeMember(bound_first_dynamic_root, "active"));
    assert(bound_first_dynamic_map_errors.len == 0 && bound_first_dynamic_map_ok);
    assert(bound_first_dynamic_name_ok && bound_first_dynamic_name == "bound" && bound_first_dynamic_active_ok && bound_first_dynamic_active);

    var owned_bound_first_dynamic_map = X::AnyInvalid();
    let owned_bound_first_dynamic_map_ok, owned_bound_first_dynamic_map_errors = Pg::QFirstMapAny(
        adapter, "SELECT $1::text AS name, $2::boolean AS active", first_dynamic_params, owned_bound_first_dynamic_map,
    );
    let owned_bound_first_dynamic_name, owned_bound_first_dynamic_name_ok = X::AnyMapGetString(owned_bound_first_dynamic_map, "name");
    let owned_bound_first_dynamic_active, owned_bound_first_dynamic_active_ok = X::AnyMapGetString(owned_bound_first_dynamic_map, "active");
    assert(owned_bound_first_dynamic_map_errors.len == 0 && owned_bound_first_dynamic_map_ok);
    assert(owned_bound_first_dynamic_name_ok && X::ToS(owned_bound_first_dynamic_name) == "bound");
    assert(owned_bound_first_dynamic_active_ok && X::ToBool(owned_bound_first_dynamic_active));

    var plain_string_dynamic_map = S::JsonTree { .. };
    let plain_string_dynamic_map_ok, plain_string_dynamic_map_errors = Pg::QStrMapMapTree(
        adapter, "id", "SELECT 'alpha'::text AS id, 7::bigint AS count UNION ALL SELECT 'alpha', 8 UNION ALL SELECT 'beta', 9 ORDER BY count",
        plain_string_dynamic_map,
    );
    let plain_string_dynamic_root = S::JsonTreeRoot(plain_string_dynamic_map);
    let plain_string_dynamic_alpha = S::JsonTreeMember(plain_string_dynamic_root, "alpha");
    let plain_string_dynamic_alpha_count, plain_string_dynamic_alpha_count_ok = S::JsonTreeAsInt(S::JsonTreeMember(plain_string_dynamic_alpha, "count"));
    assert(plain_string_dynamic_map_errors.len == 0 && plain_string_dynamic_map_ok);
    assert(plain_string_dynamic_alpha_count_ok && plain_string_dynamic_alpha_count == 8);

    var owned_plain_string_dynamic_map = X::AnyInvalid();
    let owned_plain_string_dynamic_map_ok, owned_plain_string_dynamic_map_errors = Pg::QStrMapMapAny(
        adapter, "id", "SELECT 'alpha'::text AS id, 7::bigint AS count UNION ALL SELECT 'alpha', 8 UNION ALL SELECT 'beta', 9 ORDER BY count",
        owned_plain_string_dynamic_map,
    );
    let owned_string_dynamic_alpha, owned_string_dynamic_alpha_ok = X::AnyMapGetString(owned_plain_string_dynamic_map, "alpha");
    let owned_string_dynamic_alpha_count, owned_string_dynamic_alpha_count_ok = X::AnyMapGetString(owned_string_dynamic_alpha, "count");
    assert(owned_plain_string_dynamic_map_errors.len == 0 && owned_plain_string_dynamic_map_ok);
    assert(owned_string_dynamic_alpha_ok && owned_string_dynamic_alpha_count_ok && X::ToI(owned_string_dynamic_alpha_count) == 8);

    var indexed_dynamic_params = pg::Params { .. };
    pg::param(indexed_dynamic_params, "gamma");
    pg::param(indexed_dynamic_params, 11);
    var bound_string_dynamic_map = S::JsonTree { .. };
    let bound_string_dynamic_map_ok, bound_string_dynamic_map_errors = Pg::QStrMapMapTree(
        adapter, "id", "SELECT $1::text AS id, $2::bigint AS count", indexed_dynamic_params, bound_string_dynamic_map,
    );
    let bound_string_dynamic_root = S::JsonTreeRoot(bound_string_dynamic_map);
    let bound_string_dynamic_gamma = S::JsonTreeMember(bound_string_dynamic_root, "gamma");
    let bound_string_dynamic_count, bound_string_dynamic_count_ok = S::JsonTreeAsInt(S::JsonTreeMember(bound_string_dynamic_gamma, "count"));
    assert(bound_string_dynamic_map_errors.len == 0 && bound_string_dynamic_map_ok);
    assert(bound_string_dynamic_count_ok && bound_string_dynamic_count == 11);

    var owned_bound_string_dynamic_map = X::AnyInvalid();
    let owned_bound_string_dynamic_map_ok, owned_bound_string_dynamic_map_errors = Pg::QStrMapMapAny(
        adapter, "id", "SELECT $1::text AS id, $2::bigint AS count", indexed_dynamic_params, owned_bound_string_dynamic_map,
    );
    let owned_bound_string_dynamic_gamma, owned_bound_string_dynamic_gamma_ok = X::AnyMapGetString(owned_bound_string_dynamic_map, "gamma");
    let owned_bound_string_dynamic_count, owned_bound_string_dynamic_count_ok = X::AnyMapGetString(owned_bound_string_dynamic_gamma, "count");
    assert(owned_bound_string_dynamic_map_errors.len == 0 && owned_bound_string_dynamic_map_ok);
    assert(owned_bound_string_dynamic_gamma_ok && owned_bound_string_dynamic_count_ok && X::ToI(owned_bound_string_dynamic_count) == 11);

    var indexed_string_array_map = S::JsonTree { .. };
    let indexed_string_array_map_ok, indexed_string_array_map_errors = Pg::QStrIdxArrMapTree(
        adapter,
        1,
        "SELECT 'first'::text AS id, 'shared'::text AS label, 7::bigint AS count UNION ALL SELECT 'last', 'shared', 8 ORDER BY id",
        indexed_string_array_map,
    );
    let indexed_string_array_root = S::JsonTreeRoot(indexed_string_array_map);
    let indexed_string_array_row = S::JsonTreeMember(indexed_string_array_root, "shared");
    let indexed_string_array_first, indexed_string_array_first_ok = S::JsonTreeAsString(S::JsonTreeElement(indexed_string_array_row, 0));
    let indexed_string_array_count, indexed_string_array_count_ok = S::JsonTreeAsInt(S::JsonTreeElement(indexed_string_array_row, 2));
    assert(indexed_string_array_map_errors.len == 0 && indexed_string_array_map_ok);
    assert(S::JsonTreeCount(indexed_string_array_row) == 3);
    assert(indexed_string_array_first_ok && indexed_string_array_first == "last");
    assert(indexed_string_array_count_ok && indexed_string_array_count == 8);

    var owned_indexed_string_array_map = X::AnyInvalid();
    let owned_indexed_string_array_map_ok, owned_indexed_string_array_map_errors = Pg::QStrIdxArrMapAny(
        adapter, 1, "SELECT 'first'::text AS id, 'shared'::text AS label, 7::bigint AS count UNION ALL SELECT 'last', 'shared', 8 ORDER BY id",
        owned_indexed_string_array_map,
    );
    let owned_indexed_string_array, owned_indexed_string_array_ok = X::AnyMapGetString(owned_indexed_string_array_map, "shared");
    let owned_indexed_string_array_len, owned_indexed_string_array_len_ok = X::AnyArrayLen(owned_indexed_string_array);
    let owned_indexed_string_array_first, owned_indexed_string_array_first_ok = X::AnyArrayAt(owned_indexed_string_array, 0);
    let owned_indexed_string_array_count, owned_indexed_string_array_count_ok = X::AnyArrayAt(owned_indexed_string_array, 2);
    assert(owned_indexed_string_array_map_errors.len == 0 && owned_indexed_string_array_map_ok);
    assert(owned_indexed_string_array_ok && owned_indexed_string_array_len_ok && owned_indexed_string_array_len == 3);
    assert(owned_indexed_string_array_first_ok && X::ToS(owned_indexed_string_array_first) == "last");
    assert(owned_indexed_string_array_count_ok && X::ToI(owned_indexed_string_array_count) == 8);

    var shifted_array_params = pg::Params { .. };
    pg::param(shifted_array_params, "bound-key");
    pg::param(shifted_array_params, 12);
    var shifted_string_array_map = S::JsonTree { .. };
    let shifted_string_array_map_ok, shifted_string_array_map_errors = Pg::QStrShiftArrMapTree(
        adapter,
        "SELECT $1::text AS id, 'payload'::text AS label, $2::bigint AS count",
        shifted_array_params,
        shifted_string_array_map,
    );
    let shifted_string_array_root = S::JsonTreeRoot(shifted_string_array_map);
    let shifted_string_array_row = S::JsonTreeMember(shifted_string_array_root, "bound-key");
    let shifted_string_array_label, shifted_string_array_label_ok = S::JsonTreeAsString(S::JsonTreeElement(shifted_string_array_row, 0));
    let shifted_string_array_count, shifted_string_array_count_ok = S::JsonTreeAsInt(S::JsonTreeElement(shifted_string_array_row, 1));
    assert(shifted_string_array_map_errors.len == 0 && shifted_string_array_map_ok);
    assert(S::JsonTreeCount(shifted_string_array_row) == 2);
    assert(shifted_string_array_label_ok && shifted_string_array_label == "payload");
    assert(shifted_string_array_count_ok && shifted_string_array_count == 12);

    var owned_shifted_string_array_map = X::AnyInvalid();
    let owned_shifted_string_array_map_ok, owned_shifted_string_array_map_errors = Pg::QStrShiftArrMapAny(
        adapter, "SELECT $1::text AS id, 'payload'::text AS label, $2::bigint AS count",
        shifted_array_params, owned_shifted_string_array_map,
    );
    let owned_shifted_string_array, owned_shifted_string_array_ok = X::AnyMapGetString(owned_shifted_string_array_map, "bound-key");
    let owned_shifted_string_array_len, owned_shifted_string_array_len_ok = X::AnyArrayLen(owned_shifted_string_array);
    let owned_shifted_string_array_label, owned_shifted_string_array_label_ok = X::AnyArrayAt(owned_shifted_string_array, 0);
    let owned_shifted_string_array_count, owned_shifted_string_array_count_ok = X::AnyArrayAt(owned_shifted_string_array, 1);
    assert(owned_shifted_string_array_map_errors.len == 0 && owned_shifted_string_array_map_ok);
    assert(owned_shifted_string_array_ok && owned_shifted_string_array_len_ok && owned_shifted_string_array_len == 2);
    assert(owned_shifted_string_array_label_ok && X::ToS(owned_shifted_string_array_label) == "payload");
    assert(owned_shifted_string_array_count_ok && X::ToI(owned_shifted_string_array_count) == 12);

    var owned_alias_string_array_map = X::AnyInvalid();
    let owned_alias_string_array_map_ok, owned_alias_string_array_map_errors = Pg::QStrArrMapAny(
        adapter, "SELECT $1::text AS id, 'payload'::text AS label, $2::bigint AS count",
        shifted_array_params, owned_alias_string_array_map,
    );
    let owned_alias_string_array, owned_alias_string_array_ok = X::AnyMapGetString(owned_alias_string_array_map, "bound-key");
    let owned_alias_string_array_len, owned_alias_string_array_len_ok = X::AnyArrayLen(owned_alias_string_array);
    assert(owned_alias_string_array_map_errors.len == 0 && owned_alias_string_array_map_ok);
    assert(owned_alias_string_array_ok && owned_alias_string_array_len_ok && owned_alias_string_array_len == 2);

    var empty_first_dynamic_map = S::JsonTree { .. };
    let empty_first_dynamic_map_ok, empty_first_dynamic_map_errors = Pg::QFirstMapTree(
        adapter, "SELECT 'ignored'::text AS name WHERE FALSE", empty_first_dynamic_map,
    );
    let empty_first_dynamic_root = S::JsonTreeRoot(empty_first_dynamic_map);
    assert(empty_first_dynamic_map_errors.len == 0 && empty_first_dynamic_map_ok);
    assert(S::JsonTreeKind(empty_first_dynamic_root) == S::JSON_KIND_OBJECT && S::JsonTreeCount(empty_first_dynamic_root) == 0);

    var owned_empty_first_dynamic_map = X::AnyInvalid();
    let owned_empty_first_dynamic_map_ok, owned_empty_first_dynamic_map_errors = Pg::QFirstMapAny(
        adapter, "SELECT 'ignored'::text AS name WHERE FALSE", owned_empty_first_dynamic_map,
    );
    let owned_empty_first_dynamic_map_len, owned_empty_first_dynamic_map_len_ok = X::AnyMapLen(owned_empty_first_dynamic_map);
    assert(owned_empty_first_dynamic_map_errors.len == 0 && owned_empty_first_dynamic_map_ok);
    assert(owned_empty_first_dynamic_map_len_ok && owned_empty_first_dynamic_map_len == 0);

    var owned_empty_dynamic_rows = X::AnyInvalid();
    let owned_empty_dynamic_rows_ok, owned_empty_dynamic_rows_errors = Pg::QMapArrayAny(
        adapter, "SELECT 'ignored'::text AS name WHERE FALSE", owned_empty_dynamic_rows,
    );
    let owned_empty_dynamic_rows_len, owned_empty_dynamic_rows_len_ok = X::AnyArrayLen(owned_empty_dynamic_rows);
    assert(owned_empty_dynamic_rows_errors.len == 0 && owned_empty_dynamic_rows_ok);
    assert(owned_empty_dynamic_rows_len_ok && owned_empty_dynamic_rows_len == 0);

    var owned_empty_row_arrays = X::AnyInvalid();
    let owned_empty_row_arrays_ok, owned_empty_row_arrays_errors = Pg::QArrayAny(
        adapter, "SELECT 'ignored'::text AS name WHERE FALSE", owned_empty_row_arrays,
    );
    let owned_empty_row_arrays_len, owned_empty_row_arrays_len_ok = X::AnyArrayLen(owned_empty_row_arrays);
    assert(owned_empty_row_arrays_errors.len == 0 && owned_empty_row_arrays_ok);
    assert(owned_empty_row_arrays_len_ok && owned_empty_row_arrays_len == 0);

    var owned_empty_first_row_array = X::AnyInvalid();
    let owned_empty_first_row_array_ok, owned_empty_first_row_array_errors = Pg::QFirstArrayAny(
        adapter, "SELECT 'ignored'::text AS name WHERE FALSE", owned_empty_first_row_array,
    );
    let owned_empty_first_row_array_len, owned_empty_first_row_array_len_ok = X::AnyArrayLen(owned_empty_first_row_array);
    assert(owned_empty_first_row_array_errors.len == 0 && owned_empty_first_row_array_ok);
    assert(owned_empty_first_row_array_len_ok && owned_empty_first_row_array_len == 0);

    let owned_dynamic_tx_begin_errors = Pg::Begin(adapter);
    assert(owned_dynamic_tx_begin_errors.len == 0 && Pg::InTransaction(adapter));
    var owned_transaction_dynamic_map = X::AnyInvalid();
    let owned_transaction_dynamic_map_ok, owned_transaction_dynamic_map_errors = Pg::QFirstMapAny(
        adapter, "SELECT 3.5::double precision AS score, ARRAY['a','b']::text[] AS tags", owned_transaction_dynamic_map,
    );
    let owned_transaction_dynamic_score, owned_transaction_dynamic_score_ok = X::AnyMapGetString(owned_transaction_dynamic_map, "score");
    assert(owned_transaction_dynamic_map_errors.len == 0 && owned_transaction_dynamic_map_ok);
    assert(owned_transaction_dynamic_score_ok && X::ToF(owned_transaction_dynamic_score) == 3.5);
    let owned_dynamic_tx_commit_errors = Pg::Commit(adapter);
    assert(owned_dynamic_tx_commit_errors.len == 0 && !Pg::InTransaction(adapter));

    var bound_text_text_map_storage: u8[>..] = [];
    let bound_text_text_map, bound_text_text_map_ok, bound_text_text_map_errors = Pg::QStrStrMap(adapter, "SELECT $1::text AS first_value, $2::text AS second_value", tuple_str_str_params, bound_text_text_map_storage);
    assert(bound_text_text_map_errors.len == 0 && bound_text_text_map_ok && M::GetOr(bound_text_text_map, "alpha", "") == "beta");
    var null_text_text_map_storage: u8[>..] = [];
    let null_text_text_map, null_text_text_map_ok, null_text_text_map_errors = Pg::QStrStrMap(adapter, "SELECT NULL::text AS first_value, 'one'::text AS second_value", null_text_text_map_storage);
    assert(null_text_text_map_errors.len == 0 && !null_text_text_map_ok && M::GetOr(null_text_text_map, "", "") == "");
    var no_text_text_map_storage: u8[>..] = [];
    let no_text_text_map, no_text_text_map_ok, no_text_text_map_errors = Pg::QStrStrMap(adapter, "SELECT 'first'::text AS first_value, 'second'::text AS second_value WHERE FALSE", no_text_text_map_storage);
    assert(no_text_text_map_errors.len == 0 && no_text_text_map_ok && M::SortedKeys(no_text_text_map).len == 0);

    var text_int_map_storage: u8[>..] = [];
    let text_int_map, text_int_map_ok, text_int_map_errors = Pg::QStrIntMap(adapter, "SELECT key_value, value FROM text_int_map_samples ORDER BY position", text_int_map_storage);
    assert(text_int_map_errors.len == 0 && text_int_map_ok && text_int_map_storage.len > 0 && M::SortedKeys(text_int_map).len == 2);
    assert(M::GetOr(text_int_map, "alpha", 0) == 2 && M::GetOr(text_int_map, "beta", 0) == 3);
    var bound_text_int_map_storage: u8[>..] = [];
    let bound_text_int_map, bound_text_int_map_ok, bound_text_int_map_errors = Pg::QStrIntMap(adapter, "SELECT $1::text AS text_value, $2::bigint AS integer_value", tuple_str_int_params, bound_text_int_map_storage);
    assert(bound_text_int_map_errors.len == 0 && bound_text_int_map_ok && M::GetOr(bound_text_int_map, "seventy three", 0) == 73);
    var null_text_int_map_storage: u8[>..] = [];
    let null_text_int_map, null_text_int_map_ok, null_text_int_map_errors = Pg::QStrIntMap(adapter, "SELECT NULL::text AS text_value, 9::bigint AS integer_value", null_text_int_map_storage);
    assert(null_text_int_map_errors.len == 0 && !null_text_int_map_ok && M::GetOr(null_text_int_map, "", 0) == 0);

    let sequence_errors = Pg::FixSerialSequence(adapter, "sequence_samples");
    assert(sequence_errors.len == 0 && !Pg::InTransaction(adapter));
    let rename_errors = Pg::RenameBaseTable(adapter, "legacy_items", "items");
    assert(rename_errors.len == 0 && !Pg::InTransaction(adapter));
    let failed_rename_errors = Pg::RenameBaseTable(adapter, "broken_items", "items");
    assert(failed_rename_errors.len > 0 && !Pg::InTransaction(adapter));
    let init_functions_errors = Pg::InitFunctions(adapter);
    assert(init_functions_errors.len == 0 && !Pg::InTransaction(adapter));
    let base_table_errors = Pg::CreateBaseTable(adapter, "sample_records", "");
    assert(base_table_errors.len == 0 && !Pg::InTransaction(adapter));
    let repeated_base_table_errors = Pg::CreateBaseTable(adapter, "sample_records", "");
    assert(repeated_base_table_errors.len == 0 && !Pg::InTransaction(adapter));
    let failed_base_table_errors = Pg::CreateBaseTable(adapter, "rollback_records", "");
    assert(failed_base_table_errors.len > 0 && !Pg::InTransaction(adapter));
    let base_data_json, base_unique_id, base_deleted, base_found, base_read_errors = Pg::QBaseJSONById(adapter, "sample_records", 42);
    assert(base_read_errors.len == 0 && base_found && base_data_json == "{\"name\":\"Ada\"}" && base_unique_id == "record-key" && base_deleted);
    var base_data_tree = S::JsonTree { .. };
    assert(S::JsonParseTree(base_data_tree, base_data_json));
    assert(S::JsonTreeKind(S::JsonTreeRoot(base_data_tree)) == S::JSON_KIND_OBJECT);
    let unique_data_json, unique_record_id, unique_deleted, unique_found, unique_read_errors = Pg::QBaseJSONByUnique(adapter, "sample_records", "record-key");
    assert(unique_read_errors.len == 0 && unique_found && unique_data_json == base_data_json && unique_record_id == 42 && unique_deleted);
    let _, _, _, invalid_base_id_found, invalid_base_id_errors = Pg::QBaseJSONById(adapter, "sample_records", 0);
    assert(invalid_base_id_errors.len == 0 && !invalid_base_id_found);
    let _, _, _, empty_unique_found, empty_unique_errors = Pg::QBaseJSONByUnique(adapter, "sample_records", "");
    assert(empty_unique_errors.len == 0 && !empty_unique_found);
    let saved_base_id, base_save_ok, base_save_errors = Pg::DoBaseJSONSave(adapter, "sample_records", 42, "record-key", true, "{\"name\":\"Grace\"}", 7);
    assert(base_save_errors.len == 0 && base_save_ok && saved_base_id == 42);
    let saved_without_unique_id, base_save_without_unique_ok, base_save_without_unique_errors = Pg::DoBaseJSONSave(adapter, "sample_records", 43, "", false, "{\"name\":\"No unique ID\"}", 7);
    assert(base_save_without_unique_errors.len == 0 && base_save_without_unique_ok && saved_without_unique_id == 43);
    let inserted_base_id, base_insert_ok, base_insert_errors = Pg::DoBaseJSONSave(adapter, "sample_records", 0, "base-new-key", true, "{\"name\":\"Ada\"}", 7);
    assert(base_insert_errors.len == 0 && base_insert_ok && inserted_base_id == 46);
    var update_strings = dictionary<const u8[:], const u8[:]> {};
    update_strings.insert("name", "updated name");
    update_strings.insert("unique_id", "record-key");
    update_strings.insert("updated_by", "999");
    let updated_string_record, update_string_errors = Pg::DoUpdateStrings(adapter, "sample_records", 0, 7, update_strings);
    assert(updated_string_record && update_string_errors.len == 0);
    var update_integers = dictionary<const u8[:], i64> {};
    update_integers.insert("score", 99);
    let updated_integer_record, update_integer_errors = Pg::DoUpdate(adapter, "sample_records", 43, 7, update_integers);
    assert(updated_integer_record && update_integer_errors.len == 0);
    var insert_strings = dictionary<const u8[:], const u8[:]> {};
    insert_strings.insert("name", "Grace");
    insert_strings.insert("unique_id", "new-key");
    let inserted_record_id, inserted_record, insert_errors = Pg::DoInsertStrings(adapter, "users", 7, insert_strings);
    assert(insert_errors.len == 0 && inserted_record && inserted_record_id == 90);
    var duplicate_strings = dictionary<const u8[:], const u8[:]> {};
    duplicate_strings.insert("name", "Existing");
    duplicate_strings.insert("unique_id", "user-key");
    let duplicate_record_id, duplicate_record, duplicate_errors = Pg::DoInsertStrings(adapter, "users", 7, duplicate_strings);
    assert(duplicate_errors.len == 0 && !duplicate_record && duplicate_record_id == 0);
    var any_insert_builder = X::AnyMapBegin();
    let any_insert_name = X::AnyString("Mixed insert");
    let any_insert_unique = X::AnyString("mixed-insert-key");
    let any_insert_score = X::AnyInt(31);
    let any_insert_active = X::AnyBool(true);
    let any_insert_null = X::AnyNull();
    let any_insert_created_by = X::AnyInt(999);
    assert(X::AnyMapAppendString(any_insert_builder, "name", any_insert_name));
    assert(X::AnyMapAppendString(any_insert_builder, "unique_id", any_insert_unique));
    assert(X::AnyMapAppendString(any_insert_builder, "score", any_insert_score));
    assert(X::AnyMapAppendString(any_insert_builder, "active", any_insert_active));
    assert(X::AnyMapAppendString(any_insert_builder, "nullable_value", any_insert_null));
    assert(X::AnyMapAppendString(any_insert_builder, "created_by", any_insert_created_by));
    var any_insert_data_builder = X::AnyMapBegin();
    let any_insert_role = X::AnyString("editor");
    let any_insert_weight = X::AnyFloat(1.25);
    assert(X::AnyMapAppendString(any_insert_data_builder, "role", any_insert_role));
    assert(X::AnyMapAppendString(any_insert_data_builder, "weight", any_insert_weight));
    var any_insert_data = X::AnyMapFinish(any_insert_data_builder);
    assert(X::AnyMapAppendString(any_insert_builder, "data", any_insert_data));
    var any_insert_values = X::AnyMapFinish(any_insert_builder);
    let any_insert_id, any_inserted, any_insert_errors = Pg::DoInsertAny(
        adapter, "sample_records", 7, any_insert_values,
    );
    assert(any_insert_errors.len == 0 && any_inserted && any_insert_id == 91);
    let forced_any_values, forced_any_valid = X::AnyFromJson("{\"created_by\":999,\"name\":\"Forced any\"}");
    assert(forced_any_valid);
    let forced_any_id, forced_any_inserted, forced_any_errors = Pg::DoForcedInsertAny(
        adapter, "sample_records", 7, forced_any_values,
    );
    assert(forced_any_errors.len == 0 && forced_any_inserted && forced_any_id == 94);
    let duplicate_any_values, duplicate_any_valid = X::AnyFromJson("{\"name\":\"Duplicate any\",\"unique_id\":\"record-key\"}");
    assert(duplicate_any_valid);
    let duplicate_any_id, duplicate_any_inserted, duplicate_any_errors = Pg::DoInsertAny(
        adapter, "sample_records", 7, duplicate_any_values,
    );
    assert(duplicate_any_errors.len == 0 && !duplicate_any_inserted && duplicate_any_id == 0);
    let update_any_values, update_any_valid = X::AnyFromJson(
        "{\"active\":false,\"data\":{\"role\":\"admin\",\"weight\":2.5},\"name\":\"Mixed update\",\"nullable_value\":null,\"score\":42,\"unique_id\":\"\",\"updated_by\":999}",
    );
    assert(update_any_valid);
    let update_any_ok, update_any_errors = Pg::DoUpdateAny(adapter, "sample_records", 43, 7, update_any_values);
    assert(update_any_ok && update_any_errors.len == 0);
    let update_any_unique_values, update_any_unique_valid = X::AnyFromJson(
        "{\"name\":\"Mixed unique update\",\"unique_id\":\"record-key\",\"updated_by\":999}",
    );
    assert(update_any_unique_valid);
    let update_any_unique_ok, update_any_unique_errors = Pg::DoUpdateAny(
        adapter, "sample_records", 0, 7, update_any_unique_values,
    );
    assert(update_any_unique_ok && update_any_unique_errors.len == 0);
    let rejected_update_values, rejected_update_valid = X::AnyFromJson("{\"name\":\"Rejected update\"}");
    assert(rejected_update_valid);
    let rejected_update_ok, rejected_update_errors = Pg::DoUpdateAny(
        adapter, "rejected_records", 404, 7, rejected_update_values,
    );
    assert(!rejected_update_ok && rejected_update_errors.len > 0);
    var upsert_any_id_builder = X::AnyMapBegin();
    let upsert_any_active = X::AnyBool(true);
    let upsert_any_signed_id = X::AnyInt(42);
    let upsert_any_name = X::AnyString("Mixed id upsert");
    let upsert_any_updated_by = X::AnyInt(999);
    assert(X::AnyMapAppendString(upsert_any_id_builder, "active", upsert_any_active));
    assert(X::AnyMapAppendString(upsert_any_id_builder, "id", upsert_any_signed_id));
    assert(X::AnyMapAppendString(upsert_any_id_builder, "name", upsert_any_name));
    assert(X::AnyMapAppendString(upsert_any_id_builder, "updated_by", upsert_any_updated_by));
    var upsert_any_id_values = X::AnyMapFinish(upsert_any_id_builder);
    let upsert_any_existing_id, upsert_any_existing, upsert_any_existing_errors = Pg::DoUpsertAny(
        adapter, "sample_records", 7, upsert_any_id_values,
    );
    assert(upsert_any_existing_errors.len == 0 && upsert_any_existing && upsert_any_existing_id == 42);
    var upsert_any_new_id_builder = X::AnyMapBegin();
    let upsert_any_new_created_by = X::AnyInt(999);
    let upsert_any_new_signed_id = X::AnyInt(47);
    let upsert_any_new_name = X::AnyString("Mixed positive upsert");
    let upsert_any_new_unique = X::AnyString("positive-upsert-key");
    assert(X::AnyMapAppendString(upsert_any_new_id_builder, "created_by", upsert_any_new_created_by));
    assert(X::AnyMapAppendString(upsert_any_new_id_builder, "id", upsert_any_new_signed_id));
    assert(X::AnyMapAppendString(upsert_any_new_id_builder, "name", upsert_any_new_name));
    assert(X::AnyMapAppendString(upsert_any_new_id_builder, "unique_id", upsert_any_new_unique));
    var upsert_any_new_id_values = X::AnyMapFinish(upsert_any_new_id_builder);
    let upsert_any_new_id, upsert_any_new_id_ok, upsert_any_new_id_errors = Pg::DoUpsertAny(
        adapter, "sample_records", 7, upsert_any_new_id_values,
    );
    assert(upsert_any_new_id_errors.len == 0 && upsert_any_new_id_ok && upsert_any_new_id == 47);
    let upsert_any_unique_values, upsert_any_unique_valid = X::AnyFromJson(
        "{\"name\":\"Mixed unique upsert\",\"unique_id\":\"record-key\"}",
    );
    assert(upsert_any_unique_valid);
    let upsert_any_unique_id, upsert_any_unique, upsert_any_unique_errors = Pg::DoUpsertAny(
        adapter, "sample_records", 7, upsert_any_unique_values,
    );
    assert(upsert_any_unique_errors.len == 0 && upsert_any_unique && upsert_any_unique_id == 42);
    let upsert_any_new_values, upsert_any_new_valid = X::AnyFromJson(
        "{\"name\":\"Inserted by Any\",\"score\":55,\"unique_id\":\"any-new-key\"}",
    );
    assert(upsert_any_new_valid);
    let upsert_any_new_id, upsert_any_new, upsert_any_new_errors = Pg::DoUpsertAny(
        adapter, "sample_records", 7, upsert_any_new_values,
    );
    assert(upsert_any_new_errors.len == 0 && upsert_any_new && upsert_any_new_id == 93);
    var upsert_any_zero_builder = X::AnyMapBegin();
    let upsert_any_zero_signed_id = X::AnyInt(0);
    let upsert_any_zero_name = X::AnyString("Inserted with zero id");
    let upsert_any_zero_unique = X::AnyString("zero-id-upsert-key");
    assert(X::AnyMapAppendString(upsert_any_zero_builder, "id", upsert_any_zero_signed_id));
    assert(X::AnyMapAppendString(upsert_any_zero_builder, "name", upsert_any_zero_name));
    assert(X::AnyMapAppendString(upsert_any_zero_builder, "unique_id", upsert_any_zero_unique));
    var upsert_any_zero_values = X::AnyMapFinish(upsert_any_zero_builder);
    let upsert_any_zero_id, upsert_any_zero, upsert_any_zero_errors = Pg::DoUpsertAny(
        adapter, "sample_records", 7, upsert_any_zero_values,
    );
    assert(upsert_any_zero_errors.len == 0 && upsert_any_zero && upsert_any_zero_id == 95);
    var upsert_existing_values = dictionary<const u8[:], i64> {};
    upsert_existing_values.insert("score", 99);
    let upsert_existing_id, upsert_existing, upsert_existing_errors = Pg::DoUpsertById(adapter, "sample_records", 43, 7, upsert_existing_values);
    assert(upsert_existing_errors.len == 0 && upsert_existing && upsert_existing_id == 43);
    var upsert_id_insert_values = dictionary<const u8[:], const u8[:]> {};
    upsert_id_insert_values.insert("name", "Inserted by ID");
    upsert_id_insert_values.insert("unique_id", "id-upsert-key");
    let upsert_id_inserted, upsert_id_insert_ok, upsert_id_insert_errors = Pg::DoUpsertById(adapter, "sample_records", 44, 7, upsert_id_insert_values);
    assert(upsert_id_insert_errors.len == 0 && upsert_id_insert_ok && upsert_id_inserted == 44);
    var upsert_unique_values = dictionary<const u8[:], const u8[:]> {};
    upsert_unique_values.insert("name", "updated name");
    upsert_unique_values.insert("unique_id", "record-key");
    let upsert_unique_id, upsert_unique, upsert_unique_errors = Pg::DoUpsertStrings(adapter, "sample_records", 0, 7, upsert_unique_values);
    assert(upsert_unique_errors.len == 0 && upsert_unique && upsert_unique_id == 42);
    var upsert_new_unique_values = dictionary<const u8[:], const u8[:]> {};
    upsert_new_unique_values.insert("name", "Inserted by unique ID");
    upsert_new_unique_values.insert("unique_id", "new-upsert-key");
    let upsert_new_id, upsert_new_unique, upsert_new_unique_errors = Pg::DoUpsertStrings(adapter, "sample_records", 0, 7, upsert_new_unique_values);
    assert(upsert_new_unique_errors.len == 0 && upsert_new_unique && upsert_new_id == 45);
    let deleted, delete_errors = Pg::DoDelete(adapter, "sample_records", 42, 7);
    assert(deleted && delete_errors.len == 0);
    let restored, restore_errors = Pg::DoRestore(adapter, "sample_records", 42, 7);
    assert(restored && restore_errors.len == 0);
    let dispatched_delete, dispatched_delete_errors = Pg::DoWipeUnwipe(adapter, "delete_archive", "sample_records", 42, 7);
    assert(dispatched_delete && dispatched_delete_errors.len == 0);
    let save_action, save_action_errors = Pg::DoWipeUnwipe(adapter, "save", "sample_records", 42, 7);
    assert(!save_action && save_action_errors.len == 0);
    let unknown_action, unknown_action_errors = Pg::DoWipeUnwipe(adapter, "archive", "sample_records", 42, 7);
    assert(!unknown_action && unknown_action_errors.len == 0);

    let exec_count, exec_errors = Pg::Exec(adapter, sql, params);
    assert(exec_errors.len == 0 && exec_count == 1);
    let begin_errors = Pg::Begin(adapter);
    assert(begin_errors.len == 0 && Pg::InTransaction(adapter));
    let commit_errors = Pg::Commit(adapter);
    assert(commit_errors.len == 0 && !Pg::InTransaction(adapter));
    let second_begin_errors = Pg::Begin(adapter);
    assert(second_begin_errors.len == 0 && Pg::InTransaction(adapter));
    let rollback_errors = Pg::Rollback(adapter);
    assert(rollback_errors.len == 0 && !Pg::InTransaction(adapter));
    let transaction_errors = Pg::DoTransaction(adapter) { transaction_adapter =>
        pg_transaction_noop(transaction_adapter)
    };
    assert(transaction_errors.len == 0 && !Pg::InTransaction(adapter));
    let failed_transaction_errors = Pg::DoTransaction(adapter) { transaction_adapter =>
        pg_transaction_fail(transaction_adapter)
    };
    assert(failed_transaction_errors.len > 0 && !Pg::InTransaction(adapter));
    Pg::Close(adapter);

    let require_url = str("postgres://gotro@127.0.0.1:", port, "/gotro?sslmode=require");
    let require_errors = Pg::Connect(adapter, require_url, 2000);
    assert(require_errors.len > 0);
    Pg::Close(adapter);
    let prefer_url = str("postgres://gotro@127.0.0.1:", port, "/gotro?sslmode=prefer");
    let prefer_errors = Pg::Connect(adapter, prefer_url, 2000);
    assert(prefer_errors.len == 0);
    Pg::Close(adapter);
    let allow_plain_url = str("postgres://gotro@127.0.0.1:", port, "/gotro?sslmode=allow");
    let allow_plain_errors = Pg::Connect(adapter, allow_plain_url, 2000);
    assert(allow_plain_errors.len == 0);
    Pg::Close(adapter);

    var tls_port_text: u8[>..] = [];
    assert(env("GOTRO_PG_TLS_TEST_PORT", tls_port_text));
    var tls_port: i64 = 0;
    for byte in tls_port_text {
        assert(byte >= '0' && byte <= '9');
        tls_port = tls_port * 10 + (byte - '0');
    }
    assert(tls_port > 0 && tls_port < 65536);
    var tls_ca_path: u8[>..] = [];
    assert(env("GOTRO_PG_TLS_TEST_CA", tls_ca_path));
    let tls_url = str("postgres://gotro@127.0.0.1:", tls_port, "/gotro?sslmode=verify-full&sslrootcert=", tls_ca_path);
    let tls_connect_errors = Pg::Connect(adapter, tls_url, 2000);
    assert(tls_connect_errors.len == 0);
    Pg::Close(adapter);
    let prefer_tls_url = str("postgres://gotro@127.0.0.1:", tls_port, "/gotro?sslmode=prefer&sslrootcert=", tls_ca_path);
    let prefer_tls_errors = Pg::Connect(adapter, prefer_tls_url, 2000);
    assert(prefer_tls_errors.len == 0);
    Pg::Close(adapter);
    var allow_port_text: u8[>..] = [];
    assert(env("GOTRO_PG_ALLOW_TEST_PORT", allow_port_text));
    var allow_port: i64 = 0;
    for byte in allow_port_text {
        assert(byte >= '0' && byte <= '9');
        allow_port = allow_port * 10 + (byte - '0');
    }
    assert(allow_port > 0 && allow_port < 65536);
    let allow_url = str("postgres://gotro@127.0.0.1:", allow_port, "/gotro?sslmode=allow&sslrootcert=", tls_ca_path);
    let allow_errors = Pg::Connect(adapter, allow_url, 2000);
    assert(allow_errors.len == 0);
    Pg::Close(adapter);
    print("Gotro Goose PostgreSQL local peer integration test: ok");
    print("Gotro Goose PostgreSQL TLS peer integration test: ok");
    print("Gotro Goose PostgreSQL sslmode=prefer fallback integration test: ok");
    print("Gotro Goose PostgreSQL sslmode=prefer TLS integration test: ok");
    print("Gotro Goose PostgreSQL sslmode=allow plaintext integration test: ok");
    print("Gotro Goose PostgreSQL sslmode=allow TLS fallback integration test: ok");
}
