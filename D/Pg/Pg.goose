import std;
import dictionary;
import A from "../../A";
import Dummy from "../Dummy";
import F from "../../F";
import L from "../../L";
import M from "../../M";
import RamCache from "../RamCache";
import S from "../../S";
import T from "../../T";
import X from "../../X";
import PgTls from "./PgTls";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";
import S from "../../S";

namespace Pg;

// These mirror PostgreSQL.go's default SQL-literal aliases in Go.
fn Z(value: u8[:]) -> u8[>..] { return S::Z(value); }
fn ZZ(value: u8[:]) -> u8[>..] { return S::ZZ(value); }
fn ZJ(value: u8[:]) -> u8[>..] { return S::ZJJ(value); }
fn ZI(value: i64) -> u8[>..] { return S::ZI(value); }
fn ZLIKE(value: u8[:]) -> u8[>..] { return S::ZLIKE(value); }
fn ZJLIKE(value: u8[:]) -> u8[>..] { return S::ZJLIKE(value); }
fn ZS(value: u8[:]) -> u8[>..] { return S::ZS(value); }

// GenInsert builds a PostgreSQL INSERT statement and returns values in the
// same order as its placeholders. Keys are sorted for deterministic output.
fn GenInsert<V>(table: const u8[:], values: dictionary<const u8[:], V>&) -> u8[>..], V[>..] {
    let keys = M::SortedKeys(values);
    var query:  u8[>..] = [];
    var params: V[>..]  = [];
    query.append("INSERT INTO ");
    query.append(table);
    query.append("( ");
    for index in keys.len {
        if index > 0 { query.append(", "); }
        query.append(keys[index]);
        let value, found = M::TryGet(values, keys[index]);
        assert(found);
        params.push(value);
    }
    query.append(" ) VALUES ( ");
    for index in keys.len {
        if index > 0 { query.append(", "); }
        query.push('$');
        format_int(query, index + 1);
    }
    query.append(" ) RETURNING id");
    return query, params;
}

fn gen_update_where<V>(
    table:        const u8[:],
    where_clause: const u8[:],
    keys:         const u8[:][:],
    values:       dictionary<const u8[:], V>&,
) -> u8[>..], V[>..] {
    var query:  u8[>..] = [];
    var params: V[>..]  = [];
    query.append("UPDATE ");
    query.append(table);
    query.append(" SET ");
    for index in keys.len {
        if index > 0 { query.append(", "); }
        query.append(keys[index]);
        query.append(" = $");
        format_int(query, index + 1);
        let value, found = M::TryGet(values, keys[index]);
        assert(found);
        params.push(value);
    }
    query.append(" WHERE ");
    query.append(where_clause);
    return query, params;
}

// GenUpdateWhere builds a parameterized UPDATE for any homogeneous Goose
// dictionary value type. Table, column, and where text are SQL fragments and
// must come from trusted application code.
fn GenUpdateWhere<V>(
    table:        const u8[:],
    where_clause: const u8[:],
    values:       dictionary<const u8[:], V>&,
) -> u8[>..], V[>..] {
    let keys = M::SortedKeys(values);
    return gen_update_where(table, where_clause, keys, values);
}

// GenUpdateWhereStrings preserves Go's special behavior of omitting an empty
// unique_id field. Goose dictionaries have one static value type, so this
// rule is explicit in the string-valued variant.
fn GenUpdateWhereStrings(
    table:        const u8[:],
    where_clause: const u8[:],
    values:       dictionary<const u8[:], const u8[:]>&,
) -> u8[>..], const u8[:][>..] {
    let sorted_keys = M::SortedKeys(values);
    var keys: const u8[:][>..] = [];
    for key in sorted_keys {
        let value, found = M::TryGet(values, key);
        assert(found);
        if key == "unique_id" && value.len == 0 { continue; }
        keys.push(key);
    }
    return gen_update_where(table, where_clause, keys, values);
}

fn GenUpdateId<V>(
    table:  const u8[:],
    id:     i64,
    values: dictionary<const u8[:], V>&,
) -> u8[>..], V[>..] {
    var where_clause: u8[>..] = [];
    where_clause.append("id = ");
    format_int(where_clause, id);
    return GenUpdateWhere(table, where_clause, values);
}

fn GenUpdateIdStrings(
    table:  const u8[:],
    id:     i64,
    values: dictionary<const u8[:], const u8[:]>&,
) -> u8[>..], const u8[:][>..] {
    var where_clause: u8[>..] = [];
    where_clause.append("id = ");
    format_int(where_clause, id);
    return GenUpdateWhereStrings(table, where_clause, values);
}

// Adapter is one blocking PostgreSQL connection. Keep it caller-owned so
// callers can choose connection lifetime and error boundaries explicitly.
root struct Adapter {
    db:            pg::Db<Transport> = pg::Db { t: Transport { .. }, .. },
    connected:     bool              = false,
    debug_enabled: bool              = false,
}

// SetDebug enables query-duration logging for this caller-owned adapter.
// It matches the default 100 ms threshold used by Go's Pg.DEBUG/QAll path
// without introducing process-wide mutable state.
fn SetDebug(adapter: Adapter&, enabled: bool) {
    adapter.debug_enabled = enabled;
}

fn DebugEnabled(adapter: const Adapter&) -> bool {
    return adapter.debug_enabled;
}

// Base mirrors Go's PostgreSQL Base record with explicit Goose ownership and
// validity fields. Nullable timestamps are stored as Unix microseconds.
root struct Base {
    Id:                   i64     = 0,
    Table:                u8[>..] = [],
    UniqueId:             u8[>..] = [],
    UniqueIdValid:        bool    = false,
    CreatedAtUnixMicros:  i64     = 0,
    CreatedAtValid:       bool    = false,
    UpdatedAtUnixMicros:  i64     = 0,
    UpdatedAtValid:       bool    = false,
    DeletedAtUnixMicros:  i64     = 0,
    DeletedAtValid:       bool    = false,
    RestoredAtUnixMicros: i64     = 0,
    RestoredAtValid:      bool    = false,
    ModifiedAtUnixMicros: i64     = 0,
    ModifiedAtValid:      bool    = false,
    CreatedBy:            i64     = 0,
    CreatedByValid:       bool    = false,
    UpdatedBy:            i64     = 0,
    UpdatedByValid:       bool    = false,
    DeletedBy:            i64     = 0,
    DeletedByValid:       bool    = false,
    RestoredBy:           i64     = 0,
    RestoredByValid:      bool    = false,
    IsDeleted:            bool    = false,
    DataJson:             u8[>..] = [],
    XData:                X::Any,
}

struct Transport {
    socket:      http::Socket,
    timeout_ms:  i64         = -1,
    tls_active:  bool        = false,
    tls_pending: u8[..65536] = [],
    tls_host:    u8[..255]   = [],
    tls_ca_path: u8[..1024]  = [],
    last_error:  u8[..1024]  = [],
    tls_conn:    PgTls::Conn = PgTls::Conn { .. },
}

// parse_connection_url removes sslmode before handing the URL to
// goose-postgres, which currently rejects TLS modes itself. sslrootcert is
// retained for the adapter and decoded as a URL path.
fn parse_connection_url(url: const u8[:]) -> u8[>..], bool, bool, bool, u8[>..], bool {
    let query_start = find(url, "?");
    let base_end = if query_start < 0 { url.len } else { query_start };
    let base = url[..base_end];
    let query = if query_start < 0 { url[..0] } else { url[query_start + 1..] };
    var ssl_mode:   u8[..32] = [];
    var ca_path:    u8[>..]  = [];
    var kept_query: u8[>..]  = [];
    var url_valid = true;
    each_split(query, '&') {
        if starts_with(it, "sslmode=") {
            ssl_mode.clear();
            if it.len - 8 > 32 { url_valid = false; }
            else { ssl_mode.append(it[8..]); }
        } else {
            if kept_query.len > 0 { kept_query.push('&'); }
            kept_query.append(it);
            if starts_with(it, "sslrootcert=") {
                ca_path.clear();
                if !pg::decode_into(ca_path, it[12..], 1024) { url_valid = false; }
            }
        }
    };

    var tls_required = false;
    var tls_prefer = false;
    var tls_allow = false;
    if ssl_mode == "" || ssl_mode == "disable" {
        tls_required = false;
    } else if ssl_mode == "allow" {
        tls_allow = true;
    } else if ssl_mode == "prefer" {
        tls_prefer = true;
    } else if ssl_mode == "require" || ssl_mode == "verify-ca" || ssl_mode == "verify-full" {
        tls_required = true;
    } else {
        url_valid = false;
    }

    var connect_url: u8[>..] = [];
    connect_url.append(base);
    if kept_query.len > 0 {
        connect_url.push('?');
        connect_url.append(kept_query);
    }
    return connect_url, tls_required && url_valid, tls_prefer && url_valid, tls_allow && url_valid, ca_path, url_valid;
}

// Connect opens a postgres:// URL and returns SQLSTATE errors from the driver.
// TLS modes use system roots unless sslrootcert names a PEM CA file. The client
// offers TLS 1.3 and TLS 1.2, and hostname verification remains enabled.
// sslmode=prefer falls back only
// when the server explicitly answers N to SSLRequest, never after a TLS error.
fn Connect(adapter: Adapter&, url: const u8[:], timeout_ms: i64) -> pg::Error[] {
    if adapter.connected { Close(adapter); }
    let connect_url, tls_required, tls_prefer, tls_allow, ca_path, url_ok = parse_connection_url(url);
    if tls_allow && url_ok {
        // libpq's allow mode tries plaintext first, then retries TLS if the
        // plaintext startup fails. Each attempt gets a fresh connection.
        let plain_errors = connect_parsed_url(adapter, connect_url, timeout_ms, false, false, ca_path, url_ok);
        if plain_errors.len == 0 { return plain_errors; }
        return connect_parsed_url(adapter, connect_url, timeout_ms, true, false, ca_path, url_ok);
    }
    return connect_parsed_url(adapter, connect_url, timeout_ms, tls_required, tls_prefer, ca_path, url_ok);
}

fn connect_parsed_url(
    adapter:      Adapter&, connect_url: const u8[:], timeout_ms: i64,
    tls_required: bool, tls_prefer: bool, ca_path: const u8[:], url_ok: bool,
) -> pg::Error[] {
    let errors = pg::run() {
        guard url_ok else { pg::fail(pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, "invalid PostgreSQL URL or sslmode"); }
        let config, valid = pg::parse_url(connect_url);
        guard valid else { pg::fail(pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, "invalid PostgreSQL URL"); }
        let socket, connect_error = http::connect(config.host, config.port, timeout_ms);
        guard connect_error.code == 0 else {
            pg::fail(pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, str("PostgreSQL socket: ", connect_error.call));
        }
        adapter.db.t = Transport { socket: socket, timeout_ms: timeout_ms };
        adapter.connected = true;
        if tls_required || tls_prefer {
            let tls_started, tls_refused = postgres_tls_start(adapter.db.t, config.host, ca_path);
            if !tls_started {
                if tls_prefer && tls_refused {
                    adapter.db.t.last_error.clear();
                } else {
                    pg::fail(pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, adapter.db.t.last_error);
                }
            }
        }
        pg::connect(adapter.db, config);
    };
    if errors.len > 0 { Close(adapter); }
    return errors;
}

fn Close(adapter: Adapter&) {
    if adapter.connected {
        pg::close(adapter.db);
        adapter.connected = false;
    }
}

fn InTransaction(adapter: const Adapter&) -> bool {
    return pg::in_transaction(adapter.db);
}

fn Begin(adapter: Adapter&) -> pg::Error[] {
    let _, errors = Exec(adapter, "BEGIN");
    return errors;
}

fn Commit(adapter: Adapter&) -> pg::Error[] {
    let _, errors = Exec(adapter, "COMMIT");
    return errors;
}

fn Rollback(adapter: Adapter&) -> pg::Error[] {
    let _, errors = Exec(adapter, "ROLLBACK");
    return errors;
}

// DoTransaction runs work inside a PostgreSQL transaction, commits when the
// callback returns no errors, and rolls back when it returns any errors. A
// failed begin is returned without invoking the callback. Commit failures are
// returned after a best-effort rollback. Goose reports errors explicitly; it
// does not recover panics or log a callback-provided string like Go's helper.
fn DoTransaction<Work: fn(Adapter&) -> pg::Error[]>(adapter: Adapter&) -> pg::Error[] {
    let begin_errors = Begin(adapter);
    if begin_errors.len > 0 { return begin_errors; }

    let work_errors = Work(adapter);
    if work_errors.len > 0 {
        let _ = Rollback(adapter);
        return work_errors;
    }

    let commit_errors = Commit(adapter);
    if commit_errors.len > 0 {
        let _ = Rollback(adapter);
        return commit_errors;
    }
    return [];
}

// InitTriggerSQL returns Gotro's PostgreSQL audit timestamp trigger function.
fn InitTriggerSQL() -> u8[>..] {
    let lines = [
        "CREATE OR REPLACE FUNCTION timestamp_changer() RETURNS trigger AS $$",
        "DECLARE",
        "    changed BOOLEAN := FALSE;",
        "    log_table TEXT := quote_ident('_log_' || TG_TABLE_NAME);",
        "    info TEXT := '';",
        "    mod_time TIMESTAMP := CURRENT_TIMESTAMP;",
        "    actor BIGINT;",
        "    query TEXT := '';",
        "BEGIN",
        "    IF (OLD.unique_id <> NEW.unique_id) THEN",
        "        NEW.updated_at := mod_time;",
        "        actor := NEW.updated_by;",
        "        changed := TRUE;",
        "        IF info <> '' THEN info := info || chr(10); END IF;",
        "        info := info || 'unique' || E'\\t' || OLD.unique_id || E'\\t' || NEW.unique_id;",
        "    END IF;",
        "    IF (OLD.is_deleted = TRUE) AND (NEW.is_deleted = FALSE) THEN",
        "        NEW.restored_at := mod_time;",
        "        actor := NEW.restored_by;",
        "        IF info <> '' THEN info := info || chr(10); END IF;",
        "        info := info || 'restore';",
        "        changed := TRUE;",
        "    END IF;",
        "    IF (OLD.is_deleted = FALSE) AND (NEW.is_deleted = TRUE) THEN",
        "        NEW.deleted_at := mod_time;",
        "        actor := NEW.deleted_by;",
        "        IF info <> '' THEN info := info || chr(10); END IF;",
        "        info := info || 'delete';",
        "        changed := TRUE;",
        "    END IF;",
        "    IF (OLD.data <> NEW.data) THEN",
        "        NEW.updated_at := mod_time;",
        "        IF info <> '' THEN info := info || chr(10); END IF;",
        "        info := info || 'update';",
        "        query := 'INSERT INTO ' || log_table || '( record_id, user_id, date, info, data_after, data_before )' || ' VALUES(' || OLD.id || ',' || NEW.updated_by || ',' || quote_literal(mod_time) || ',' || quote_literal(info) || ',' || quote_literal(NEW.data) || ',' || quote_literal(OLD.data) || ')';",
        "        EXECUTE query;",
        "        changed := TRUE;",
        "    ELSEIF changed THEN",
        "        query := 'INSERT INTO ' || log_table || '( record_id, user_id, date, info )' || ' VALUES(' || OLD.id || ',' || actor || ',' || quote_literal(mod_time) || ',' || quote_literal(info) || ')';",
        "        EXECUTE query;",
        "    END IF;",
        "    IF changed THEN NEW.modified_at := mod_time; END IF;",
        "    RETURN NEW;",
        "END; $$ LANGUAGE plpgsql;",
    ];
    return A::StrJoin(lines, "\n");
}

// InitTrigger creates or replaces the shared audit trigger function in a
// transaction and returns driver errors instead of using Go's panic/log path.
fn InitTrigger(adapter: Adapter&) -> pg::Error[] {
    let begin_errors = Begin(adapter);
    if begin_errors.len > 0 { return begin_errors; }

    let _, errors = Exec(adapter, InitTriggerSQL());
    if errors.len > 0 {
        let _ = Rollback(adapter);
        return errors;
    }
    return Commit(adapter);
}

// InitFunctionsStatements returns the shared SQL helpers installed by Go InitFunctions.
// Each statement is separate because PostgreSQL's extended query protocol
// rejects a prepared statement containing multiple SQL commands.
fn InitFunctionsStatements() -> A::StringList {
    var statements = A::NewStringList();
    A::StringListPush(statements, str(
        "CREATE OR REPLACE FUNCTION jsonb_merge(JSONB, JSONB)\n",
        "RETURNS JSONB AS $$\n",
        "WITH json_union AS (\n",
        "SELECT * FROM JSONB_EACH($1)\n",
        "UNION ALL\n",
        "SELECT * FROM JSONB_EACH($2)\n",
        ") SELECT JSON_OBJECT_AGG(key, value)::JSONB\n",
        "FROM json_union\n",
        "WHERE key NOT IN (SELECT key FROM json_union WHERE value ='null');\n",
        "$$ LANGUAGE SQL;",
    ));
    A::StringListPush(statements, str(
        "CREATE OR REPLACE FUNCTION eng_num(num INT) RETURNS TEXT AS $$\n",
        "BEGIN\n",
        "RETURN CASE num % 10\n",
        "WHEN 1 THEN num || 'st'\n",
        "WHEN 2 THEN num || 'nd'\n",
        "WHEN 3 THEN num || 'rd'\n",
        "ELSE num || 'th'\n",
        "END;\n",
        "END\n",
        "$$ LANGUAGE plpgsql;",
    ));
    A::StringListPush(statements, str(
        "CREATE OR REPLACE FUNCTION alnum_str(str TEXT) RETURNS TEXT AS $$\n",
        "BEGIN\n",
        "RETURN CASE\n",
        "WHEN str IS NULL THEN ''\n",
        "ELSE LOWER(REGEXP_REPLACE(str,'[^A-Za-z0-9]','','g'))\n",
        "END;\n",
        "END\n",
        "$$ LANGUAGE plpgsql;",
    ));
    A::StringListPush(statements, str(
        "CREATE OR REPLACE FUNCTION trim_dates(str TEXT) RETURNS TEXT AS $$\n",
        "BEGIN\n",
        "RETURN CASE WHEN (str IS NULL)\n",
        "OR str = '' OR TRIM(BOTH FROM str) = ''\n",
        "OR str = '0001-01-01T00:00:00Z' OR str = '0001-01-01' OR str = '0000-01-01'\n",
        "THEN NULL\n",
        "ELSE str\n",
        "END;\n",
        "END\n",
        "$$ LANGUAGE plpgsql;",
    ));
    A::StringListPush(statements, str(
        "CREATE OR REPLACE FUNCTION trim_date(str TEXT) RETURNS TEXT AS $$\n",
        "BEGIN\n",
        "RETURN CASE WHEN (str IS NULL)\n",
        "OR str = '' OR TRIM(BOTH FROM str) = ''\n",
        "OR str = '0001-01-01T00:00:00Z' OR str = '0001-01-01' OR str = '0000-01-01'\n",
        "THEN NULL\n",
        "ELSE LEFT(TRIM(BOTH FROM str),10)\n",
        "END;\n",
        "END\n",
        "$$ LANGUAGE plpgsql;",
    ));
    A::StringListPush(statements, str(
        "CREATE OR REPLACE FUNCTION yymm_date(str TEXT) RETURNS TEXT AS $$\n",
        "BEGIN\n",
        "RETURN CASE WHEN (str IS NULL)\n",
        "OR str = '' OR TRIM(BOTH FROM str) = ''\n",
        "OR str = '0001-01-01T00:00:00Z' OR str = '0001-01-01' OR str = '0000-01-01'\n",
        "THEN NULL\n",
        "ELSE LEFT(TRIM(BOTH FROM str),7)\n",
        "END;\n",
        "END\n",
        "$$ LANGUAGE plpgsql;",
    ));
    A::StringListPush(statements, str(
        "CREATE OR REPLACE FUNCTION distance(lat1 float, long1 float, lat2 float, long2 float) RETURNS float AS $$\n",
        "DECLARE\n",
        "    p FLOAT = 0.017453292519943295;\n",
        "    d FLOAT;\n",
        "BEGIN\n",
        "    d = 12742 * asin(sqrt((0.5 - COS((lat2 - (lat1)) * p)/2 + COS(lat1 * p) * COS(lat2 * p) *\n",
        "        (1 - COS((long2 - (long1)) * p))/2 )));\n",
        "    RETURN d;\n",
        "END\n",
        "$$ LANGUAGE plpgsql;",
    ));
    A::StringListPush(statements, str(
        "CREATE OR REPLACE FUNCTION emails_join(data JSONB) RETURNS TEXT AS $$\n",
        "DECLARE\n",
        "    emails TEXT;\n",
        "BEGIN\n",
        "    emails = ARRAY_TO_STRING(ARRAY[\n",
        "        ARRAY[\n",
        "            (CASE WHEN data->>'gmail' = '' THEN NULL ELSE data->>'gmail' END),\n",
        "            (CASE WHEN data->>'yahoo' = '' THEN NULL ELSE data->>'yahoo' END),\n",
        "            (CASE WHEN data->>'email' = '' THEN NULL ELSE data->>'email' END),\n",
        "            (CASE WHEN data->>'outlook' = '' THEN NULL ELSE data->>'outlook' END),\n",
        "            (CASE WHEN data->>'office_mail' = '' THEN NULL ELSE data->>'office_mail' END)\n",
        "        ]\n",
        "    ],', ');\n",
        "    RETURN emails;\n",
        "END\n",
        "$$ LANGUAGE plpgsql;",
    ));
    A::StringListPush(statements, str(
        "CREATE OR REPLACE FUNCTION is_num(text) RETURNS BOOLEAN AS $$\n",
        "DECLARE x NUMERIC;\n",
        "BEGIN\n",
        "    x = $1::NUMERIC;\n",
        "    RETURN TRUE;\n",
        "EXCEPTION WHEN others THEN\n",
        "    RETURN FALSE;\n",
        "END;\n",
        "$$\n",
        "STRICT\n",
        "LANGUAGE plpgsql IMMUTABLE;",
    ));
    return statements;
}

// InitFunctions installs the shared trigger and SQL helper functions. As in
// the Go helper, trigger creation and SQL_FUNCTIONS use separate transactions.
fn InitFunctions(adapter: Adapter&) -> pg::Error[] {
    let trigger_errors = InitTrigger(adapter);
    if trigger_errors.len > 0 { return copy(trigger_errors); }

    let begin_errors = Begin(adapter);
    if begin_errors.len > 0 { return begin_errors; }
    let statements = InitFunctionsStatements();
    for index in A::StringListLen(statements) {
        let _, function_errors = Exec(adapter, A::StringListAt(statements, index));
        if function_errors.len > 0 { return pg_rollback_errors(adapter, function_errors); }
    }
    return Commit(adapter);
}

// CreateBaseTableStatements returns the base and audit-log table DDL. Table
// names are trusted SQL identifiers, matching the Go RDBMS helper.
fn CreateBaseTableStatements(name: const u8[:], users_table: const u8[:]) -> A::StringList {
    let user_table = S::IfEmpty(users_table, "users");
    var statements = A::NewStringList();
    A::StringListPush(statements, str(
        "CREATE TABLE IF NOT EXISTS ", name, " (\n",
        "    id BIGSERIAL PRIMARY KEY,\n",
        "    unique_id VARCHAR(4096) UNIQUE,\n",
        "    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,\n",
        "    updated_at TIMESTAMP WITH TIME ZONE,\n",
        "    deleted_at TIMESTAMP WITH TIME ZONE,\n",
        "    restored_at TIMESTAMP WITH TIME ZONE,\n",
        "    modified_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,\n",
        "    created_by BIGINT,\n",
        "    updated_by BIGINT,\n",
        "    deleted_by BIGINT,\n",
        "    restored_by BIGINT,\n",
        "    is_deleted BOOLEAN DEFAULT FALSE,\n",
        "    data JSONB\n",
        ");",
    ));
    A::StringListPush(statements, str(
        "CREATE TABLE IF NOT EXISTS _log_", name, " (\n",
        "    id BIGSERIAL PRIMARY KEY,\n",
        "    record_id BIGINT REFERENCES ", name, "(id) ON UPDATE CASCADE,\n",
        "    user_id BIGINT REFERENCES ", user_table, "(id),\n",
        "    date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,\n",
        "    info TEXT,\n",
        "    data_before JSONB NULL,\n",
        "    data_after JSONB NULL\n",
        ");",
    ));
    return statements;
}

fn pg_create_index_if_missing(
    adapter:    Adapter&,
    index_name: const u8[:],
    create_sql: const u8[:],
) -> pg::Error[] {
    var params = pg::Params { .. };
    pg::param(params, index_name);
    let count, found, query_errors = QInt(adapter, "SELECT COUNT(*) FROM pg_indexes WHERE indexname = $1", params);
    if query_errors.len > 0 { return query_errors; }
    if !found {
        return pg::run() {
            pg::fail(pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, "PostgreSQL index lookup returned no row");
        };
    }
    if count > 0 { return []; }
    let _, create_errors = Exec(adapter, create_sql);
    return create_errors;
}

fn pg_rollback_errors(adapter: Adapter&, errors: const pg::Error[]&) -> pg::Error[] {
    let _ = Rollback(adapter);
    return copy(errors);
}

// CreateBaseTable creates Gotro's standard JSONB record table, audit table,
// indexes, and update trigger in one transaction. Table names are trusted SQL
// identifiers. The shared timestamp_changer function must be installed first.
fn CreateBaseTable(adapter: Adapter&, name: const u8[:], users_table: const u8[:]) -> pg::Error[] {
    let begin_errors = Begin(adapter);
    if begin_errors.len > 0 { return begin_errors; }

    let statements = CreateBaseTableStatements(name, users_table);
    let _, table_errors = Exec(adapter, A::StringListAt(statements, 0));
    if table_errors.len > 0 { return pg_rollback_errors(adapter, table_errors); }

    let index_name = str(name, "__is_deleted__index");
    let is_deleted_errors = pg_create_index_if_missing(
        adapter,
        index_name,
        str("CREATE INDEX IF NOT EXISTS ", index_name, " ON ", name, "(is_deleted);"),
    );
    if is_deleted_errors.len > 0 { return pg_rollback_errors(adapter, is_deleted_errors); }

    let index_name = str(name, "__modified_at__index");
    let modified_at_errors = pg_create_index_if_missing(
        adapter,
        index_name,
        str("CREATE INDEX IF NOT EXISTS ", index_name, " ON ", name, "(modified_at);"),
    );
    if modified_at_errors.len > 0 { return pg_rollback_errors(adapter, modified_at_errors); }

    let index_name = str(name, "__unique__pattern");
    let unique_pattern_errors = pg_create_index_if_missing(
        adapter,
        index_name,
        str("CREATE INDEX IF NOT EXISTS ", index_name, " ON ", name, " (unique_id varchar_pattern_ops);"),
    );
    if unique_pattern_errors.len > 0 { return pg_rollback_errors(adapter, unique_pattern_errors); }

    let index_name = str(name, "_data_idx");
    let data_index_errors = pg_create_index_if_missing(
        adapter,
        index_name,
        str("CREATE INDEX IF NOT EXISTS ", index_name, " ON ", name, " USING GIN(data)"),
    );
    if data_index_errors.len > 0 { return pg_rollback_errors(adapter, data_index_errors); }

    let trigger_name = str(name, "__timestamp_changer");
    var trigger_params = pg::Params { .. };
    pg::param(trigger_params, trigger_name);
    let trigger_count, trigger_found, trigger_query_errors = QInt(
        adapter,
        "SELECT COUNT(*) FROM pg_trigger WHERE tgname = $1",
        trigger_params,
    );
    if trigger_query_errors.len > 0 { return pg_rollback_errors(adapter, trigger_query_errors); }
    if !trigger_found {
        let trigger_lookup_errors = pg::run() {
            pg::fail(pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, "PostgreSQL trigger lookup returned no row");
        };
        return pg_rollback_errors(adapter, trigger_lookup_errors);
    }
    if trigger_count == 0 {
        let _, drop_errors = Exec(adapter, str("DROP TRIGGER IF EXISTS ", trigger_name, " ON ", name));
        if drop_errors.len > 0 { return pg_rollback_errors(adapter, drop_errors); }
        let _, create_errors = Exec(
            adapter,
            str(
                "CREATE TRIGGER ", trigger_name,
                " BEFORE UPDATE ON ", name,
                " FOR EACH ROW EXECUTE PROCEDURE timestamp_changer();",
            ),
        );
        if create_errors.len > 0 { return pg_rollback_errors(adapter, create_errors); }
    }

    let _, log_errors = Exec(adapter, A::StringListAt(statements, 1));
    if log_errors.len > 0 { return pg_rollback_errors(adapter, log_errors); }

    let log_table = str("_log_", name);
    let index_name = str(log_table, "__record_id__idx");
    let record_index_errors = pg_create_index_if_missing(
        adapter,
        index_name,
        str("CREATE INDEX IF NOT EXISTS ", index_name, " ON ", log_table, " (record_id);"),
    );
    if record_index_errors.len > 0 { return pg_rollback_errors(adapter, record_index_errors); }

    let index_name = str(log_table, "__date__idx");
    let date_index_errors = pg_create_index_if_missing(
        adapter,
        index_name,
        str("CREATE INDEX IF NOT EXISTS ", index_name, " ON ", log_table, " (date);"),
    );
    if date_index_errors.len > 0 { return pg_rollback_errors(adapter, date_index_errors); }

    let index_name = str(log_table, "__user_id__idx");
    let user_index_errors = pg_create_index_if_missing(
        adapter,
        index_name,
        str("CREATE INDEX IF NOT EXISTS ", index_name, " ON ", log_table, " (user_id);"),
    );
    if user_index_errors.len > 0 { return pg_rollback_errors(adapter, user_index_errors); }

    return Commit(adapter);
}

// RenameBaseTableStatements returns the five DDL statements used to rename a
// base table and its trigger, sequence, log table, and log sequence. Names are
// trusted SQL identifiers, matching the Go helper and S::ZZ behavior.
fn RenameBaseTableStatements(oldname: const u8[:], newname: const u8[:]) -> A::StringList {
    let old_table = S::ZZ(oldname);
    let new_table = S::ZZ(newname);
    let old_trigger = S::ZZ(str(oldname, "__trigger"));
    let new_trigger = S::ZZ(str(newname, "__trigger"));
    let old_sequence = S::ZZ(str(oldname, "_id_seq"));
    let new_sequence = S::ZZ(str(newname, "_id_seq"));
    let old_log = S::ZZ(str("_log_", oldname));
    let new_log = S::ZZ(str("_log_", newname));
    let old_log_sequence = S::ZZ(str("_log_", oldname, "_id_seq"));
    let new_log_sequence = S::ZZ(str("_log_", newname, "_id_seq"));

    var statements = A::NewStringList();
    A::StringListPush(statements, str("ALTER TABLE ", old_table, " RENAME TO ", new_table));
    A::StringListPush(statements, str("ALTER TRIGGER ", old_trigger, " ON ", new_table, " RENAME TO ", new_trigger));
    A::StringListPush(statements, str("ALTER SEQUENCE ", old_sequence, " RENAME TO ", new_sequence));
    A::StringListPush(statements, str("ALTER TABLE ", old_log, " RENAME TO ", new_log));
    A::StringListPush(statements, str("ALTER SEQUENCE ", old_log_sequence, " RENAME TO ", new_log_sequence));
    return statements;
}

// RenameBaseTable renames the base table and its related trigger and
// sequences in one transaction. It returns the first driver error and rolls
// back after any failed statement.
fn RenameBaseTable(adapter: Adapter&, oldname: const u8[:], newname: const u8[:]) -> pg::Error[] {
    let begin_errors = Begin(adapter);
    if begin_errors.len > 0 { return begin_errors; }

    let statements = RenameBaseTableStatements(oldname, newname);
    for index in A::StringListLen(statements) {
        let _, errors = Exec(adapter, A::StringListAt(statements, index));
        if errors.len > 0 {
            let _ = Rollback(adapter);
            return errors;
        }
    }
    return Commit(adapter);
}

// FixSerialSequence resets <table>_id_seq to MAX(id)+1. Table is a trusted
// SQL identifier, matching the Go helper; it is not a bound value. All query
// and DDL work runs in one transaction and any failure before commit rolls it
// back.
fn FixSerialSequence(adapter: Adapter&, table: const u8[:]) -> pg::Error[] {
    let begin_errors = Begin(adapter);
    if begin_errors.len > 0 { return begin_errors; }

    let next_id, found, query_errors = QInt(adapter, str("SELECT COALESCE(MAX(id)+1,1) FROM ", table));
    if query_errors.len > 0 {
        let _ = Rollback(adapter);
        return query_errors;
    }
    if !found {
        let _ = Rollback(adapter);
        return pg::run() {
            pg::fail(pg::SQLCLIENT_UNABLE_TO_ESTABLISH_SQLCONNECTION, "PostgreSQL sequence query returned no row");
        };
    }

    let _, alter_errors = Exec(adapter, str("ALTER SEQUENCE ", table, "_id_seq RESTART WITH ", next_id));
    if alter_errors.len > 0 {
        let _ = Rollback(adapter);
        return alter_errors;
    }
    return Commit(adapter);
}

// Query gives each decoded PostgreSQL row to the caller while the row buffer
// is live. Use Pg::Exec for commands that do not need row callbacks.
fn Query<F: fn(pg::Row)>(adapter: Adapter&, sql: const u8[:]) -> i64, pg::Error[] {
    var rows = 0;
    let started_ns = if adapter.debug_enabled { time_ns() } else { 0 };
    let errors = pg::run() {
        rows = pg::query(adapter.db, sql) { row => F(row) };
    };
    if adapter.debug_enabled && errors.len == 0 {
        var query_name: u8[>..] = [];
        query_name.append(sql);
        let _ = L::LogTrack(started_ns, query_name);
    }
    return rows, errors;
}

fn Query<F: fn(pg::Row)>(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> i64, pg::Error[] {
    var rows = 0;
    let started_ns = if adapter.debug_enabled { time_ns() } else { 0 };
    let errors = pg::run() {
        rows = pg::query(adapter.db, sql, params) { row => F(row) };
    };
    if adapter.debug_enabled && errors.len == 0 {
        var query_name: u8[>..] = [];
        query_name.append(sql);
        let _ = L::LogTrack(started_ns, query_name);
    }
    return rows, errors;
}

fn append_tsv_row(output: u8[>..]&, row: pg::Row) {
    for index in FieldCount(row) {
        if !IsNull(row, index) { output.append(Text(row, index)); }
        output.push('\t');
    }
    output.push('\n');
}

// QTsv writes header verbatim, then one tab-delimited line per query row.
// Fields are PostgreSQL text values; NULL fields become empty, and a tab is
// written after every field to match the Go RDBMS.QTsv output. Driver errors
// are returned explicitly alongside any header or rows already collected.
fn QTsv(adapter: Adapter&, header: const u8[:], sql: const u8[:]) -> u8[>..], pg::Error[] {
    var output: u8[>..] = [];
    output.append(header);
    let _, errors = Query(adapter, sql) { row => append_tsv_row(output, row) };
    return output, errors;
}

fn QTsv(adapter: Adapter&, header: const u8[:], sql: const u8[:], params: const pg::Params&) -> u8[>..], pg::Error[] {
    var output: u8[>..] = [];
    output.append(header);
    let _, errors = Query(adapter, sql, params) { row => append_tsv_row(output, row) };
    return output, errors;
}

fn QTsvChecked(adapter: Adapter&, header: const u8[:], sql: const u8[:]) -> u8[>..], pg::Error[] {
    return QTsv(adapter, header, sql);
}

fn QTsvChecked(
    adapter: Adapter&, header: const u8[:], sql: const u8[:], params: const pg::Params&,
) -> u8[>..], pg::Error[] {
    return QTsv(adapter, header, sql, params);
}

fn append_first_text_row(values: A::StringList&, row: pg::Row, valid: bool&) {
    let field_count = FieldCount(row);
    if field_count == 0 { valid = false; }
    for index in field_count {
        if IsNull(row, index) {
            A::StringListPush(values, "");
            valid = false;
        } else {
            A::StringListPush(values, Text(row, index));
        }
    }
}

// QFirstStrArr is the statically typed text projection of Go's QFirstArray.
// It collects the first row into an owned A::StringList. NULL fields become
// empty strings and set row_valid to false; found distinguishes no row from an
// empty row result. Query errors are returned separately.
fn QFirstStrArr(adapter: Adapter&, sql: const u8[:]) -> A::StringList, bool, bool, pg::Error[] {
    var values = A::NewStringList();
    var found = false;
    var row_valid = true;
    let _, errors = Query(adapter, sql) { row =>
        if !found {
            found = true;
            append_first_text_row(values, row, row_valid);
        }
    };
    return values, found, row_valid && errors.len == 0, errors;
}

fn QFirstStrArr(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> A::StringList, bool, bool, pg::Error[] {
    var values = A::NewStringList();
    var found = false;
    var row_valid = true;
    let _, errors = Query(adapter, sql, params) { row =>
        if !found {
            found = true;
            append_first_text_row(values, row, row_valid);
        }
    };
    return values, found, row_valid && errors.len == 0, errors;
}

fn QFirstStrArrChecked(adapter: Adapter&, sql: const u8[:]) -> A::StringList, bool, bool, pg::Error[] {
    return QFirstStrArr(adapter, sql);
}

fn QFirstStrArrChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&,
) -> A::StringList, bool, bool, pg::Error[] {
    return QFirstStrArr(adapter, sql, params);
}

// QInt reads the first column of the first row as a signed 64-bit integer.
// It reports whether a non-NULL, valid value was present and returns driver
// errors explicitly instead of panicking like the Go convenience wrapper.
fn QInt(adapter: Adapter&, sql: const u8[:]) -> i64, bool, pg::Error[] {
    var value: i64 = 0;
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql) { row =>
        if !seen {
            seen = true;
            value, valid = Int64(row, 0);
        }
    };
    return value, seen && valid, errors;
}

fn QInt(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> i64, bool, pg::Error[] {
    var value: i64 = 0;
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql, params) { row =>
        if !seen {
            seen = true;
            value, valid = Int64(row, 0);
        }
    };
    return value, seen && valid, errors;
}

fn QIntChecked(adapter: Adapter&, sql: const u8[:]) -> i64, bool, pg::Error[] {
    return QInt(adapter, sql);
}

fn QIntChecked(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> i64, bool, pg::Error[] {
    return QInt(adapter, sql, params);
}

// dynamic_crud_keys validates a Go-compatible M.SX-like X::Any map before any
// database query is issued. Null maps act like empty Go maps. Duplicate keys,
// non-string keys, and values unsupported by ParamAny are rejected.
fn dynamic_crud_keys(values: X::Any&) -> A::StringList, bool {
    var empty = A::NewStringList();
    if X::AnyIsNull(values) { return empty, true; }
    let keys, keys_valid = M::SortedKeys(values);
    if !keys_valid { return empty, false; }
    let count, map_valid = X::AnyMapLen(values);
    if !map_valid || count != A::StringListLen(keys) { return empty, false; }

    var validation_params = pg::Params { .. };
    for index in A::StringListLen(keys) {
        let key = A::StringListAt(keys, index);
        let item, found = X::AnyMapGetString(values, key);
        if !found || !ParamAny(validation_params, item) { return empty, false; }
    }
    return keys, true;
}

fn dynamic_crud_string(values: X::Any&, key: const u8[:]) -> u8[>..], bool {
    let item, found = X::AnyMapGetString(values, key);
    if !found || X::AnyKind(item) != X::AnyKindString { return [], false; }
    return X::AnyAsString(item);
}

fn dynamic_crud_int(values: X::Any&, key: const u8[:]) -> i64, bool {
    let item, found = X::AnyMapGetString(values, key);
    if !found { return 0, false; }
    let kind = X::AnyKind(item);
    if kind != X::AnyKindInt && kind != X::AnyKindUInt { return 0, false; }
    return X::AnyAsInt(item);
}

// InsertReturningId executes the parameterized INSERT built by GenInsert and
// reads its returned id. Table and dictionary keys are trusted SQL identifiers;
// values are bound through PostgreSQL's parameter API. The caller controls
// transaction boundaries with Begin, Commit, and Rollback.
fn InsertReturningId<V>(
    adapter: Adapter&, table: const u8[:], values: dictionary<const u8[:], V>&,
) -> i64, bool, pg::Error[] {
    let query, ordered_values = GenInsert(table, values);
    var params = pg::Params { .. };
    for value in ordered_values { pg::param(params, value); }
    return QInt(adapter, query, params);
}

fn do_forced_insert<V>(
    adapter: Adapter&, table: const u8[:], actor: i64,
    values:  dictionary<const u8[:], V>&,
) -> i64, bool, pg::Error[] {
    let keys = M::SortedKeys(values);
    var columns:      u8[>..] = [];
    var placeholders: u8[>..] = [];
    var params = pg::Params { .. };
    var value_count: i64 = 0;
    for key in keys {
        if key == "created_by" { continue; }
        if value_count > 0 {
            columns.append(", ");
            placeholders.append(", ");
        }
        columns.append(key);
        placeholders.push('$');
        format_int(placeholders, value_count + 1);
        let value, found = M::TryGet(values, key);
        assert(found);
        pg::param(params, value);
        value_count++;
    }
    if value_count > 0 {
        columns.append(", ");
        placeholders.append(", ");
    }
    columns.append("created_by");
    placeholders.push('$');
    format_int(placeholders, value_count + 1);
    pg::param(params, actor);
    let query = str("INSERT INTO ", table, "( ", columns, " ) VALUES ( ", placeholders, " ) RETURNING id");
    return QInt(adapter, query, params);
}

// DoForcedInsert inserts one row and overwrites created_by with the actor.
// Table and column names are trusted SQL identifiers. The caller owns
// transactions; PostgreSQL errors are returned instead of panicking.
fn DoForcedInsert<V>(
    adapter: Adapter&, table: const u8[:], actor: i64,
    values:  dictionary<const u8[:], V>&,
) -> i64, bool, pg::Error[] {
    return do_forced_insert(adapter, table, actor, values);
}

// DoInsertStrings first checks unique_id and skips an existing row, matching
// Go's non-forced insert path. A missing unique_id still attempts the insert.
fn DoInsertStrings(
    adapter: Adapter&, table: const u8[:], actor: i64,
    values:  dictionary<const u8[:], const u8[:]>&,
) -> i64, bool, pg::Error[] {
    var null_values = dictionary<const u8[:], bool> {};
    return do_insert_nullable_strings(adapter, table, actor, values, null_values);
}

fn do_update_id<V>(
    adapter: Adapter&, table: const u8[:], id: i64, actor: i64,
    values:  dictionary<const u8[:], V>&,
) -> bool, pg::Error[] {
    let keys = M::SortedKeys(values);
    var query: u8[>..] = [];
    var params = pg::Params { .. };
    var set_count: i64 = 0;
    query.append("UPDATE ");
    query.append(table);
    query.append(" SET ");
    for key in keys {
        if key == "updated_by" { continue; }
        if set_count > 0 { query.append(", "); }
        query.append(key);
        query.append(" = $");
        format_int(query, set_count + 1);
        let value, found = M::TryGet(values, key);
        assert(found);
        pg::param(params, value);
        set_count++;
    }
    if set_count > 0 { query.append(", "); }
    query.append("updated_by = $");
    format_int(query, set_count + 1);
    pg::param(params, actor);
    query.append(" WHERE id = $");
    format_int(query, set_count + 2);
    pg::param(params, id);
    let affected, errors = Exec(adapter, query, params);
    return affected > 0, errors;
}

// DoUpdate updates a row selected by a positive ID and sets updated_by to the
// actor, overriding any value with that key in values. Goose dictionaries are
// homogeneous; use a parameter type supported by goose-postgres. Table and
// column names are trusted SQL identifiers. The caller owns transactions.
fn DoUpdate<V>(
    adapter: Adapter&, table: const u8[:], id: i64, actor: i64,
    values:  dictionary<const u8[:], V>&,
) -> bool, pg::Error[] {
    if id <= 0 { return false, []; }
    return do_update_id(adapter, table, id, actor, values);
}

// DoUpdateStrings also resolves a missing/non-positive ID through unique_id,
// matching Go's convenience path. A nonempty unique_id remains in the update;
// an empty unique_id is omitted as in the Go SQL generator.
fn DoUpdateStrings(
    adapter: Adapter&, table: const u8[:], id: i64, actor: i64,
    values:  dictionary<const u8[:], const u8[:]>&,
) -> bool, pg::Error[] {
    var null_values = dictionary<const u8[:], bool> {};
    return do_update_nullable_strings(adapter, table, id, actor, values, null_values);
}

fn do_upsert_insert<V>(
    adapter: Adapter&, table: const u8[:], id: i64, actor: i64,
    values:  dictionary<const u8[:], V>&,
) -> i64, bool, pg::Error[] {
    let keys = M::SortedKeys(values);
    var columns:      u8[>..] = [];
    var placeholders: u8[>..] = [];
    var params = pg::Params { .. };
    var value_count: i64 = 0;
    if id > 0 {
        columns.append("id");
        placeholders.append("$1");
        pg::param(params, id);
        value_count++;
    }
    for key in keys {
        if key == "id" || key == "created_by" { continue; }
        if value_count > 0 {
            columns.append(", ");
            placeholders.append(", ");
        }
        columns.append(key);
        placeholders.push('$');
        format_int(placeholders, value_count + 1);
        let value, found = M::TryGet(values, key);
        assert(found);
        pg::param(params, value);
        value_count++;
    }
    if value_count > 0 {
        columns.append(", ");
        placeholders.append(", ");
    }
    columns.append("created_by");
    placeholders.push('$');
    format_int(placeholders, value_count + 1);
    pg::param(params, actor);
    let query = str("INSERT INTO ", table, "( ", columns, " ) VALUES ( ", placeholders, " ) RETURNING id");
    return QInt(adapter, query, params);
}

// DoUpsertById ports Go's ID-based upsert choice. Existing IDs update; missing
// positive IDs are inserted explicitly; non-positive IDs use the table's
// sequence. The homogeneous dictionary contains payload columns only: pass the
// ID separately, and use DoUpsertStrings when selection by unique_id is needed.
fn DoUpsertById<V>(
    adapter: Adapter&, table: const u8[:], id: i64, actor: i64,
    values:  dictionary<const u8[:], V>&,
) -> i64, bool, pg::Error[] {
    if id > 0 {
        let exists, _, lookup_errors = QExists(adapter, table, id);
        if lookup_errors.len > 0 { return 0, false, lookup_errors; }
        if exists {
            let _, errors = do_update_id(adapter, table, id, actor, values);
            return id, errors.len == 0, errors;
        }
    }
    return do_upsert_insert(adapter, table, id, actor, values);
}

// DoUpsertStrings selects a positive explicit ID first, then unique_id, then
// inserts a new sequence ID. Strings make metadata lookup available while
// keeping every database value parameterized. created_by and updated_by are
// always replaced by actor. Table/column names are trusted SQL identifiers.
fn DoUpsertStrings(
    adapter: Adapter&, table: const u8[:], id: i64, actor: i64,
    values:  dictionary<const u8[:], const u8[:]>&,
) -> i64, bool, pg::Error[] {
    var null_values = dictionary<const u8[:], bool> {};
    return do_upsert_nullable_strings(adapter, table, id, actor, values, null_values);
}

fn do_forced_insert_any(
    adapter: Adapter&, table: const u8[:], actor: i64,
    values:  X::Any&, keys: A::StringList&, omit_id: bool,
) -> i64, bool, pg::Error[] {
    var columns:      u8[>..] = [];
    var placeholders: u8[>..] = [];
    var params = pg::Params { .. };
    var value_count: i64 = 0;
    for index in A::StringListLen(keys) {
        let key = A::StringListAt(keys, index);
        if key == "created_by" || (omit_id && key == "id") { continue; }
        if value_count > 0 {
            columns.append(", ");
            placeholders.append(", ");
        }
        columns.append(key);
        placeholders.push('$');
        format_int(placeholders, value_count + 1);
        let item, found = X::AnyMapGetString(values, key);
        if !found || !ParamAny(params, item) { return 0, false, []; }
        value_count++;
    }
    if value_count > 0 {
        columns.append(", ");
        placeholders.append(", ");
    }
    columns.append("created_by");
    placeholders.push('$');
    format_int(placeholders, value_count + 1);
    pg::param(params, actor);
    let query = str("INSERT INTO ", table, "( ", columns, " ) VALUES ( ", placeholders, " ) RETURNING id");
    return QInt(adapter, query, params);
}

// DoForcedInsertAny inserts a mixed-value string-keyed X::Any map and replaces
// created_by with actor. Nested arrays/maps bind as JSON text, binary values
// use bytea encoding, and unsupported values fail before database access.
fn DoForcedInsertAny(
    adapter: Adapter&, table: const u8[:], actor: i64, values: X::Any&,
) -> i64, bool, pg::Error[] {
    let keys, valid = dynamic_crud_keys(values);
    if !valid { return 0, false, []; }
    return do_forced_insert_any(adapter, table, actor, values, keys, false);
}

// DoInsertAny checks a string unique_id before inserting, matching Go's
// M.SX-based DoInsert behavior. Missing or non-string unique_id values still
// attempt an insert. Invalid maps are rejected without issuing a query.
fn DoInsertAny(
    adapter: Adapter&, table: const u8[:], actor: i64, values: X::Any&,
) -> i64, bool, pg::Error[] {
    let keys, valid = dynamic_crud_keys(values);
    if !valid { return 0, false, []; }
    let unique_id, has_unique_id = dynamic_crud_string(values, "unique_id");
    let existing_id, exists, lookup_errors = QId(adapter, table, unique_id);
    if lookup_errors.len > 0 { return 0, false, lookup_errors; }
    if has_unique_id && exists && existing_id > 0 { return 0, false, []; }
    return do_forced_insert_any(adapter, table, actor, values, keys, false);
}

fn do_update_id_any(
    adapter: Adapter&, table: const u8[:], id: i64, actor: i64,
    values:  X::Any&, keys: A::StringList&,
) -> bool, pg::Error[] {
    var query: u8[>..] = [];
    var params = pg::Params { .. };
    var set_count: i64 = 0;
    query.append("UPDATE ");
    query.append(table);
    query.append(" SET ");
    for index in A::StringListLen(keys) {
        let key = A::StringListAt(keys, index);
        if key == "updated_by" { continue; }
        if key == "unique_id" {
            let unique_id, is_string = dynamic_crud_string(values, key);
            if is_string && unique_id.len == 0 { continue; }
        }
        if set_count > 0 { query.append(", "); }
        query.append(key);
        query.append(" = $");
        format_int(query, set_count + 1);
        let item, found = X::AnyMapGetString(values, key);
        if !found || !ParamAny(params, item) { return false, []; }
        set_count++;
    }
    if set_count > 0 { query.append(", "); }
    query.append("updated_by = $");
    format_int(query, set_count + 1);
    pg::param(params, actor);
    query.append(" WHERE id = $");
    format_int(query, set_count + 2);
    pg::param(params, id);
    let affected, errors = Exec(adapter, query, params);
    return affected > 0, errors;
}

// DoUpdateAny updates by positive ID, or resolves a non-positive ID through a
// string unique_id. It overwrites updated_by with actor and omits an empty
// unique_id from the SET list, matching Go's M.SX transaction helper.
fn DoUpdateAny(
    adapter: Adapter&, table: const u8[:], id: i64, actor: i64, values: X::Any&,
) -> bool, pg::Error[] {
    let keys, valid = dynamic_crud_keys(values);
    if !valid { return false, []; }
    var resolved_id = id;
    if resolved_id <= 0 {
        let unique_id, found = dynamic_crud_string(values, "unique_id");
        if !found { return false, []; }
        let queried_id, queried, lookup_errors = QId(adapter, table, unique_id);
        if lookup_errors.len > 0 { return false, lookup_errors; }
        if !queried || queried_id <= 0 { return false, []; }
        resolved_id = queried_id;
    }
    return do_update_id_any(adapter, table, resolved_id, actor, values, keys);
}

// DoUpsertAny mirrors Go's M.SX choice: positive integer id first, then a
// string unique_id lookup, then insert. Missing IDs use the sequence; an
// explicitly missing positive ID is inserted as supplied. Audit columns are
// replaced by actor. Invalid maps fail before any query is issued.
fn DoUpsertAny(
    adapter: Adapter&, table: const u8[:], actor: i64, values: X::Any&,
) -> i64, bool, pg::Error[] {
    let keys, valid = dynamic_crud_keys(values);
    if !valid { return 0, false, []; }
    let requested_id, has_integer_id = dynamic_crud_int(values, "id");
    if has_integer_id && requested_id > 0 {
        let exists, _, lookup_errors = QExists(adapter, table, requested_id);
        if lookup_errors.len > 0 { return 0, false, lookup_errors; }
        if exists {
            let _, errors = do_update_id_any(adapter, table, requested_id, actor, values, keys);
            return requested_id, errors.len == 0, errors;
        }
        return do_forced_insert_any(adapter, table, actor, values, keys, false);
    }

    let unique_id, has_unique_id = dynamic_crud_string(values, "unique_id");
    let existing_id, exists, lookup_errors = QId(adapter, table, unique_id);
    if lookup_errors.len > 0 { return 0, false, lookup_errors; }
    if has_unique_id && exists && existing_id > 0 {
        let _, errors = do_update_id_any(adapter, table, existing_id, actor, values, keys);
        return existing_id, errors.len == 0, errors;
    }
    return do_forced_insert_any(adapter, table, actor, values, keys, existing_id == 0);
}

fn param_nullable_string(
    params:      pg::Params&, key: const u8[:], value: const u8[:],
    null_values: dictionary<const u8[:], bool>&,
) {
    let is_null, found = M::TryGet(null_values, key);
    if found && is_null { pg::param(params, pg::NULL); }
    else { pg::param(params, value); }
}

fn do_forced_insert_nullable_strings(
    adapter:     Adapter&, table: const u8[:], actor: i64,
    values:      dictionary<const u8[:], const u8[:]>&,
    null_values: dictionary<const u8[:], bool>&,
) -> i64, bool, pg::Error[] {
    let keys = M::SortedKeys(values);
    var columns:      u8[>..] = [];
    var placeholders: u8[>..] = [];
    var params = pg::Params { .. };
    var value_count: i64 = 0;
    for key in keys {
        if key == "created_by" { continue; }
        if value_count > 0 {
            columns.append(", ");
            placeholders.append(", ");
        }
        columns.append(key);
        placeholders.push('$');
        format_int(placeholders, value_count + 1);
        let value, found = M::TryGet(values, key);
        assert(found);
        param_nullable_string(params, key, value, null_values);
        value_count++;
    }
    if value_count > 0 {
        columns.append(", ");
        placeholders.append(", ");
    }
    columns.append("created_by");
    placeholders.push('$');
    format_int(placeholders, value_count + 1);
    pg::param(params, actor);
    let query = str("INSERT INTO ", table, "( ", columns, " ) VALUES ( ", placeholders, " ) RETURNING id");
    return QInt(adapter, query, params);
}

fn do_insert_nullable_strings(
    adapter:     Adapter&, table: const u8[:], actor: i64,
    values:      dictionary<const u8[:], const u8[:]>&,
    null_values: dictionary<const u8[:], bool>&,
) -> i64, bool, pg::Error[] {
    let unique_id, has_unique_id = M::TryGet(values, "unique_id");
    let unique_id_null, has_null_flag = M::TryGet(null_values, "unique_id");
    let existing_id, exists, lookup_errors = QId(adapter, table, unique_id);
    if lookup_errors.len > 0 { return 0, false, lookup_errors; }
    if has_unique_id && !(has_null_flag && unique_id_null) && exists && existing_id > 0 {
        return 0, false, [];
    }
    return do_forced_insert_nullable_strings(adapter, table, actor, values, null_values);
}

fn do_update_id_nullable_strings(
    adapter:     Adapter&, table: const u8[:], id: i64, actor: i64,
    values:      dictionary<const u8[:], const u8[:]>&,
    null_values: dictionary<const u8[:], bool>&,
) -> bool, pg::Error[] {
    let keys = M::SortedKeys(values);
    var query: u8[>..] = [];
    var params = pg::Params { .. };
    var set_count: i64 = 0;
    query.append("UPDATE ");
    query.append(table);
    query.append(" SET ");
    for key in keys {
        if key == "updated_by" { continue; }
        let value, found = M::TryGet(values, key);
        assert(found);
        let is_null, has_null_flag = M::TryGet(null_values, key);
        if key == "unique_id" && value.len == 0 && !(has_null_flag && is_null) { continue; }
        if set_count > 0 { query.append(", "); }
        query.append(key);
        query.append(" = $");
        format_int(query, set_count + 1);
        param_nullable_string(params, key, value, null_values);
        set_count++;
    }
    if set_count > 0 { query.append(", "); }
    query.append("updated_by = $");
    format_int(query, set_count + 1);
    pg::param(params, actor);
    query.append(" WHERE id = $");
    format_int(query, set_count + 2);
    pg::param(params, id);
    let affected, errors = Exec(adapter, query, params);
    return affected > 0, errors;
}

fn do_update_nullable_strings(
    adapter:     Adapter&, table: const u8[:], id: i64, actor: i64,
    values:      dictionary<const u8[:], const u8[:]>&,
    null_values: dictionary<const u8[:], bool>&,
) -> bool, pg::Error[] {
    var resolved_id = id;
    if resolved_id <= 0 {
        let unique_id, found = M::TryGet(values, "unique_id");
        if !found { return false, []; }
        let is_null, has_null_flag = M::TryGet(null_values, "unique_id");
        if has_null_flag && is_null { return false, []; }
        let queried_id, queried, errors = QId(adapter, table, unique_id);
        if errors.len > 0 { return false, errors; }
        if !queried || queried_id <= 0 { return false, []; }
        resolved_id = queried_id;
    }
    return do_update_id_nullable_strings(adapter, table, resolved_id, actor, values, null_values);
}

fn do_upsert_insert_nullable_strings(
    adapter:     Adapter&, table: const u8[:], id: i64, actor: i64,
    values:      dictionary<const u8[:], const u8[:]>&,
    null_values: dictionary<const u8[:], bool>&,
) -> i64, bool, pg::Error[] {
    let keys = M::SortedKeys(values);
    var columns:      u8[>..] = [];
    var placeholders: u8[>..] = [];
    var params = pg::Params { .. };
    var value_count: i64 = 0;
    if id > 0 {
        columns.append("id");
        placeholders.append("$1");
        pg::param(params, id);
        value_count++;
    }
    for key in keys {
        if key == "id" || key == "created_by" { continue; }
        if value_count > 0 {
            columns.append(", ");
            placeholders.append(", ");
        }
        columns.append(key);
        placeholders.push('$');
        format_int(placeholders, value_count + 1);
        let value, found = M::TryGet(values, key);
        assert(found);
        param_nullable_string(params, key, value, null_values);
        value_count++;
    }
    if value_count > 0 {
        columns.append(", ");
        placeholders.append(", ");
    }
    columns.append("created_by");
    placeholders.push('$');
    format_int(placeholders, value_count + 1);
    pg::param(params, actor);
    let query = str("INSERT INTO ", table, "( ", columns, " ) VALUES ( ", placeholders, " ) RETURNING id");
    return QInt(adapter, query, params);
}

fn do_upsert_nullable_strings(
    adapter:     Adapter&, table: const u8[:], id: i64, actor: i64,
    values:      dictionary<const u8[:], const u8[:]>&,
    null_values: dictionary<const u8[:], bool>&,
) -> i64, bool, pg::Error[] {
    if id > 0 {
        let exists, _, lookup_errors = QExists(adapter, table, id);
        if lookup_errors.len > 0 { return 0, false, lookup_errors; }
        if exists {
            let _, errors = do_update_id_nullable_strings(adapter, table, id, actor, values, null_values);
            return id, errors.len == 0, errors;
        }
        return do_upsert_insert_nullable_strings(adapter, table, id, actor, values, null_values);
    }

    let unique_id, has_unique_id = M::TryGet(values, "unique_id");
    let unique_id_null, has_null_flag = M::TryGet(null_values, "unique_id");
    if has_unique_id && !(has_null_flag && unique_id_null) {
        let existing_id, exists, lookup_errors = QId(adapter, table, unique_id);
        if lookup_errors.len > 0 { return 0, false, lookup_errors; }
        if exists && existing_id > 0 {
            let _, errors = do_update_id_nullable_strings(adapter, table, existing_id, actor, values, null_values);
            return existing_id, errors.len == 0, errors;
        }
    }
    return do_upsert_insert_nullable_strings(adapter, table, 0, actor, values, null_values);
}

// DoDelete marks a record deleted and records the acting user. The table name
// is trusted SQL; all values are bound. The caller controls the transaction.
fn DoDelete(adapter: Adapter&, table: const u8[:], id: i64, actor: i64) -> bool, pg::Error[] {
    var params = pg::Params { .. };
    pg::param(params, actor);
    pg::param(params, true);
    pg::param(params, id);
    let affected, errors = Exec(
        adapter,
        str("UPDATE ", table, " SET deleted_by = $1, is_deleted = $2 WHERE id = $3"),
        params,
    );
    return affected > 0, errors;
}

// DoRestore clears the deleted flag and records the restoring user. The table
// name is trusted SQL; all values are bound. The caller controls the transaction.
fn DoRestore(adapter: Adapter&, table: const u8[:], id: i64, actor: i64) -> bool, pg::Error[] {
    var params = pg::Params { .. };
    pg::param(params, false);
    pg::param(params, actor);
    pg::param(params, id);
    let affected, errors = Exec(
        adapter,
        str("UPDATE ", table, " SET is_deleted = $1, restored_by = $2 WHERE id = $3"),
        params,
    );
    return affected > 0, errors;
}

// DoWipeUnwipe dispatches the legacy delete/restore action names. Other
// actions, including save, are no-ops and do not issue SQL.
fn DoWipeUnwipe(
    adapter: Adapter&, action: const u8[:], table: const u8[:], id: i64, actor: i64,
) -> bool, pg::Error[] {
    if action.len == 0 || action == "save" { return false, []; }
    if action == "delete" || S::StartsWith(action, "delete_") {
        return DoDelete(adapter, table, id, actor);
    }
    if action == "restore" || S::StartsWith(action, "restore_") {
        return DoRestore(adapter, table, id, actor);
    }
    return false, [];
}

// DoDelete2 loads the row, invokes caller policy, then soft-deletes it. A
// nonempty policy message is added to the caller-owned Ajax map and prevents
// the write; database errors are returned explicitly.
fn DoDelete2<Validate: fn(Base&) -> u8[>..]>(
    adapter: Adapter&, table: const u8[:], id: i64, actor: i64, ajax: X::Any&,
) -> bool, pg::Error[] {
    var base = Base { .. };
    let _, valid, load_errors = QBaseById(adapter, base, table, id);
    if load_errors.len > 0 || !valid { return false, load_errors; }
    let message = Validate(base);
    if message.len > 0 {
        W2::AjaxError(ajax, message);
        return false, [];
    }
    return BaseDelete(adapter, base, actor);
}

// DoRestore2 loads the row, invokes caller policy, then clears its deleted
// flag. A nonempty policy message prevents the write and is added to Ajax.
fn DoRestore2<Validate: fn(Base&) -> u8[>..]>(
    adapter: Adapter&, table: const u8[:], id: i64, actor: i64, ajax: X::Any&,
) -> bool, pg::Error[] {
    var base = Base { .. };
    let _, valid, load_errors = QBaseById(adapter, base, table, id);
    if load_errors.len > 0 || !valid { return false, load_errors; }
    let message = Validate(base);
    if message.len > 0 {
        W2::AjaxError(ajax, message);
        return false, [];
    }
    return BaseRestore(adapter, base, actor);
}

// QCount wraps a row-returning query in SELECT COUNT(*), matching Go's
// convenience helper. The query is a trusted SQL fragment and takes no args.
fn QCount(adapter: Adapter&, query: const u8[:]) -> i64, bool, pg::Error[] {
    var wrapped: u8[>..] = [];
    wrapped.append("\nSELECT COUNT(*)\nFROM (\n\t");
    wrapped.append(query);
    wrapped.append("\n) count_sq0");
    return QInt(adapter, wrapped);
}

// QId selects a row ID by unique_id. table is a trusted SQL identifier; the
// user value is bound as a parameter.
fn QId(adapter: Adapter&, table: const u8[:], unique_id: const u8[:]) -> i64, bool, pg::Error[] {
    var params = pg::Params { .. };
    pg::param(params, unique_id);
    return QInt(adapter, str("SELECT id FROM ", table, " WHERE unique_id = $1"), params);
}

// QExists checks whether an ID is present in a trusted table identifier.
fn QExists(adapter: Adapter&, table: const u8[:], id: i64) -> bool, bool, pg::Error[] {
    var params = pg::Params { .. };
    pg::param(params, id);
    let count, found, errors = QInt(adapter, str("SELECT COUNT(*) FROM ", table, " WHERE id = $1"), params);
    return count != 0, found, errors;
}

// QUniq returns unique_id for an existing row ID from a trusted table.
fn QUniq(adapter: Adapter&, table: const u8[:], id: i64) -> u8[>..], bool, pg::Error[] {
    var params = pg::Params { .. };
    pg::param(params, id);
    return QStr(adapter, str("SELECT unique_id FROM ", table, " WHERE id = $1"), params);
}

fn QCountChecked(adapter: Adapter&, query: const u8[:]) -> i64, bool, pg::Error[] {
    return QCount(adapter, query);
}

fn QIdChecked(adapter: Adapter&, table: const u8[:], unique_id: const u8[:]) -> i64, bool, pg::Error[] {
    return QId(adapter, table, unique_id);
}

fn QExistsChecked(adapter: Adapter&, table: const u8[:], id: i64) -> bool, bool, pg::Error[] {
    return QExists(adapter, table, id);
}

fn QUniqChecked(adapter: Adapter&, table: const u8[:], id: i64) -> u8[>..], bool, pg::Error[] {
    return QUniq(adapter, table, id);
}

// QBaseJSONById loads the JSONB payload and base metadata used by Go's Base
// helpers. The returned JSON text is owned and can be parsed with
// S::JsonParseTree. Non-positive IDs are treated as missing without a query.
fn QBaseJSONById(
    adapter: Adapter&, table: const u8[:], id: i64,
) -> u8[>..], u8[>..], bool, bool, pg::Error[] {
    var data_json: u8[>..] = [];
    var unique_id: u8[>..] = [];
    var is_deleted = false;
    var found = false;
    if id <= 0 { return data_json, unique_id, is_deleted, found, []; }
    var params = pg::Params { .. };
    pg::param(params, id);
    let _, errors = Query(
        adapter,
        str("SELECT COALESCE(data::text,''), COALESCE(unique_id,''), is_deleted FROM ", table, " WHERE id = $1"),
        params,
    ) { row =>
        if !found {
            found = true;
            for byte in Text(row, 0) { data_json.push(byte); }
            for byte in Text(row, 1) { unique_id.push(byte); }
            if !IsNull(row, 2) { is_deleted = Bool(row, 2); }
        }
    };
    return data_json, unique_id, is_deleted, found, errors;
}

// QBaseJSONByUnique loads the same JSON-backed record selected by unique_id.
// Returned JSON text is owned and can be parsed with S::JsonParseTree.
fn QBaseJSONByUnique(
    adapter: Adapter&, table: const u8[:], unique_id: const u8[:],
) -> u8[>..], i64, bool, bool, pg::Error[] {
    var data_json: u8[>..] = [];
    var id:        i64     = 0;
    var is_deleted = false;
    var found = false;
    if unique_id.len == 0 { return data_json, id, is_deleted, found, []; }
    var params = pg::Params { .. };
    pg::param(params, unique_id);
    let _, errors = Query(
        adapter,
        str("SELECT COALESCE(data::text,''), id, is_deleted FROM ", table, " WHERE unique_id = $1"),
        params,
    ) { row =>
        if !found {
            let record_id, valid_id = Int64(row, 1);
            if valid_id {
                id = record_id;
                found = true;
                for byte in Text(row, 0) { data_json.push(byte); }
                if !IsNull(row, 2) { is_deleted = Bool(row, 2); }
            }
        }
    };
    return data_json, id, is_deleted, found, errors;
}

// DoBaseJSONSave ports Base.Save using serialized JSON as the data value and
// the same ID/unique-ID selection rules as Go. has_unique_id preserves the
// distinction between a missing sql.NullString and a valid empty string.
fn DoBaseJSONSave(
    adapter:       Adapter&, table: const u8[:], id: i64, unique_id: const u8[:],
    has_unique_id: bool, data_json: const u8[:], actor: i64,
) -> i64, bool, pg::Error[] {
    var values = dictionary<const u8[:], const u8[:]> {};
    values.insert("data", data_json);
    if has_unique_id { values.insert("unique_id", unique_id); }
    return DoUpsertStrings(adapter, table, id, actor, values);
}

// BaseInit initializes a caller-owned Base record. The invalid XData value
// represents Go's nil M.SX until a JSON object is loaded or set.
fn BaseInit(base: Base&, table: const u8[:]) {
    base.Id = 0;
    base.Table.clear();
    base.Table.append(table);
    base.UniqueId.clear();
    base.UniqueIdValid = false;
    base.CreatedAtUnixMicros = 0;
    base.CreatedAtValid = false;
    base.UpdatedAtUnixMicros = 0;
    base.UpdatedAtValid = false;
    base.DeletedAtUnixMicros = 0;
    base.DeletedAtValid = false;
    base.RestoredAtUnixMicros = 0;
    base.RestoredAtValid = false;
    base.ModifiedAtUnixMicros = 0;
    base.ModifiedAtValid = false;
    base.CreatedBy = 0;
    base.CreatedByValid = false;
    base.UpdatedBy = 0;
    base.UpdatedByValid = false;
    base.DeletedBy = 0;
    base.DeletedByValid = false;
    base.RestoredBy = 0;
    base.RestoredByValid = false;
    base.IsDeleted = false;
    base.DataJson.clear();
    base.XData = X::AnyInvalid();
}

// BaseDataToMap loads DataJson into an owned X::Any map. Empty text leaves the
// current map intact; JSON null matches Go's nil map. Invalid/non-object JSON
// returns false and resets XData to an empty map, like Go's JsonToMap fallback.
fn BaseDataToMap(base: Base&) -> bool {
    if base.DataJson.len == 0 { return true; }
    if base.DataJson == "null" {
        base.XData = X::AnyInvalid();
        return true;
    }
    let data, valid = X::AnyMapFromJson(base.DataJson);
    if !valid {
        let empty, empty_valid = X::AnyMapFromJson("{}");
        if empty_valid { base.XData = copy(empty); }
        return false;
    }
    base.XData = copy(data);
    return true;
}

// BaseMapToData serializes XData as JSON. An invalid XData value is Go's nil
// map and serializes as null.
fn BaseMapToData(base: Base&) -> bool {
    if !X::AnyIsValid(base.XData) {
        base.DataJson = "null";
        return true;
    }
    if X::AnyKind(base.XData) != X::AnyKindMap { return false; }
    let encoded, valid = X::AnyMapToJson(base.XData);
    if !valid { return false; }
    base.DataJson = copy(encoded);
    return true;
}

fn BaseGetStr(base: Base&, key: const u8[:]) -> u8[>..] {
    let value, found = X::AnyMapGetString(base.XData, key);
    if !found { return []; }
    return X::ToS(value);
}

fn BaseGetBool(base: Base&, key: const u8[:]) -> bool {
    return X::AnyMapGetBoolValue(base.XData, key);
}

fn BaseGetInt(base: Base&, key: const u8[:]) -> i64 {
    return X::AnyMapGetIntValue(base.XData, key);
}

fn BaseGetFloat(base: Base&, key: const u8[:]) -> f64 {
    return X::AnyMapGetFloatValue(base.XData, key);
}

// BaseGetMap and BaseGetArray return owned explicit dynamic values. Missing
// or wrong-kind fields produce empty containers, matching Go's nil results.
fn BaseGetMap(base: Base&, key: const u8[:]) -> X::Any {
    let value, found = X::AnyMapGetString(base.XData, key);
    if found {
        let map, valid = X::ToMSX(value);
        if valid { return map; }
    }
    let empty, _valid = X::AnyMapFromJson("{}");
    return empty;
}

// BaseGetMSX and BaseGetArr preserve the Go Base accessor names while
// returning Goose's explicit X::Any map and array representations.
fn BaseGetMSX(base: Base&, key: const u8[:]) -> X::Any {
    return BaseGetMap(base, key);
}

fn BaseGetArray(base: Base&, key: const u8[:]) -> X::Any {
    let value, found = X::AnyMapGetString(base.XData, key);
    if found && X::AnyKind(value) == X::AnyKindArray { return value; }
    return X::AnyEmptyArray();
}

fn BaseGetArr(base: Base&, key: const u8[:]) -> X::Any {
    return BaseGetArray(base, key);
}

fn BaseGetId(base: Base&) -> i64 { return base.Id; }

fn BaseGetUniqueId(base: Base&) -> u8[>..] {
    var result: u8[>..] = [];
    result.append(base.UniqueId);
    return result;
}

// BaseSetVal replaces a JSON map field. Callers construct values with X::Any
// constructors so heterogeneous values stay explicit in Goose.
fn BaseSetVal(base: Base&, key: const u8[:], value: X::Any&) -> bool {
    if !X::AnyIsValid(base.XData) {
        let empty, valid = X::AnyMapFromJson("{}");
        if !valid { return false; }
        base.XData = copy(empty);
    }
    return X::AnyMapSetString(base.XData, key, value);
}

fn base_read_nullable_timestamp(base: Base&, row: pg::Row, index: i64) -> bool {
    if IsNull(row, index) { return true; }
    let value, valid = TimestampUnixMicros(row, index);
    if !valid { return false; }
    if index == 2 { base.CreatedAtUnixMicros = value; base.CreatedAtValid = true; }
    else if index == 3 { base.UpdatedAtUnixMicros = value; base.UpdatedAtValid = true; }
    else if index == 4 { base.DeletedAtUnixMicros = value; base.DeletedAtValid = true; }
    else if index == 5 { base.RestoredAtUnixMicros = value; base.RestoredAtValid = true; }
    else if index == 6 { base.ModifiedAtUnixMicros = value; base.ModifiedAtValid = true; }
    else { return false; }
    return true;
}

fn base_read_nullable_integer(base: Base&, row: pg::Row, index: i64) -> bool {
    if IsNull(row, index) { return true; }
    let value, valid = Int64(row, index);
    if !valid { return false; }
    if index == 7 { base.CreatedBy = value; base.CreatedByValid = true; }
    else if index == 8 { base.UpdatedBy = value; base.UpdatedByValid = true; }
    else if index == 9 { base.DeletedBy = value; base.DeletedByValid = true; }
    else if index == 10 { base.RestoredBy = value; base.RestoredByValid = true; }
    else { return false; }
    return true;
}

fn base_read_row(base: Base&, row: pg::Row) -> bool {
    if FieldCount(row) != 13 { return false; }
    let id, id_valid = Int64(row, 0);
    if !id_valid { return false; }
    base.Id = id;
    base.UniqueIdValid = !IsNull(row, 1);
    base.UniqueId.clear();
    if base.UniqueIdValid { base.UniqueId.append(Text(row, 1)); }
    for index in [2, 3, 4, 5, 6] {
        if !base_read_nullable_timestamp(base, row, index) { return false; }
    }
    for index in [7, 8, 9, 10] {
        if !base_read_nullable_integer(base, row, index) { return false; }
    }
    base.IsDeleted = !IsNull(row, 11) && Bool(row, 11);
    base.DataJson.clear();
    base.DataJson.append(Text(row, 12));
    return true;
}

const base_select_columns: u8[:] = "id, unique_id, created_at, updated_at, deleted_at, restored_at, modified_at, created_by, updated_by, deleted_by, restored_by, is_deleted, COALESCE(data::text,'')";

// QBaseById and QBaseByUnique load one Base record. found is separate from
// valid so malformed JSON or timestamp text is distinguishable from no row.
fn QBaseById(adapter: Adapter&, base: Base&, table: const u8[:], id: i64) -> bool, bool, pg::Error[] {
    BaseInit(base, table);
    if id <= 0 { return false, true, []; }
    var params = pg::Params { .. };
    pg::param(params, id);
    var found = false;
    var row_valid = true;
    let _, errors = Query(adapter, str("SELECT ", base_select_columns, " FROM ", table, " WHERE id = $1"), params) { row =>
        if !found { found = true; row_valid = base_read_row(base, row); }
    };
    let data_valid = !found || BaseDataToMap(base);
    return found, row_valid && data_valid && errors.len == 0, errors;
}

fn QBaseByUnique(adapter: Adapter&, base: Base&, table: const u8[:], unique_id: const u8[:]) -> bool, bool, pg::Error[] {
    BaseInit(base, table);
    if unique_id.len == 0 { return false, true, []; }
    var params = pg::Params { .. };
    pg::param(params, unique_id);
    var found = false;
    var row_valid = true;
    let _, errors = Query(adapter, str("SELECT ", base_select_columns, " FROM ", table, " WHERE unique_id = $1"), params) { row =>
        if !found { found = true; row_valid = base_read_row(base, row); }
    };
    let data_valid = !found || BaseDataToMap(base);
    return found, row_valid && data_valid && errors.len == 0, errors;
}

fn BaseSave(adapter: Adapter&, base: Base&, actor: i64) -> bool, pg::Error[] {
    if !BaseMapToData(base) { return false, []; }
    let saved_id, saved, errors = DoBaseJSONSave(
        adapter, base.Table, base.Id, base.UniqueId, base.UniqueIdValid, base.DataJson, actor,
    );
    if saved && errors.len == 0 { base.Id = saved_id; }
    return saved && errors.len == 0, errors;
}

fn BaseDelete(adapter: Adapter&, base: Base&, actor: i64) -> bool, pg::Error[] {
    let deleted, errors = DoDelete(adapter, base.Table, base.Id, actor);
    if deleted && errors.len == 0 { base.IsDeleted = true; }
    return deleted, errors;
}

fn BaseRestore(adapter: Adapter&, base: Base&, actor: i64) -> bool, pg::Error[] {
    let restored, errors = DoRestore(adapter, base.Table, base.Id, actor);
    if restored && errors.len == 0 { base.IsDeleted = false; }
    return restored, errors;
}

// ViewExists checks information_schema.views using a bound table name.
fn ViewExists(adapter: Adapter&, view_name: const u8[:]) -> bool, bool, pg::Error[] {
    var params = pg::Params { .. };
    pg::param(params, view_name);
    let count, found, errors = QInt(
        adapter,
        "SELECT COALESCE((SELECT COUNT(*) FROM information_schema.views WHERE table_name = $1),0)",
        params,
    );
    return count > 0, found, errors;
}

// TableExists checks information_schema.tables using a bound table name.
// Like the Go helper, this view also reports views as existing tables.
fn TableExists(adapter: Adapter&, table_name: const u8[:]) -> bool, bool, pg::Error[] {
    var params = pg::Params { .. };
    pg::param(params, table_name);
    let count, found, errors = QInt(
        adapter,
        "SELECT COALESCE((SELECT COUNT(*) FROM information_schema.tables WHERE table_name = $1),0)",
        params,
    );
    return count > 0, found, errors;
}

fn InitTriggerChecked(adapter: Adapter&) -> pg::Error[] {
    return InitTrigger(adapter);
}

fn InitFunctionsChecked(adapter: Adapter&) -> pg::Error[] {
    return InitFunctions(adapter);
}

fn CreateBaseTableChecked(
    adapter: Adapter&, name: const u8[:], users_table: const u8[:],
) -> pg::Error[] {
    return CreateBaseTable(adapter, name, users_table);
}

fn FixSerialSequenceChecked(adapter: Adapter&, table: const u8[:]) -> pg::Error[] {
    return FixSerialSequence(adapter, table);
}

fn QBaseChecked(
    adapter: Adapter&, base: Base&, table: const u8[:], id: i64,
) -> bool, bool, pg::Error[] {
    return QBaseById(adapter, base, table, id);
}

fn QBaseUniqChecked(
    adapter: Adapter&, base: Base&, table: const u8[:], unique_id: const u8[:],
) -> bool, bool, pg::Error[] {
    return QBaseByUnique(adapter, base, table, unique_id);
}

fn ViewExistsChecked(adapter: Adapter&, view_name: const u8[:]) -> bool, bool, pg::Error[] {
    return ViewExists(adapter, view_name);
}

fn TableExistsChecked(adapter: Adapter&, table_name: const u8[:]) -> bool, bool, pg::Error[] {
    return TableExists(adapter, table_name);
}

// QFloat reads the first column of the first row as a float64. The returned
// value is copied before Query's row buffer expires.
fn QFloat(adapter: Adapter&, sql: const u8[:]) -> f64, bool, pg::Error[] {
    var value = 0.0;
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql) { row =>
        if !seen {
            seen = true;
            valid = !IsNull(row, 0);
            if valid { value = Float64(row, 0); }
        }
    };
    return value, seen && valid, errors;
}

fn QFloat(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> f64, bool, pg::Error[] {
    var value = 0.0;
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql, params) { row =>
        if !seen {
            seen = true;
            valid = !IsNull(row, 0);
            if valid { value = Float64(row, 0); }
        }
    };
    return value, seen && valid, errors;
}

fn QFloatChecked(adapter: Adapter&, sql: const u8[:]) -> f64, bool, pg::Error[] {
    return QFloat(adapter, sql);
}

fn QFloatChecked(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> f64, bool, pg::Error[] {
    return QFloat(adapter, sql, params);
}

// QBool reads the first column of the first row as a boolean.
fn QBool(adapter: Adapter&, sql: const u8[:]) -> bool, bool, pg::Error[] {
    var value = false;
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql) { row =>
        if !seen {
            seen = true;
            valid = !IsNull(row, 0);
            if valid { value = Bool(row, 0); }
        }
    };
    return value, seen && valid, errors;
}

fn QBool(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> bool, bool, pg::Error[] {
    var value = false;
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql, params) { row =>
        if !seen {
            seen = true;
            valid = !IsNull(row, 0);
            if valid { value = Bool(row, 0); }
        }
    };
    return value, seen && valid, errors;
}

fn QBoolChecked(adapter: Adapter&, sql: const u8[:]) -> bool, bool, pg::Error[] {
    return QBool(adapter, sql);
}

fn QBoolChecked(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> bool, bool, pg::Error[] {
    return QBool(adapter, sql, params);
}

// QStr copies the first column of the first row into owned storage. It is
// therefore safe to keep after Query returns, unlike Pg::Text(row, index).
fn QStr(adapter: Adapter&, sql: const u8[:]) -> u8[>..], bool, pg::Error[] {
    var value: u8[>..] = [];
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql) { row =>
        if !seen {
            seen = true;
            valid = !IsNull(row, 0);
            if valid {
                for byte in Text(row, 0) { value.push(byte); }
            }
        }
    };
    return value, seen && valid, errors;
}

fn QStr(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> u8[>..], bool, pg::Error[] {
    var value: u8[>..] = [];
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql, params) { row =>
        if !seen {
            seen = true;
            valid = !IsNull(row, 0);
            if valid {
                for byte in Text(row, 0) { value.push(byte); }
            }
        }
    };
    return value, seen && valid, errors;
}

fn QStrChecked(adapter: Adapter&, sql: const u8[:]) -> u8[>..], bool, pg::Error[] {
    return QStr(adapter, sql);
}

fn QStrChecked(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> u8[>..], bool, pg::Error[] {
    return QStr(adapter, sql, params);
}

// QIntArr copies the first column of each row into a typed array. Invalid or
// NULL cells become zero and make the returned validity flag false.
fn QIntArr(adapter: Adapter&, sql: const u8[:]) -> i64[>..], bool, pg::Error[] {
    var values: i64[>..] = [];
    var valid = true;
    let _, errors = Query(adapter, sql) { row =>
        let value, value_ok = Int64(row, 0);
        values.push(if value_ok { value } else { 0 });
        if !value_ok { valid = false; }
    };
    return values, valid && errors.len == 0, errors;
}

fn QIntArr(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> i64[>..], bool, pg::Error[] {
    var values: i64[>..] = [];
    var valid = true;
    let _, errors = Query(adapter, sql, params) { row =>
        let value, value_ok = Int64(row, 0);
        values.push(if value_ok { value } else { 0 });
        if !value_ok { valid = false; }
    };
    return values, valid && errors.len == 0, errors;
}

// QStrArr copies the first column of each row into owned StringList
// storage. NULL cells become empty strings and make the validity flag false.
fn QStrArr(adapter: Adapter&, sql: const u8[:]) -> A::StringList, bool, pg::Error[] {
    var values = A::NewStringList();
    var valid = true;
    let _, errors = Query(adapter, sql) { row =>
        if IsNull(row, 0) {
            A::StringListPush(values, []);
            valid = false;
        } else { A::StringListPush(values, Text(row, 0)); }
    };
    return values, valid && errors.len == 0, errors;
}

fn QStrArr(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> A::StringList, bool, pg::Error[] {
    var values = A::NewStringList();
    var valid = true;
    let _, errors = Query(adapter, sql, params) { row =>
        if IsNull(row, 0) {
            A::StringListPush(values, []);
            valid = false;
        } else { A::StringListPush(values, Text(row, 0)); }
    };
    return values, valid && errors.len == 0, errors;
}

fn QIntArrChecked(adapter: Adapter&, sql: const u8[:]) -> i64[>..], bool, pg::Error[] {
    return QIntArr(adapter, sql);
}

fn QIntArrChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&,
) -> i64[>..], bool, pg::Error[] {
    return QIntArr(adapter, sql, params);
}

fn QStrArrChecked(adapter: Adapter&, sql: const u8[:]) -> A::StringList, bool, pg::Error[] {
    return QStrArr(adapter, sql);
}

fn QStrArrChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&,
) -> A::StringList, bool, pg::Error[] {
    return QStrArr(adapter, sql, params);
}

// QIntCountMap counts each integer returned in the first and only column.
// Invalid, NULL, or multi-column rows retain Go's zero-value key behavior and
// make the returned validity flag false.
fn QIntCountMap(adapter: Adapter&, sql: const u8[:]) -> dictionary<i64, i64>, bool, pg::Error[] {
    var values = dictionary<i64, i64> {};
    var valid = true;
    let _, errors = Query(adapter, sql) { row =>
        let value, value_ok = Int64(row, 0);
        let key = if FieldCount(row) == 1 && value_ok { value } else { 0 };
        values.insert(key, M::GetOr(values, key, 0) + 1);
        if FieldCount(row) != 1 || !value_ok { valid = false; }
    };
    return values, valid && errors.len == 0, errors;
}

fn QIntCountMap(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> dictionary<i64, i64>, bool, pg::Error[] {
    var values = dictionary<i64, i64> {};
    var valid = true;
    let _, errors = Query(adapter, sql, params) { row =>
        let value, value_ok = Int64(row, 0);
        let key = if FieldCount(row) == 1 && value_ok { value } else { 0 };
        values.insert(key, M::GetOr(values, key, 0) + 1);
        if FieldCount(row) != 1 || !value_ok { valid = false; }
    };
    return values, valid && errors.len == 0, errors;
}

fn copy_pg_map_key(key: const u8[:], backing: u8[>..]&) -> const u8[:] {
    let start = backing.len;
    for byte in key { backing.push(byte); }
    return backing[start..backing.len];
}

// QStrCountMap counts each string returned in the first and only column.
// String keys are copied into caller-owned key_storage, which must be retained
// for as long as the map is used. Invalid or NULL rows count under the empty-
// string zero value, matching Go's ignored Scan error behavior.
fn QStrCountMap(adapter: Adapter&, sql: const u8[:], key_storage: u8[>..]&) -> dictionary<const u8[:], i64>, bool, pg::Error[] {
    var values = dictionary<const u8[:], i64> {};
    var valid = true;
    let _, errors = Query(adapter, sql) { row =>
        if FieldCount(row) == 1 && !IsNull(row, 0) {
            let key = copy_pg_map_key(Text(row, 0), key_storage);
            values.insert(key, M::GetOr(values, key, 0) + 1);
        } else {
            let key: const u8[:] = "";
            values.insert(key, M::GetOr(values, key, 0) + 1);
            valid = false;
        }
    };
    return values, valid && errors.len == 0, errors;
}

fn QStrCountMap(adapter: Adapter&, sql: const u8[:], params: const pg::Params&, key_storage: u8[>..]&) -> dictionary<const u8[:], i64>, bool, pg::Error[] {
    var values = dictionary<const u8[:], i64> {};
    var valid = true;
    let _, errors = Query(adapter, sql, params) { row =>
        if FieldCount(row) == 1 && !IsNull(row, 0) {
            let key = copy_pg_map_key(Text(row, 0), key_storage);
            values.insert(key, M::GetOr(values, key, 0) + 1);
        } else {
            let key: const u8[:] = "";
            values.insert(key, M::GetOr(values, key, 0) + 1);
            valid = false;
        }
    };
    return values, valid && errors.len == 0, errors;
}

// QIntBoolMap returns every integer from the first and only column as a set.
// Like Go's loop, a scan failure reuses the preceding key and makes validity
// false; the initial key is zero.
fn QIntBoolMap(adapter: Adapter&, sql: const u8[:]) -> dictionary<i64, bool>, bool, pg::Error[] {
    var values = dictionary<i64, bool> {};
    var key: i64 = 0;
    var valid = true;
    let _, errors = Query(adapter, sql) { row =>
        let value, value_ok = Int64(row, 0);
        if FieldCount(row) == 1 && value_ok { key = value; }
        else { valid = false; }
        values.insert(key, true);
    };
    return values, valid && errors.len == 0, errors;
}

fn QIntBoolMap(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> dictionary<i64, bool>, bool, pg::Error[] {
    var values = dictionary<i64, bool> {};
    var key: i64 = 0;
    var valid = true;
    let _, errors = Query(adapter, sql, params) { row =>
        let value, value_ok = Int64(row, 0);
        if FieldCount(row) == 1 && value_ok { key = value; }
        else { valid = false; }
        values.insert(key, true);
    };
    return values, valid && errors.len == 0, errors;
}

// QStrBoolMap returns every string from the first and only column as a set.
// String keys are copied into caller-owned key_storage, which must outlive the
// returned map. Like Go's loop, scan failures reuse the preceding key; the
// initial key is empty, and validity reports the failure.
fn QStrBoolMap(adapter: Adapter&, sql: const u8[:], key_storage: u8[>..]&) -> dictionary<const u8[:], bool>, bool, pg::Error[] {
    var values = dictionary<const u8[:], bool> {};
    var key_start = key_storage.len;
    var key_end = key_start;
    var valid = true;
    let _, errors = Query(adapter, sql) { row =>
        if FieldCount(row) == 1 && !IsNull(row, 0) {
            key_start = key_storage.len;
            let _ = copy_pg_map_key(Text(row, 0), key_storage);
            key_end = key_storage.len;
        } else {
            valid = false;
        }
        let key = key_storage[key_start..key_end];
        values.insert(key, true);
    };
    return values, valid && errors.len == 0, errors;
}

fn QStrBoolMap(adapter: Adapter&, sql: const u8[:], params: const pg::Params&, key_storage: u8[>..]&) -> dictionary<const u8[:], bool>, bool, pg::Error[] {
    var values = dictionary<const u8[:], bool> {};
    var key_start = key_storage.len;
    var key_end = key_start;
    var valid = true;
    let _, errors = Query(adapter, sql, params) { row =>
        if FieldCount(row) == 1 && !IsNull(row, 0) {
            key_start = key_storage.len;
            let _ = copy_pg_map_key(Text(row, 0), key_storage);
            key_end = key_storage.len;
        } else {
            valid = false;
        }
        let key = key_storage[key_start..key_end];
        values.insert(key, true);
    };
    return values, valid && errors.len == 0, errors;
}

fn QIntCountMapChecked(adapter: Adapter&, sql: const u8[:]) -> dictionary<i64, i64>, bool, pg::Error[] {
    return QIntCountMap(adapter, sql);
}

fn QIntCountMapChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&,
) -> dictionary<i64, i64>, bool, pg::Error[] {
    return QIntCountMap(adapter, sql, params);
}

fn QStrCountMapChecked(
    adapter: Adapter&, sql: const u8[:], key_storage: u8[>..]&,
) -> dictionary<const u8[:], i64>, bool, pg::Error[] {
    return QStrCountMap(adapter, sql, key_storage);
}

fn QStrCountMapChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, key_storage: u8[>..]&,
) -> dictionary<const u8[:], i64>, bool, pg::Error[] {
    return QStrCountMap(adapter, sql, params, key_storage);
}

fn QIntBoolMapChecked(adapter: Adapter&, sql: const u8[:]) -> dictionary<i64, bool>, bool, pg::Error[] {
    return QIntBoolMap(adapter, sql);
}

fn QIntBoolMapChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&,
) -> dictionary<i64, bool>, bool, pg::Error[] {
    return QIntBoolMap(adapter, sql, params);
}

fn QStrBoolMapChecked(
    adapter: Adapter&, sql: const u8[:], key_storage: u8[>..]&,
) -> dictionary<const u8[:], bool>, bool, pg::Error[] {
    return QStrBoolMap(adapter, sql, key_storage);
}

fn QStrBoolMapChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, key_storage: u8[>..]&,
) -> dictionary<const u8[:], bool>, bool, pg::Error[] {
    return QStrBoolMap(adapter, sql, params, key_storage);
}

// QIntIntMap maps the first integer column to the second. Duplicate keys keep
// the last row, matching the Go map helper; failed scans leave zero values.
fn QIntIntMap(adapter: Adapter&, sql: const u8[:]) -> dictionary<i64, i64>, bool, pg::Error[] {
    var values = dictionary<i64, i64> {};
    var valid = true;
    let _, errors = Query(adapter, sql) { row =>
        var key:   i64 = 0;
        var value: i64 = 0;
        if FieldCount(row) == 2 {
            let parsed_key, key_ok = Int64(row, 0);
            if key_ok {
                key = parsed_key;
                let parsed_value, value_ok = Int64(row, 1);
                if value_ok { value = parsed_value; }
                else { valid = false; }
            } else { valid = false; }
        } else { valid = false; }
        values.insert(key, value);
    };
    return values, valid && errors.len == 0, errors;
}

fn QIntIntMap(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> dictionary<i64, i64>, bool, pg::Error[] {
    var values = dictionary<i64, i64> {};
    var valid = true;
    let _, errors = Query(adapter, sql, params) { row =>
        var key:   i64 = 0;
        var value: i64 = 0;
        if FieldCount(row) == 2 {
            let parsed_key, key_ok = Int64(row, 0);
            if key_ok {
                key = parsed_key;
                let parsed_value, value_ok = Int64(row, 1);
                if value_ok { value = parsed_value; }
                else { valid = false; }
            } else { valid = false; }
        } else { valid = false; }
        values.insert(key, value);
    };
    return values, valid && errors.len == 0, errors;
}

// QIntStrMap maps integer keys to copied text values. Duplicate keys keep the
// last row. text_storage must outlive the returned map's string values.
fn QIntStrMap(adapter: Adapter&, sql: const u8[:], text_storage: u8[>..]&) -> dictionary<i64, const u8[:]>, bool, pg::Error[] {
    var values = dictionary<i64, const u8[:]> {};
    var valid = true;
    let _, errors = Query(adapter, sql) { row =>
        var key: i64 = 0;
        var value_start = text_storage.len;
        var value_end = value_start;
        if FieldCount(row) == 2 {
            let parsed_key, key_ok = Int64(row, 0);
            if key_ok {
                key = parsed_key;
                if !IsNull(row, 1) {
                    value_start = text_storage.len;
                    let _ = copy_pg_map_key(Text(row, 1), text_storage);
                    value_end = text_storage.len;
                } else { valid = false; }
            } else { valid = false; }
        } else { valid = false; }
        values.insert(key, text_storage[value_start..value_end]);
    };
    return values, valid && errors.len == 0, errors;
}

fn QIntStrMap(adapter: Adapter&, sql: const u8[:], params: const pg::Params&, text_storage: u8[>..]&) -> dictionary<i64, const u8[:]>, bool, pg::Error[] {
    var values = dictionary<i64, const u8[:]> {};
    var valid = true;
    let _, errors = Query(adapter, sql, params) { row =>
        var key: i64 = 0;
        var value_start = text_storage.len;
        var value_end = value_start;
        if FieldCount(row) == 2 {
            let parsed_key, key_ok = Int64(row, 0);
            if key_ok {
                key = parsed_key;
                if !IsNull(row, 1) {
                    value_start = text_storage.len;
                    let _ = copy_pg_map_key(Text(row, 1), text_storage);
                    value_end = text_storage.len;
                } else { valid = false; }
            } else { valid = false; }
        } else { valid = false; }
        values.insert(key, text_storage[value_start..value_end]);
    };
    return values, valid && errors.len == 0, errors;
}

// QStrStrMap maps copied text keys to copied text values. Duplicate keys keep
// the last row. text_storage must outlive all strings in the returned map.
fn QStrStrMap(adapter: Adapter&, sql: const u8[:], text_storage: u8[>..]&) -> dictionary<const u8[:], const u8[:]>, bool, pg::Error[] {
    var values = dictionary<const u8[:], const u8[:]> {};
    var valid = true;
    let _, errors = Query(adapter, sql) { row =>
        var key_start = text_storage.len;
        var key_end = key_start;
        var value_start = text_storage.len;
        var value_end = value_start;
        if FieldCount(row) == 2 {
            if !IsNull(row, 0) {
                key_start = text_storage.len;
                let _ = copy_pg_map_key(Text(row, 0), text_storage);
                key_end = text_storage.len;
                if !IsNull(row, 1) {
                    value_start = text_storage.len;
                    let _ = copy_pg_map_key(Text(row, 1), text_storage);
                    value_end = text_storage.len;
                } else { valid = false; }
            } else { valid = false; }
        } else { valid = false; }
        values.insert(text_storage[key_start..key_end], text_storage[value_start..value_end]);
    };
    return values, valid && errors.len == 0, errors;
}

fn QStrStrMap(adapter: Adapter&, sql: const u8[:], params: const pg::Params&, text_storage: u8[>..]&) -> dictionary<const u8[:], const u8[:]>, bool, pg::Error[] {
    var values = dictionary<const u8[:], const u8[:]> {};
    var valid = true;
    let _, errors = Query(adapter, sql, params) { row =>
        var key_start = text_storage.len;
        var key_end = key_start;
        var value_start = text_storage.len;
        var value_end = value_start;
        if FieldCount(row) == 2 {
            if !IsNull(row, 0) {
                key_start = text_storage.len;
                let _ = copy_pg_map_key(Text(row, 0), text_storage);
                key_end = text_storage.len;
                if !IsNull(row, 1) {
                    value_start = text_storage.len;
                    let _ = copy_pg_map_key(Text(row, 1), text_storage);
                    value_end = text_storage.len;
                } else { valid = false; }
            } else { valid = false; }
        } else { valid = false; }
        values.insert(text_storage[key_start..key_end], text_storage[value_start..value_end]);
    };
    return values, valid && errors.len == 0, errors;
}

// QStrIntMap maps copied text keys to integer values. Duplicate keys keep the
// last row. key_storage must outlive the returned map's string keys.
fn QStrIntMap(adapter: Adapter&, sql: const u8[:], key_storage: u8[>..]&) -> dictionary<const u8[:], i64>, bool, pg::Error[] {
    var values = dictionary<const u8[:], i64> {};
    var valid = true;
    let _, errors = Query(adapter, sql) { row =>
        var key_start = key_storage.len;
        var key_end = key_start;
        var value: i64 = 0;
        if FieldCount(row) == 2 {
            if !IsNull(row, 0) {
                key_start = key_storage.len;
                let _ = copy_pg_map_key(Text(row, 0), key_storage);
                key_end = key_storage.len;
                let parsed_value, value_ok = Int64(row, 1);
                if value_ok { value = parsed_value; }
                else { valid = false; }
            } else { valid = false; }
        } else { valid = false; }
        values.insert(key_storage[key_start..key_end], value);
    };
    return values, valid && errors.len == 0, errors;
}

fn QStrIntMap(adapter: Adapter&, sql: const u8[:], params: const pg::Params&, key_storage: u8[>..]&) -> dictionary<const u8[:], i64>, bool, pg::Error[] {
    var values = dictionary<const u8[:], i64> {};
    var valid = true;
    let _, errors = Query(adapter, sql, params) { row =>
        var key_start = key_storage.len;
        var key_end = key_start;
        var value: i64 = 0;
        if FieldCount(row) == 2 {
            if !IsNull(row, 0) {
                key_start = key_storage.len;
                let _ = copy_pg_map_key(Text(row, 0), key_storage);
                key_end = key_storage.len;
                let parsed_value, value_ok = Int64(row, 1);
                if value_ok { value = parsed_value; }
                else { valid = false; }
            } else { valid = false; }
        } else { valid = false; }
        values.insert(key_storage[key_start..key_end], value);
    };
    return values, valid && errors.len == 0, errors;
}

fn QIntIntMapChecked(
    adapter: Adapter&, sql: const u8[:],
) -> dictionary<i64, i64>, bool, pg::Error[] {
    return QIntIntMap(adapter, sql);
}

fn QIntIntMapChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&,
) -> dictionary<i64, i64>, bool, pg::Error[] {
    return QIntIntMap(adapter, sql, params);
}

fn QIntStrMapChecked(
    adapter: Adapter&, sql: const u8[:], text_storage: u8[>..]&,
) -> dictionary<i64, const u8[:]>, bool, pg::Error[] {
    return QIntStrMap(adapter, sql, text_storage);
}

fn QIntStrMapChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, text_storage: u8[>..]&,
) -> dictionary<i64, const u8[:]>, bool, pg::Error[] {
    return QIntStrMap(adapter, sql, params, text_storage);
}

fn QStrIntMapChecked(
    adapter: Adapter&, sql: const u8[:], key_storage: u8[>..]&,
) -> dictionary<const u8[:], i64>, bool, pg::Error[] {
    return QStrIntMap(adapter, sql, key_storage);
}

fn QStrIntMapChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, key_storage: u8[>..]&,
) -> dictionary<const u8[:], i64>, bool, pg::Error[] {
    return QStrIntMap(adapter, sql, params, key_storage);
}

fn QStrStrMapChecked(
    adapter: Adapter&, sql: const u8[:], text_storage: u8[>..]&,
) -> dictionary<const u8[:], const u8[:]>, bool, pg::Error[] {
    return QStrStrMap(adapter, sql, text_storage);
}

fn QStrStrMapChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, text_storage: u8[>..]&,
) -> dictionary<const u8[:], const u8[:]>, bool, pg::Error[] {
    return QStrStrMap(adapter, sql, params, text_storage);
}

fn JsonIntArrayText(text: const u8[:]) -> i64[>..], bool {
    var values: i64[>..] = [];
    var tree = S::JsonTree { .. };
    if !S::JsonParseTree(tree, text) { return values, false; }
    let root = S::JsonTreeRoot(tree);
    if S::JsonTreeKind(root) != S::JSON_KIND_ARRAY { return values, false; }

    S::JsonTreeEach(root) { item =>
        var value: i64 = 0;
        match S::JsonTreeKind(item) {
            S::JSON_KIND_INT => {
                let parsed, ok = S::JsonTreeAsInt(item);
                if ok { value = X::ToI(parsed); }
            },
            S::JSON_KIND_NUMBER => {
                let parsed, ok = S::JsonTreeAsFloat(item);
                if ok { value = X::ToI(parsed); }
            },
            S::JSON_KIND_STRING => {
                let parsed, ok = S::JsonTreeAsString(item);
                if ok { value = X::ToI(parsed); }
            },
            S::JSON_KIND_BOOL => {
                let parsed, ok = S::JsonTreeAsBool(item);
                if ok { value = X::ToI(parsed); }
            },
            _ => {},
        }
        values.push(value);
    };
    return values, true;
}

// QJsonIntArr reads the first column of the first row as a JSON integer array.
// It returns an empty array and false for missing, NULL, or invalid JSON data.
fn QJsonIntArr(adapter: Adapter&, sql: const u8[:]) -> i64[>..], bool, pg::Error[] {
    var values: i64[>..] = [];
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql) { row =>
        if !seen {
            seen = true;
            if !IsNull(row, 0) {
                values, valid = JsonIntArrayText(Text(row, 0));
            }
        }
    };
    return values, seen && valid && errors.len == 0, errors;
}

fn QJsonIntArr(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> i64[>..], bool, pg::Error[] {
    var values: i64[>..] = [];
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql, params) { row =>
        if !seen {
            seen = true;
            if !IsNull(row, 0) {
                values, valid = JsonIntArrayText(Text(row, 0));
            }
        }
    };
    return values, seen && valid && errors.len == 0, errors;
}

fn QJsonIntArrChecked(adapter: Adapter&, sql: const u8[:]) -> i64[>..], bool, pg::Error[] {
    return QJsonIntArr(adapter, sql);
}

fn QJsonIntArrChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&,
) -> i64[>..], bool, pg::Error[] {
    return QJsonIntArr(adapter, sql, params);
}

fn copy_text_to_owned(text: const u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    for byte in text { result.push(byte); }
    return result;
}

// QIntStr and the related tuple readers copy the first row's values before the
// PostgreSQL driver's row buffer expires. `found` is false for no row, NULL,
// or a value that cannot be converted to the requested type.
fn QIntStr(adapter: Adapter&, sql: const u8[:]) -> i64, u8[>..], bool, pg::Error[] {
    var integer: i64     = 0;
    var text:    u8[>..] = [];
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql) { row =>
        if !seen {
            seen = true;
            if FieldCount(row) == 2 {
                let parsed, integer_ok = Int64(row, 0);
                if integer_ok && !IsNull(row, 1) {
                    integer = parsed;
                    text = copy_text_to_owned(Text(row, 1));
                    valid = true;
                }
            }
        }
    };
    return integer, text, seen && valid && errors.len == 0, errors;
}

fn QIntStr(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> i64, u8[>..], bool, pg::Error[] {
    var integer: i64     = 0;
    var text:    u8[>..] = [];
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql, params) { row =>
        if !seen {
            seen = true;
            if FieldCount(row) == 2 {
                let parsed, integer_ok = Int64(row, 0);
                if integer_ok && !IsNull(row, 1) {
                    integer = parsed;
                    text = copy_text_to_owned(Text(row, 1));
                    valid = true;
                }
            }
        }
    };
    return integer, text, seen && valid && errors.len == 0, errors;
}

fn QStrInt(adapter: Adapter&, sql: const u8[:]) -> u8[>..], i64, bool, pg::Error[] {
    var text:    u8[>..] = [];
    var integer: i64     = 0;
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql) { row =>
        if !seen {
            seen = true;
            if FieldCount(row) == 2 && !IsNull(row, 0) {
                let parsed, integer_ok = Int64(row, 1);
                if integer_ok {
                    text = copy_text_to_owned(Text(row, 0));
                    integer = parsed;
                    valid = true;
                }
            }
        }
    };
    return text, integer, seen && valid && errors.len == 0, errors;
}

fn QStrInt(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> u8[>..], i64, bool, pg::Error[] {
    var text:    u8[>..] = [];
    var integer: i64     = 0;
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql, params) { row =>
        if !seen {
            seen = true;
            if FieldCount(row) == 2 && !IsNull(row, 0) {
                let parsed, integer_ok = Int64(row, 1);
                if integer_ok {
                    text = copy_text_to_owned(Text(row, 0));
                    integer = parsed;
                    valid = true;
                }
            }
        }
    };
    return text, integer, seen && valid && errors.len == 0, errors;
}

fn QStrStr(adapter: Adapter&, sql: const u8[:]) -> u8[>..], u8[>..], bool, pg::Error[] {
    var first:  u8[>..] = [];
    var second: u8[>..] = [];
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql) { row =>
        if !seen {
            seen = true;
            if FieldCount(row) == 2 && !IsNull(row, 0) && !IsNull(row, 1) {
                first = copy_text_to_owned(Text(row, 0));
                second = copy_text_to_owned(Text(row, 1));
                valid = true;
            }
        }
    };
    return first, second, seen && valid && errors.len == 0, errors;
}

fn QStrStr(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> u8[>..], u8[>..], bool, pg::Error[] {
    var first:  u8[>..] = [];
    var second: u8[>..] = [];
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql, params) { row =>
        if !seen {
            seen = true;
            if FieldCount(row) == 2 && !IsNull(row, 0) && !IsNull(row, 1) {
                first = copy_text_to_owned(Text(row, 0));
                second = copy_text_to_owned(Text(row, 1));
                valid = true;
            }
        }
    };
    return first, second, seen && valid && errors.len == 0, errors;
}

fn QIntStrChecked(adapter: Adapter&, sql: const u8[:]) -> i64, u8[>..], bool, pg::Error[] {
    return QIntStr(adapter, sql);
}

fn QIntStrChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&,
) -> i64, u8[>..], bool, pg::Error[] {
    return QIntStr(adapter, sql, params);
}

fn QStrIntChecked(adapter: Adapter&, sql: const u8[:]) -> u8[>..], i64, bool, pg::Error[] {
    return QStrInt(adapter, sql);
}

fn QStrIntChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&,
) -> u8[>..], i64, bool, pg::Error[] {
    return QStrInt(adapter, sql, params);
}

fn QStrStrChecked(adapter: Adapter&, sql: const u8[:]) -> u8[>..], u8[>..], bool, pg::Error[] {
    return QStrStr(adapter, sql);
}

fn QStrStrChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&,
) -> u8[>..], u8[>..], bool, pg::Error[] {
    return QStrStr(adapter, sql, params);
}

fn Exec(adapter: Adapter&, sql: const u8[:]) -> i64, pg::Error[] {
    var rows = 0;
    let errors = pg::run() {
        rows = pg::exec(adapter.db, sql);
    };
    return rows, errors;
}

fn Exec(adapter: Adapter&, sql: const u8[:], params: const pg::Params&) -> i64, pg::Error[] {
    var rows = 0;
    let errors = pg::run() {
        rows = pg::exec(adapter.db, sql, params);
    };
    return rows, errors;
}

fn FieldCount(row: pg::Row) -> i64 { return pg::field_count(row); }
fn IsNull(row: pg::Row, index: i64) -> bool { return pg::is_null(row, index); }
fn Int(row: pg::Row, index: i64) -> i64 { return pg::int(row, index); }
// Uint64 reads a non-negative integer from PostgreSQL's text result format.
// It returns false for NULL, negative values, malformed text, or overflow.
fn Uint64(row: pg::Row, index: i64) -> u64, bool {
    if pg::is_null(row, index) { return 0, false; }
    return parse_uint(pg::text(row, index), 10);
}
// Int64 reads a signed integer from PostgreSQL's text result format. It
// returns false for NULL, malformed text, or overflow.
fn Int64(row: pg::Row, index: i64) -> i64, bool {
    if pg::is_null(row, index) { return 0, false; }
    return parse_int(pg::text(row, index));
}

const PgNumericKindFinite:           u8 = 0;
const PgNumericKindNaN:              u8 = 1;
const PgNumericKindPositiveInfinity: u8 = 2;
const PgNumericKindNegativeInfinity: u8 = 3;

// PgNumeric keeps finite arbitrary-precision NUMERIC values as a signed
// base-10 coefficient and decimal scale. The coefficient is text so no
// precision is lost to a fixed-width integer or floating-point conversion.
// PostgreSQL's NaN and infinities use kind with an empty coefficient.
struct PgNumeric {
    kind:        u8      = PgNumericKindFinite,
    scale:       i64     = 0,
    coefficient: u8[>..] = [],
}

fn Numeric(row: pg::Row, index: i64) -> PgNumeric, bool {
    if pg::is_null(row, index) { return PgNumeric { .. }, false; }
    return NumericText(pg::text(row, index));
}

// QNumericChecked reads the first column of the first row as an exact
// PostgreSQL NUMERIC value. Missing rows, NULL, and malformed text return
// found=false; query errors are returned separately. When a later row fails,
// the first row's valid numeric value is retained along with the error.
fn QNumericChecked(adapter: Adapter&, sql: const u8[:]) -> PgNumeric, bool, pg::Error[] {
    var value = PgNumeric { .. };
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql) { row =>
        if !seen {
            seen = true;
            value, valid = Numeric(row, 0);
        }
    };
    if !valid { value = PgNumeric { .. }; }
    return value, valid, errors;
}

fn QNumericChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&,
) -> PgNumeric, bool, pg::Error[] {
    var value = PgNumeric { .. };
    var seen = false;
    var valid = false;
    let _, errors = Query(adapter, sql, params) { row =>
        if !seen {
            seen = true;
            value, valid = Numeric(row, 0);
        }
    };
    if !valid { value = PgNumeric { .. }; }
    return value, valid, errors;
}

// NumericText parses PostgreSQL NUMERIC text without imposing a finite
// coefficient length limit. Finite values are coefficient / (10 ^ scale).
// Special values are tagged in kind and have an empty coefficient.
fn NumericText(text: const u8[:]) -> PgNumeric, bool {
    if text.len == 0 { return PgNumeric { .. }, false; }
    if text == "NaN" { return PgNumeric { kind: PgNumericKindNaN }, true; }
    if text == "Infinity" { return PgNumeric { kind: PgNumericKindPositiveInfinity }, true; }
    if text == "-Infinity" { return PgNumeric { kind: PgNumericKindNegativeInfinity }, true; }
    var position = 0;
    var negative = false;
    if text[position] == '-' || text[position] == '+' {
        negative = text[position] == '-';
        position++;
    }
    if position == text.len { return PgNumeric { .. }, false; }

    var digits: u8[>..] = [];
    var scale = 0;
    var decimal_seen = false;
    for index in text.len - position {
        let byte = text[position + index];
        if byte == '.' {
            if decimal_seen { return PgNumeric { .. }, false; }
            decimal_seen = true;
            continue;
        }
        if byte < '0' || byte > '9' { return PgNumeric { .. }, false; }
        digits.push(byte);
        if decimal_seen { scale++; }
    }
    if digits.len == 0 { return PgNumeric { .. }, false; }

    var first_significant = 0;
    while first_significant + 1 < digits.len && digits[first_significant] == '0' {
        first_significant++;
    }
    var nonzero = false;
    for digit in digits { if digit != '0' { nonzero = true; } }
    var coefficient: u8[>..] = [];
    if negative && nonzero { coefficient.push('-'); }
    coefficient.append(digits[first_significant..]);
    return PgNumeric { coefficient: coefficient, scale: scale }, true;
}

fn Bool(row: pg::Row, index: i64) -> bool { return pg::boolean(row, index); }
fn Text(row: pg::Row, index: i64) -> const u8[:] { return pg::text(row, index); }
fn Bytes(row: pg::Row, index: i64) -> const u8[:] { return pg::bytes(row, index); }

// DateUnix parses PostgreSQL's ISO date text as midnight UTC. It returns
// false for NULL, malformed dates, and dates outside Goose T's four-digit AD
// calendar range; use Text when the database date must remain a civil date.
fn DateUnix(row: pg::Row, index: i64) -> i64, bool {
    if pg::is_null(row, index) { return 0, false; }
    return DateUnixText(pg::text(row, index));
}

fn DateUnixText(text: const u8[:]) -> i64, bool {
    if text.len != 10 { return 0, false; }
    for index in 10 {
        if index == 4 || index == 7 { continue; }
        if text[index] < '0' || text[index] > '9' { return 0, false; }
    }
    let year, year_ok = parse_int(text[0..4]);
    if !year_ok || year < 1 { return 0, false; }
    let unix_seconds = T::ToEpoch(text);
    if unix_seconds == 0 && text != "1970-01-01" { return 0, false; }
    return unix_seconds, true;
}

fn timestamp_two_digits(text: const u8[:], offset: i64) -> i64, bool {
    if offset < 0 || offset + 2 > text.len { return 0, false; }
    let first = text[offset];
    let second = text[offset + 1];
    if first < '0' || first > '9' || second < '0' || second > '9' { return 0, false; }
    return (first - '0') * 10 + (second - '0'), true;
}

// TimestampUnixMicros reads PostgreSQL timestamp text as Unix microseconds.
// Values without a zone are interpreted as UTC. ISO offsets (+HH, +HHMM, or
// +HH:MM) and Z are supported; BC, infinity, and named zones are not.
fn TimestampUnixMicros(row: pg::Row, index: i64) -> i64, bool {
    if pg::is_null(row, index) { return 0, false; }
    return TimestampTextUnixMicros(pg::text(row, index));
}

fn TimestampTextUnixMicros(text: const u8[:]) -> i64, bool {
    if text.len < 19 || (text[10] != ' ' && text[10] != 'T') || text[13] != ':' || text[16] != ':' {
        return 0, false;
    }
    let date_seconds, date_ok = DateUnixText(text[0..10]);
    if !date_ok { return 0, false; }
    let hour, hour_ok = timestamp_two_digits(text, 11);
    let minute, minute_ok = timestamp_two_digits(text, 14);
    let second, second_ok = timestamp_two_digits(text, 17);
    if !hour_ok || !minute_ok || !second_ok || hour > 23 || minute > 59 || second > 59 {
        return 0, false;
    }

    var position:        i64 = 19;
    var fraction_micros: i64 = 0;
    if position < text.len && text[position] == '.' {
        position++;
        var fraction_digits: i64 = 0;
        while position < text.len && text[position] >= '0' && text[position] <= '9' {
            if fraction_digits >= 6 { return 0, false; }
            fraction_micros = fraction_micros * 10 + (text[position] - '0');
            fraction_digits++;
            position++;
        }
        if fraction_digits == 0 { return 0, false; }
        while fraction_digits < 6 {
            fraction_micros *= 10;
            fraction_digits++;
        }
    }

    var offset_seconds: i64 = 0;
    if position < text.len {
        if text[position] == 'Z' || text[position] == 'z' {
            position++;
        } else if text[position] == '+' || text[position] == '-' {
            let offset_sign: i64 = if text[position] == '+' { 1 } else { -1 };
            position++;
            let offset_hour, offset_hour_ok = timestamp_two_digits(text, position);
            if !offset_hour_ok || offset_hour > 15 { return 0, false; }
            position += 2;
            var offset_minute: i64 = 0;
            if position < text.len {
                if text[position] == ':' {
                    position++;
                    let parsed_minute, minute_ok = timestamp_two_digits(text, position);
                    if !minute_ok { return 0, false; }
                    offset_minute = parsed_minute;
                    position += 2;
                } else if text[position] >= '0' && text[position] <= '9' {
                    let parsed_minute, minute_ok = timestamp_two_digits(text, position);
                    if !minute_ok { return 0, false; }
                    offset_minute = parsed_minute;
                    position += 2;
                }
            }
            if offset_minute > 59 { return 0, false; }
            offset_seconds = offset_sign * (offset_hour * 3600 + offset_minute * 60);
        } else {
            return 0, false;
        }
    }
    if position != text.len { return 0, false; }

    let unix_seconds = date_seconds + hour * 3600 + minute * 60 + second - offset_seconds;
    return unix_seconds * 1000000 + fraction_micros, true;
}

fn uuid_hex_digit(byte: u8) -> i64, bool {
    if byte >= '0' && byte <= '9' { return byte - '0', true; }
    if byte >= 'a' && byte <= 'f' { return byte - 'a' + 10, true; }
    if byte >= 'A' && byte <= 'F' { return byte - 'A' + 10, true; }
    return 0, false;
}

// UuidBytes decodes PostgreSQL's canonical 8-4-4-4-12 text form into 16
// bytes. It returns false for NULL or malformed values.
fn UuidBytes(row: pg::Row, index: i64) -> u8[16], bool {
    if pg::is_null(row, index) { return [0; 16], false; }
    return UuidTextBytes(pg::text(row, index));
}

fn UuidTextBytes(text: const u8[:]) -> u8[16], bool {
    var result: u8[16] = [0; 16];
    if text.len != 36 { return result, false; }
    var position:   i64 = 0;
    var byte_index: i64 = 0;
    while byte_index < 16 {
        if byte_index == 4 || byte_index == 6 || byte_index == 8 || byte_index == 10 {
            if text[position] != '-' { return [0; 16], false; }
            position++;
        }
        let high, high_ok = uuid_hex_digit(text[position]);
        let low, low_ok = uuid_hex_digit(text[position + 1]);
        if !high_ok || !low_ok { return [0; 16], false; }
        result[byte_index] = (high * 16 + low) as! u8;
        position += 2;
        byte_index++;
    }
    return result, position == text.len;
}

// PgArray owns the decoded text for a one-dimensional PostgreSQL array and
// stores elements as byte spans. NULL elements have no span and are identified
// with TextArrayIsNull. Element strings remain valid for the lifetime of PgArray.
struct PgArray {
    // Each element is stored as a ULEB length plus one followed by bytes;
    // zero length marks SQL NULL. A single packed buffer keeps this value
    // returnable without a root allocation.
    data: u8[>..] = [],
}

fn empty_pg_array() -> PgArray {
    return PgArray { data: [] };
}

fn pg_array_null_token(value: const u8[:]) -> bool {
    return value.len == 4
        && (value[0] == 'N' || value[0] == 'n')
        && (value[1] == 'U' || value[1] == 'u')
        && (value[2] == 'L' || value[2] == 'l')
        && (value[3] == 'L' || value[3] == 'l');
}

// TextArrayText decodes PostgreSQL's one-dimensional text array representation.
// Quoted values, backslash escapes, empty strings, and NULL elements are
// supported. Nested arrays and explicit dimension prefixes are rejected.
fn TextArrayText(text: const u8[:]) -> PgArray, bool {
    if text.len < 2 || text[0] != '{' || text[text.len - 1] != '}' {
        return empty_pg_array(), false;
    }
    var result = empty_pg_array();
    if text.len == 2 { return result, true; }

    var position: i64 = 1;
    while position < text.len - 1 {
        var value: u8[>..] = [];
        var is_null = false;
        if text[position] == '"' {
            position++;
            var closed = false;
            while position < text.len - 1 {
                if text[position] == '\\' {
                    position++;
                    if position >= text.len - 1 { return empty_pg_array(), false; }
                    value.push(text[position]);
                    position++;
                } else if text[position] == '"' {
                    position++;
                    closed = true;
                    break;
                } else {
                    value.push(text[position]);
                    position++;
                }
            }
            if !closed { return empty_pg_array(), false; }
        } else {
            while position < text.len - 1 && text[position] != ',' && text[position] != '}' {
                if text[position] == '"' || text[position] == '{' {
                    return empty_pg_array(), false;
                }
                if text[position] == '\\' {
                    position++;
                    if position >= text.len - 1 { return empty_pg_array(), false; }
                }
                value.push(text[position]);
                position++;
            }
            if value.len == 0 { return empty_pg_array(), false; }
            is_null = pg_array_null_token(value);
        }

        if position >= text.len || (text[position] != ',' && text[position] != '}') {
            return empty_pg_array(), false;
        }
        if is_null { format_uleb(result.data, 0); }
        else {
            format_uleb(result.data, value.len + 1);
            result.data.append(value);
        }

        if text[position] == '}' {
            if position != text.len - 1 { return empty_pg_array(), false; }
            return result, true;
        }
        position++;
        if position >= text.len - 1 { return empty_pg_array(), false; }
    }
    return empty_pg_array(), false;
}

// TextArray reads a text-format PostgreSQL array column. NULL columns and
// malformed representations return false.
fn TextArray(row: pg::Row, index: i64) -> PgArray, bool {
    if pg::is_null(row, index) { return empty_pg_array(), false; }
    return TextArrayText(pg::text(row, index));
}

fn TextArrayLen(array: const PgArray&) -> i64 {
    var offset = 0;
    var count = 0;
    while offset < array.data.len {
        let length, header = parse_uleb(array.data[offset..]);
        if header <= 0 { return 0; }
        offset += header;
        if length > 0 { offset += length - 1; }
        if offset > array.data.len { return 0; }
        count++;
    }
    return count;
}

fn pg_array_element(array: const PgArray&, index: i64) -> i64, i64, bool, bool {
    if index < 0 { return 0, 0, false, false; }
    var offset = 0;
    var current = 0;
    while offset < array.data.len {
        let length, header = parse_uleb(array.data[offset..]);
        if header <= 0 { return 0, 0, false, false; }
        offset += header;
        let is_null = length == 0;
        let value_length = if is_null { 0 } else { length - 1 };
        if offset + value_length > array.data.len { return 0, 0, false, false; }
        if current == index { return offset, value_length, is_null, true; }
        offset += value_length;
        current++;
    }
    return 0, 0, false, false;
}

fn TextArrayIsNull(array: const PgArray&, index: i64) -> bool {
    let _, _, is_null, found = pg_array_element(array, index);
    assert(found);
    return is_null;
}

fn TextArrayValue(array: const PgArray&, index: i64) -> const u8[:] {
    let offset, length, is_null, found = pg_array_element(array, index);
    assert(found && !is_null);
    return array.data[offset..offset + length];
}

// Int64ArrayText converts every element of a text-format PostgreSQL array.
// NULL elements, malformed values, and overflow reject the entire array.
fn Int64ArrayText(text: const u8[:]) -> i64[>..], bool {
    let array, valid = TextArrayText(text);
    if !valid { return [], false; }
    var result: i64[>..] = [];
    var offset = 0;
    while offset < array.data.len {
        let encoded_length, header = parse_uleb(array.data[offset..]);
        if header <= 0 || encoded_length == 0 { return [], false; }
        offset += header;
        let value_length = encoded_length - 1;
        if offset + value_length > array.data.len { return [], false; }
        let value, value_valid = parse_int(array.data[offset..offset + value_length]);
        if !value_valid { return [], false; }
        result.push(value);
        offset += value_length;
    }
    return result, true;
}

fn Uint64ArrayText(text: const u8[:]) -> u64[>..], bool {
    let array, valid = TextArrayText(text);
    if !valid { return [], false; }
    var result: u64[>..] = [];
    var offset = 0;
    while offset < array.data.len {
        let encoded_length, header = parse_uleb(array.data[offset..]);
        if header <= 0 || encoded_length == 0 { return [], false; }
        offset += header;
        let value_length = encoded_length - 1;
        if offset + value_length > array.data.len { return [], false; }
        let value, value_valid = parse_uint(array.data[offset..offset + value_length], 10);
        if !value_valid { return [], false; }
        result.push(value);
        offset += value_length;
    }
    return result, true;
}

fn pg_float64_array_value(text: const u8[:]) -> f64, bool {
    if text == "NaN" {
        var zero = 0.0;
        return zero / zero, true;
    }
    if text == "Infinity" { return 1e308 * 2.0, true; }
    if text == "-Infinity" { return -1e308 * 2.0, true; }
    let value, valid = parse_flt(text);
    if !valid { return value, false; }
    if value > 0.0 && value / 2.0 == value { return value, false; }
    if value < 0.0 && value / 2.0 == value { return value, false; }
    return value, true;
}

// Float64ArrayText converts finite values and PostgreSQL's NaN/Infinity
// spellings. NULL, malformed values, and overflow reject the whole array.
fn Float64ArrayText(text: const u8[:]) -> f64[>..], bool {
    let array, valid = TextArrayText(text);
    if !valid { return [], false; }
    var result: f64[>..] = [];
    var offset = 0;
    while offset < array.data.len {
        let encoded_length, header = parse_uleb(array.data[offset..]);
        if header <= 0 || encoded_length == 0 { return [], false; }
        offset += header;
        let value_length = encoded_length - 1;
        if offset + value_length > array.data.len { return [], false; }
        let value, value_valid = pg_float64_array_value(array.data[offset..offset + value_length]);
        if !value_valid { return [], false; }
        result.push(value);
        offset += value_length;
    }
    return result, true;
}

fn pg_bool_array_value(text: const u8[:]) -> bool, bool {
    let value = S::ToLower(text);
    if value == "t" || value == "true" || value == "y" || value == "yes" || value == "on" || value == "1" {
        return true, true;
    }
    if value == "f" || value == "false" || value == "n" || value == "no" || value == "off" || value == "0" {
        return false, true;
    }
    return false, false;
}

// BoolArrayText converts PostgreSQL's text boolean spellings. NULL and
// malformed values reject the whole array.
fn BoolArrayText(text: const u8[:]) -> bool[>..], bool {
    let array, valid = TextArrayText(text);
    if !valid { return [], false; }
    var result: bool[>..] = [];
    var offset = 0;
    while offset < array.data.len {
        let encoded_length, header = parse_uleb(array.data[offset..]);
        if header <= 0 || encoded_length == 0 { return [], false; }
        offset += header;
        let value_length = encoded_length - 1;
        if offset + value_length > array.data.len { return [], false; }
        let value, value_valid = pg_bool_array_value(array.data[offset..offset + value_length]);
        if !value_valid { return [], false; }
        result.push(value);
        offset += value_length;
    }
    return result, true;
}

fn Int64Array(row: pg::Row, index: i64) -> i64[>..], bool {
    if pg::is_null(row, index) { return [], false; }
    return Int64ArrayText(pg::text(row, index));
}

fn Uint64Array(row: pg::Row, index: i64) -> u64[>..], bool {
    if pg::is_null(row, index) { return [], false; }
    return Uint64ArrayText(pg::text(row, index));
}

fn Float64Array(row: pg::Row, index: i64) -> f64[>..], bool {
    if pg::is_null(row, index) { return [], false; }
    return Float64ArrayText(pg::text(row, index));
}

fn BoolArray(row: pg::Row, index: i64) -> bool[>..], bool {
    if pg::is_null(row, index) { return [], false; }
    return BoolArrayText(pg::text(row, index));
}

// postgres_bytea_parameter_text converts bytes to PostgreSQL's BYTEA hex input.
fn postgres_bytea_parameter_text(value: const u8[:]) -> u8[>..] {
    let hex = "0123456789abcdef";
    var result: u8[>..] = [];
    result.append("\\x");
    for byte in value {
        result.push(hex[(byte >> 4) as! i64]);
        result.push(hex[(byte & 0x0F) as! i64]);
    }
    return result;
}

// ParamBytes binds arbitrary bytes using PostgreSQL's BYTEA hex input format.
fn ParamBytes(params: pg::Params&, value: const u8[:]) {
    let encoded = postgres_bytea_parameter_text(value);
    pg::param(params, encoded);
}

// ParamFloat64 binds PostgreSQL's text representation of a float value.
fn ParamFloat64(params: pg::Params&, value: f64) {
    if value != value { pg::param(params, "NaN"); }
    else if value > 0.0 && value / 2.0 == value { pg::param(params, "Infinity"); }
    else if value < 0.0 && value / 2.0 == value { pg::param(params, "-Infinity"); }
    else { pg::param(params, F::ToS(value)); }
}

// ParamUint64 binds an unsigned integer as exact decimal text. PostgreSQL
// queries should give the placeholder a compatible numeric type context.
fn ParamUint64(params: pg::Params&, value: u64) {
    pg::param(params, str(value));
}

fn pg_timestamp_floor_div(value: i64, divisor: i64) -> i64 {
    let quotient = value / divisor;
    let remainder = value % divisor;
    if value < 0 && remainder != 0 { return quotient - 1; }
    return quotient;
}

// pg_timestamp_parameter_text matches lib/pq's default UTC timestamp text for
// a MessagePack timestamp instant, including nanoseconds and PostgreSQL BC
// year notation. The original Go location has already been discarded by the
// canonical MessagePack timestamp representation.
fn pg_timestamp_parameter_text(value: X::Timestamp) -> u8[>..], bool {
    if value.Nanoseconds < 0 || value.Nanoseconds >= 1000000000 { return [], false; }
    let days = pg_timestamp_floor_div(value.UnixSeconds, 86400);
    let day_start = days * 86400;
    let second_of_day = value.UnixSeconds - day_start;
    let civil_days = days + 719468;
    let era = pg_timestamp_floor_div(civil_days, 146097);
    let day_of_era = civil_days - era * 146097;
    let year_of_era = (day_of_era - day_of_era / 1460 + day_of_era / 36524 - day_of_era / 146096) / 365;
    var year = year_of_era + era * 400;
    let day_of_year = day_of_era - (365 * year_of_era + year_of_era / 4 - year_of_era / 100);
    let month_prime = (5 * day_of_year + 2) / 153;
    let day = day_of_year - (153 * month_prime + 2) / 5 + 1;
    let month = if month_prime < 10 { month_prime + 3 } else { month_prime - 9 };
    if month <= 2 { year++; }

    var result: u8[>..] = [];
    if year <= 0 { format_int(result, 1 - year, 10, 4, '0'); }
    else { format_int(result, year, 10, 4, '0'); }
    result.push('-');
    format_int(result, month, 10, 2, '0');
    result.push('-');
    format_int(result, day, 10, 2, '0');
    result.push(' ');
    format_int(result, second_of_day / 3600, 10, 2, '0');
    result.push(':');
    format_int(result, (second_of_day / 60) % 60, 10, 2, '0');
    result.push(':');
    format_int(result, second_of_day % 60, 10, 2, '0');
    if value.Nanoseconds > 0 {
        var fraction: u8[>..] = [];
        format_int(fraction, value.Nanoseconds, 10, 9, '0');
        var fraction_length = 9;
        var trailing = value.Nanoseconds;
        while trailing % 10 == 0 { trailing /= 10; fraction_length--; }
        result.push('.');
        result.append(fraction[..fraction_length]);
    }
    result.push('Z');
    if year <= 0 { result.append(" BC"); }
    return result, true;
}

// ParamAny appends one X::Any value using the PostgreSQL client's supported
// text binds. Arrays and maps become JSON text and need a JSON/JSONB placeholder
// context. Map keys follow X::AnyToJson's JSON conversion rules. Standard
// MessagePack timestamps bind as UTC timestamp text; other extensions and
// invalid values fail without changing params.
fn ParamAny(params: pg::Params&, value: X::Any&) -> bool {
    if !X::AnyIsValid(value) { return false; }
    let kind = X::AnyKind(value);
    if kind == X::AnyKindNil {
        pg::param(params, pg::NULL);
        return true;
    }
    if kind == X::AnyKindBool {
        let item, valid = X::AnyAsBool(value);
        if !valid { return false; }
        pg::param(params, item);
        return true;
    }
    if kind == X::AnyKindInt {
        let item, valid = X::AnyAsInt(value);
        if !valid { return false; }
        pg::param(params, item);
        return true;
    }
    if kind == X::AnyKindUInt {
        let item, valid = X::AnyAsUInt(value);
        if !valid { return false; }
        ParamUint64(params, item);
        return true;
    }
    if kind == X::AnyKindFloat {
        let item, valid = X::AnyAsFloat(value);
        if !valid { return false; }
        ParamFloat64(params, item);
        return true;
    }
    if kind == X::AnyKindString {
        let item, valid = X::AnyAsString(value);
        if !valid { return false; }
        pg::param(params, item);
        return true;
    }
    if kind == X::AnyKindBinary {
        let item, valid = X::AnyAsBinary(value);
        if !valid { return false; }
        ParamBytes(params, item);
        return true;
    }
    if kind == X::AnyKindArray || kind == X::AnyKindMap {
        let item, valid = X::AnyToJson(value);
        if !valid { return false; }
        pg::param(params, item);
        return true;
    }
    if kind == X::AnyKindExtension {
        let timestamp, timestamp_valid = X::ToTime(value);
        if !timestamp_valid { return false; }
        let item, text_valid = pg_timestamp_parameter_text(timestamp);
        if !text_valid { return false; }
        pg::param(params, item);
        return true;
    }
    return false;
}

// Int64ArrayParameterText serializes a PostgreSQL one-dimensional int8 array
// using lib/pq's text-array syntax. Empty slices become {}, while callers bind
// SQL NULL explicitly with pg::NULL.
fn Int64ArrayParameterText(values: const i64[:]) -> u8[>..] {
    var result: u8[>..] = "{";
    for index in values.len {
        if index > 0 { result.push(','); }
        format_int(result, values[index]);
    }
    result.push('}');
    return result;
}

// Int32ArrayParameterText serializes a PostgreSQL one-dimensional int4 array.
fn Int32ArrayParameterText(values: const i32[:]) -> u8[>..] {
    var result: u8[>..] = "{";
    for index in values.len {
        if index > 0 { result.push(','); }
        format_int(result, values[index]);
    }
    result.push('}');
    return result;
}

// Float64ArrayParameterText serializes a PostgreSQL one-dimensional float8
// array using the text representation accepted by PostgreSQL.
fn Float64ArrayParameterText(values: const f64[:]) -> u8[>..] {
    var result: u8[>..] = "{";
    for index in values.len {
        if index > 0 { result.push(','); }
        result.append(F::ToS(values[index]));
    }
    result.push('}');
    return result;
}

// Float32ArrayParameterText serializes a PostgreSQL one-dimensional float4
// array. Casting each item to f64 preserves its exact float32 value for text
// input, even when the spelling is longer than lib/pq's shortest form.
fn Float32ArrayParameterText(values: const f32[:]) -> u8[>..] {
    var result: u8[>..] = "{";
    for index in values.len {
        if index > 0 { result.push(','); }
        result.append(F::ToS(values[index]));
    }
    result.push('}');
    return result;
}

// BoolArrayParameterText uses lib/pq's t/f array elements.
fn BoolArrayParameterText(values: const bool[:]) -> u8[>..] {
    var result: u8[>..] = "{";
    for index in values.len {
        if index > 0 { result.push(','); }
        result.append(if values[index] { "t" } else { "f" });
    }
    result.push('}');
    return result;
}

// StringArrayParameterText quotes every element and escapes backslashes and
// quotes, matching lib/pq.StringArray, including empty strings and "NULL".
fn StringArrayParameterText(values: const A::StringList&) -> u8[>..] {
    var result: u8[>..] = "{";
    for index in A::StringListLen(values) {
        if index > 0 { result.push(','); }
        result.push('"');
        for byte in A::StringListAt(values, index) {
            if byte == '"' || byte == '\\' { result.push('\\'); }
            result.push(byte);
        }
        result.push('"');
    }
    result.push('}');
    return result;
}

// ByteaArrayParameterText hex-encodes bytea values and escapes them inside the
// surrounding PostgreSQL array text, matching lib/pq.ByteaArray.
fn ByteaArrayParameterText(values: const A::StringList&) -> u8[>..] {
    let hex = "0123456789abcdef";
    var result: u8[>..] = "{";
    for index in A::StringListLen(values) {
        if index > 0 { result.push(','); }
        result.push('"');
        result.push('\\');
        result.push('\\');
        result.push('x');
        for byte in A::StringListAt(values, index) {
            result.push(hex[(byte >> 4) as! i64]);
            result.push(hex[(byte & 0x0F) as! i64]);
        }
        result.push('"');
    }
    result.push('}');
    return result;
}

// Param*Array binders add text-form PostgreSQL arrays. Cast placeholders in
// SQL to the intended element type, for example $1::bigint[] or $1::text[].
fn ParamInt64Array(params: pg::Params&, values: const i64[:]) { pg::param(params, Int64ArrayParameterText(values)); }
fn ParamInt32Array(params: pg::Params&, values: const i32[:]) { pg::param(params, Int32ArrayParameterText(values)); }
fn ParamFloat64Array(params: pg::Params&, values: const f64[:]) { pg::param(params, Float64ArrayParameterText(values)); }
fn ParamFloat32Array(params: pg::Params&, values: const f32[:]) { pg::param(params, Float32ArrayParameterText(values)); }
fn ParamBoolArray(params: pg::Params&, values: const bool[:]) { pg::param(params, BoolArrayParameterText(values)); }
fn ParamStringArray(params: pg::Params&, values: const A::StringList&) { pg::param(params, StringArrayParameterText(values)); }
fn ParamBytesArray(params: pg::Params&, values: const A::StringList&) { pg::param(params, ByteaArrayParameterText(values)); }

// Float64 reads a text-format float result. It returns zero for NULL or invalid text.
fn Float64(row: pg::Row, index: i64) -> f64 {
    let text = pg::text(row, index);
    if text == "NaN" {
        var zero = 0.0;
        return zero / zero;
    }
    if text == "Infinity" { return 1e308 * 2.0; }
    if text == "-Infinity" { return -1e308 * 2.0; }
    let value, ok = parse_flt(text);
    return if ok { value } else { 0.0 };
}

fn pg::send(transport: Pg::Transport&, bytes: const u8[:]) -> bool {
    guard transport.socket.fd >= 0 else { return false; }
    if !transport.tls_active {
        return http::send_all(transport.socket, bytes, transport.timeout_ms).code == 0;
    }
    var wire: u8[>..] = [];
    guard PgTls::send(transport.tls_conn, bytes, wire) else { return false; }
    return http::send_all(transport.socket, wire, transport.timeout_ms).code == 0;
}

fn pg::receive(transport: Pg::Transport&, into: u8[>..]&) -> bool {
    guard transport.socket.fd >= 0 else { return false; }
    var buffer: u8[16384] = [0; 16384];
    if !transport.tls_active {
        let count = http::recv(transport.socket, buffer, transport.timeout_ms);
        guard count > 0 else { return false; }
        into.append(buffer[..count]);
        return true;
    }
    if transport.tls_pending.len > 0 {
        into.append(transport.tls_pending);
        transport.tls_pending.clear();
        return true;
    }
    let config, config_ok, _ = PgTls::client_config(transport.tls_host, transport.tls_ca_path);
    guard config_ok else { return false; }
    loop {
        let wire_count = http::recv(transport.socket, buffer, transport.timeout_ms);
        guard wire_count > 0 else { return false; }
        var outgoing: u8[>..] = [];
        var app:      u8[>..] = [];
        guard PgTls::feed(config, transport.tls_conn, buffer[..wire_count], outgoing, app) else { return false; }
        if outgoing.len > 0 {
            guard http::send_all(transport.socket, outgoing, transport.timeout_ms).code == 0 else { return false; }
        }
        if app.len > 0 {
            into.append(app);
            return true;
        }
    }
}

fn pg::close(transport: Pg::Transport&) {
    var outgoing: u8[>..] = [];
    PgTls::close(transport.tls_conn, outgoing);
    if transport.tls_active && outgoing.len > 0 {
        let _ = http::send_all(transport.socket, outgoing, transport.timeout_ms);
    }
    transport.tls_conn = PgTls::Conn { .. };
    transport.tls_active = false;
    transport.tls_pending.clear();
    http::hangup(transport.socket);
}

fn postgres_tls_start(transport: Pg::Transport&, host: const u8[:], ca_path: const u8[:]) -> bool, bool {
    let config, config_ok, config_error = PgTls::client_config(host, ca_path);
    if !config_ok {
        transport.last_error = config_error;
        return false, false;
    }
    let ssl_request: u8[8] = [0, 0, 0, 8, 4, 210, 22, 47];
    let send_error = http::send_all(transport.socket, ssl_request, transport.timeout_ms);
    if send_error.code != 0 {
        transport.last_error = str("PostgreSQL SSLRequest send failed: ", send_error.call);
        return false, false;
    }
    var response: u8[1] = [0];
    let response_size = http::recv(transport.socket, response, transport.timeout_ms);
    if response_size == 1 && response[0] == 'N' {
        transport.last_error = "PostgreSQL server refused TLS";
        return false, true;
    }
    if response_size != 1 {
        transport.last_error = "PostgreSQL SSLRequest response was not received";
        return false, false;
    }
    if response[0] != 'S' {
        transport.last_error = "PostgreSQL SSLRequest returned an invalid response";
        return false, false;
    }

    transport.tls_host.clear();
    transport.tls_host.append(host);
    transport.tls_ca_path.clear();
    transport.tls_ca_path.append(ca_path);
    transport.tls_conn = PgTls::client(config);
    if !postgres_tls_handshake(transport, config) {
        transport.last_error = str("PostgreSQL TLS handshake failed (alert ", PgTls::alert(transport.tls_conn), ")");
        return false, false;
    }
    return true, false;
}

fn postgres_tls_handshake(transport: Pg::Transport&, config: const PgTls::Config&) -> bool {
    var wire: u8[16384] = [0; 16384];
    var app:  u8[>..]   = [];
    guard PgTls::start(config, transport.tls_conn) else { return false; }
    guard http::send_all(transport.socket, PgTls::start_bytes(transport.tls_conn), transport.timeout_ms).code == 0 else { return false; }
    loop {
        if PgTls::connected(transport.tls_conn) {
            guard PgTls::verified(transport.tls_conn) else { return false; }
            transport.tls_active = true;
            return true;
        }
        let count = http::recv(transport.socket, wire, transport.timeout_ms);
        guard count > 0 else { return false; }
        var outgoing: u8[>..] = [];
        app.clear();
        guard PgTls::feed(config, transport.tls_conn, wire[..count], outgoing, app) else { return false; }
        if app.len > 0 { transport.tls_pending.append(app); }
        if outgoing.len > 0 {
            guard http::send_all(transport.socket, outgoing, transport.timeout_ms).code == 0 else { return false; }
        }
    }
}

fn query_cache_bucket_prefix(bucket: const u8[:]) -> u8[>..] {
    var prefix: u8[>..] = "gotro:pg-cache:";
    format_int(prefix, bucket.len);
    prefix.push(':');
    prefix.append(bucket);
    prefix.push(':');
    return prefix;
}

fn query_cache_key(bucket: const u8[:], ram_key: const u8[:]) -> u8[>..] {
    var key = query_cache_bucket_prefix(bucket);
    key.append("v:");
    format_int(key, ram_key.len);
    key.push(':');
    key.append(ram_key);
    return key;
}

fn query_cache_found_key(key: const u8[:]) -> u8[>..] {
    return str(key, ":found");
}

fn query_cache_ttl_key(bucket: const u8[:], ram_key: const u8[:], result_kind: const u8[:]) -> u8[>..] {
    var key = query_cache_key(bucket, ram_key);
    key.append(":ttl:");
    key.append(result_kind);
    return key;
}

fn query_cache_set_json_ttl(
    cache: RamCache::Cache&, key: const u8[:], json_text: const u8[:], found: bool, ttl_seconds: i64,
) -> bool {
    if ttl_seconds <= 0 { return false; }
    let value, valid_json = Dummy::Json(json_text);
    if !valid_json { return false; }
    let value_set = RamCache::SetValueTTL(cache, key, copy(value), ttl_seconds);
    let found_set = RamCache::SetValueTTL(
        cache, query_cache_found_key(key), Dummy::Bool(found), ttl_seconds,
    );
    return value_set && found_set;
}

fn query_cache_get_key(
    cache: RamCache::Cache&, key: const u8[:], expected_kind: i64,
) -> Dummy::Value, bool, bool {
    let value = RamCache::GetValue(cache, key);
    let found_value = RamCache::GetValue(cache, query_cache_found_key(key));
    if value.kind != expected_kind || found_value.kind != Dummy::ValueKindBool {
        return Dummy::Value { .. }, false, false;
    }
    return value, found_value.boolean, true;
}

fn query_cache_get(
    cache: RamCache::Cache&, bucket: const u8[:], ram_key: const u8[:], expected_kind: i64,
) -> Dummy::Value, bool, bool {
    return query_cache_get_key(cache, query_cache_key(bucket, ram_key), expected_kind);
}

// InvalidateQueryBucket removes the cached results belonging to one query
// bucket and returns the number of stored values it removed. It scans the
// bounded caller-owned cache only on invalidation; normal cache lookups remain
// indexed. The cache lifetime is set by RamCache::Init (use 3 seconds to match
// Go's Pg.TTL for the default CQ* helpers).
fn InvalidateQueryBucket(cache: RamCache::Cache&, bucket: const u8[:]) -> i64 {
    return RamCache::DeletePrefix(cache, query_cache_bucket_prefix(bucket));
}

fn DeleteCachedQuery(cache: RamCache::Cache&, bucket: const u8[:], ram_key: const u8[:]) {
    let key = query_cache_key(bucket, ram_key);
    // Delete every typed result variant for this key and each found marker.
    RamCache::DeletePrefix(cache, key);
}

fn query_cache_key_matches_ram_key(key: const u8[:], ram_key: const u8[:]) -> bool {
    const prefix = "gotro:pg-cache:";
    if !S::StartsWith(key, prefix) { return false; }
    let rest = key[prefix.len..];

    let bucket_length_end = find(rest, ":");
    if bucket_length_end < 0 { return false; }
    let bucket_length, bucket_length_ok = parse_int(rest[..bucket_length_end], 10);
    if !bucket_length_ok || bucket_length < 0 || bucket_length > 65535 { return false; }
    let bucket_start = bucket_length_end + 1;
    if bucket_start > rest.len || bucket_length > rest.len - bucket_start { return false; }
    let bucket_end = bucket_start + bucket_length;
    if rest.len < bucket_end + 3 || rest[bucket_end..bucket_end + 3] != ":v:" { return false; }

    let key_data = rest[bucket_end + 3..];
    let key_length_end = find(key_data, ":");
    if key_length_end < 0 { return false; }
    let key_length, key_length_ok = parse_int(key_data[..key_length_end], 10);
    if !key_length_ok || key_length < 0 || key_length != ram_key.len { return false; }
    let key_start = key_length_end + 1;
    if key_start > key_data.len || key_length > key_data.len - key_start { return false; }
    let key_end = key_start + key_length;
    if key_data[key_start..key_end] != ram_key { return false; }
    return key_end == key_data.len || key_data[key_end] == ':';
}

// DeleteCachedQueriesByKey matches Go's legacy RamDel_ByQuery behavior: it
// removes a literal entry with this key and all PostgreSQL query-cache entries
// using it across buckets, without matching the same text inside another key
// or bucket name. Returns the number of removed entries.
fn DeleteCachedQueriesByKey(cache: RamCache::Cache&, ram_key: const u8[:]) -> i64 {
    return RamCache::DeleteWhere(cache) { key =>
        key == ram_key || query_cache_key_matches_ram_key(key, ram_key)
    };
}

fn CQInt(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> i64, bool, pg::Error[] {
    let cached, found, hit = query_cache_get(cache, bucket, ram_key, Dummy::ValueKindInt);
    if hit { var errors: pg::Error[] = []; return cached.integer, found, errors; }
    let value, value_found, errors = QInt(adapter, sql);
    if errors.len == 0 {
        let key = query_cache_key(bucket, ram_key);
        RamCache::SetInt(cache, key, value);
        RamCache::SetBool(cache, query_cache_found_key(key), value_found);
    }
    return value, value_found, errors;
}

fn CQFloat(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> f64, bool, pg::Error[] {
    let cached, found, hit = query_cache_get(cache, bucket, ram_key, Dummy::ValueKindFloat);
    if hit { var errors: pg::Error[] = []; return cached.float, found, errors; }
    let value, value_found, errors = QFloat(adapter, sql);
    if errors.len == 0 {
        let key = query_cache_key(bucket, ram_key);
        RamCache::SetFloat(cache, key, value);
        RamCache::SetBool(cache, query_cache_found_key(key), value_found);
    }
    return value, value_found, errors;
}

fn CQBool(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> bool, bool, pg::Error[] {
    let cached, found, hit = query_cache_get(cache, bucket, ram_key, Dummy::ValueKindBool);
    if hit { var errors: pg::Error[] = []; return cached.boolean, found, errors; }
    let value, value_found, errors = QBool(adapter, sql);
    if errors.len == 0 {
        let key = query_cache_key(bucket, ram_key);
        RamCache::SetBool(cache, key, value);
        RamCache::SetBool(cache, query_cache_found_key(key), value_found);
    }
    return value, value_found, errors;
}

fn CQStr(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> u8[>..], bool, pg::Error[] {
    let cached, found, hit = query_cache_get(cache, bucket, ram_key, Dummy::ValueKindString);
    if hit { var errors: pg::Error[] = []; return str(cached.text), found, errors; }
    let value, value_found, errors = QStr(adapter, sql);
    if errors.len == 0 {
        let key = query_cache_key(bucket, ram_key);
        RamCache::SetStr(cache, key, value);
        RamCache::SetBool(cache, query_cache_found_key(key), value_found);
    }
    return value, value_found, errors;
}

fn CQIntChecked(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> i64, bool, pg::Error[] {
    return CQInt(cache, adapter, bucket, ram_key, sql);
}

fn CQFloatChecked(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> f64, bool, pg::Error[] {
    return CQFloat(cache, adapter, bucket, ram_key, sql);
}

fn CQBoolChecked(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> bool, bool, pg::Error[] {
    return CQBool(cache, adapter, bucket, ram_key, sql);
}

fn CQStrChecked(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> u8[>..], bool, pg::Error[] {
    return CQStr(cache, adapter, bucket, ram_key, sql);
}

fn CTQInt(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> i64, bool, pg::Error[] {
    let key = query_cache_ttl_key(bucket, ram_key, "int");
    if ttl_seconds > 0 {
        let cached, found, hit = query_cache_get_key(cache, key, Dummy::ValueKindInt);
        if hit { var errors: pg::Error[] = []; return cached.integer, found, errors; }
    }
    let value, value_found, errors = QInt(adapter, sql);
    if errors.len == 0 && ttl_seconds > 0 {
        RamCache::SetValueTTL(cache, key, Dummy::Int(value), ttl_seconds);
        RamCache::SetValueTTL(cache, query_cache_found_key(key), Dummy::Bool(value_found), ttl_seconds);
    }
    return value, value_found, errors;
}

fn CTQFloat(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> f64, bool, pg::Error[] {
    let key = query_cache_ttl_key(bucket, ram_key, "float");
    if ttl_seconds > 0 {
        let cached, found, hit = query_cache_get_key(cache, key, Dummy::ValueKindFloat);
        if hit { var errors: pg::Error[] = []; return cached.float, found, errors; }
    }
    let value, value_found, errors = QFloat(adapter, sql);
    if errors.len == 0 && ttl_seconds > 0 {
        RamCache::SetValueTTL(cache, key, Dummy::Float(value), ttl_seconds);
        RamCache::SetValueTTL(cache, query_cache_found_key(key), Dummy::Bool(value_found), ttl_seconds);
    }
    return value, value_found, errors;
}

fn CTQBool(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> bool, bool, pg::Error[] {
    let key = query_cache_ttl_key(bucket, ram_key, "bool");
    if ttl_seconds > 0 {
        let cached, found, hit = query_cache_get_key(cache, key, Dummy::ValueKindBool);
        if hit { var errors: pg::Error[] = []; return cached.boolean, found, errors; }
    }
    let value, value_found, errors = QBool(adapter, sql);
    if errors.len == 0 && ttl_seconds > 0 {
        RamCache::SetValueTTL(cache, key, Dummy::Bool(value), ttl_seconds);
        RamCache::SetValueTTL(cache, query_cache_found_key(key), Dummy::Bool(value_found), ttl_seconds);
    }
    return value, value_found, errors;
}

fn CTQStr(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> u8[>..], bool, pg::Error[] {
    let key = query_cache_ttl_key(bucket, ram_key, "string");
    if ttl_seconds > 0 {
        let cached, found, hit = query_cache_get_key(cache, key, Dummy::ValueKindString);
        if hit { var errors: pg::Error[] = []; return str(cached.text), found, errors; }
    }
    let value, value_found, errors = QStr(adapter, sql);
    if errors.len == 0 && ttl_seconds > 0 {
        RamCache::SetValueTTL(cache, key, Dummy::String(value), ttl_seconds);
        RamCache::SetValueTTL(cache, query_cache_found_key(key), Dummy::Bool(value_found), ttl_seconds);
    }
    return value, value_found, errors;
}

fn CTQIntChecked(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> i64, bool, pg::Error[] {
    return CTQInt(cache, adapter, ttl_seconds, bucket, ram_key, sql);
}

fn CTQFloatChecked(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> f64, bool, pg::Error[] {
    return CTQFloat(cache, adapter, ttl_seconds, bucket, ram_key, sql);
}

fn CTQBoolChecked(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> bool, bool, pg::Error[] {
    return CTQBool(cache, adapter, ttl_seconds, bucket, ram_key, sql);
}

fn CTQStrChecked(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> u8[>..], bool, pg::Error[] {
    return CTQStr(cache, adapter, ttl_seconds, bucket, ram_key, sql);
}

fn CQIntArr(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> i64[>..], bool, pg::Error[] {
    var key = query_cache_key(bucket, ram_key);
    key.append(":int-array");
    let cached = RamCache::GetValue(cache, key);
    let valid_value = RamCache::GetValue(cache, query_cache_found_key(key));
    if cached.kind == Dummy::ValueKindJson && valid_value.kind == Dummy::ValueKindBool {
        let values, valid_json = JsonIntArrayText(cached.text);
        if valid_json { var errors: pg::Error[] = []; return values, valid_value.boolean, errors; }
        RamCache::DeletePrefix(cache, key);
    }
    let values, valid, errors = QIntArr(adapter, sql);
    if errors.len == 0 {
        RamCache::SetJsonChecked(cache, key, A::ToJson(values));
        RamCache::SetBool(cache, query_cache_found_key(key), valid);
    }
    return values, valid, errors;
}

fn CQStrArr(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> A::StringList, bool, pg::Error[] {
    var key = query_cache_key(bucket, ram_key);
    key.append(":string-array");
    let cached = RamCache::GetValue(cache, key);
    let valid_value = RamCache::GetValue(cache, query_cache_found_key(key));
    if cached.kind == Dummy::ValueKindJson && valid_value.kind == Dummy::ValueKindBool {
        var json_text = str(cached.text);
        let values, valid_json = S::JsonAsStrArr(json_text);
        if valid_json { var errors: pg::Error[] = []; return values, valid_value.boolean, errors; }
        RamCache::DeletePrefix(cache, key);
    }
    let values, valid, errors = QStrArr(adapter, sql);
    if errors.len == 0 {
        RamCache::SetJsonChecked(cache, key, A::ToJson(values));
        RamCache::SetBool(cache, query_cache_found_key(key), valid);
    }
    return values, valid, errors;
}

fn CQStrStrMap(
    cache:        RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
    text_storage: u8[>..]&,
) -> dictionary<const u8[:], const u8[:]>, bool, pg::Error[] {
    var key = query_cache_key(bucket, ram_key);
    key.append(":string-string-map");
    let cached = RamCache::GetValue(cache, key);
    let valid_value = RamCache::GetValue(cache, query_cache_found_key(key));
    if cached.kind == Dummy::ValueKindJson && valid_value.kind == Dummy::ValueKindBool {
        var json_text = str(cached.text);
        let values, valid_json = S::JsonAsStrStrMap(json_text, text_storage);
        if valid_json { var errors: pg::Error[] = []; return values, valid_value.boolean, errors; }
        RamCache::DeletePrefix(cache, key);
    }
    let values, valid, errors = QStrStrMap(adapter, sql, text_storage);
    if errors.len == 0 {
        RamCache::SetJsonChecked(cache, key, M::ToJson(values));
        RamCache::SetBool(cache, query_cache_found_key(key), valid);
    }
    return values, valid, errors;
}

fn JsonIntStrMapText(
    text: const u8[:], text_storage: u8[>..]&,
) -> dictionary<i64, const u8[:]>, bool {
    var values = dictionary<i64, const u8[:]> {};
    var tree = S::JsonTree { .. };
    if !S::JsonParseTree(tree, text) { return values, false; }
    let root = S::JsonTreeRoot(tree);
    if S::JsonTreeKind(root) != S::JSON_KIND_OBJECT { return values, false; }
    var valid = true;
    S::JsonTreeEach(root) { child =>
        let key_text = S::JsonTreeKey(child);
        if str(X::ToI(key_text)) != key_text { valid = false; }
        let _, string_value = S::JsonTreeAsString(child);
        if !string_value { valid = false; }
    };
    if !valid { return values, false; }
    S::JsonTreeEach(root) { child =>
        let key = X::ToI(S::JsonTreeKey(child));
        let text_value, _ = S::JsonTreeAsString(child);
        let value_start = text_storage.len;
        text_storage.append(text_value);
        values.insert(key, text_storage[value_start..]);
    };
    return values, true;
}

fn CQIntStrMap(
    cache:        RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
    text_storage: u8[>..]&,
) -> dictionary<i64, const u8[:]>, bool, pg::Error[] {
    var key = query_cache_key(bucket, ram_key);
    key.append(":int-string-map");
    let cached = RamCache::GetValue(cache, key);
    let valid_value = RamCache::GetValue(cache, query_cache_found_key(key));
    if cached.kind == Dummy::ValueKindJson && valid_value.kind == Dummy::ValueKindBool {
        var json_text = str(cached.text);
        let values, valid_json = JsonIntStrMapText(json_text, text_storage);
        if valid_json { var errors: pg::Error[] = []; return values, valid_value.boolean, errors; }
        RamCache::DeletePrefix(cache, key);
    }
    let values, valid, errors = QIntStrMap(adapter, sql, text_storage);
    if errors.len == 0 {
        RamCache::SetJsonChecked(cache, key, M::ToJson(values));
        RamCache::SetBool(cache, query_cache_found_key(key), valid);
    }
    return values, valid, errors;
}

fn CTQIntArr(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> i64[>..], bool, pg::Error[] {
    let key = query_cache_ttl_key(bucket, ram_key, "int-array");
    if ttl_seconds > 0 {
        let cached, found, hit = query_cache_get_key(cache, key, Dummy::ValueKindJson);
        if hit {
            let values, valid_json = JsonIntArrayText(cached.text);
            if valid_json { var errors: pg::Error[] = []; return values, found, errors; }
            RamCache::DeletePrefix(cache, key);
        }
    }
    let values, valid, errors = QIntArr(adapter, sql);
    if errors.len == 0 && ttl_seconds > 0 {
        query_cache_set_json_ttl(cache, key, A::ToJson(values), valid, ttl_seconds);
    }
    return values, valid, errors;
}

fn CTQStrArr(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> A::StringList, bool, pg::Error[] {
    let key = query_cache_ttl_key(bucket, ram_key, "string-array");
    if ttl_seconds > 0 {
        let cached, found, hit = query_cache_get_key(cache, key, Dummy::ValueKindJson);
        if hit {
            var json_text = str(cached.text);
            let values, valid_json = S::JsonAsStrArr(json_text);
            if valid_json { var errors: pg::Error[] = []; return values, found, errors; }
            RamCache::DeletePrefix(cache, key);
        }
    }
    let values, valid, errors = QStrArr(adapter, sql);
    if errors.len == 0 && ttl_seconds > 0 {
        query_cache_set_json_ttl(cache, key, A::ToJson(values), valid, ttl_seconds);
    }
    return values, valid, errors;
}

fn CTQStrStrMap(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:], text_storage: u8[>..]&,
) -> dictionary<const u8[:], const u8[:]>, bool, pg::Error[] {
    let key = query_cache_ttl_key(bucket, ram_key, "string-string-map");
    if ttl_seconds > 0 {
        let cached, found, hit = query_cache_get_key(cache, key, Dummy::ValueKindJson);
        if hit {
            var json_text = str(cached.text);
            let values, valid_json = S::JsonAsStrStrMap(json_text, text_storage);
            if valid_json { var errors: pg::Error[] = []; return values, found, errors; }
            RamCache::DeletePrefix(cache, key);
        }
    }
    let values, valid, errors = QStrStrMap(adapter, sql, text_storage);
    if errors.len == 0 && ttl_seconds > 0 {
        query_cache_set_json_ttl(cache, key, M::ToJson(values), valid, ttl_seconds);
    }
    return values, valid, errors;
}

fn CTQIntStrMap(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:], text_storage: u8[>..]&,
) -> dictionary<i64, const u8[:]>, bool, pg::Error[] {
    let key = query_cache_ttl_key(bucket, ram_key, "int-string-map");
    if ttl_seconds > 0 {
        let cached, found, hit = query_cache_get_key(cache, key, Dummy::ValueKindJson);
        if hit {
            let values, valid_json = JsonIntStrMapText(cached.text, text_storage);
            if valid_json { var errors: pg::Error[] = []; return values, found, errors; }
            RamCache::DeletePrefix(cache, key);
        }
    }
    let values, valid, errors = QIntStrMap(adapter, sql, text_storage);
    if errors.len == 0 && ttl_seconds > 0 {
        query_cache_set_json_ttl(cache, key, M::ToJson(values), valid, ttl_seconds);
    }
    return values, valid, errors;
}

// Checked aliases preserve Go's cache-query names for typed collections.
fn CQIntArrChecked(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> i64[>..], bool, pg::Error[] {
    return CQIntArr(cache, adapter, bucket, ram_key, sql);
}

fn CQStrArrChecked(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> A::StringList, bool, pg::Error[] {
    return CQStrArr(cache, adapter, bucket, ram_key, sql);
}

fn CQStrStrMapChecked(
    cache:        RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
    text_storage: u8[>..]&,
) -> dictionary<const u8[:], const u8[:]>, bool, pg::Error[] {
    return CQStrStrMap(cache, adapter, bucket, ram_key, sql, text_storage);
}

fn CQIntStrMapChecked(
    cache:        RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
    text_storage: u8[>..]&,
) -> dictionary<i64, const u8[:]>, bool, pg::Error[] {
    return CQIntStrMap(cache, adapter, bucket, ram_key, sql, text_storage);
}

fn CTQIntArrChecked(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> i64[>..], bool, pg::Error[] {
    return CTQIntArr(cache, adapter, ttl_seconds, bucket, ram_key, sql);
}

fn CTQStrArrChecked(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:],
) -> A::StringList, bool, pg::Error[] {
    return CTQStrArr(cache, adapter, ttl_seconds, bucket, ram_key, sql);
}

fn CTQStrStrMapChecked(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:], text_storage: u8[>..]&,
) -> dictionary<const u8[:], const u8[:]>, bool, pg::Error[] {
    return CTQStrStrMap(cache, adapter, ttl_seconds, bucket, ram_key, sql, text_storage);
}

fn CTQIntStrMapChecked(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:], text_storage: u8[>..]&,
) -> dictionary<i64, const u8[:]>, bool, pg::Error[] {
    return CTQIntStrMap(cache, adapter, ttl_seconds, bucket, ram_key, sql, text_storage);
}

// PostgreSQL's JSON conversion is the Goose equivalent of Go's dynamic map
// scan: unlike a statically typed dictionary, JsonTree can retain nested
// objects, arrays, nulls, booleans, numbers, and strings. The returned tree
// owns the parsed node arena and must stay alive while its nodes are used.
fn pg_dynamic_query_body(sql: const u8[:]) -> u8[>..] {
    return S::TrimChars(sql, "; \t\r\n");
}

fn pg_json_rows_sql(sql: const u8[:]) -> u8[>..] {
    let query = pg_dynamic_query_body(sql);
    return str(
        "SELECT COALESCE(jsonb_agg(gotro_data.value ORDER BY gotro_data.ordinal), '[]'::jsonb)::text ",
        "FROM (SELECT row_number() OVER () AS ordinal, to_jsonb(gotro_row) AS value ",
        "FROM (", query, ") AS gotro_row) AS gotro_data",
    );
}

fn pg_json_row_arrays_sql(sql: const u8[:]) -> u8[>..] {
    let query = pg_dynamic_query_body(sql);
    return str(
        "SELECT COALESCE(jsonb_agg(gotro_data.value ORDER BY gotro_data.ordinal), '[]'::jsonb)::text FROM (",
        "SELECT row_number() OVER () AS ordinal, ",
        "(SELECT COALESCE(json_agg(gotro_value.value ORDER BY gotro_value.ordinal), '[]'::json) ",
        "FROM json_each(gotro_row.row_json) WITH ORDINALITY AS gotro_value(key, value, ordinal)) AS value ",
        "FROM (SELECT row_to_json(gotro_source)::json AS row_json FROM (", query,
        ") AS gotro_source) AS gotro_row",
        ") AS gotro_data",
    );
}

fn pg_json_first_array_sql(sql: const u8[:]) -> u8[>..] {
    let query = pg_dynamic_query_body(sql);
    return str(
        "SELECT COALESCE((SELECT (SELECT COALESCE(json_agg(gotro_value.value ORDER BY gotro_value.ordinal), '[]'::json) ",
        "FROM json_each(gotro_row.row_json) WITH ORDINALITY AS gotro_value(key, value, ordinal)) ",
        "FROM (SELECT row_to_json(gotro_source)::json AS row_json FROM (", query,
        ") AS gotro_source LIMIT 1) AS gotro_row), '[]'::json)::text",
    );
}

fn pg_json_first_row_sql(sql: const u8[:]) -> u8[>..] {
    let query = pg_dynamic_query_body(sql);
    return str(
        "SELECT COALESCE((SELECT to_jsonb(gotro_row) FROM (", query,
        ") AS gotro_row LIMIT 1), '{}'::jsonb)::text",
    );
}

fn pg_json_text_key_sql(key: const u8[:]) -> u8[>..] {
    const digits: const u8[:] = "0123456789abcdef";
    var hex: u8[>..] = [];
    for byte in key {
        hex.push(digits[(byte >> 4) as i64]);
        hex.push(digits[(byte & 0x0F) as i64]);
    }
    return str("convert_from(decode('", hex, "', 'hex'), 'UTF8')");
}

fn pg_json_indexed_rows_sql(index: const u8[:], sql: const u8[:]) -> u8[>..] {
    let query = pg_dynamic_query_body(sql);
    let key = pg_json_text_key_sql(index);
    return str(
        "SELECT COALESCE(jsonb_object_agg(",
        "COALESCE(gotro_data.value ->> ", key, ", ''), gotro_data.value ORDER BY gotro_data.ordinal), ",
        "'{}'::jsonb)::text FROM (",
        "SELECT row_number() OVER () AS ordinal, to_jsonb(gotro_row) AS value ",
        "FROM (", query, ") AS gotro_row",
        ") AS gotro_data",
    );
}

// pg_json_indexed_arrays_sql keeps result columns in their SELECT order by
// using row_to_json (the json, not jsonb, representation) and json_each's
// ordinality. key_index is zero-based; value_start is one-based and lets the
// caller either retain the key column or return only the columns after it.
fn pg_json_indexed_arrays_sql(key_index: i64, value_start: i64, sql: const u8[:]) -> u8[>..] {
    let query = pg_dynamic_query_body(sql);
    let key_position = X::ToS(key_index);
    let value_position = X::ToS(value_start);
    return str(
        "SELECT COALESCE(jsonb_object_agg(gotro_data.key, gotro_data.value ORDER BY gotro_data.ordinal), ",
        "'{}'::jsonb)::text FROM (",
        "SELECT row_number() OVER () AS ordinal, COALESCE(gotro_key.value #>> '{}', '') AS key, ",
        "(SELECT COALESCE(json_agg(gotro_value.value ORDER BY gotro_value.ordinal), '[]'::json) ",
        "FROM json_each(gotro_row.row_json) WITH ORDINALITY AS gotro_value(key, value, ordinal) ",
        "WHERE gotro_value.ordinal >= ", value_position, ") AS value ",
        "FROM (SELECT row_to_json(gotro_source)::json AS row_json FROM (", query,
        ") AS gotro_source) AS gotro_row ",
        "CROSS JOIN LATERAL json_each(gotro_row.row_json) WITH ORDINALITY ",
        "AS gotro_key(key, value, ordinal) ",
        "WHERE gotro_key.ordinal - 1 = ", key_position,
        ") AS gotro_data",
    );
}

fn load_pg_json_tree(tree: S::JsonTree&, adapter: Adapter&, sql: const u8[:]) -> bool, pg::Error[] {
    let json_text, found, errors = QStr(adapter, sql);
    if !found || errors.len > 0 { return false, errors; }
    return S::JsonParseTree(tree, json_text), errors;
}

fn load_pg_json_tree(
    tree: S::JsonTree&, adapter: Adapter&, sql: const u8[:], params: const pg::Params&,
) -> bool, pg::Error[] {
    let json_text, found, errors = QStr(adapter, sql, params);
    if !found || errors.len > 0 { return false, errors; }
    return S::JsonParseTree(tree, json_text), errors;
}

fn load_pg_json_any(value: X::Any&, adapter: Adapter&, sql: const u8[:]) -> bool, pg::Error[] {
    let json_text, found, errors = QStr(adapter, sql);
    if !found || errors.len > 0 { return false, errors; }
    let decoded, valid = X::AnyFromJsonExact(json_text);
    if !valid { return false, errors; }
    value = copy(decoded);
    return true, errors;
}

fn load_pg_json_any(
    value: X::Any&, adapter: Adapter&, sql: const u8[:], params: const pg::Params&,
) -> bool, pg::Error[] {
    let json_text, found, errors = QStr(adapter, sql, params);
    if !found || errors.len > 0 { return false, errors; }
    let decoded, valid = X::AnyFromJsonExact(json_text);
    if !valid { return false, errors; }
    value = copy(decoded);
    return true, errors;
}

// QMapArrayTree is the dynamic JSON-tree equivalent of Go's QMapArray. It
// keeps PostgreSQL values typed in JSON (including nested arrays, objects,
// booleans, and nulls) and returns an owned tree that the caller can inspect.
fn QMapArrayTree(adapter: Adapter&, sql: const u8[:], tree: S::JsonTree&) -> bool, pg::Error[] {
    return load_pg_json_tree(tree, adapter, pg_json_rows_sql(sql));
}

fn QMapArrayTree(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return load_pg_json_tree(tree, adapter, pg_json_rows_sql(sql), params);
}

// QArrayTree returns every row as a JSON array in SELECT-column order, which
// is the dynamic-tree equivalent of Go's QArray. Nested values and SQL NULL
// remain typed JSON values.
fn QArrayTree(adapter: Adapter&, sql: const u8[:], tree: S::JsonTree&) -> bool, pg::Error[] {
    return load_pg_json_tree(tree, adapter, pg_json_row_arrays_sql(sql));
}

fn QArrayTree(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return load_pg_json_tree(tree, adapter, pg_json_row_arrays_sql(sql), params);
}

// QFirstArrayTree returns the first row as an ordered JSON array. An empty
// result returns [], matching Go's QFirstArray empty-slice zero value.
fn QFirstArrayTree(adapter: Adapter&, sql: const u8[:], tree: S::JsonTree&) -> bool, pg::Error[] {
    return load_pg_json_tree(tree, adapter, pg_json_first_array_sql(sql));
}

fn QFirstArrayTree(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return load_pg_json_tree(tree, adapter, pg_json_first_array_sql(sql), params);
}

// QFirstMapTree returns the first result row as an object. An empty query
// returns an empty object, matching Go's QFirstMap zero value.
fn QFirstMapTree(adapter: Adapter&, sql: const u8[:], tree: S::JsonTree&) -> bool, pg::Error[] {
    return load_pg_json_tree(tree, adapter, pg_json_first_row_sql(sql));
}

fn QFirstMapTree(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return load_pg_json_tree(tree, adapter, pg_json_first_row_sql(sql), params);
}

// QStrMapMapTree indexes each result row by the selected field's text value.
// Duplicate keys keep the last row, matching Go's QStrMapMap helper.
fn QStrMapMapTree(
    adapter: Adapter&, index: const u8[:], sql: const u8[:], tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return load_pg_json_tree(tree, adapter, pg_json_indexed_rows_sql(index, sql));
}

fn QStrMapMapTree(
    adapter: Adapter&, index: const u8[:], sql: const u8[:], params: const pg::Params&, tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return load_pg_json_tree(tree, adapter, pg_json_indexed_rows_sql(index, sql), params);
}

// QStrIdxArrMapTree indexes each row by its zero-based result-column position
// and keeps the full row as a JSON array in SELECT-column order. Duplicate
// keys keep the last row, matching Go's QStrIdxArrMap. Nested JSON values and
// SQL NULL are retained as JSON values.
fn QStrIdxArrMapTree(
    adapter: Adapter&, key_index: i64, sql: const u8[:], tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return load_pg_json_tree(tree, adapter, pg_json_indexed_arrays_sql(key_index, 1, sql));
}

fn QStrIdxArrMapTree(
    adapter: Adapter&, key_index: i64, sql: const u8[:], params: const pg::Params&, tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return load_pg_json_tree(tree, adapter, pg_json_indexed_arrays_sql(key_index, 1, sql), params);
}

// QStrShiftArrMapTree indexes by the first result column and returns the rest
// of each row as an array in SELECT-column order, matching Go's
// QStrShiftArrMap and QStrArrMap helpers.
fn QStrShiftArrMapTree(adapter: Adapter&, sql: const u8[:], tree: S::JsonTree&) -> bool, pg::Error[] {
    return load_pg_json_tree(tree, adapter, pg_json_indexed_arrays_sql(0, 2, sql));
}

fn QStrShiftArrMapTree(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return load_pg_json_tree(tree, adapter, pg_json_indexed_arrays_sql(0, 2, sql), params);
}

// QStrArrMapTree is the direct Go-name alias for QStrShiftArrMapTree.
fn QStrArrMapTree(adapter: Adapter&, sql: const u8[:], tree: S::JsonTree&) -> bool, pg::Error[] {
    return QStrShiftArrMapTree(adapter, sql, tree);
}

fn QStrArrMapTree(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return QStrShiftArrMapTree(adapter, sql, params, tree);
}

// The Any projection helpers return owned X::Any values with the same nested
// JSON shapes as the Go dynamic query helpers. AnyFromJsonExact preserves
// signed and unsigned integer tokens and keeps decimal or out-of-range integer
// tokens available as exact JSON numbers.
fn QMapArrayAny(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return load_pg_json_any(value, adapter, pg_json_rows_sql(sql));
}

fn QMapArrayAny(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return load_pg_json_any(value, adapter, pg_json_rows_sql(sql), params);
}

fn QArrayAny(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return load_pg_json_any(value, adapter, pg_json_row_arrays_sql(sql));
}

fn QArrayAny(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return load_pg_json_any(value, adapter, pg_json_row_arrays_sql(sql), params);
}

fn QFirstArrayAny(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return load_pg_json_any(value, adapter, pg_json_first_array_sql(sql));
}

fn QFirstArrayAny(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return load_pg_json_any(value, adapter, pg_json_first_array_sql(sql), params);
}

fn QFirstMapAny(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return load_pg_json_any(value, adapter, pg_json_first_row_sql(sql));
}

fn QFirstMapAny(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return load_pg_json_any(value, adapter, pg_json_first_row_sql(sql), params);
}

fn QStrMapMapAny(
    adapter: Adapter&, index: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return load_pg_json_any(value, adapter, pg_json_indexed_rows_sql(index, sql));
}

fn QStrMapMapAny(
    adapter: Adapter&, index: const u8[:], sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return load_pg_json_any(value, adapter, pg_json_indexed_rows_sql(index, sql), params);
}

fn QStrIdxArrMapAny(
    adapter: Adapter&, key_index: i64, sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return load_pg_json_any(value, adapter, pg_json_indexed_arrays_sql(key_index, 1, sql));
}

fn QStrIdxArrMapAny(
    adapter: Adapter&, key_index: i64, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return load_pg_json_any(value, adapter, pg_json_indexed_arrays_sql(key_index, 1, sql), params);
}

fn QStrShiftArrMapAny(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return load_pg_json_any(value, adapter, pg_json_indexed_arrays_sql(0, 2, sql));
}

fn QStrShiftArrMapAny(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return load_pg_json_any(value, adapter, pg_json_indexed_arrays_sql(0, 2, sql), params);
}

fn QStrArrMapAny(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return QStrShiftArrMapAny(adapter, sql, value);
}

fn QStrArrMapAny(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return QStrShiftArrMapAny(adapter, sql, params, value);
}

// The base names match Go's dynamic projection helpers. Goose keeps its
// caller-owned X::Any output and explicit validity/error results.
fn QArray(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return QArrayAny(adapter, sql, value);
}

fn QArray(adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&) -> bool, pg::Error[] {
    return QArrayAny(adapter, sql, params, value);
}

fn QFirstMap(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return QFirstMapAny(adapter, sql, value);
}

fn QFirstMap(adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&) -> bool, pg::Error[] {
    return QFirstMapAny(adapter, sql, params, value);
}

fn QFirstArray(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return QFirstArrayAny(adapter, sql, value);
}

fn QFirstArray(adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&) -> bool, pg::Error[] {
    return QFirstArrayAny(adapter, sql, params, value);
}

fn QMapArray(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return QMapArrayAny(adapter, sql, value);
}

fn QMapArray(adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&) -> bool, pg::Error[] {
    return QMapArrayAny(adapter, sql, params, value);
}

fn QStrIdxArrMap(
    adapter: Adapter&, key_index: i64, sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return QStrIdxArrMapAny(adapter, key_index, sql, value);
}

fn QStrIdxArrMap(
    adapter: Adapter&, key_index: i64, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return QStrIdxArrMapAny(adapter, key_index, sql, params, value);
}

fn QStrShiftArrMap(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return QStrShiftArrMapAny(adapter, sql, value);
}

fn QStrShiftArrMap(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return QStrShiftArrMapAny(adapter, sql, params, value);
}

fn QStrArrMap(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return QStrArrMapAny(adapter, sql, value);
}

fn QStrArrMap(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return QStrArrMapAny(adapter, sql, params, value);
}

fn QStrMapMap(
    adapter: Adapter&, index: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return QStrMapMapAny(adapter, index, sql, value);
}

fn QStrMapMap(
    adapter: Adapter&, index: const u8[:], sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return QStrMapMapAny(adapter, index, sql, params, value);
}

fn QArrayChecked(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return QArrayAny(adapter, sql, value);
}

fn QArrayChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return QArrayAny(adapter, sql, params, value);
}

fn QFirstMapChecked(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return QFirstMapAny(adapter, sql, value);
}

fn QFirstMapChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return QFirstMapAny(adapter, sql, params, value);
}

fn QFirstArrayChecked(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return QFirstArrayAny(adapter, sql, value);
}

fn QFirstArrayChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return QFirstArrayAny(adapter, sql, params, value);
}

fn QMapArrayChecked(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return QMapArrayAny(adapter, sql, value);
}

fn QMapArrayChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return QMapArrayAny(adapter, sql, params, value);
}

fn QStrIdxArrMapChecked(
    adapter: Adapter&, key_index: i64, sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return QStrIdxArrMapAny(adapter, key_index, sql, value);
}

fn QStrIdxArrMapChecked(
    adapter: Adapter&, key_index: i64, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return QStrIdxArrMapAny(adapter, key_index, sql, params, value);
}

fn QStrShiftArrMapChecked(
    adapter: Adapter&, sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return QStrShiftArrMapAny(adapter, sql, value);
}

fn QStrShiftArrMapChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return QStrShiftArrMapAny(adapter, sql, params, value);
}

fn QStrArrMapChecked(adapter: Adapter&, sql: const u8[:], value: X::Any&) -> bool, pg::Error[] {
    return QStrArrMapAny(adapter, sql, value);
}

fn QStrArrMapChecked(
    adapter: Adapter&, sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return QStrArrMapAny(adapter, sql, params, value);
}

fn QStrMapMapChecked(
    adapter: Adapter&, index: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return QStrMapMapAny(adapter, index, sql, value);
}

fn QStrMapMapChecked(
    adapter: Adapter&, index: const u8[:], sql: const u8[:], params: const pg::Params&, value: X::Any&,
) -> bool, pg::Error[] {
    return QStrMapMapAny(adapter, index, sql, params, value);
}

fn query_dynamic_tree(
    cache:       RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:],
    result_kind: const u8[:], sql: const u8[:], tree: S::JsonTree&,
) -> bool, pg::Error[] {
    let key = query_cache_ttl_key(bucket, ram_key, result_kind);
    let cached, found, hit = query_cache_get_key(cache, key, Dummy::ValueKindJson);
    if hit {
        if S::JsonParseTree(tree, cached.text) {
            var errors: pg::Error[] = [];
            return found, errors;
        }
        RamCache::DeletePrefix(cache, key);
    }

    let valid, errors = load_pg_json_tree(tree, adapter, sql);
    if errors.len == 0 && valid {
        RamCache::SetJsonChecked(cache, key, tree.source);
        RamCache::SetBool(cache, query_cache_found_key(key), valid);
    }
    return valid, errors;
}

fn query_dynamic_tree_custom_ttl(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], result_kind: const u8[:],
    sql:    const u8[:], tree: S::JsonTree&,
) -> bool, pg::Error[] {
    let key = query_cache_ttl_key(bucket, ram_key, str("custom-", result_kind));
    if ttl_seconds > 0 {
        let cached, found, hit = query_cache_get_key(cache, key, Dummy::ValueKindJson);
        if hit {
            if S::JsonParseTree(tree, cached.text) {
                var errors: pg::Error[] = [];
                return found, errors;
            }
            RamCache::DeletePrefix(cache, key);
        }
    }

    let valid, errors = load_pg_json_tree(tree, adapter, sql);
    if errors.len == 0 && valid && ttl_seconds > 0 {
        query_cache_set_json_ttl(cache, key, tree.source, valid, ttl_seconds);
    }
    return valid, errors;
}

fn query_dynamic_any(
    cache:       RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:],
    result_kind: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    let key = query_cache_ttl_key(bucket, ram_key, result_kind);
    let cached, found, hit = query_cache_get_key(cache, key, Dummy::ValueKindJson);
    if hit {
        let decoded, valid = X::AnyFromJsonExact(cached.text);
        if valid { value = copy(decoded); var errors: pg::Error[] = []; return found, errors; }
        RamCache::DeletePrefix(cache, key);
    }

    let json_text, row_found, errors = QStr(adapter, sql);
    if !row_found || errors.len > 0 { return false, errors; }
    let decoded, valid = X::AnyFromJsonExact(json_text);
    if !valid { return false, errors; }
    value = copy(decoded);
    RamCache::SetJsonChecked(cache, key, json_text);
    RamCache::SetBool(cache, query_cache_found_key(key), true);
    return true, errors;
}

fn query_dynamic_any_custom_ttl(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], result_kind: const u8[:],
    sql:    const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    let key = query_cache_ttl_key(bucket, ram_key, str("custom-", result_kind));
    if ttl_seconds > 0 {
        let cached, found, hit = query_cache_get_key(cache, key, Dummy::ValueKindJson);
        if hit {
            let decoded, valid = X::AnyFromJsonExact(cached.text);
            if valid { value = copy(decoded); var errors: pg::Error[] = []; return found, errors; }
            RamCache::DeletePrefix(cache, key);
        }
    }

    let json_text, row_found, errors = QStr(adapter, sql);
    if !row_found || errors.len > 0 { return false, errors; }
    let decoded, valid = X::AnyFromJsonExact(json_text);
    if !valid { return false, errors; }
    value = copy(decoded);
    if ttl_seconds > 0 { query_cache_set_json_ttl(cache, key, json_text, true, ttl_seconds); }
    return true, errors;
}

// CQMapArrayTree is a read-only dynamic JSON-tree equivalent of Go's
// CQMapArray, preserving PostgreSQL row values and nested JSON types.
fn CQMapArrayTree(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:],
    sql:   const u8[:], tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return query_dynamic_tree(cache, adapter, bucket, ram_key, "dynamic-row-array", pg_json_rows_sql(sql), tree);
}

// CQFirstMapTree returns the first row as a JSON object, or an empty object
// when the query returns no rows, matching Go's CQFirstMap zero value.
fn CQFirstMapTree(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:],
    sql:   const u8[:], tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return query_dynamic_tree(
        cache, adapter, bucket, ram_key, "dynamic-first-map", pg_json_first_row_sql(sql), tree,
    );
}

// CQStrMapMapTree returns a JSON object keyed by the selected row field. The
// key is encoded as hex in generated SQL, so arbitrary UTF-8 names cannot
// become SQL syntax. Duplicate keys keep the last row, as Go's map helper does.
fn CQStrMapMapTree(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:],
    index: const u8[:], sql: const u8[:], tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return query_dynamic_tree(
        cache, adapter, bucket, ram_key, "dynamic-string-map-map", pg_json_indexed_rows_sql(index, sql), tree,
    );
}

// CTQMapArrayTree uses a caller-selected TTL instead of RamCache::Init. It
// preserves the dynamic JSON values represented by Go's CTQMapArray.
fn CTQMapArrayTree(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:], tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return query_dynamic_tree_custom_ttl(
        cache, adapter, ttl_seconds, bucket, ram_key, "dynamic-row-array", pg_json_rows_sql(sql), tree,
    );
}

// CTQFirstMapTree is the custom-TTL JSON-tree equivalent of Go's CTQFirstMap.
fn CTQFirstMapTree(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:], tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return query_dynamic_tree_custom_ttl(
        cache, adapter, ttl_seconds, bucket, ram_key, "dynamic-first-map", pg_json_first_row_sql(sql), tree,
    );
}

// CTQStrMapMapTree indexes a JSON-tree result and applies a caller-selected TTL.
fn CTQStrMapMapTree(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], index: const u8[:], sql: const u8[:], tree: S::JsonTree&,
) -> bool, pg::Error[] {
    return query_dynamic_tree_custom_ttl(
        cache, adapter, ttl_seconds, bucket, ram_key, "dynamic-string-map-map",
        pg_json_indexed_rows_sql(index, sql), tree,
    );
}

// CQ*Any and CTQ*Any return Go-shaped dynamic query results as owned X::Any.
// Their cache keys are type-specific, so an Any result cannot collide with the
// existing JSON-tree cache entry for the same bucket and key.
fn CQMapArrayAny(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:],
    sql:   const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return query_dynamic_any(cache, adapter, bucket, ram_key, "dynamic-any-row-map", pg_json_rows_sql(sql), value);
}

fn CQFirstMapAny(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:],
    sql:   const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return query_dynamic_any(cache, adapter, bucket, ram_key, "dynamic-any-first-map", pg_json_first_row_sql(sql), value);
}

fn CQStrMapMapAny(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:],
    index: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return query_dynamic_any(
        cache, adapter, bucket, ram_key, "dynamic-any-string-map-map", pg_json_indexed_rows_sql(index, sql), value,
    );
}

fn CTQMapArrayAny(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return query_dynamic_any_custom_ttl(
        cache, adapter, ttl_seconds, bucket, ram_key, "dynamic-any-row-map", pg_json_rows_sql(sql), value,
    );
}

fn CTQFirstMapAny(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return query_dynamic_any_custom_ttl(
        cache, adapter, ttl_seconds, bucket, ram_key, "dynamic-any-first-map", pg_json_first_row_sql(sql), value,
    );
}

fn CTQStrMapMapAny(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], index: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return query_dynamic_any_custom_ttl(
        cache, adapter, ttl_seconds, bucket, ram_key, "dynamic-any-string-map-map",
        pg_json_indexed_rows_sql(index, sql), value,
    );
}

// Cached base names match Go's dynamic projection helpers and retain Goose's
// caller-owned X::Any output and explicit validity/error results.
fn CQMapArray(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:],
    sql:   const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return CQMapArrayAny(cache, adapter, bucket, ram_key, sql, value);
}

fn CQFirstMap(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:],
    sql:   const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return CQFirstMapAny(cache, adapter, bucket, ram_key, sql, value);
}

fn CQStrMapMap(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:],
    index: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return CQStrMapMapAny(cache, adapter, bucket, ram_key, index, sql, value);
}

fn CTQMapArray(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return CTQMapArrayAny(cache, adapter, ttl_seconds, bucket, ram_key, sql, value);
}

fn CTQFirstMap(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return CTQFirstMapAny(cache, adapter, ttl_seconds, bucket, ram_key, sql, value);
}

fn CTQStrMapMap(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], index: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return CTQStrMapMapAny(cache, adapter, ttl_seconds, bucket, ram_key, index, sql, value);
}

// Checked aliases match Go's cached dynamic-projection names while retaining
// Goose's caller-owned X::Any output and explicit PostgreSQL errors.
fn CQMapArrayChecked(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:],
    sql:   const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return CQMapArrayAny(cache, adapter, bucket, ram_key, sql, value);
}

fn CQFirstMapChecked(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:],
    sql:   const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return CQFirstMapAny(cache, adapter, bucket, ram_key, sql, value);
}

fn CQStrMapMapChecked(
    cache: RamCache::Cache&, adapter: Adapter&, bucket: const u8[:], ram_key: const u8[:],
    index: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return CQStrMapMapAny(cache, adapter, bucket, ram_key, index, sql, value);
}

fn CTQMapArrayChecked(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return CTQMapArrayAny(cache, adapter, ttl_seconds, bucket, ram_key, sql, value);
}

fn CTQFirstMapChecked(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return CTQFirstMapAny(cache, adapter, ttl_seconds, bucket, ram_key, sql, value);
}

fn CTQStrMapMapChecked(
    cache:  RamCache::Cache&, adapter: Adapter&, ttl_seconds: i64,
    bucket: const u8[:], ram_key: const u8[:], index: const u8[:], sql: const u8[:], value: X::Any&,
) -> bool, pg::Error[] {
    return CTQStrMapMapAny(cache, adapter, ttl_seconds, bucket, ram_key, index, sql, value);
}
