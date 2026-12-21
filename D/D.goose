import std;
import dictionary;
import S from "../S";

namespace D;

const REDIS:   u8[:] = "Rd";
const SCYLLA:  u8[:] = "Sc";
const POSTGRE: u8[:] = "Pg";
const DUMMY:   u8[:] = "Du";
const ARANGO:  u8[:] = "Ar";
const AEROSP:  u8[:] = "As";

// These mirror the default Go D aliases while keeping Goose's helpers
// statically bound to S rather than mutable package-level function values.
fn Z(value: u8[:]) -> u8[>..] { return S::Z(value); }
fn ZZ(value: u8[:]) -> u8[>..] { return S::ZZ(value); }
fn ZJ(value: u8[:]) -> u8[>..] { return S::ZJJ(value); }
fn ZI(value: i64) -> u8[>..] { return S::ZI(value); }
fn ZLIKE(value: u8[:]) -> u8[>..] { return S::ZLIKE(value); }
fn ZS(value: u8[:]) -> u8[>..] { return S::ZS(value); }

// These builders preserve Gotro's legacy quoted-IN syntax. They do not bind
// parameters and must not be treated as safe substitutes for prepared queries.
fn WhereIn(values: const u8[:][:]) -> u8[>..] {
    if values.len == 0 { return " IN ('')"; }
    var result: u8[>..] = [];
    result.append(" IN (");
    for index in values.len {
        if index > 0 { result.push(','); }
        result.append(S::Z(values[index]));
    }
    result.push(')');
    return result;
}

fn WhereInStrIds(values: const u8[:][:]) -> u8[>..] {
    if values.len == 0 { return " IN ('0')"; }
    var result: u8[>..] = [];
    result.append(" IN (");
    for index in values.len {
        if index > 0 { result.push(','); }
        result.append(S::Z(values[index]));
    }
    result.push(')');
    return result;
}

fn WhereInIds(values: i64[:]) -> u8[>..] {
    if values.len == 0 { return " IN ('0')"; }
    var result: u8[>..] = [];
    result.append(" IN (");
    for index in values.len {
        if index > 0 { result.push(','); }
        result.append(S::ZI(values[index]));
    }
    result.push(')');
    return result;
}

fn GenInsert<V>(table: u8[:], values: dictionary<const u8[:], V>&) -> u8[>..], V[>..] {
    var query:  u8[>..] = [];
    var params: V[>..]  = [];
    query.append("INSERT INTO ");
    query.append(table);
    query.append("( ");
    var count = 0;
    values.each() { key, value =>
        if count > 0 { query.append(", "); }
        query.append(key);
        params.push(value);
        count += 1;
    };
    query.append(" ) VALUES ( ");
    for index in count {
        if index > 0 { query.append(", "); }
        query.push('$');
        format_int(query, index + 1);
    }
    query.append(" ) RETURNING id");
    return query, params;
}

fn GenUpdateId<V>(table: u8[:], id: i64, values: dictionary<const u8[:], V>&) -> u8[>..], V[>..] {
    return gen_update_where(table, str("id = ", id), values);
}

fn GenUpdateIdStrings(table: u8[:], id: i64, values: dictionary<const u8[:], const u8[:]>&) -> u8[>..], const u8[:][>..] {
    return GenUpdateWhereStrings(table, str("id = ", id), values);
}

fn GenUpdateWhere<V>(table: u8[:], where: u8[:], values: dictionary<const u8[:], V>&) -> u8[>..], V[>..] {
    return gen_update_where(table, where, values);
}

fn GenUpdateWhereStrings(table: u8[:], where: u8[:], values: dictionary<const u8[:], const u8[:]>&) -> u8[>..], const u8[:][>..] {
    var query:  u8[>..]          = [];
    var params: const u8[:][>..] = [];
    query.append("UPDATE ");
    query.append(table);
    query.append(" SET ");
    var placeholder = 1;
    values.each() { key, value =>
        if key != "unique_id" || value.len > 0 {
            if placeholder > 1 { query.append(", "); }
            query.append(key);
            query.append(" = $");
            format_int(query, placeholder);
            params.push(value);
            placeholder += 1;
        }
    };
    query.append(" WHERE ");
    query.append(where);
    return query, params;
}

fn gen_update_where<V>(table: u8[:], where: u8[:], values: dictionary<const u8[:], V>&) -> u8[>..], V[>..] {
    var query:  u8[>..] = [];
    var params: V[>..]  = [];
    query.append("UPDATE ");
    query.append(table);
    query.append(" SET ");
    var placeholder = 1;
    values.each() { key, value =>
        if placeholder > 1 { query.append(", "); }
        query.append(key);
        query.append(" = $");
        format_int(query, placeholder);
        params.push(value);
        placeholder += 1;
    };
    query.append(" WHERE ");
    query.append(where);
    return query, params;
}
