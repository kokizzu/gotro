import std;
import A from "../A";
import B from "../B";
import F from "../F";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import I from "../I";
import L from "../L";
import M from "../M";
import S from "../S";
import X from "../X";
import W2 from "../W2";
import W2Http from "./http";

fn main() {
    let fixture = L::ReadFile("W/ajax_parity.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var ajax = X::AnyInvalid();
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 9);
        let argument = fields[1];
        let flag = fields[2] == "true";
        var got_return: u8[>..] = [];
        if fields[0] == "new" {
            ajax = W2::NewAjax();
            got_return.append("-");
        } else if fields[0] == "info" {
            W2::AjaxInfo(ajax, argument);
            got_return.append("-");
        } else if fields[0] == "error" {
            got_return.append(W2::AjaxError(ajax, argument));
        } else if fields[0] == "error_if" {
            let returned = W2::AjaxErrorIf(ajax, flag, argument);
            got_return.append(if returned { "true" } else { "false" });
        } else if fields[0] == "overwrite_info" {
            W2::AjaxOverwriteInfo(ajax, argument);
            got_return.append("-");
        } else if fields[0] == "clear_errors" {
            W2::AjaxClearErrors(ajax);
            got_return.append("-");
        } else if fields[0] == "test_error" {
            let returned = W2::AjaxTestError(ajax, flag, argument);
            got_return.append(if returned { "true" } else { "false" });
        } else {
            assert(false);
        }
        assert(got_return == fields[3]);

        let info, info_found = X::AnyMapGetString(ajax, "info");
        if fields[4] == "@missing@" {
            assert(!info_found);
        } else {
            let actual_info, actual_info_ok = X::AnyAsString(info);
            let expected_info = S::Replace(fields[4], "@BR@", "\n<br/>");
            assert(info_found && actual_info_ok && actual_info == expected_info);
        }

        let errors, errors_found = X::AnyMapGetString(ajax, "errors");
        if fields[5] == "@missing@" {
            assert(!errors_found);
        } else {
            let error_count, errors_are_array = X::AnyArrayLen(errors);
            assert(errors_found && errors_are_array);
            if fields[5] == "@empty@" {
                assert(error_count == 0);
            } else {
                let expected_errors = S::Split(fields[5], ";");
                assert(error_count == expected_errors.len);
                for error_index in error_count {
                    let error_value, error_found = X::AnyArrayAt(errors, error_index);
                    let actual_error, actual_error_ok = X::AnyAsString(error_value);
                    assert(error_found && actual_error_ok && actual_error == expected_errors[error_index]);
                }
            }
        }
        let last_error = W2::AjaxLastError(ajax);
        assert(last_error == fields[6]);
        let has_error = W2::AjaxHasError(ajax);
        assert(has_error == (fields[7] == "true"));

        let success, success_found = X::AnyMapGetString(ajax, "is_success");
        if fields[8] == "@missing@" {
            assert(!success_found);
        } else {
            let success_value, success_is_bool = X::AnyAsBool(success);
            assert(success_found && success_is_bool && !success_value);
        }
    }

    var extra_builder = X::AnyMapBegin();
    var extra_value = X::AnyString("preserved");
    assert(X::AnyMapAppendString(extra_builder, "application_field", extra_value));
    var ajax_with_extra = X::AnyMapFinish(extra_builder);
    assert(W2::AjaxInfo(ajax_with_extra, "note"));
    assert(W2::AjaxError(ajax_with_extra, "failure") == "failure");
    let preserved, preserved_found = X::AnyMapGetString(ajax_with_extra, "application_field");
    let preserved_text, preserved_is_string = X::AnyAsString(preserved);
    assert(preserved_found && preserved_is_string && preserved_text == "preserved");
    let encoded_ajax, encoded_ajax_valid = X::AnyToJson(ajax_with_extra);
    assert(encoded_ajax_valid && find(encoded_ajax, "\"application_field\":\"preserved\"") >= 0);

    var malformed_builder = X::AnyMapBegin();
    var malformed_errors = X::AnyString("not an error array");
    assert(X::AnyMapAppendString(malformed_builder, "errors", malformed_errors));
    var malformed_ajax = X::AnyMapFinish(malformed_builder);
    assert(W2::AjaxError(malformed_ajax, "rejected") == "rejected");
    assert(!W2::AjaxHasError(malformed_ajax));
    let retained_malformed_errors, malformed_errors_found = X::AnyMapGetString(malformed_ajax, "errors");
    let retained_text, retained_is_string = X::AnyAsString(retained_malformed_errors);
    assert(malformed_errors_found && retained_is_string && retained_text == "not an error array");

    var malformed_array_builder = X::AnyArrayBegin();
    var non_string_error = X::AnyInt(7);
    assert(X::AnyArrayAppend(malformed_array_builder, non_string_error));
    var malformed_array = X::AnyArrayFinish(malformed_array_builder);
    var malformed_item_map_builder = X::AnyMapBegin();
    assert(X::AnyMapAppendString(malformed_item_map_builder, "errors", malformed_array));
    var malformed_item_ajax = X::AnyMapFinish(malformed_item_map_builder);
    assert(W2::AjaxError(malformed_item_ajax, "rejected") == "rejected");
    let retained_array, retained_array_found = X::AnyMapGetString(malformed_item_ajax, "errors");
    let retained_count, retained_array_valid = X::AnyArrayLen(retained_array);
    let retained_item, retained_item_found = X::AnyArrayAt(retained_array, 0);
    let retained_number, retained_is_integer = X::AnyAsInt(retained_item);
    assert(retained_array_found && retained_array_valid && retained_count == 1);
    assert(retained_item_found && retained_is_integer && retained_number == 7);
    print("Gotro Goose W2 Ajax parity: ok");
}
