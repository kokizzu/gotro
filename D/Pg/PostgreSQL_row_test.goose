import std;
import A from "../../A";
import B from "../../B";
import C from "../../C";
import F from "../../F";
import I from "../../I";
import L from "../../L";
import M from "../../M";
import S from "../../S";
import T from "../../T";
import X from "../../X";
import Dummy from "../Dummy";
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
import RamCache from "../RamCache";
import W2 from "../../W2";
import W2Http from "../../W2/http";
import os;
import .PostgreSQL_model;
import .PostgreSQL_query_params;
import .PostgreSQL_row;

fn test_row_value(value_json: const u8[:]) -> X::Any {
    let value, valid = X::AnyFromJson(value_json);
    assert(valid);
    return value;
}

fn main() {
    let fixture = L::ReadFile("D/Pg/row_state_parity.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line in lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let values = S::Split(line, "|");
        assert(values.len == 12);
        var data, data_valid = X::AnyFromJson(values[2]);
        var nondata, nondata_valid = X::AnyMapFromJson("{}");
        var posts, posts_valid = X::AnyMapFromJson("{}");
        var ajax = W2::NewAjax();
        assert(data_valid && nondata_valid && posts_valid);
        var row = Pg::Row { .. };
        Pg::RowInit(row, "records", S::ToI(values[1]), 0, values[3], data, nondata, posts, ajax);
        var value = test_row_value(values[6]);
        let condition = values[7] == "true";
        if values[4] == "set" { Pg::RowSetVal(row, values[5], value); }
        else if values[4] == "once" { Pg::RowSetValOnce(row, values[5], value); }
        else if values[4] == "unset" { Pg::RowUnset(row, values[5]); }
        else if values[4] == "unique" { Pg::RowSetUniqueId(row, X::ToS(value)); }
        else if values[4] == "raw" { Pg::RowSetValNoXSS(row, values[5], value); }
        else if values[4] == "conditional" { Pg::RowSetValIf(row, condition, values[5], value); }
        else if values[4] == "nondata" { Pg::RowSetNonDataVal(row, values[5], value); }
        else { assert(false); }

        let data_json, data_json_valid = X::AnyToJson(row.Data);
        let nondata_json, nondata_json_valid = X::AnyToJson(row.NonData);
        if !data_json_valid || data_json != values[8] {
            L::ParentDescribe(str("Row fixture data mismatch ", values[0], ": ", data_json, " != ", values[8]));
        }
        assert(data_json_valid && data_json == values[8]);
        assert(nondata_json_valid && nondata_json == values[9]);
        assert(row.UniqueId == values[10] && row.Log == S::Replace(values[11], "@BR@", S::WebBR));
        cases++;
    }
    assert(cases == 10);

    let posts_fixture = L::ReadFile("D/Pg/row_posts_parity.tsv");
    assert(posts_fixture.len > 0);
    let posts_lines = S::Split(posts_fixture, "\n");
    var posts_cases = 0;
    for line in posts_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let values = S::Split(line, "|");
        assert(values.len == 9);
        let post_text: u8[>..] = if values[4] == "@empty@" { "" } else if values[4] == "@spaces@" { "  " } else { values[4] };
        var posts_builder = X::AnyMapBegin();
        var post_item = X::AnyString(post_text);
        assert(X::AnyMapAppendString(posts_builder, values[3], post_item));
        var posts = X::AnyMapFinish(posts_builder);
        var data, data_valid = X::AnyFromJson(values[5]);
        var nondata, nondata_valid = X::AnyMapFromJson("{}");
        var ajax = W2::NewAjax();
        assert(data_valid && nondata_valid);
        var row = Pg::Row { .. };
        assert(Pg::RowInit(row, "records", S::ToI(values[1]), 0, "", data, nondata, posts, ajax));
        var operation_result: u8[>..] = [];
        if values[2] == "str" { Pg::RowSetStr(row, values[3]); }
        else if values[2] == "int" { Pg::RowSetInt(row, values[3]); }
        else if values[2] == "float" { Pg::RowSetFloat(row, values[3]); }
        else if values[2] == "bool" { Pg::RowSetBool(row, values[3]); }
        else if values[2] == "phone" { Pg::RowSetStrPhone(row, values[3]); }
        else if values[2] == "intl-phone" { operation_result = Pg::RowSetIntlPhone(row, values[3]); }
        else if values[2] == "clock" { Pg::RowSetUnsetClock(row, values[3]); }
        else if values[2] == "json-int" { Pg::RowSetJsonIntArray(row, values[3]); }
        else if values[2] == "json-str" { Pg::RowSetJsonStringArray(row, values[3]); }
        else if values[2] == "json-obj" { Pg::RowSetJsonObjectArray(row, values[3]); }
        else if values[2] == "json-map" { Pg::RowSetJsonMap(row, values[3]); }
        else { assert(false); }
        let data_json, data_json_valid = X::AnyToJson(row.Data);
        if !data_json_valid || data_json != values[6] {
            L::ParentDescribe(str("Row post fixture data mismatch ", values[0], ": ", data_json, " != ", values[6]));
        }
        assert(data_json_valid && data_json == values[6]);
        assert(row.Log == S::Replace(values[7], "@BR@", S::WebBR));
        assert(W2::AjaxHasError(row.Ajax) == (values[8] == "true"));
        if values[2] == "intl-phone" {
            assert(operation_result == Pg::RowGetStr(row, values[3]));
        }
        posts_cases++;
    }
    assert(posts_cases == 23);

    let email_fixture = L::ReadFile("D/Pg/row_emails_parity.tsv");
    assert(email_fixture.len > 0);
    let email_lines = S::Split(email_fixture, "\n");
    var email_cases = 0;
    for line in email_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let values = S::Split(line, "|");
        assert(values.len == 12);
        let source_emails: u8[>..] = if values[3] == "@empty@" { "" } else { values[3] };
        var data, data_valid = X::AnyFromJson(values[2]);
        var nondata, nondata_valid = X::AnyMapFromJson("{}");
        var posts, posts_valid = X::AnyMapFromJson("{}");
        var ajax = W2::NewAjax();
        assert(data_valid && nondata_valid && posts_valid);
        var row = Pg::Row { .. };
        assert(Pg::RowInit(row, "users", S::ToI(values[1]), 0, "", data, nondata, posts, ajax));
        let ok = Pg::RowSetUserEmailFields(row, source_emails, values[4]);
        let data_json, data_json_valid = X::AnyToJson(row.Data);
        if !data_json_valid || data_json != values[8] {
            L::ParentDescribe(str("Row email fixture data mismatch ", values[0], ": ", data_json, " != ", values[8]));
        }
        assert(data_json_valid && data_json == values[8]);
        assert(ok == (values[7] == "true"));
        assert(row.Log == S::Replace(values[9], "@BR@", S::WebBR));
        email_cases++;
    }
    assert(email_cases == 5);

    var getter_data, getter_data_valid = X::AnyFromJson("{\"active\":true,\"count\":42,\"name\":\"Ada\",\"ratio\":1.25}");
    assert(getter_data_valid);
    var empty, empty_valid = X::AnyMapFromJson("{}");
    assert(empty_valid);
    var empty_posts, empty_posts_valid = X::AnyMapFromJson("{}");
    assert(empty_posts_valid);
    var getter_ajax = W2::NewAjax();
    var getters = Pg::Row { .. };
    Pg::RowInit(getters, "records", 9, 0, "key-9", getter_data, empty, empty_posts, getter_ajax);
    assert(Pg::RowGetStr(getters, "name") == "Ada");
    assert(Pg::RowGetBool(getters, "active"));
    assert(Pg::RowGetInt(getters, "count") == 42);
    assert(Pg::RowGetFloat(getters, "ratio") == 1.25);
    assert(Pg::RowGetId(getters) == 9 && Pg::RowGetUniqueId(getters) == "key-9");

    var password_data, password_data_valid = X::AnyMapFromJson("{}");
    var password_nondata, password_nondata_valid = X::AnyMapFromJson("{}");
    var password_posts, password_posts_valid = X::AnyMapFromJson("{}");
    var password_ajax = W2::NewAjax();
    assert(password_data_valid && password_nondata_valid && password_posts_valid);
    var password_row = Pg::Row { .. };
    assert(Pg::RowInit(password_row, "records", 0, 0, "", password_data, password_nondata, password_posts, password_ajax));
    Pg::RowSetUserPassword(password_row, "abc");
    assert(Pg::RowCheckUserPassword(password_row, "abc"));
    assert(!Pg::RowCheckUserPassword(password_row, "wrong"));
    assert(Pg::RowGetStr(password_row, "password") == S::HashPassword("abc"));
    assert(Pg::RowGetInt(password_row, "last_reset_password_at") > 0);
    assert(password_row.Log == str(S::ZZ("password"), " changed", S::WebBR));
    let epoch = Pg::RowSetValEpoch(password_row, "updated_at");
    let epoch_item, epoch_found = X::AnyMapGetString(password_row.Data, "updated_at");
    assert(epoch > 0.0 && epoch_found);
    assert(X::ToI(epoch_item) == epoch as! i64);
    let old_log = str(password_row.Log);
    assert(Pg::RowSetValEpochOnce(password_row, "updated_at") == epoch);
    assert(password_row.Log == old_log);
}
