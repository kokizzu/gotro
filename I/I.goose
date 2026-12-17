import std;

namespace I;

fn If(condition: bool, yes: i64) -> i64 {
    if condition { return yes; }
    return 0;
}

fn IfElse(condition: bool, yes: i64, no: i64) -> i64 {
    if condition { return yes; }
    return no;
}

fn IfZero(value: i64, fallback: i64) -> i64 {
    if value == 0 { return fallback; }
    return value;
}

fn IsZero(value: i64, fallback: i64) -> i64 {
    return IfZero(value, fallback);
}

fn UIf(condition: bool, yes: u64) -> u64 {
    if condition { return yes; }
    return 0;
}

fn UIfElse(condition: bool, yes: u64, no: u64) -> u64 {
    if condition { return yes; }
    return no;
}

fn UIfZero(value: u64, fallback: u64) -> u64 {
    if value == 0 { return fallback; }
    return value;
}

fn UIsZero(value: u64, fallback: u64) -> u64 {
    return UIfZero(value, fallback);
}

fn ToS(value: i64) -> u8[>..] {
    return str(value);
}

fn ToStr(value: i64) -> u8[>..] {
    return ToS(value);
}

fn UToS(value: u64) -> u8[>..] {
    return str(value);
}

fn UToStr(value: u64) -> u8[>..] {
    return UToS(value);
}

fn Min(a: i64, b: i64) -> i64 {
    if a < b { return a; }
    return b;
}

fn Max(a: i64, b: i64) -> i64 {
    if a > b { return a; }
    return b;
}

fn UMin(a: u64, b: u64) -> u64 {
    if a < b { return a; }
    return b;
}

fn UMax(a: u64, b: u64) -> u64 {
    if a > b { return a; }
    return b;
}

fn MinOf(a: i64, b: i64) -> i64 {
    return Min(a, b);
}

fn MaxOf(a: i64, b: i64) -> i64 {
    return Max(a, b);
}

fn UMinOf(a: u64, b: u64) -> u64 {
    return UMin(a, b);
}

fn UMaxOf(a: u64, b: u64) -> u64 {
    return UMax(a, b);
}

fn ToEnglishNum(value: i64) -> u8[>..] {
    if value < 0 { return []; }
    var suffix: const u8[:] = "th";
    let last_two = value % 100;
    let last = value % 10;
    if last_two != 11 && last_two != 12 && last_two != 13 {
        if last == 1 { suffix = "st"; }
        else if last == 2 { suffix = "nd"; }
        else if last == 3 { suffix = "rd"; }
    }
    return str(value, suffix);
}

fn PadZero(value: i64, width: i64) -> u8[>..] {
    let text = str(value);
    if text.len >= width { return str(text); }
    var result: u8[>..] = [];
    for _ in (text.len as! i64)..width { result.push('0'); }
    result.append(text);
    return result;
}

fn Roman(value: i64) -> u8[>..] {
    let places: i64[6]         = [100000, 10000, 1000, 100, 10, 1];
    let ones:   const u8[:][6] = ["ↈ", "ↂ", "M", "C", "X", "I"];
    let fives:  const u8[:][6] = ["", "ↇ", "ↁ", "D", "L", "V"];
    var result:   u8[>..]     = [];
    var previous: const u8[:] = " ";
    var remaining = value;
    for index in 6 {
        let place = places[index];
        let digit = remaining / place;
        remaining -= digit * place;
        if digit == 1 { result.append(ones[index]); }
        else if digit == 2 { result.append(ones[index]); result.append(ones[index]); }
        else if digit == 3 { result.append(ones[index]); result.append(ones[index]); result.append(ones[index]); }
        else if digit == 4 {
            result.append(ones[index]);
            if index == 0 { result.push(0); } else { result.append(fives[index]); }
        }
        else if digit == 5 {
            if index == 0 { result.push(0); }
            else { result.append(fives[index]); }
        }
        else if digit == 6 {
            if index == 0 { result.push(0); } else { result.append(fives[index]); }
            result.append(ones[index]);
        }
        else if digit == 7 {
            if index == 0 { result.push(0); } else { result.append(fives[index]); }
            result.append(ones[index]); result.append(ones[index]);
        }
        else if digit == 8 {
            if index == 0 { result.push(0); } else { result.append(fives[index]); }
            result.append(ones[index]); result.append(ones[index]); result.append(ones[index]);
        }
        else if digit == 9 { result.append(ones[index]); result.append(previous); }
        previous = ones[index];
    }
    return result;
}
