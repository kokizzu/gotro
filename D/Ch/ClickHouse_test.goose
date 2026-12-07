import std;
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import A from "../../A";
import S from "../../S";
import Ch from "../Ch";

fn main() {
    assert(Ch::ClickHouseURL(false, "localhost", 8123, "") == "http://localhost:8123/");
    assert(Ch::ClickHouseURL(false, "localhost", 8123, "analytics") == "http://localhost:8123/?database=analytics");
    assert(Ch::ClickHouseURL(false, "localhost", 8123, "metrics zone") == "http://localhost:8123/?database=metrics+zone");
    assert(Ch::ClickHouseURL(false, "localhost", 8123, "db/a&b") == "http://localhost:8123/?database=db%2Fa%26b");
    assert(Ch::ClickHouseURL(true, "::1", 8443, "analytics") == "https://[::1]:8443/?database=analytics");
    assert(Ch::ClickHouseURL(true, "[::1]", 8443, "analytics") == "https://[::1]:8443/?database=analytics");

    var fields:  u8[>..] = [];
    var payload: u8[>..] = [];
    var req = http::ClientRequest { lines: fields, payload: payload };
    Ch::ClickHouseRequest(req, "default", "key", "SELECT 1");
    assert(req.refused.len == 0);
    assert(req.media == "text/plain");
    assert(req.payload == "SELECT 1");
    assert(find(req.lines, "X-ClickHouse-User: default\r\n") >= 0);
    assert(find(req.lines, "X-ClickHouse-Key: key\r\n") >= 0);

    let url_text = Ch::ClickHouseURL(false, "127.0.0.1", 8123, "analytics");
    let url, valid = http::parse_url(url_text);
    assert(valid);
    var wire: u8[>..] = [];
    http::write_request(wire, "POST", url, req);
    assert(find(wire, "POST /?database=analytics HTTP/1.1\r\n") == 0);
    assert(find(wire, "\r\n\r\nSELECT 1") >= 0);

    var bad_fields:  u8[>..] = [];
    var bad_payload: u8[>..] = [];
    var bad_req = http::ClientRequest { lines: bad_fields, payload: bad_payload };
    Ch::ClickHouseRequest(bad_req, "bad\r\nuser", "", "SELECT 1");
    assert(bad_req.refused == "header");

    var ok_response = http::ClientResponse { status: 200, .. };
    var failed_response = http::ClientResponse { status: 500, .. };
    // The helper reports HTTP status only; ClickHouse may put SQL errors in a 200 body.
    ok_response.body.append("Code: 62. DB::Exception: syntax error");
    assert(Ch::ClickHouseHTTPStatusOk(ok_response));
    assert(!Ch::ClickHouseHTTPStatusOk(failed_response));
    let sql_response_error = Ch::ClickHouseResponseError(ok_response, "ClickHouse test");
    assert(sql_response_error.code == 62 && sql_response_error.call == "ClickHouse test");
    let http_response_error = Ch::ClickHouseResponseError(failed_response, "ClickHouse test");
    assert(http_response_error.code == 500 && http_response_error.call == "ClickHouse test");

    var session = http::session(1000);
    let failed_query, query_error = Ch::ClickHouseQuery(session, false, "bad host", 8123, "analytics", "default", "key", "SELECT 1");
    assert(query_error.call == "url" && query_error.code != 0);
    assert(failed_query.status == 0);
    Ch::ClickHouseClose(session);
    let table_fields = [
        Ch::ClickHouseField { name: "id", type_name: "UInt64" },
        Ch::ClickHouseField { name: "created_at", type_name: "DateTime" },
    ];
    const table_partitions: const u8[:][>..] = ["toYYYYMM(created_at)"];
    const table_orders:     const u8[:][>..] = ["id", "created_at"];
    let table_props = Ch::ClickHouseTableProp {
        fields:        table_fields,
        engine:        "ReplacingMergeTree",
        partitions:    table_partitions,
        orders:        table_orders,
        default_codec: "CODEC(LZ4HC)",
    };
    assert(Ch::ClickHouseCreateTableSQL("events", table_props) ==
        "CREATE TABLE IF NOT EXISTS events (\nid UInt64 CODEC(LZ4HC),\ncreated_at DateTime CODEC(LZ4HC)\n) ENGINE = ReplacingMergeTree()\nPARTITION BY (toYYYYMM(created_at))\nORDER BY (id, created_at)");

    const default_orders: const u8[:][>..] = ["id"];
    let default_table_props = Ch::ClickHouseTableProp {
        fields: table_fields,
        orders: default_orders,
    };
    assert(Ch::ClickHouseUpsertTableSQL("events", default_table_props) ==
        "CREATE TABLE IF NOT EXISTS events (\nid UInt64 CODEC(LZ4HC),\ncreated_at DateTime CODEC(LZ4HC)\n) ENGINE = ReplacingMergeTree()\nORDER BY (id)");

    const view_columns:    const u8[:][>..] = ["toDate(created_at) AS event_date", "count() AS total"];
    const view_partitions: const u8[:][>..] = ["event_date"];
    const view_orders:     const u8[:][>..] = ["event_date"];
    let view_props = Ch::ClickHouseMaterializedViewProp {
        source_table:   "events",
        source_columns: view_columns,
        engine:         "AggregatingMergeTree",
        partitions:     view_partitions,
        orders:         view_orders,
    };
    assert(Ch::ClickHouseMaterializedViewSQL("daily_events", view_props) ==
        "CREATE MATERIALIZED VIEW IF NOT EXISTS daily_events\nENGINE = AggregatingMergeTree()\nPARTITION BY (event_date)\nORDER BY (event_date)\nAS SELECT toDate(created_at) AS event_date, count() AS total\nFROM events");
    const clickhouse_type_names: const u8[:][>..] = [
        "DateTime", "DateTime64", "Decimal", "FixedString", "Float32", "Float64",
        "IPv4", "IPv6", "Int16", "Int32", "Int64", "Int8", "String",
        "UInt16", "UInt32", "UInt64", "UInt8",
    ];
    const clickhouse_type_constants: const u8[:][>..] = [
        "Ch.DateTime", "Ch.DateTime64", "Ch.Decimal", "Ch.FixedString", "Ch.Float32", "Ch.Float64",
        "Ch.IPv4", "Ch.IPv6", "Ch.Int16", "Ch.Int32", "Ch.Int64", "Ch.Int8", "Ch.String",
        "Ch.UInt16", "Ch.UInt32", "Ch.UInt64", "Ch.UInt8",
    ];
    assert(clickhouse_type_names.len == clickhouse_type_constants.len);
    for index in clickhouse_type_names.len {
        assert(Ch::ClickHouseTypeConst(clickhouse_type_names[index]) == clickhouse_type_constants[index]);
    }
    assert(Ch::ClickHouseTypeConst("Date") == "");

    assert(Ch::ClickHouseSchemaColumnsQuery("events") ==
        "SELECT name, type, position FROM system.columns WHERE database = currentDatabase() AND table = 'events' ORDER BY position FORMAT JSON");
    assert(Ch::ClickHouseSQLStringLiteral("a'b\\c") == "'a\\'b\\\\c'");
    const schema_json: const u8[:] = "{\"data\":[{\"name\":\"id\",\"type\":\"UInt64\",\"position\":1},{\"name\":\"old_name\",\"type\":\"String\",\"position\":2}]}";
    let schema_columns, schema_ok = Ch::ClickHouseParseSchemaColumns(schema_json);
    assert(schema_ok && A::StringListLen(schema_columns) == 6);
    assert(A::StringListAt(schema_columns, 0) == "id" && A::StringListAt(schema_columns, 1) == "UInt64" && A::StringListAt(schema_columns, 2) == "1");
    assert(A::StringListAt(schema_columns, 3) == "old_name" && A::StringListAt(schema_columns, 4) == "String" && A::StringListAt(schema_columns, 5) == "2");
    let migration_fields = [
        Ch::ClickHouseField { name: "id", type_name: "UInt64" },
        Ch::ClickHouseField { name: "created_at", type_name: "DateTime" },
        Ch::ClickHouseField { name: "user_id", type_name: "UInt32" },
    ];
    let migration_props = Ch::ClickHouseTableProp {
        fields:        migration_fields,
        engine:        "ReplacingMergeTree",
        default_codec: "CODEC(LZ4HC)",
    };
    let migration_sql = Ch::ClickHouseAlterMissingColumnSQL("events", migration_props, schema_columns);
    assert(A::StringListLen(migration_sql) == 3);
    assert(A::StringListAt(migration_sql, 0) == "ALTER TABLE events RENAME COLUMN old_name TO created_at");
    assert(A::StringListAt(migration_sql, 1) == "ALTER TABLE events MODIFY COLUMN created_at DateTime");
    assert(A::StringListAt(migration_sql, 2) == "ALTER TABLE events ADD COLUMN user_id UInt32 CODEC(LZ4HC)");

    const malformed_schema: const u8[:] = "{\"data\":[{\"name\":\"id\",\"type\":\"UInt64\",\"position\":0}]}";
    let _, malformed_schema_ok = Ch::ClickHouseParseSchemaColumns(malformed_schema);
    assert(!malformed_schema_ok);
    print("Gotro Goose ClickHouse HTTP request tests: ok");
}
