import std;
import S from "../S";

namespace D;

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
