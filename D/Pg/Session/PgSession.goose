import std;
import dictionary;
import pg from "github.com/kaitk/goose-postgres@v0.0.10";
import Pg from "..";
import PgTls from "../PgTls";
import tls from "SorinS/tlsgoose@v0.9.5";
import entropy from "SorinS/entropygoose@v0.9.5";
import bignum from "SorinS/bigmongoose@v0.9.5";
import asn1 from "SorinS/asn1goose@v0.9.5";
import x509 from "SorinS/x509goose@v0.9.5";
import tls.handshake;
import tls.record;
import x509.pool;
import F from "../../../F";
import S from "../../../S";
import T from "../../../T";
import X from "../../../X";

namespace PgSession;

const session_actor_id: i64 = 1;

// Product is the PostgreSQL session backend identifier used by Go's
// PostgreSession.Product.
fn Product() -> const u8[:] { return "Pg"; }

// Init installs the shared PostgreSQL helper functions and creates the base
// table used by Go's NewSession. Table names must be trusted SQL identifiers.
fn Init(adapter: Pg::Adapter&, table: const u8[:], users_table: const u8[:]) -> pg::Error[] {
    let function_errors = Pg::InitFunctions(adapter);
    if function_errors.len > 0 { return function_errors; }
    return Pg::CreateBaseTable(adapter, table, users_table);
}

// GetStr matches Go's scalar M.SX.GetStr conversions after its JSON decode.
// Go decodes JSON numbers into float64, so parse PostgreSQL's exact JSONB text
// as float64 before formatting it with Go-compatible fixed decimal notation.
fn GetStr(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> u8[>..], bool, pg::Error[] {
    var params = pg::Params { .. };
    pg::param(params, key);
    let tagged, found, errors = Pg::QStr(
        adapter,
        str(
            "SELECT CASE WHEN jsonb_typeof(data->'value') = 'number' ",
            "THEN 'n:' || (data->>'value') ELSE 's:' || ",
            "CASE WHEN jsonb_typeof(data->'value') IN ('array','object','null') THEN '' ",
            "ELSE COALESCE(data->>'value','') END END FROM ", table,
            " WHERE unique_id = $1 AND NOT is_deleted",
        ),
        params,
    );
    if errors.len > 0 || !found { return [], found, errors; }
    if tagged.len < 2 || tagged[1] != ':' { return [], false, []; }
    let value = tagged[2..];
    if tagged[0] == 'n' {
        let numeric, valid = S::AsF(value);
        if !valid { return [], true, []; }
        return F::ToS(numeric), true, [];
    }
    return value, true, [];
}

// GetInt applies Go's M.SX.GetInt conversion, including booleans as 0 or 1.
fn GetInt(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> i64, bool, pg::Error[] {
    return get_session_int_field(adapter, table, key, "value");
}

// GetJson returns an object-valued session entry as owned JSON text. Goose uses
// this typed JSON boundary in place of Go's map[string]any result.
fn GetJson(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> u8[>..], bool, pg::Error[] {
    var params = pg::Params { .. };
    pg::param(params, key);
    let value, found, errors = Pg::QStr(
        adapter,
        str("SELECT COALESCE((data->'value')::text,'') FROM ", table, " WHERE unique_id = $1 AND NOT is_deleted"),
        params,
    );
    if errors.len > 0 || !found { return value, false, errors; }
    if !json_object_valid(value) { return [], false, []; }
    return value, true, [];
}

// GetAny returns the session value as an owned dynamic value. Unlike GetJson,
// it accepts every JSON value (including arrays, scalars, and null) and
// preserves wide integers instead of limiting callers to an object map.
fn GetAny(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> X::Any, bool, pg::Error[] {
    var params = pg::Params { .. };
    pg::param(params, key);
    let value, found, errors = Pg::QStr(
        adapter,
        str("SELECT COALESCE((data->'value')::text,'') FROM ", table, " WHERE unique_id = $1 AND NOT is_deleted"),
        params,
    );
    if errors.len > 0 || !found { return X::AnyNull(), false, errors; }
    let dynamic, valid = X::AnyFromJson(value);
    if !valid { return X::AnyNull(), false, []; }
    return dynamic, true, [];
}

// GetMSX matches Go's map-valued session accessor. The output is a dynamic
// object because Goose exposes the JSON-compatible map through X::Any.
fn GetMSX(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> X::Any, bool, pg::Error[] {
    let value, found, errors = GetAny(adapter, table, key);
    if errors.len > 0 || !found { return X::AnyNull(), false, errors; }
    let _, is_map = X::AnyMapLen(value);
    if !is_map { return X::AnyNull(), false, []; }
    return value, true, [];
}

// Expiry returns the remaining whole seconds, matching Go's PostgreSession.
// A found record without an expiry returns zero; an already-expired record may
// return a negative value.
fn Expiry(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> i64, bool, pg::Error[] {
    let expiry, found, errors = get_session_int_field(adapter, table, key, "expired_at");
    if errors.len > 0 || !found { return 0, found, errors; }
    if expiry < 1 { return 0, true, []; }
    return expiry - T::Epoch(), true, [];
}

// Match Go's JSON map accessors: numbers have already become float64, while
// string values still use X::ToI's integer-then-float conversion.
fn get_session_int_field(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], field: const u8[:]) -> i64, bool, pg::Error[] {
    var params = pg::Params { .. };
    pg::param(params, key);
    let tagged, found, errors = Pg::QStr(
        adapter,
        str(
            "SELECT CASE WHEN jsonb_typeof(data->'", field, "') = 'number' ",
            "THEN 'n:' || COALESCE(data->>'", field, "','') ",
            "WHEN jsonb_typeof(data->'", field, "') = 'boolean' ",
            "THEN 'b:' || CASE WHEN data->'", field, "' = 'true'::jsonb THEN '1' ELSE '0' END ",
            "ELSE 's:' || COALESCE(data->>'", field, "','') END FROM ", table,
            " WHERE unique_id = $1 AND NOT is_deleted",
        ),
        params,
    );
    if errors.len > 0 || !found { return 0, found, errors; }
    if tagged.len < 2 || tagged[1] != ':' { return 0, false, []; }
    let value = tagged[2..];
    if tagged[0] == 'n' {
        let numeric, valid = S::AsF(value);
        if !valid { return 0, true, []; }
        return numeric as! i64, true, [];
    }
    return X::ToI(value), true, [];
}

// Typed setters preserve other data keys and any existing expiry.
fn SetStr(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: const u8[:]) -> i64, bool, pg::Error[] {
    return set_value(adapter, table, key, X::ToJson(value), 0, false);
}

fn SetInt(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: i64) -> i64, bool, pg::Error[] {
    return set_value(adapter, table, key, X::ToJson(value), 0, false);
}

fn SetFloat(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: f64) -> i64, bool, pg::Error[] {
    return set_value(adapter, table, key, X::ToJson(value), 0, false);
}

fn SetBool(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: bool) -> i64, bool, pg::Error[] {
    return set_value(adapter, table, key, X::ToJson(value), 0, false);
}

fn SetJson(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value_json: const u8[:]) -> i64, bool, pg::Error[] {
    if !json_object_valid(value_json) { return 0, false, []; }
    return set_value(adapter, table, key, value_json, 0, false);
}

// SetAny stores a JSON-compatible dynamic value and preserves nested values and
// exact i64/u64 integers. Unsupported MessagePack-only values are rejected.
fn SetAny(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: X::Any&) -> i64, bool, pg::Error[] {
    let value_json, valid = X::AnyToJson(value);
    if !valid { return 0, false, []; }
    return set_value(adapter, table, key, value_json, 0, false);
}

// SetMSX preserves Go's map-shaped setter name and boundary. Null is accepted
// for a nil Go map; other non-object JSON values are rejected.
fn SetMSX(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: X::Any&) -> i64, bool, pg::Error[] {
    let kind = X::AnyKind(value);
    if kind != X::AnyKindMap && kind != X::AnyKindNil { return 0, false, []; }
    return SetAny(adapter, table, key, value);
}

// Fade helpers set the same expiration field as Go's PostgreSession.FadeVal.
// JSON input must be an object, as Go's M.SX is.
fn FadeStr(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: const u8[:], seconds: i64) -> i64, bool, pg::Error[] {
    return set_value(adapter, table, key, X::ToJson(value), T::Epoch() + seconds, true);
}

fn FadeInt(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: i64, seconds: i64) -> i64, bool, pg::Error[] {
    return set_value(adapter, table, key, X::ToJson(value), T::Epoch() + seconds, true);
}

fn FadeFloat(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: f64, seconds: i64) -> i64, bool, pg::Error[] {
    return set_value(adapter, table, key, X::ToJson(value), T::Epoch() + seconds, true);
}

fn FadeBool(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: bool, seconds: i64) -> i64, bool, pg::Error[] {
    return set_value(adapter, table, key, X::ToJson(value), T::Epoch() + seconds, true);
}

fn FadeJson(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value_json: const u8[:], seconds: i64) -> i64, bool, pg::Error[] {
    if !json_object_valid(value_json) { return 0, false, []; }
    return set_value(adapter, table, key, value_json, T::Epoch() + seconds, true);
}

fn FadeAny(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: X::Any&, seconds: i64) -> i64, bool, pg::Error[] {
    let value_json, valid = X::AnyToJson(value);
    if !valid { return 0, false, []; }
    return set_value(adapter, table, key, value_json, T::Epoch() + seconds, true);
}

// FadeMSX is the expiring counterpart to SetMSX and retains its map boundary.
fn FadeMSX(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: X::Any&, seconds: i64) -> i64, bool, pg::Error[] {
    let kind = X::AnyKind(value);
    if kind != X::AnyKindMap && kind != X::AnyKindNil { return 0, false, []; }
    return FadeAny(adapter, table, key, value, seconds);
}

fn set_value(
    adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value_json: const u8[:],
    expiry:  i64, has_expiry: bool,
) -> i64, bool, pg::Error[] {
    if value_json.len == 0 { return 0, false, []; }
    var params = pg::Params { .. };
    pg::param(params, key);
    pg::param(params, value_json);
    var query: u8[>..] = [];
    query.append("INSERT INTO ");
    query.append(table);
    query.append(" (unique_id, data, created_by) VALUES ($1, jsonb_build_object('value', $2::jsonb");
    if has_expiry {
        pg::param(params, expiry);
        query.append(", 'expired_at', $3::bigint");
    }
    query.append("), 1) ON CONFLICT (unique_id) DO UPDATE SET data = COALESCE(data, '{}'::jsonb) || jsonb_build_object('value', $2::jsonb");
    if has_expiry { query.append(", 'expired_at', $3::bigint"); }
    query.append("), updated_by = 1 RETURNING id");
    var id = 0;
    var found = false;
    let _, errors = Pg::Query(adapter, query, params) { row =>
        let row_id, valid = Pg::Int64(row, 0);
        if valid { id = row_id; found = true; }
    };
    return id, found && errors.len == 0, errors;
}

// Del soft-deletes the active session row, using the same actor ID as Go.
fn Del(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> bool, pg::Error[] {
    var params = pg::Params { .. };
    pg::param(params, session_actor_id);
    pg::param(params, key);
    let affected, errors = Pg::Exec(
        adapter,
        str("UPDATE ", table, " SET deleted_by = $1, is_deleted = TRUE WHERE unique_id = $2 AND NOT is_deleted"),
        params,
    );
    return affected > 0, errors;
}

// Inc atomically increments the JSON value field, preserving Go's default of
// one for a missing/null value. Malformed non-null integer text is a SQL error.
fn Inc(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> i64, bool, pg::Error[] {
    var params = pg::Params { .. };
    pg::param(params, key);
    let query = str(
        "INSERT INTO ", table, " (unique_id, data) VALUES ($1, jsonb_build_object('value', 1)) ",
        "ON CONFLICT (unique_id) DO UPDATE SET data = jsonb_merge(data, ",
        "jsonb_build_object('value', COALESCE((data->>'value')::BIGINT + 1, 1))), updated_by = 1 ",
        "RETURNING (data->>'value')::BIGINT",
    );
    var value = 0;
    var found = false;
    let _, errors = Pg::Query(adapter, query, params) { row =>
        let row_value, valid = Pg::Int64(row, 0);
        if valid { value = row_value; found = true; }
    };
    return value, found && errors.len == 0, errors;
}

fn json_object_valid(text: const u8[:]) -> bool {
    var tree = S::JsonTree { .. };
    if !S::JsonParseTree(tree, text) { return false; }
    return S::JsonTreeKind(S::JsonTreeRoot(tree)) == S::JSON_KIND_OBJECT;
}

// Go-name checked aliases retain the explicit Goose adapter, table, and
// dynamic-value arguments while matching PostgreSession's checked API names.
fn DelChecked(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> bool, pg::Error[] {
    return Del(adapter, table, key);
}

fn ExpiryChecked(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> i64, bool, pg::Error[] {
    return Expiry(adapter, table, key);
}

fn GetStrChecked(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> u8[>..], bool, pg::Error[] {
    return GetStr(adapter, table, key);
}

fn GetIntChecked(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> i64, bool, pg::Error[] {
    return GetInt(adapter, table, key);
}

fn GetMSXChecked(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> X::Any, bool, pg::Error[] {
    return GetMSX(adapter, table, key);
}

fn GetAnyChecked(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> X::Any, bool, pg::Error[] {
    return GetAny(adapter, table, key);
}

fn IncChecked(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> i64, pg::Error[] {
    let value, _, errors = Inc(adapter, table, key);
    return value, errors;
}

fn IncCheckedWithStatus(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:]) -> i64, bool, pg::Error[] {
    return Inc(adapter, table, key);
}

fn SetValChecked(
    adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: X::Any&,
) -> i64, bool, pg::Error[] {
    return SetAny(adapter, table, key, value);
}

fn FadeValChecked(
    adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: X::Any&, seconds: i64,
) -> i64, bool, pg::Error[] {
    return FadeAny(adapter, table, key, value, seconds);
}

fn SetStrChecked(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: const u8[:]) -> i64, bool, pg::Error[] {
    return SetStr(adapter, table, key, value);
}

fn SetIntChecked(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: i64) -> i64, bool, pg::Error[] {
    return SetInt(adapter, table, key, value);
}

fn SetFloatChecked(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: f64) -> i64, bool, pg::Error[] {
    return SetFloat(adapter, table, key, value);
}

fn SetBoolChecked(adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: bool) -> i64, bool, pg::Error[] {
    return SetBool(adapter, table, key, value);
}

fn FadeStrChecked(
    adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: const u8[:], seconds: i64,
) -> i64, bool, pg::Error[] {
    return FadeStr(adapter, table, key, value, seconds);
}

fn FadeIntChecked(
    adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value, seconds: i64,
) -> i64, bool, pg::Error[] {
    return FadeInt(adapter, table, key, value, seconds);
}

fn FadeFloatChecked(
    adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: f64, seconds: i64,
) -> i64, bool, pg::Error[] {
    return FadeFloat(adapter, table, key, value, seconds);
}

fn FadeBoolChecked(
    adapter: Pg::Adapter&, table: const u8[:], key: const u8[:], value: bool, seconds: i64,
) -> i64, bool, pg::Error[] {
    return FadeBool(adapter, table, key, value, seconds);
}
