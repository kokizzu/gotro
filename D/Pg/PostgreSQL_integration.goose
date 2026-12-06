import std;
import F from "../../F";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";
import Pg from ".";
import os;

fn main() {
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

    var params = pg::Params { .. };
    pg::param(params, 42);
    Pg::ParamFloat64(params, 1.25);
    Pg::ParamFloat64(params, 1e308 * 2.0);
    Pg::ParamFloat64(params, -1e308 * 2.0);
    var zero = 0.0;
    Pg::ParamFloat64(params, zero / zero);
    Pg::ParamUint64(params, 18446744073709551615);
    var rows_seen = 0;
    var answer = 0;
    var ratio = 0.0;
    var positive_infinity = 0.0;
    var negative_infinity = 0.0;
    var nan = 0.0;
    let sql = "SELECT $1::bigint AS answer, $2::float8 AS ratio, $3::float8 AS positive_infinity, $4::float8 AS negative_infinity, $5::float8 AS nan, 18446744073709551615::numeric AS uint_max, -1::numeric AS negative_uint, 18446744073709551616::numeric AS uint_overflow, NULL::numeric AS null_uint, $6::numeric AS bound_uint64";
    var uint_max: u64 = 0;
    var uint_max_ok = false;
    var negative_uint_ok = true;
    var uint_overflow_ok = true;
    var null_uint_ok = true;
    var bound_uint64: u64 = 0;
    var bound_uint64_ok = false;
    let row_count, query_errors = Pg::Query(adapter, sql, params) { row =>
        assert(Pg::FieldCount(row) == 10);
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
        rows_seen++;
    };
    assert(query_errors.len == 0 && row_count == 1 && rows_seen == 1 && answer == 42 && ratio == 1.25);
    assert(uint_max_ok && uint_max == 18446744073709551615);
    assert(!negative_uint_ok && !uint_overflow_ok && !null_uint_ok);
    assert(bound_uint64_ok && bound_uint64 == 18446744073709551615);
    assert(positive_infinity / 2.0 == positive_infinity);
    assert(negative_infinity / 2.0 == negative_infinity);
    assert(nan != nan);
    assert(!Pg::InTransaction(adapter));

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
    Pg::Close(adapter);
    print("Gotro Goose PostgreSQL local peer integration test: ok");
}
