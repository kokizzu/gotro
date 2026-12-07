import http from "github.com/kaitk/goose-http@v0.5.10";
import http.client;
import A from "../../A";

namespace Ch;

const MergeTree:                    u8[:] = "MergeTree";
const ReplacingMergeTree:           u8[:] = "ReplacingMergeTree";
const CodecLz4hc:                   u8[:] = "CODEC(LZ4HC)";
const SummingMergeTree:             u8[:] = "SummingMergeTree";
const AggregatingMergeTree:         u8[:] = "AggregatingMergeTree";
const CollapsingMergeTree:          u8[:] = "CollapsingMergeTree";
const VersionedCollapsingMergeTree: u8[:] = "VersionedCollapsingMergeTree";
const GraphiteMergeTree:            u8[:] = "GraphiteMergeTree";
const TinyLog:                      u8[:] = "TinyLog";
const StripeLog:                    u8[:] = "StripeLog";
const Log:                          u8[:] = "Log";
const ODBC:                         u8[:] = "ODBC";
const JDBC:                         u8[:] = "JDBC";
const MySQL:                        u8[:] = "MySQL";
const MongoDB:                      u8[:] = "MongoDB";
const HDFS:                         u8[:] = "HDFS";
const S3:                           u8[:] = "S3";
const Kafka:                        u8[:] = "Kafka";
const EmbeddedRocksDB:              u8[:] = "EmbeddedRocksDB";
const RabbitMQ:                     u8[:] = "RabbitMQ";
const PostgreSQL:                   u8[:] = "PostgreSQL";
const Distributed:                  u8[:] = "Distributed";
const MaterializedView:             u8[:] = "MaterializedView";
const Dictionary:                   u8[:] = "Dictionary";
const Merge:                        u8[:] = "Merge";
const File:                         u8[:] = "File";
const Null:                         u8[:] = "Null";
const Set:                          u8[:] = "Set";
const Join:                         u8[:] = "Join";
const URL:                          u8[:] = "URL";
const View:                         u8[:] = "View";
const Memory:                       u8[:] = "Memory";
const Buffer:                       u8[:] = "Buffer";

const DateTime:    u8[:] = "DateTime";
const DateTime64:  u8[:] = "DateTime64";
const Decimal:     u8[:] = "Decimal";
const FixedString: u8[:] = "FixedString";
const Float32:     u8[:] = "Float32";
const Float64:     u8[:] = "Float64";
const IPv4:        u8[:] = "IPv4";
const IPv6:        u8[:] = "IPv6";
const Int16:       u8[:] = "Int16";
const Int32:       u8[:] = "Int32";
const Int64:       u8[:] = "Int64";
const Int8:        u8[:] = "Int8";
const String:      u8[:] = "String";
const UInt16:      u8[:] = "UInt16";
const UInt32:      u8[:] = "UInt32";
const UInt64:      u8[:] = "UInt64";
const UInt8:       u8[:] = "UInt8";

struct ClickHouseField {
    name:      const u8[:],
    type_name: const u8[:],
}

const ClickHouseEmptyFields:  ClickHouseField[0] = [];
const ClickHouseEmptyStrings: const u8[:][0]     = [];

struct ClickHouseTableProp {
    const fields: const ClickHouseField[:] = ClickHouseEmptyFields,
    engine: const u8[:] = "",
    const partitions: const u8[:][:] = ClickHouseEmptyStrings,
    const orders:     const u8[:][:] = ClickHouseEmptyStrings,
    default_codec: const u8[:] = "",
}

struct ClickHouseMaterializedViewProp {
    source_table: const u8[:],
    const source_columns: const u8[:][:],
    engine: const u8[:],
    const partitions: const u8[:][:] = ClickHouseEmptyStrings,
    const orders:     const u8[:][:] = ClickHouseEmptyStrings,
}

fn ClickHouseTypeConst(data_type: const u8[:]) -> u8[:] {
    if data_type == DateTime { return "Ch.DateTime"; }
    if data_type == DateTime64 { return "Ch.DateTime64"; }
    if data_type == Decimal { return "Ch.Decimal"; }
    if data_type == FixedString { return "Ch.FixedString"; }
    if data_type == Float32 { return "Ch.Float32"; }
    if data_type == Float64 { return "Ch.Float64"; }
    if data_type == IPv4 { return "Ch.IPv4"; }
    if data_type == IPv6 { return "Ch.IPv6"; }
    if data_type == Int16 { return "Ch.Int16"; }
    if data_type == Int32 { return "Ch.Int32"; }
    if data_type == Int64 { return "Ch.Int64"; }
    if data_type == Int8 { return "Ch.Int8"; }
    if data_type == String { return "Ch.String"; }
    if data_type == UInt16 { return "Ch.UInt16"; }
    if data_type == UInt32 { return "Ch.UInt32"; }
    if data_type == UInt64 { return "Ch.UInt64"; }
    if data_type == UInt8 { return "Ch.UInt8"; }
    return "";
}

// ClickHouseCreateTableSQL mirrors the Go adapter's trusted schema-string
// builder. Names, types, engine, codecs, partitions, and order expressions are
// configuration and must not contain untrusted input.
fn ClickHouseCreateTableSQL(table_name: const u8[:], props: ClickHouseTableProp) -> u8[>..] {
    var query: u8[>..] = [];
    query.append("CREATE TABLE IF NOT EXISTS ");
    query.append(table_name);
    query.append(" (\n");
    for index in props.fields.len {
        let field = props.fields[index];
        query.append(field.name);
        query.push(' ');
        query.append(field.type_name);
        query.push(' ');
        query.append(props.default_codec);
        if index < props.fields.len - 1 { query.push(','); }
        query.push('\n');
    }
    query.append(") ENGINE = ");
    query.append(props.engine);
    query.append("()");
    if props.partitions.len > 0 {
        query.append("\nPARTITION BY (");
        query.append(A::StrJoin(props.partitions, ", "));
        query.push(')');
    }
    query.append("\nORDER BY (");
    query.append(A::StrJoin(props.orders, ", "));
    query.push(')');
    return query;
}

// ClickHouseUpsertTableSQL applies the same ReplacingMergeTree and LZ4HC
// defaults as the Go adapter before building the CREATE TABLE statement.
fn ClickHouseUpsertTableSQL(table_name: const u8[:], props: ClickHouseTableProp) -> u8[>..] {
    if props.engine.len == 0 { props.engine = ReplacingMergeTree; }
    if props.default_codec.len == 0 { props.default_codec = CodecLz4hc; }
    return ClickHouseCreateTableSQL(table_name, props);
}

fn ClickHouseMaterializedViewSQL(view_name: const u8[:], props: ClickHouseMaterializedViewProp) -> u8[>..] {
    var query: u8[>..] = [];
    query.append("CREATE MATERIALIZED VIEW IF NOT EXISTS ");
    query.append(view_name);
    query.append("\nENGINE = ");
    query.append(props.engine);
    query.append("()");
    if props.partitions.len > 0 {
        query.append("\nPARTITION BY (");
        query.append(A::StrJoin(props.partitions, ", "));
        query.push(')');
    }
    query.append("\nORDER BY (");
    query.append(A::StrJoin(props.orders, ", "));
    query.append(")\nAS SELECT ");
    query.append(A::StrJoin(props.source_columns, ", "));
    query.append("\nFROM ");
    query.append(props.source_table);
    return query;
}

fn query_unreserved(byte: u8) -> bool {
    return (byte >= 'A' && byte <= 'Z') || (byte >= 'a' && byte <= 'z')
        || (byte >= '0' && byte <= '9') || byte == '-' || byte == '_' || byte == '.' || byte == '~';
}

fn append_query_value(output: u8[>..]&, value: const u8[:]) {
    let hex = "0123456789ABCDEF";
    for byte in value {
        if query_unreserved(byte) { output.push(byte); }
        else if byte == ' ' { output.push('+'); }
        else {
            output.push('%');
            output.push(hex[(byte >> 4) as! i64]);
            output.push(hex[(byte & 0x0F) as! i64]);
        }
    }
}

// ClickHouseURL builds the HTTP interface URL. Bare IPv6 literals are bracketed
// and the database name is escaped as a URL query value like the Go HTTP driver.
fn ClickHouseURL(secure: bool, host: const u8[:], port: i64, database: const u8[:]) -> u8[>..] {
    var url: u8[>..] = [];
    url.append(if secure { "https://" } else { "http://" });
    let needs_brackets = find(host, ":") >= 0 && (host.len == 0 || host[0] != '[');
    if needs_brackets { url.push('['); }
    url.append(host);
    if needs_brackets { url.push(']'); }
    url.push(':');
    format_int(url, port);
    if database.len > 0 {
        url.append("/?database=");
        append_query_value(url, database);
    } else {
        url.push('/');
    }
    return url;
}

// ClickHouseRequest adds the HTTP database/auth headers and SQL body. Header
// validation is delegated to goose-http so control bytes in credentials fail.
fn ClickHouseRequest(req: http::ClientRequest&, user: const u8[:], password: const u8[:], query: const u8[:]) {
    if user.len > 0 { http::header(req, "X-ClickHouse-User", user); }
    if password.len > 0 { http::header(req, "X-ClickHouse-Key", password); }
    http::body(req, "text/plain", query);
}

// ClickHouseQuery sends one SQL statement over the ClickHouse HTTP interface.
// It returns the raw response body and status; callers own and reuse session.
fn ClickHouseQuery(session: http::Session&, secure: bool, host: const u8[:], port: i64, database: const u8[:], user: const u8[:], password: const u8[:], query: const u8[:]) -> http::ClientResponse, http::Error {
    let url = ClickHouseURL(secure, host, port, database);
    return http::post(session, url) { req =>
        ClickHouseRequest(req, user, password, query);
    };
}

// ClickHouseHTTPStatusOk checks only the HTTP status. Some server-side SQL
// errors can still arrive in a 200 response body, which callers must inspect.
fn ClickHouseHTTPStatusOk(response: const http::ClientResponse&) -> bool {
    return response.status >= 200 && response.status < 300;
}

// ClickHouseClose releases the persistent HTTP connection and TLS context.
fn ClickHouseClose(session: http::Session&) {
    http::free(session);
}
