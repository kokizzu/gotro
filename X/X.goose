import std;
import B from "../B";
import F from "../F";
import I from "../I";
import S from "../S";
import json;

namespace X;

fn ToU(value: u64) -> u64 { return value; }
fn ToU(value: i64) -> u64 { return value as! u64; }
fn ToU(value: f64) -> u64 { return value as! u64; }
fn ToU(value: bool) -> u64 { if value { return 1; } return 0; }
fn ToU(value: u8[:]) -> u64 {
    let text = trim(value);
    if text.len == 0 { return 0; }
    let integer, integer_ok = parse_uint(text, 10);
    if integer_ok { return integer; }
    let decimal, decimal_ok = parse_flt(text);
    if decimal_ok { return decimal as! u64; }
    return 0;
}

fn ToByte(value: u8) -> u8 { return value; }
fn ToByte(value: i64) -> u8 { return value as! u8; }
fn ToByte(value: u64) -> u8 { return value as! u8; }
fn ToByte(value: f64) -> u8 { return value as! u8; }
fn ToByte(value: bool) -> u8 { if value { return 1; } return 0; }
fn ToByte(value: u8[:]) -> u8 {
    let text = trim(value);
    let integer, integer_ok = parse_int(text, 10);
    if integer_ok { return integer as! u8; }
    let decimal, decimal_ok = parse_flt(text);
    if decimal_ok { return decimal as! u8; }
    return 0;
}

fn ToI(value: i64) -> i64 { return value; }
fn ToI(value: u64) -> i64 { return value as! i64; }
fn ToI(value: f64) -> i64 { return value as! i64; }
fn ToI(value: bool) -> i64 { if value { return 1; } return 0; }
fn ToI(value: u8[:]) -> i64 {
    let text = trim(value);
    let integer, integer_ok = parse_int(text, 10);
    if integer_ok { return integer; }
    let decimal, decimal_ok = parse_flt(text);
    if decimal_ok { return decimal as! i64; }
    return 0;
}

fn ToF(value: f64) -> f64 { return value; }
fn ToF(value: i64) -> f64 { return value; }
fn ToF(value: u64) -> f64 { return value; }
fn ToF(value: bool) -> f64 { if value { return 1.0; } return 0.0; }
fn ToF(value: u8[:]) -> f64 {
    let parsed, ok = parse_flt(trim(value));
    if ok { return parsed; }
    return 0.0;
}

fn ToS(value: u8[:]) -> u8[>..] { return str(value); }
fn ToS(value: i64) -> u8[>..] { return I::ToS(value); }
fn ToS(value: u64) -> u8[>..] { return I::UToS(value); }
fn ToS(value: f64) -> u8[>..] { return F::ToS(value); }
fn ToS(value: bool) -> u8[>..] { return B::ToS(value); }

fn ToBool(value: bool) -> bool { return value; }
fn ToBool(value: i64) -> bool { return value != 0; }
fn ToBool(value: u64) -> bool { return value != 0; }
fn ToBool(value: f64) -> bool { return value != 0.0; }
fn ToBool(value: u8[:]) -> bool {
    let text = ToLowerAscii(trim(value));
    return !(text.len == 0 || text == "0" || text == "f" || text == "false" || text == "no" || text == "n");
}

fn ToJson(value: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    json::format_string(result, value);
    return result;
}

fn ToJson(value: i64) -> u8[>..] {
    var result: u8[>..] = [];
    json::format_int(result, value);
    return result;
}

fn ToJson(value: f64) -> u8[>..] {
    if value != value || value > 1.0e308 || value < -1.0e308 { return []; }
    var result: u8[>..] = [];
    json::format_number(result, value);
    return result;
}

fn ToJson(value: bool) -> u8[>..] {
    var result: u8[>..] = [];
    json::format_bool(result, value);
    return result;
}

fn ToLowerAscii(value: u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    for byte in value {
        if byte >= 'A' && byte <= 'Z' { result.push(byte + ('a' - 'A')); }
        else { result.push(byte); }
    }
    return result;
}
