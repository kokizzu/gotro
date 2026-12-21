import http from "github.com/kaitk/goose-http@v0.5.10";
import http.client;
import A from "../../A";
import S from "../../S";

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

struct ClickHouseTableMigration {
    name:  const u8[:],
    props: ClickHouseTableProp,
}

fn ClickHouseSQLStringLiteral(value: const u8[:]) -> u8[>..] {
    var output: u8[>..] = [];
    output.push('\'');
    for byte in value {
        if byte == 92 { output.append("\\\\"); }
        else if byte == 39 { output.append("\\'"); }
        else if byte == 9 { output.append("\\t"); }
        else if byte == 10 { output.append("\\n"); }
        else if byte == 13 { output.append("\\r"); }
        else { output.push(byte); }
    }
    output.push('\'');
    return output;
}

fn ClickHouseSchemaColumnsQuery(table_name: const u8[:]) -> u8[>..] {
    var query: u8[>..] = [];
    query.append("SELECT name, type, position FROM system.columns WHERE database = currentDatabase() AND table = ");
    query.append(ClickHouseSQLStringLiteral(table_name));
    query.append(" ORDER BY position FORMAT JSON");
    return query;
}

fn ClickHouseParseSchemaColumns(json_text: const u8[:]) -> A::StringList, bool {
    var schema = A::NewStringList();
    var tree = S::JsonTree { .. };
    if !S::JsonParseTree(tree, json_text) { return schema, false; }
    let root = S::JsonTreeRoot(tree);
    if S::JsonTreeKind(root) != S::JSON_KIND_OBJECT { return schema, false; }
    let data = S::JsonTreeMember(root, "data");
    let count = S::JsonTreeCount(data);
    if S::JsonTreeKind(data) != S::JSON_KIND_ARRAY || count < 0 { return schema, false; }
    for index in count {
        let row = S::JsonTreeElement(data, index);
        let name, name_ok = S::JsonTreeAsString(S::JsonTreeMember(row, "name"));
        let type_name, type_ok = S::JsonTreeAsString(S::JsonTreeMember(row, "type"));
        let position, position_ok = S::JsonTreeAsInt(S::JsonTreeMember(row, "position"));
        if S::JsonTreeKind(row) != S::JSON_KIND_OBJECT || !name_ok || !type_ok || !position_ok || name.len == 0 || type_name.len == 0 || position < 1 {
            return A::NewStringList(), false;
        }
        A::StringListPush(schema, name);
        A::StringListPush(schema, type_name);
        var position_text: u8[>..] = [];
        format(position_text, position);
        A::StringListPush(schema, position_text);
    }
    return schema, true;
}

// ClickHouseAlterMissingColumnSQL mirrors the Go adapter's ordinal migration:
// rename and type-correct existing positions, then append missing columns.
fn ClickHouseAlterMissingColumnSQL(
    table_name: const u8[:], props: ClickHouseTableProp, existing: A::StringList&,
) -> A::StringList {
    var statements = A::NewStringList();
    var position = 0;
    let column_count = A::StringListLen(existing) / 3;
    for column_index in column_count {
        let record = column_index * 3;
        let column_name = A::StringListAt(existing, record);
        let column_type = A::StringListAt(existing, record + 1);
        let position_text = A::StringListAt(existing, record + 2);
        let parsed_position, position_ok = parse_int(position_text);
        if !position_ok { continue; }
        position = parsed_position;
        if position < 1 { continue; }
        let field_index = position - 1;
        if field_index >= props.fields.len { continue; }
        let field = props.fields[field_index];
        if column_name != field.name {
            var rename: u8[>..] = [];
            rename.append("ALTER TABLE ");
            rename.append(table_name);
            rename.append(" RENAME COLUMN ");
            rename.append(column_name);
            rename.append(" TO ");
            rename.append(field.name);
            A::StringListPush(statements, rename);
        }
        if column_type != field.type_name {
            var modify: u8[>..] = [];
            modify.append("ALTER TABLE ");
            modify.append(table_name);
            modify.append(" MODIFY COLUMN ");
            modify.append(field.name);
            modify.push(' ');
            modify.append(field.type_name);
            A::StringListPush(statements, modify);
        }
    }
    for index in position..props.fields.len {
        let field = props.fields[index];
        var add: u8[>..] = [];
        add.append("ALTER TABLE ");
        add.append(table_name);
        add.append(" ADD COLUMN ");
        add.append(field.name);
        add.push(' ');
        add.append(field.type_name);
        add.push(' ');
        if props.default_codec.len == 0 { add.append(CodecLz4hc); }
        else { add.append(props.default_codec); }
        A::StringListPush(statements, add);
    }
    return statements;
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

fn clickhouse_error(call: const u8[:], code: i64) -> http::Error {
    return http::Error { call: call, code: code };
}

fn clickhouse_no_error() -> http::Error {
    return http::Error { call: "", code: 0 };
}

// ClickHouseResponseError checks both the HTTP status and ClickHouse's
// exception text, which may arrive in an otherwise successful HTTP response.
fn ClickHouseResponseError(response: const http::ClientResponse&, call: const u8[:]) -> http::Error {
    if !ClickHouseHTTPStatusOk(response) {
        return clickhouse_error(call, if response.status == 0 { 22 } else { response.status });
    }
    let body = trim(response.body);
    if find(body, "Code:") == 0 {
        let detail = trim(body[5..]);
        let separator = find(detail, ".");
        let code_text = if separator > 0 { detail[..separator] } else { detail };
        let server_code, code_ok = parse_int(code_text);
        return clickhouse_error(call, if code_ok && server_code != 0 { server_code } else { 1 });
    }
    return clickhouse_no_error();
}

fn clickhouse_query_checked(
    session:  http::Session&, secure: bool, host: const u8[:], port: i64,
    database: const u8[:], user: const u8[:], password: const u8[:],
    query:    const u8[:], call: const u8[:],
) -> http::Error {
    let response, transport_error = ClickHouseQuery(session, secure, host, port, database, user, password, query);
    if transport_error.code != 0 { return transport_error; }
    return ClickHouseResponseError(response, call);
}

fn clickhouse_schema_columns(
    session:    http::Session&, secure: bool, host: const u8[:], port: i64,
    database:   const u8[:], user: const u8[:], password: const u8[:],
    table_name: const u8[:],
) -> A::StringList, http::Error {
    let response, transport_error = ClickHouseQuery(
        session, secure, host, port, database, user, password, ClickHouseSchemaColumnsQuery(table_name),
    );
    if transport_error.code != 0 { return A::NewStringList(), transport_error; }
    let response_error = ClickHouseResponseError(response, "ClickHouse schema query");
    if response_error.code != 0 { return A::NewStringList(), response_error; }
    let columns, parsed = ClickHouseParseSchemaColumns(response.body);
    if !parsed { return A::NewStringList(), clickhouse_error("ClickHouse schema JSON", 1); }
    return columns, clickhouse_no_error();
}

// ClickHouseCreateTable executes only the create-table statement, matching the
// Go adapter's CreateTable operation without applying schema migrations.
fn ClickHouseCreateTable(
    session:    http::Session&, secure: bool, host: const u8[:], port: i64,
    database:   const u8[:], user: const u8[:], password: const u8[:],
    table_name: const u8[:], props: ClickHouseTableProp,
) -> http::Error {
    return clickhouse_query_checked(
        session, secure, host, port, database, user, password,
        ClickHouseCreateTableSQL(table_name, props), "ClickHouse CREATE TABLE",
    );
}

fn ClickHouseUpsertTable(
    session:    http::Session&, secure: bool, host: const u8[:], port: i64,
    database:   const u8[:], user: const u8[:], password: const u8[:],
    table_name: const u8[:], props: ClickHouseTableProp,
) -> http::Error {
    let create_error = clickhouse_query_checked(
        session, secure, host, port, database, user, password,
        ClickHouseUpsertTableSQL(table_name, props), "ClickHouse CREATE TABLE",
    );
    if create_error.code != 0 { return create_error; }
    let columns, schema_error = clickhouse_schema_columns(
        session, secure, host, port, database, user, password, table_name,
    );
    if schema_error.code != 0 { return schema_error; }
    let statements = ClickHouseAlterMissingColumnSQL(table_name, props, columns);
    var first_error = clickhouse_no_error();
    for index in A::StringListLen(statements) {
        let statement_error = clickhouse_query_checked(
            session, secure, host, port, database, user, password,
            A::StringListAt(statements, index), "ClickHouse ALTER TABLE",
        );
        if first_error.code == 0 && statement_error.code != 0 { first_error = statement_error; }
    }
    return first_error;
}

fn ClickHouseMigrateTables(
    session:  http::Session&, secure: bool, host: const u8[:], port: i64,
    database: const u8[:], user: const u8[:], password: const u8[:],
    tables:   const ClickHouseTableMigration[:],
) -> http::Error {
    var first_error = clickhouse_no_error();
    for table in tables {
        let migration_error = ClickHouseUpsertTable(
            session, secure, host, port, database, user, password, table.name, table.props,
        );
        if first_error.code == 0 && migration_error.code != 0 { first_error = migration_error; }
    }
    return first_error;
}

fn ClickHouseCheckTable(
    session:    http::Session&, secure: bool, host: const u8[:], port: i64,
    database:   const u8[:], user: const u8[:], password: const u8[:],
    table_name: const u8[:], props: ClickHouseTableProp,
) -> http::Error {
    let columns, schema_error = clickhouse_schema_columns(
        session, secure, host, port, database, user, password, table_name,
    );
    if schema_error.code != 0 { return schema_error; }
    let column_count = A::StringListLen(columns) / 3;
    for field in props.fields {
        var found = false;
        for index in column_count {
            let record = index * 3;
            if A::StringListAt(columns, record) == field.name {
                found = true;
                if A::StringListAt(columns, record + 1) != field.type_name {
                    return clickhouse_error("ClickHouse column type mismatch", 1);
                }
                break;
            }
        }
        if !found { return clickhouse_error("ClickHouse column missing", 1); }
    }
    return clickhouse_no_error();
}

fn ClickHouseCheckTables(
    session:  http::Session&, secure: bool, host: const u8[:], port: i64,
    database: const u8[:], user: const u8[:], password: const u8[:],
    tables:   const ClickHouseTableMigration[:],
) -> http::Error {
    for table in tables {
        let check_error = ClickHouseCheckTable(
            session, secure, host, port, database, user, password, table.name, table.props,
        );
        if check_error.code != 0 { return check_error; }
    }
    return clickhouse_no_error();
}

fn ClickHouseCreateMaterializedView(
    session:   http::Session&, secure: bool, host: const u8[:], port: i64,
    database:  const u8[:], user: const u8[:], password: const u8[:],
    view_name: const u8[:], props: ClickHouseMaterializedViewProp,
) -> http::Error {
    return clickhouse_query_checked(
        session, secure, host, port, database, user, password,
        ClickHouseMaterializedViewSQL(view_name, props), "ClickHouse CREATE MATERIALIZED VIEW",
    );
}

// ClickHouseClose releases the persistent HTTP connection and TLS context.
fn ClickHouseClose(session: http::Session&) {
    http::free(session);
}

const ClickHouseHTTPPoolJobTag:        i32 = 1;
const ClickHouseHTTPPoolTransportTag:  i32 = -1;
const ClickHouseHTTPPoolTooLongTag:    i32 = -2;
const ClickHouseHTTPPoolMaxQueryBytes: i64 = 8192;
const ClickHouseHTTPPoolMaxReplyBytes: i64 = 1048576;

struct ClickHouseHTTPPoolConfig {
    secure:       bool    = false,
    host:         u8[256] = [0; 256],
    host_len:     i64     = 0,
    port:         i64     = 0,
    database:     u8[128] = [0; 128],
    database_len: i64     = 0,
    user:         u8[128] = [0; 128],
    user_len:     i64     = 0,
    password:     u8[256] = [0; 256],
    password_len: i64     = 0,
    timeout_ms:   i64     = 30000,
}

struct ClickHouseHTTPPoolJob {
    reply:     http::MailAddress,
    query_len: i64      = 0,
    query:     u8[8192] = [0; 8192],
}

struct ClickHouseHTTPPoolTicket {
    pending: bool = false,
}

struct ClickHouseHTTPPoolResponse {
    complete: bool        = false,
    status:   i32         = 0,
    body:     const u8[:] = "",
    error:    http::Error = http::Error { .. },
}

thread_fn clickhouse_http_pool_worker(box: http::Box, config: ClickHouseHTTPPoolConfig) {
    var session = http::session(config.timeout_ms);
    session.max_body = ClickHouseHTTPPoolMaxReplyBytes;
    http::lane(box) { tag, bytes =>
        if tag == ClickHouseHTTPPoolJobTag {
            var job = ClickHouseHTTPPoolJob { .. };
            if http::mail_value(bytes, job) && job.query_len > 0
                && job.query_len <= ClickHouseHTTPPoolMaxQueryBytes {
                let response, err = ClickHouseQuery(
                    session, config.secure, config.host[..config.host_len], config.port,
                    config.database[..config.database_len], config.user[..config.user_len],
                    config.password[..config.password_len], job.query[..job.query_len],
                );
                if err.code != 0 {
                    var detail: u8[>..] = [];
                    format(detail, err.code, " ", err.call);
                    http::mail_send(job.reply, ClickHouseHTTPPoolTransportTag, detail);
                    // Never replay an arbitrary query after a failed request:
                    // writes may have reached ClickHouse. Drop the broken
                    // connection so the next queued request reconnects cleanly.
                    http::free(session);
                    session = http::session(config.timeout_ms);
                    session.max_body = ClickHouseHTTPPoolMaxReplyBytes;
                } else {
                    let sent = http::mail_send(job.reply, response.status as! i32, response.body);
                    if sent == http::TOO_LONG {
                        http::mail_send(
                            job.reply, ClickHouseHTTPPoolTooLongTag,
                            "ClickHouse pooled response exceeds destination mail_size",
                        );
                    }
                }
            }
        }
    };
    http::free(session);
}

// ClickHouseHTTPPoolOpen starts independent HTTP sessions on bounded lane
// threads. Each lane thread owns and reuses its own session; stop the pool only
// after http::run returns. Configure each server worker's mail_size to at least
// ClickHouseHTTPPoolMaxReplyBytes and enable mail_slots/max_waiting.
fn ClickHouseHTTPPoolOpen(
    secure: bool, host: const u8[:], port: i64, database: const u8[:],
    user:   const u8[:], password: const u8[:], threads: i64, slots: i64, timeout_ms: i64,
) -> http::Lane, bool {
    if host.len == 0 || host.len > 255 || port <= 0 || port > 65535
        || database.len > 127 || user.len > 127 || password.len > 255
        || threads < 1 || threads > 64 || slots < 2 || slots > 256
        || (slots & (slots - 1)) != 0 || timeout_ms <= 0 {
        return http::Lane { .. }, false;
    }
    var config = ClickHouseHTTPPoolConfig { secure: secure, port: port, timeout_ms: timeout_ms, .. };
    config.host_len = host.len;
    config.database_len = database.len;
    config.user_len = user.len;
    config.password_len = password.len;
    for index in host.len { config.host[index] = host[index]; }
    for index in database.len { config.database[index] = database[index]; }
    for index in user.len { config.user[index] = user[index]; }
    for index in password.len { config.password[index] = password[index]; }
    let lane = http::lane_open(http::LaneConfig {
        threads: threads as i32,
        slots:   slots as i32,
        size:    16384,
        ..
    }, config, clickhouse_http_pool_worker);
    return lane, true;
}

fn ClickHouseHTTPPoolClose(pool: http::Lane) {
    http::lane_stop(pool);
}

// Call once at REQUEST and again for each subsequent event in the same
// connection state. On WAKE, body is the raw ClickHouse HTTP response. A
// completed response is borrowed from ev.data and must be consumed in-handler.
fn ClickHouseHTTPPoolQuery(
    pool:   http::Lane, ev: http::Event, out: http::Reply,
    ticket: ClickHouseHTTPPoolTicket&, query: const u8[:], wait_ms: i64,
) -> ClickHouseHTTPPoolResponse {
    if ev.kind == http::REQUEST {
        if ticket.pending || query.len == 0 || query.len > ClickHouseHTTPPoolMaxQueryBytes
            || wait_ms <= 0 || wait_ms > 2147483647 {
            return ClickHouseHTTPPoolResponse {
                error: http::Error { call: "ClickHouse HTTP pool query size/state", code: 413 }, ..
            };
        }
        let reply = http::later(out, wait_ms as i32);
        var job = ClickHouseHTTPPoolJob { reply: reply, query_len: query.len, .. };
        for index in query.len { job.query[index] = query[index]; }
        let sent = http::lane_send_value(pool, ClickHouseHTTPPoolJobTag, job);
        if sent != http::SENT {
            return ClickHouseHTTPPoolResponse {
                error: http::Error { call: "ClickHouse HTTP pool busy", code: 503 }, ..
            };
        }
        ticket.pending = true;
        return ClickHouseHTTPPoolResponse { .. };
    }
    if !ticket.pending { return ClickHouseHTTPPoolResponse { .. }; }
    if ev.kind == http::WAKE {
        ticket.pending = false;
        if ev.tag == ClickHouseHTTPPoolTransportTag {
            return ClickHouseHTTPPoolResponse {
                body:  ev.data,
                error: http::Error { call: "ClickHouse HTTP pool transport", code: 502 }, ..
            };
        }
        if ev.tag == ClickHouseHTTPPoolTooLongTag {
            return ClickHouseHTTPPoolResponse {
                body:  ev.data,
                error: http::Error { call: "ClickHouse HTTP pool response too large", code: 413 }, ..
            };
        }
        return ClickHouseHTTPPoolResponse { complete: true, status: ev.tag, body: ev.data, .. };
    }
    if ev.kind == http::TIMEOUT {
        ticket.pending = false;
        return ClickHouseHTTPPoolResponse {
            error: http::Error {
                call: if ev.tag == http::NO_ROOM { "ClickHouse HTTP pool waiting limit" } else { "ClickHouse HTTP pool timeout" },
                code: if ev.tag == http::NO_ROOM { 503 } else { 504 },
            }, ..
        };
    }
    if ev.kind == http::CLOSED {
        ticket.pending = false;
        return ClickHouseHTTPPoolResponse {
            error: http::Error { call: "ClickHouse HTTP pool client closed", code: 499 }, ..
        };
    }
    return ClickHouseHTTPPoolResponse { .. };
}

fn ClickHouseHTTPPoolResponseError(response: ClickHouseHTTPPoolResponse) -> http::Error {
    if response.error.code != 0 { return response.error; }
    if !response.complete { return http::Error { call: "ClickHouse HTTP pool response pending", code: 1 }; }
    if response.status < 200 || response.status >= 300 {
        return http::Error { call: "ClickHouse HTTP pool status", code: response.status };
    }
    let body = trim(response.body);
    if find(body, "Code:") == 0 {
        let detail = trim(body[5..]);
        let separator = find(detail, ".");
        let code_text = if separator > 0 { detail[..separator] } else { detail };
        let server_code, code_ok = parse_int(code_text);
        return http::Error { call: "ClickHouse HTTP pool SQL", code: if code_ok && server_code != 0 { server_code } else { 1 } };
    }
    return http::Error { .. };
}
