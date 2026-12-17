import std;
import A from "../../A";
import dictionary;
import I from "../../I";
import S from "../../S";
import T from "../../T";
import X from "../../X";
import W2 from "../../W2";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";

namespace Pg;

// Row is the explicit Goose counterpart to Go's D.Pg.Row. Request fields,
// record JSON, non-data columns, and Ajax response values are caller-owned
// X::Any maps; this avoids hidden W.RequestModel and runtime-any state.
root struct Row {
    Data:       X::Any,
    NonData:    X::Any,
    PostFields: X::Any,
    Ajax:       X::Any,
    Table:      u8[>..] = [],
    Id:         i64     = 0,
    Actor:      i64     = 0,
    Log:        u8[>..] = [],
    UniqueId:   u8[>..] = [],
    IsDeleted:  bool    = false,
}

// JsonRow ports Go RDBMS.JsonRow with caller-owned Base data and W2 Ajax maps.
// found describes the database lookup, valid describes callback/row conversion
// success, and database errors remain explicit in the final return value.
fn JsonRow<Validate: fn(Base&) -> u8[>..]>(
    adapter: Adapter&, table: const u8[:], id: i64,
) -> X::Any, bool, bool, pg::Error[] {
    var base = Base { .. };
    let found, row_valid, errors = QBaseById(adapter, base, table, id);
    if errors.len > 0 || !row_valid { return W2::NewAjax(), found, false, errors; }

    let callback_error = Validate(base);
    if callback_error.len > 0 {
        var ajax = W2::NewAjax();
        W2::AjaxError(ajax, callback_error);
        return ajax, found, false, [];
    }

    var response = X::AnyInvalid();
    if X::AnyKind(base.XData) == X::AnyKindMap {
        response = copy(base.XData);
    } else {
        let empty, empty_valid = X::AnyMapFromJson("{}");
        if !empty_valid { return W2::NewAjax(), found, false, []; }
        response = copy(empty);
    }
    var unique_id = X::AnyString(BaseGetUniqueId(base));
    var is_deleted = X::AnyBool(base.IsDeleted);
    if !X::AnyMapSetString(response, "unique_id", unique_id) ||
       !X::AnyMapSetString(response, "is_deleted", is_deleted) {
        return W2::NewAjax(), found, false, [];
    }
    return response, found, true, errors;
}

fn row_empty_map() -> X::Any {
    let value, valid = X::AnyMapFromJson("{}");
    assert(valid);
    return value;
}

// RowInit validates and copies the caller-owned maps into a reusable row.
fn RowInit(
    row:  Row&, table: const u8[:], id: i64, actor: i64, unique_id: const u8[:],
    data: X::Any&, non_data: X::Any&, post_fields: X::Any&, ajax: X::Any&,
) -> bool {
    let _, data_valid = X::AnyMapLen(data);
    let _, non_data_valid = X::AnyMapLen(non_data);
    let _, posts_valid = X::AnyMapLen(post_fields);
    let _, ajax_valid = X::AnyMapLen(ajax);
    if !data_valid || !non_data_valid || !posts_valid || !ajax_valid { return false; }
    row.Data = copy(data);
    row.NonData = copy(non_data);
    row.PostFields = copy(post_fields);
    row.Ajax = copy(ajax);
    row.Table = str(table);
    row.Id = id;
    row.Actor = actor;
    row.Log.clear();
    row.UniqueId = str(unique_id);
    row.IsDeleted = false;
    return true;
}

fn RowInitEmpty(
    row: Row&, table: const u8[:], id: i64, actor: i64, post_fields: X::Any&,
) -> bool {
    var data = row_empty_map();
    var non_data = row_empty_map();
    var ajax = row_empty_map();
    return RowInit(row, table, id, actor, "", data, non_data, post_fields, ajax);
}

fn RowDataToJson(row: Row&) -> u8[>..], bool {
    if !X::AnyIsValid(row.Data) { return "null", true; }
    if X::AnyKind(row.Data) != X::AnyKindMap { return [], false; }
    return X::AnyMapToJson(row.Data);
}

fn RowGetStr(row: Row&, key: const u8[:]) -> u8[>..] {
    return X::AnyMapGetStringValue(row.Data, key);
}

fn RowGetBool(row: Row&, key: const u8[:]) -> bool {
    return X::AnyMapGetBoolValue(row.Data, key);
}

fn RowGetInt(row: Row&, key: const u8[:]) -> i64 {
    return X::AnyMapGetIntValue(row.Data, key);
}

fn RowGetFloat(row: Row&, key: const u8[:]) -> f64 {
    return X::AnyMapGetFloatValue(row.Data, key);
}

fn RowGetArray(row: Row&, key: const u8[:]) -> X::Any {
    let value, found = X::AnyMapGetString(row.Data, key);
    if found && X::AnyKind(value) == X::AnyKindArray { return value; }
    return X::AnyEmptyArray();
}

fn RowGetMap(row: Row&, key: const u8[:]) -> X::Any {
    let value, found = X::AnyMapGetString(row.Data, key);
    if found && X::AnyKind(value) == X::AnyKindMap { return value; }
    return row_empty_map();
}

fn RowGetId(row: Row&) -> i64 { return row.Id; }
fn RowGetUniqueId(row: Row&) -> u8[>..] { return str(row.UniqueId); }
fn RowIsChanged(row: Row&) -> bool { return row.Log.len > 0; }

fn RowLogIt(row: Row&, key: const u8[:], value: X::Any&) {
    let value_text = X::ToS(value);
    let key_label = S::ZZ(key);
    let value_label = S::ZZ(value_text);
    if row.Id == 0 {
        row.Log.append(str(key_label, " = ", value_label, S::WebBR));
        return;
    }
    let old_value, found = X::AnyMapGetString(row.Data, key);
    var old_text: u8[>..] = [];
    if found { old_text = X::ToS(old_value); }
    if old_text != value_text {
        let old_label = S::ZZ(old_text);
        row.Log.append(str(key_label, " from ", old_label, " to ", value_label, S::WebBR));
    }
}

fn RowNotLogIt(row: Row&, key: const u8[:], value: X::Any&) {
    let old_value, found = X::AnyMapGetString(row.Data, key);
    var old_text: u8[>..] = [];
    if found { old_text = X::ToS(old_value); }
    let value_text = X::ToS(value);
    if old_text != value_text {
        row.Log.append(str(
            "NOT overwriting ", S::ZZ(key), " from ", S::ZZ(old_text), " to ", S::ZZ(value_text), S::WebBR,
        ));
    }
}

fn RowLogNonData(row: Row&, key: const u8[:], value: X::Any&) {
    row.Log.append(str(S::ZZ(key), " = ", S::ZZ(X::ToS(value)), S::WebBR));
}

fn RowSetVal(row: Row&, key: const u8[:], value: X::Any&) -> X::Any {
    var stored = copy(value);
    if X::AnyKind(value) == X::AnyKindString {
        let plain_text = X::ToS(value);
        let escaped_text = S::XSS(plain_text);
        stored = X::AnyString(escaped_text);
    }
    RowLogIt(row, key, stored);
    assert(X::AnyMapSetString(row.Data, key, stored));
    return copy(stored);
}

fn RowSetValOnce(row: Row&, key: const u8[:], value: X::Any&) -> X::Any {
    let old_value, found = X::AnyMapGetString(row.Data, key);
    if row.Id != 0 && found {
        RowNotLogIt(row, key, value);
        return old_value;
    }
    return RowSetVal(row, key, value);
}

fn RowSetValNoXSS(row: Row&, key: const u8[:], value: X::Any&) -> X::Any {
    RowLogIt(row, key, value);
    assert(X::AnyMapSetString(row.Data, key, value));
    return copy(value);
}

fn RowSetValIf(row: Row&, condition: bool, key: const u8[:], value: X::Any&) {
    if condition { RowSetVal(row, key, value); }
}

fn RowUnset(row: Row&, key: const u8[:]) {
    let old_value, found = X::AnyMapGetString(row.Data, key);
    if found {
        row.Log.append(str(S::ZZ(key), " removed, previously ", S::ZZ(X::ToS(old_value)), S::WebBR));
        X::AnyMapDeleteString(row.Data, key);
    }
}

fn RowSetUniqueId(row: Row&, value: const u8[:]) {
    if value.len == 0 { return; }
    if value != row.UniqueId {
        let new_value = S::Trim(value);
        row.Log.append(str(S::ZZ("unique_id"), " = ", S::ZZ(new_value), S::WebBR));
        row.UniqueId = copy(new_value);
    }
}

fn RowSetNonDataVal(row: Row&, key: const u8[:], value: X::Any&) {
    if !X::AnyIsValid(value) || X::AnyIsNull(value) { return; }
    assert(X::AnyMapSetString(row.NonData, key, value));
    RowLogNonData(row, key, value);
}

fn RowPostStr(row: Row&, key: const u8[:]) -> u8[>..] {
    return X::AnyMapGetStringValue(row.PostFields, key);
}

fn RowSetStr(row: Row&, key: const u8[:]) -> u8[>..] {
    let value = RowPostStr(row, key);
    if value.len > 0 {
        var item = X::AnyString(S::XSS(value));
        RowLogIt(row, key, item);
        X::AnyMapSetString(row.Data, key, item);
    }
    return RowGetStr(row, key);
}

fn RowSetStrPhone(row: Row&, key: const u8[:]) -> u8[>..] {
    let value = S::ValidatePhone(RowPostStr(row, key));
    if value.len > 0 {
        var item = X::AnyString(value);
        RowLogIt(row, key, item);
        X::AnyMapSetString(row.Data, key, item);
    }
    return RowGetStr(row, key);
}

fn RowSetIntlPhone(row: Row&, key: const u8[:]) -> u8[>..] {
    let value = S::Trim(RowPostStr(row, key));
    if value.len == 0 { return RowGetStr(row, key); }
    let parts = S::Split(value, " ");
    if value[0] != '+' || parts.len != 2 || S::ValidatePhone(value) != value {
        W2::AjaxError(row.Ajax, str("Invalid international phone format (+xx xxxxxx): ", value));
        return RowGetStr(row, key);
    }
    var item = X::AnyString(value);
    RowLogIt(row, key, item);
    X::AnyMapSetString(row.Data, key, item);
    return RowGetStr(row, key);
}

fn RowSetInt(row: Row&, key: const u8[:]) -> i64 {
    let value = RowPostStr(row, key);
    if value.len > 0 {
        let lowered = S::ToLower(value);
        let number = if lowered == "now" { T::Epoch() } else { S::ToI(value) };
        var item = X::AnyInt(number);
        RowLogIt(row, key, item);
        X::AnyMapSetString(row.Data, key, item);
    }
    return RowGetInt(row, key);
}

fn RowSetFloat(row: Row&, key: const u8[:]) -> f64 {
    let value = RowPostStr(row, key);
    if value.len > 0 {
        if S::Trim(value).len == 0 {
            RowUnset(row, key);
            return 0.0;
        }
        let number = if S::ToLower(value) == "now" { T::Epoch() as! f64 } else { S::ToF(value) };
        var item = X::AnyFloat(number);
        RowLogIt(row, key, item);
        X::AnyMapSetString(row.Data, key, item);
    }
    return RowGetFloat(row, key);
}

fn RowSetBool(row: Row&, key: const u8[:]) -> bool {
    let value = RowPostStr(row, key);
    if value.len > 0 {
        var logged = X::AnyString(value);
        RowLogIt(row, key, logged);
        var item = X::AnyBool(value == "true");
        X::AnyMapSetString(row.Data, key, item);
    }
    return RowGetBool(row, key);
}

fn RowSetUnsetIntVal(row: Row&, key: const u8[:], value: i64) -> i64 {
    if value <= 0 { RowUnset(row, key); return 0; }
    var item = X::AnyInt(value);
    RowSetVal(row, key, item);
    return value;
}

fn RowSetValStr(row: Row&, key: const u8[:], value: const u8[:]) {
    if value.len == 0 { return; }
    var item = X::AnyString(S::XSS(value));
    RowLogIt(row, key, item);
    X::AnyMapSetString(row.Data, key, item);
}

fn RowSetValEpoch(row: Row&, key: const u8[:]) -> f64 {
    let value = T::Epoch();
    var item = X::AnyInt(value);
    RowLogIt(row, key, item);
    X::AnyMapSetString(row.Data, key, item);
    return value;
}

fn RowSetValEpochOnce(row: Row&, key: const u8[:]) -> f64 {
    let previous = RowGetFloat(row, key);
    if previous > 0.0 { return previous; }
    return RowSetValEpoch(row, key);
}

fn RowSetUserPassword(row: Row&, password: const u8[:]) {
    if password.len == 0 { return; }
    row.Log.append(str(S::ZZ("password"), " changed", S::WebBR));
    var hash = X::AnyString(S::HashPassword(password));
    X::AnyMapSetString(row.Data, "password", hash);
    var reset_at = X::AnyInt(T::Epoch());
    X::AnyMapSetString(row.Data, "last_reset_password_at", reset_at);
}

fn RowCheckUserPassword(row: Row&, password: const u8[:]) -> bool {
    return RowGetStr(row, "password") == S::HashPassword(password);
}

fn RowSetJsonArray(row: Row&, key: const u8[:]) -> bool {
    let text = S::Trim(RowPostStr(row, key));
    if text.len == 0 || text[0] != '[' { return false; }
    var value, valid = X::AnyFromJson(text);
    if !valid || X::AnyKind(value) != X::AnyKindArray { value = X::AnyEmptyArray(); }
    var logged = X::AnyString(text);
    RowLogIt(row, key, logged);
    return X::AnyMapSetString(row.Data, key, value);
}

fn row_store_json_post(row: Row&, key: const u8[:], text: const u8[:], value: X::Any&) -> bool {
    var logged = X::AnyString(text);
    RowLogIt(row, key, logged);
    return X::AnyMapSetString(row.Data, key, value);
}

fn row_int_array_any(values: const i64[:]) -> X::Any, bool {
    var array: X::AnyArray = X::AnyArray { .. };
    for value in values {
        var item = X::AnyInt(value);
        if !X::AnyArrayPush(array, item) { return X::AnyInvalid(), false; }
    }
    let encoded, valid = X::AnyArrayToMsgpChecked(array);
    if !valid { return X::AnyInvalid(), false; }
    return X::AnyFromMsgp(encoded);
}

fn row_string_array_any(values: A::StringList&) -> X::Any, bool {
    var array: X::AnyArray = X::AnyArray { .. };
    for index in A::StringListLen(values) {
        var item = X::AnyString(A::StringListAt(values, index));
        if !X::AnyArrayPush(array, item) { return X::AnyInvalid(), false; }
    }
    let encoded, valid = X::AnyArrayToMsgpChecked(array);
    if !valid { return X::AnyInvalid(), false; }
    return X::AnyFromMsgp(encoded);
}

fn RowSetJsonIntArray(row: Row&, key: const u8[:]) -> X::Any {
    let text = S::Trim(RowPostStr(row, key));
    if text.len == 0 || text[0] != '[' { return X::AnyEmptyArray(); }
    let values = S::JsonToIntArr(text);
    let array, valid = row_int_array_any(values);
    if !valid { return X::AnyEmptyArray(); }
    row_store_json_post(row, key, text, array);
    return array;
}

fn RowSetJsonStringArray(row: Row&, key: const u8[:]) -> X::Any {
    let text = S::Trim(RowPostStr(row, key));
    if text.len == 0 || text[0] != '[' { return X::AnyEmptyArray(); }
    let values = S::JsonToStrArr(text);
    let array, valid = row_string_array_any(values);
    if !valid { return X::AnyEmptyArray(); }
    row_store_json_post(row, key, text, array);
    return array;
}

fn RowSetJsonObjectArray(row: Row&, key: const u8[:]) -> X::Any {
    let text = S::Trim(RowPostStr(row, key));
    if text.len == 0 || text[0] != '[' { return X::AnyEmptyArray(); }
    var tree = S::JsonTree { .. };
    let shape_valid = S::JsonAsObjArrTree(tree, text);
    var array, valid = X::AnyFromJson(text);
    if !shape_valid || !valid || X::AnyKind(array) != X::AnyKindArray { array = X::AnyEmptyArray(); }
    row_store_json_post(row, key, text, array);
    return array;
}

fn RowSetJsonMap(row: Row&, key: const u8[:]) -> bool {
    let text = S::Trim(RowPostStr(row, key));
    if text.len == 0 || text[0] != '{' { return false; }
    var value, valid = X::AnyMapFromJson(text);
    if !valid { value = row_empty_map(); }
    var logged = X::AnyString(text);
    RowLogIt(row, key, logged);
    return X::AnyMapSetString(row.Data, key, value);
}

fn RowSetUnsetClock(row: Row&, key: const u8[:]) -> u8[>..] {
    return RowSetUnsetValClock(row, key, RowPostStr(row, key));
}

fn RowSetUnsetValClock(row: Row&, key: const u8[:], value: const u8[:]) -> u8[>..] {
    if value.len == 0 { return RowGetStr(row, key); }
    let trimmed = S::Trim(value);
    if trimmed.len == 0 { RowUnset(row, key); return []; }
    let normalized = S::Replace(trimmed, ".", ":");
    let parts = S::Split(normalized, ":");
    if parts.len < 2 {
        W2::AjaxError(row.Ajax, str("invalid format for '", key, "': ", normalized, ", time format must a HH:MM"));
        return [];
    }
    let hour = S::ToI(parts[0]);
    if hour < 0 || hour > 23 {
        W2::AjaxError(row.Ajax, str("invalid hour for '", key, "': ", normalized));
        return [];
    }
    let minute = S::ToI(parts[1]);
    if minute < 0 || minute > 59 {
        W2::AjaxError(row.Ajax, str("invalid minute for '", key, "': ", normalized));
        return [];
    }
    let formatted = str(S::PadLeft(I::ToS(hour), "0", 2), ":", S::PadLeft(I::ToS(minute), "0", 2));
    var item = X::AnyString(formatted);
    RowLogIt(row, key, item);
    X::AnyMapSetString(row.Data, key, item);
    return formatted;
}

fn RowSetType(row: Row&, value: const u8[:]) -> u8[>..] {
    if row.Id > 0 {
        let old_type = RowGetStr(row, "type");
        if old_type.len > 0 && old_type != value {
            return W2::AjaxError(row.Ajax, str(
                "Invalid record type, trying to overwrite a ", S::Z(old_type), " record to ", S::Z(value),
                " record, this should not be happened, please contact Site Administrator",
            ));
        }
    }
    var item = X::AnyString(value);
    RowSetVal(row, "type", item);
    return [];
}

fn RowSetNonData(row: Row&, key: const u8[:]) {
    let value = RowPostStr(row, key);
    if value.len == 0 { return; }
    var item = X::AnyString(S::XSS(value));
    RowSetNonDataVal(row, key, item);
}

fn RowSetUniqueIdFromPost(row: Row&, key: const u8[:]) {
    RowSetUniqueId(row, RowPostStr(row, key));
}

// RowSetUserEmailFields validates and categorizes comma-separated email input.
// The office suffix is explicit instead of a package global; callers may then
// run RowCheckUserEmailUniqueness with their database adapter.
fn RowSetUserEmailFields(row: Row&, emails: const u8[:], office_suffix: const u8[:]) -> bool {
    if emails.len == 0 { return true; }
    let normalized = S::ToLower(S::XSS(emails));
    var office_mail: u8[>..] = [];
    var gmail:       u8[>..] = [];
    var yahoo:       u8[>..] = [];
    var outlook:     u8[>..] = [];
    var email:       u8[>..] = [];
    for part in S::Split(normalized, ",") {
        let original = S::Trim(part);
        let validated = S::ValidateEmail(original);
        if validated.len == 0 { return false; }
        if S::EndsWith(validated, office_suffix) { office_mail = copy(validated); }
        else if S::Contains(validated, "@gmail.") { gmail = copy(validated); }
        else if S::Contains(validated, "@yahoo.") || S::Contains(validated, "@ymail.") || S::Contains(validated, "@rocketmail.") {
            yahoo = copy(validated);
        } else if S::Contains(validated, "@outlook.") || S::Contains(validated, "@hotmail.") || S::Contains(validated, "@live.") || S::Contains(validated, "@windowslive.") {
            outlook = copy(validated);
        } else { email = copy(validated); }
    }
    var office_value = X::AnyString(office_mail);
    var gmail_value = X::AnyString(gmail);
    var yahoo_value = X::AnyString(yahoo);
    var outlook_value = X::AnyString(outlook);
    var email_value = X::AnyString(email);
    RowSetVal(row, "office_mail", office_value);
    RowSetVal(row, "gmail", gmail_value);
    RowSetVal(row, "yahoo", yahoo_value);
    RowSetVal(row, "outlook", outlook_value);
    RowSetVal(row, "email", email_value);
    return true;
}

fn RowCheckUserEmailUniqueness(
    adapter: Adapter&, row: Row&, table: const u8[:],
) -> bool, pg::Error[] {
    for index in 5 {
        let key = row_email_field_key(index);
        let value = RowGetStr(row, key);
        if value.len == 0 { continue; }
        var params = pg::Params { .. };
        pg::param(params, key);
        pg::param(params, value);
        pg::param(params, row.Id);
        let query = str(
            "SELECT COALESCE((SELECT id FROM ", table,
            " WHERE data->>$1 = $2 AND id <> $3 AND is_deleted = false LIMIT 1),0)",
        );
        let duplicate_id, found, errors = QInt(adapter, query, params);
        if errors.len > 0 { return false, errors; }
        if !found { return false, []; }
        if duplicate_id == 0 { continue; }
        let message = str(
            "The ", S::Z(key), " is being used by another user account: ", S::Z(value),
            ", if you think this should not be happened, please send a bug report to the WebMaster.",
        );
        W2::AjaxError(row.Ajax, message);
        return false, [];
    }
    return true, [];
}

fn row_email_field_key(index: i64) -> u8[>..] {
    if index == 0 { return str("office_mail"); }
    if index == 1 { return str("gmail"); }
    if index == 2 { return str("yahoo"); }
    if index == 3 { return str("outlook"); }
    return str("email");
}

fn RowSetUserEmails(
    adapter: Adapter&, row: Row&, emails: const u8[:], table: const u8[:], office_suffix: const u8[:],
) -> bool, pg::Error[] {
    if emails.len == 0 { return true, []; }
    if !RowSetUserEmailFields(row, emails, office_suffix) { return false, []; }
    return RowCheckUserEmailUniqueness(adapter, row, table);
}

fn RowLoadById(adapter: Adapter&, row: Row&, id: i64) -> bool, bool, pg::Error[] {
    var base = Base { .. };
    let found, valid, errors = QBaseById(adapter, base, row.Table, id);
    row.Id = id;
    row.UniqueId.clear();
    row.IsDeleted = false;
    row.Data = row_empty_map();
    row.NonData = row_empty_map();
    if found {
        row.Id = base.Id;
        row.UniqueId = if base.UniqueIdValid { copy(base.UniqueId) } else { [] };
        row.IsDeleted = base.IsDeleted;
        if X::AnyIsValid(base.XData) && X::AnyKind(base.XData) == X::AnyKindMap {
            row.Data = copy(base.XData);
        }
    }
    row.Log.clear();
    return found, valid, errors;
}

fn RowLoadByUnique(adapter: Adapter&, row: Row&, unique_id: const u8[:]) -> bool, bool, pg::Error[] {
    var base = Base { .. };
    let found, valid, errors = QBaseByUnique(adapter, base, row.Table, unique_id);
    row.Id = 0;
    row.UniqueId.clear();
    row.IsDeleted = false;
    row.Data = row_empty_map();
    row.NonData = row_empty_map();
    row.Log.clear();
    if found {
        row.Id = base.Id;
        row.UniqueId = if base.UniqueIdValid { copy(base.UniqueId) } else { [] };
        row.IsDeleted = base.IsDeleted;
        if X::AnyIsValid(base.XData) && X::AnyKind(base.XData) == X::AnyKindMap {
            row.Data = copy(base.XData);
        }
    } else {
        RowSetUniqueId(row, unique_id);
    }
    return found, valid, errors;
}

fn row_db_add(
    storage: A::StringList&, key_indexes: i64[>..]&, value_indexes: i64[>..]&, null_indexes: bool[>..]&,
    key:     const u8[:], value: const u8[:], is_null: bool,
) {
    key_indexes.push(A::StringListLen(storage));
    A::StringListPush(storage, key);
    value_indexes.push(A::StringListLen(storage));
    A::StringListPush(storage, value);
    null_indexes.push(is_null);
}

// row_db_values keeps explicit null entries from RowInit's NonData map so
// PostgreSQL receives SQL NULL; other non-data values retain their text form.
fn row_db_values(
    row: Row&, storage: A::StringList&, key_indexes: i64[>..]&, value_indexes: i64[>..]&, null_indexes: bool[>..]&,
) -> bool {
    let data_count, data_valid = X::AnyMapLen(row.Data);
    if !data_valid { return false; }
    if data_count > 0 {
        let data_json, json_valid = X::AnyMapToJson(row.Data);
        if !json_valid { return false; }
        row_db_add(storage, key_indexes, value_indexes, null_indexes, "data", data_json, false);
    }
    if row.UniqueId.len > 0 {
        row_db_add(storage, key_indexes, value_indexes, null_indexes, "unique_id", row.UniqueId, false);
    }
    let extra_count, extra_valid = X::AnyMapLen(row.NonData);
    if !extra_valid { return false; }
    for index in extra_count {
        let key, value, entry_valid = X::AnyMapEntry(row.NonData, index);
        if !entry_valid { return false; }
        let key_text, key_valid = X::AnyAsString(key);
        if !key_valid { return false; }
        if !X::AnyIsValid(value) { continue; }
        if X::AnyIsNull(value) {
            row_db_add(storage, key_indexes, value_indexes, null_indexes, key_text, "", true);
        } else {
            row_db_add(storage, key_indexes, value_indexes, null_indexes, key_text, X::ToS(value), false);
        }
    }
    return true;
}

fn row_db_values_map(
    values:  dictionary<const u8[:], const u8[:]>&, null_values: dictionary<const u8[:], bool>&,
    storage: A::StringList&, key_indexes: const i64[:], value_indexes: const i64[:], null_indexes: const bool[:],
) {
    assert(key_indexes.len == value_indexes.len && key_indexes.len == null_indexes.len);
    for index in key_indexes.len {
        let key = A::StringListAt(storage, key_indexes[index]);
        values.insert(key, A::StringListAt(storage, value_indexes[index]));
        null_values.insert(key, null_indexes[index]);
    }
}

fn row_set_ajax_id(row: Row&, key: const u8[:], id: i64, as_string: bool) {
    var value = if as_string { X::AnyString(I::ToS(id)) } else { X::AnyInt(id) };
    X::AnyMapSetString(row.Ajax, key, value);
}

fn RowInsert(adapter: Adapter&, row: Row&) -> i64, bool, pg::Error[] {
    if W2::AjaxHasError(row.Ajax) {
        W2::AjaxInfo(row.Ajax, "no record inserted..");
        row_set_ajax_id(row, "id", row.Id, false);
        return row.Id, true, [];
    }
    var storage = A::NewStringList();
    var key_indexes:   i64[>..]  = [];
    var value_indexes: i64[>..]  = [];
    var null_indexes:  bool[>..] = [];
    if !row_db_values(row, storage, key_indexes, value_indexes, null_indexes) { return 0, false, []; }
    var values = dictionary<const u8[:], const u8[:]> {};
    var null_values = dictionary<const u8[:], bool> {};
    row_db_values_map(values, null_values, storage, key_indexes, value_indexes, null_indexes);
    let new_id, saved, errors = do_insert_nullable_strings(adapter, row.Table, row.Actor, values, null_values);
    if errors.len > 0 { return 0, false, errors; }
    let label = str(row.Table, "'s row ID:", I::ToS(new_id));
    if !saved || new_id < 1 {
        W2::AjaxError(row.Ajax, str("Failed saving ", label));
        row_set_ajax_id(row, "id", new_id, false);
        return new_id, false, [];
    }
    row.Id = new_id;
    W2::AjaxInfo(row.Ajax, str("Created new ", label, " with: \n", row.Log));
    row_set_ajax_id(row, "id", new_id, true);
    return new_id, true, [];
}

fn RowUpdate(adapter: Adapter&, row: Row&) -> i64, bool, pg::Error[] {
    if W2::AjaxHasError(row.Ajax) {
        W2::AjaxInfo(row.Ajax, "no record updated..");
        row_set_ajax_id(row, "id", row.Id, false);
        return row.Id, true, [];
    }
    let label = str(row.Table, "'s row ID:", I::ToS(row.Id));
    if row.Log.len == 0 {
        W2::AjaxInfo(row.Ajax, str("No changes detected ", label));
        row_set_ajax_id(row, "id", row.Id, false);
        return row.Id, true, [];
    }
    var storage = A::NewStringList();
    var key_indexes:   i64[>..]  = [];
    var value_indexes: i64[>..]  = [];
    var null_indexes:  bool[>..] = [];
    if !row_db_values(row, storage, key_indexes, value_indexes, null_indexes) { return 0, false, []; }
    var values = dictionary<const u8[:], const u8[:]> {};
    var null_values = dictionary<const u8[:], bool> {};
    row_db_values_map(values, null_values, storage, key_indexes, value_indexes, null_indexes);
    let updated, errors = do_update_nullable_strings(adapter, row.Table, row.Id, row.Actor, values, null_values);
    if errors.len > 0 { return 0, false, errors; }
    if !updated {
        W2::AjaxError(row.Ajax, str("Failed saving ", label));
        row_set_ajax_id(row, "_updated", 0, false);
        return 0, false, [];
    }
    W2::AjaxInfo(row.Ajax, str("Updated ", label, " with: \n", row.Log));
    row_set_ajax_id(row, "_updated", 1, true);
    return 1, true, [];
}

fn RowUpsert(adapter: Adapter&, row: Row&) -> i64, bool, pg::Error[] {
    if W2::AjaxHasError(row.Ajax) {
        W2::AjaxInfo(row.Ajax, "no record upserted..");
        row_set_ajax_id(row, "id", row.Id, false);
        return row.Id, true, [];
    }
    let new_record = row.Id == 0;
    var label: u8[>..] = [];
    label.append(str(row.Table, "'s row ID:"));
    if !new_record { label.append(I::ToS(row.Id)); }
    if !new_record && row.Log.len == 0 {
        W2::AjaxInfo(row.Ajax, str("No changes detected ", label));
        row_set_ajax_id(row, "id", row.Id, false);
        return row.Id, true, [];
    }
    var storage = A::NewStringList();
    var key_indexes:   i64[>..]  = [];
    var value_indexes: i64[>..]  = [];
    var null_indexes:  bool[>..] = [];
    if !row_db_values(row, storage, key_indexes, value_indexes, null_indexes) { return 0, false, []; }
    var values = dictionary<const u8[:], const u8[:]> {};
    var null_values = dictionary<const u8[:], bool> {};
    row_db_values_map(values, null_values, storage, key_indexes, value_indexes, null_indexes);
    let new_id, saved, errors = do_upsert_nullable_strings(adapter, row.Table, row.Id, row.Actor, values, null_values);
    if errors.len > 0 { return 0, false, errors; }
    if new_record { label.append(I::ToS(new_id)); }
    if !saved || new_id < 1 {
        W2::AjaxError(row.Ajax, str("Failed saving ", label));
        row_set_ajax_id(row, "id", new_id, false);
        return new_id, false, [];
    }
    row.Id = new_id;
    if new_record && row.Log.len == 0 {
        W2::AjaxInfo(row.Ajax, str("Saved new ", label, " with empty data"));
        row_set_ajax_id(row, "id", new_id, false);
        return new_id, true, [];
    }
    let action = if new_record { "Created new " } else { "Updated " };
    W2::AjaxInfo(row.Ajax, str(action, label, " with: ", S::WebBR, row.Log));
    row_set_ajax_id(row, "id", new_id, true);
    return new_id, true, [];
}

fn row_indate_write(
    adapter:     Adapter&, row: Row&, values: dictionary<const u8[:], const u8[:]>&,
    null_values: dictionary<const u8[:], bool>&,
) -> i64, bool, pg::Error[] {
    if row.Id == 0 { return do_forced_insert_nullable_strings(adapter, row.Table, row.Actor, values, null_values); }
    return do_upsert_nullable_strings(adapter, row.Table, row.Id, row.Actor, values, null_values);
}

fn RowIndate(adapter: Adapter&, row: Row&) -> i64, bool, pg::Error[] {
    if W2::AjaxHasError(row.Ajax) {
        W2::AjaxInfo(row.Ajax, "no record upserted..");
        return row.Id, true, [];
    }
    let new_record = row.Id == 0;
    var label: u8[>..] = [];
    label.append(str(row.Table, "'s row ID:"));
    if !new_record { label.append(I::ToS(row.Id)); }
    if !new_record && row.Log.len == 0 {
        W2::AjaxInfo(row.Ajax, str("No changes detected ", label));
        row_set_ajax_id(row, "id", row.Id, false);
        return row.Id, true, [];
    }
    var storage = A::NewStringList();
    var key_indexes:   i64[>..]  = [];
    var value_indexes: i64[>..]  = [];
    var null_indexes:  bool[>..] = [];
    if !row_db_values(row, storage, key_indexes, value_indexes, null_indexes) { return 0, false, []; }
    var values = dictionary<const u8[:], const u8[:]> {};
    var null_values = dictionary<const u8[:], bool> {};
    row_db_values_map(values, null_values, storage, key_indexes, value_indexes, null_indexes);
    let new_id, saved, errors = row_indate_write(adapter, row, values, null_values);
    if errors.len > 0 { return 0, false, errors; }
    if new_record { label.append(I::ToS(new_id)); }
    if !saved || new_id < 1 {
        W2::AjaxError(row.Ajax, str("Failed saving ", label));
        row_set_ajax_id(row, "id", new_id, false);
        return new_id, false, [];
    }
    row.Id = new_id;
    if new_record && row.Log.len == 0 {
        W2::AjaxInfo(row.Ajax, str("Saved new ", label, " with empty data"));
        row_set_ajax_id(row, "id", new_id, false);
        return new_id, true, [];
    }
    let action = if new_record { "Created new " } else { "Updated " };
    W2::AjaxInfo(row.Ajax, str(action, label, " with: ", S::WebBR, row.Log));
    row_set_ajax_id(row, "id", new_id, true);
    return new_id, true, [];
}

fn RowDelete(adapter: Adapter&, row: Row&) -> bool, pg::Error[] {
    if row.Id <= 0 { return false, []; }
    let deleted, errors = DoDelete(adapter, row.Table, row.Id, row.Actor);
    if deleted && errors.len == 0 {
        row.IsDeleted = true;
        row.Log.append(str("record deleted", S::WebBR));
    }
    return deleted, errors;
}

fn RowRestore(adapter: Adapter&, row: Row&) -> bool, pg::Error[] {
    if row.Id <= 0 { return false, []; }
    let restored, errors = DoRestore(adapter, row.Table, row.Id, row.Actor);
    if restored && errors.len == 0 {
        row.IsDeleted = false;
        row.Log.append(str("record restored", S::WebBR));
    }
    return restored, errors;
}

// RowPermanentErase permanently deletes a row; callers must explicitly opt in.
// The table name is a trusted SQL identifier, while the row ID is always bound.
fn RowPermanentErase(adapter: Adapter&, row: Row&) -> i64, pg::Error[] {
    if row.Id <= 0 { return 0, []; }
    var params = pg::Params { .. };
    pg::param(params, I::ToS(row.Id));
    let affected, errors = Exec(adapter, str("DELETE FROM ", row.Table, " WHERE id = $1"), params);
    if errors.len == 0 && affected > 0 {
        row.Log.append(str("record ", I::ToS(affected), " permanently erased", S::WebBR));
    }
    return affected, errors;
}

fn RowWipeUnwipe(adapter: Adapter&, row: Row&, action: const u8[:]) -> bool, pg::Error[] {
    return DoWipeUnwipe(adapter, action, row.Table, row.Id, row.Actor);
}
