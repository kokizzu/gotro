import std;
import math;

namespace F;

fn If(condition: bool, yes: f64) -> f64 {
    if condition { return yes; }
    return 0.0;
}

fn IfElse(condition: bool, yes: f64, no: f64) -> f64 {
    if condition { return yes; }
    return no;
}

fn ToS(value: f64) -> u8[>..] {
    if value != value { return "NaN"; }
    if value > 0.0 && value / 2.0 == value { return "+Inf"; }
    if value < 0.0 && value / 2.0 == value { return "-Inf"; }

    let rendered = str(value);
    var exponent = 0;
    var mantissa = rendered[0..rendered.len];
    for index in rendered.len {
        if rendered[index] == 'e' || rendered[index] == 'E' {
            mantissa = rendered[0..index];
            let parsed, valid = parse_int(rendered[index + 1..]);
            if valid { exponent = parsed; }
            break;
        }
    }

    var result: u8[>..] = [];
    if mantissa.len > 0 && mantissa[0] == '-' {
        result.push('-');
        mantissa = mantissa[1..];
    }
    var digits: u8[>..] = [];
    var integer_digits = 0;
    var after_decimal = false;
    for character in mantissa {
        if character == '.' { after_decimal = true; }
        else {
            digits.push(character);
            if !after_decimal { integer_digits += 1; }
        }
    }
    let decimal_position = integer_digits + exponent;
    if decimal_position <= 0 {
        result.push('0');
        result.push('.');
        for _ in 0..(0 - decimal_position) { result.push('0'); }
        result.append(digits);
    } else if decimal_position >= digits.len {
        result.append(digits);
        for _ in digits.len..decimal_position { result.push('0'); }
    } else {
        result.append(digits[0..decimal_position]);
        result.push('.');
        result.append(digits[decimal_position..]);
    }

    if result.len >= 2 && result[result.len - 2] == '.' && result[result.len - 1] == '0' {
        result.resize(result.len - 2, 0);
    }
    return result;
}

fn ToStr(value: f64) -> u8[>..] {
    var result: u8[>..] = [];
    if value != value { return "NaN"; }
    if value > 0.0 && value / 2.0 == value { return "+Inf"; }
    if value < 0.0 && value / 2.0 == value { return "-Inf"; }
    if value == 0.0 { format_flt(result, value, 2); return result; }
    let magnitude = if value < 0.0 { -value } else { value };
    let eighths = magnitude * 8.0;
    // Exact binary values at a half-cent are odd multiples of 1/8. Keep the
    // check below 2^53, where every integer eighth count is exactly represented.
    if eighths < 9.007199254740992e15 && eighths == floor(eighths) && (eighths as! i64) % 2 == 1 {
        let half_cent_numerator = (eighths as! i64) * 25;
        var cents = half_cent_numerator / 2;
        if cents % 2 != 0 { cents += 1; }
        if value < 0.0 { result.push('-'); }
        format_int(result, cents / 100, 10, 1, '0');
        result.push('.');
        format_int(result, cents % 100, 10, 2, '0');
        return result;
    }
    format_flt(result, value, 2);
    return result;
}

fn ToIsoDateStr(unix_seconds: f64) -> u8[>..] {
    let seconds = unix_seconds as! i64;
    let days = floor_div(seconds, 86400);
    let second_of_day = seconds - days * 86400;
    let year, month, day = civil_from_days(days);

    var result: u8[>..] = [];
    let year_width = if year < 0 { 5 } else { 4 };
    format_int(result, year, 10, year_width, '0');
    result.push('-');
    format_int(result, month, 10, 2, '0');
    result.push('-');
    format_int(result, day, 10, 2, '0');
    result.push('T');
    format_int(result, second_of_day / 3600, 10, 2, '0');
    result.push(':');
    format_int(result, (second_of_day / 60) % 60, 10, 2, '0');
    result.push(':');
    format_int(result, second_of_day % 60, 10, 2, '0');
    result.push('Z');
    return result;
}

fn ToDateStr(unix_seconds: f64) -> u8[>..] {
    let days = floor_div(unix_seconds as! i64, 86400);
    let year, month, day = civil_from_days(days);
    var result: u8[>..] = [];
    let year_width = if year < 0 { 5 } else { 4 };
    format_int(result, year, 10, year_width, '0');
    result.push('-');
    format_int(result, month, 10, 2, '0');
    result.push('-');
    format_int(result, day, 10, 2, '0');
    return result;
}

fn floor_div(value: i64, divisor: i64) -> i64 {
    let quotient = value / divisor;
    let remainder = value % divisor;
    if value < 0 && remainder != 0 { return quotient - 1; }
    return quotient;
}

// Gregorian calendar conversion from days since 1970-01-01.
fn civil_from_days(days_since_epoch: i64) -> i64, i64, i64 {
    let shifted = days_since_epoch + 719468;
    let era = floor_div(shifted, 146097);
    let day_of_era = shifted - era * 146097;
    let year_of_era = (day_of_era - day_of_era / 1460 + day_of_era / 36524 - day_of_era / 146096) / 365;
    var year = year_of_era + era * 400;
    let day_of_year = day_of_era - (365 * year_of_era + year_of_era / 4 - year_of_era / 100);
    let month_prime = (5 * day_of_year + 2) / 153;
    let day = day_of_year - (153 * month_prime + 2) / 5 + 1;
    let month = if month_prime < 10 { month_prime + 3 } else { month_prime - 9 };
    if month <= 2 { year += 1; }
    return year, month, day;
}
