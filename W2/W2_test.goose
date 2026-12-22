import std;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import json;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import L from "../L";
import M from "../M";
import S from "../S";
import X from "../X";
import W2 from "../W2";
import W2Http from "./http";

fn CountOccurrences(text: const u8[:], needle: const u8[:]) -> i64 {
    var count = 0;
    var offset = 0;
    while offset < text.len {
        let found = find(text[offset..], needle);
        if found < 0 { break; }
        count++;
        offset += found + needle.len;
    }
    return count;
}

fn main() {
    verify_legacy_globals_parity_fixture();

    let params = W2::RouteParameterNames("/login/:userId/:encodedId");
    assert(A::StringListLen(params) == 2);
    assert(A::StringListAt(params, 0) == "userId");
    assert(A::StringListAt(params, 1) == "encodedId");
    assert(W2::RouteParameterSegment("/login/:userId/:encodedId", "userId") == 2);
    assert(W2::RouteParameterSegment("/login/:userId/:encodedId", "missing") == -1);
    let optional_names = W2::RouteParameterNames("/users/:id?");
    assert(A::StringListLen(optional_names) == 1 && A::StringListAt(optional_names, 0) == "id");
    assert(W2::RouteParameterSegment("/users/:id?", "id") == 2);
    let wildcard_names = W2::RouteParameterNames("/assets/*filepath");
    assert(A::StringListLen(wildcard_names) == 1 && A::StringListAt(wildcard_names, 0) == "filepath");
    assert(W2::RouteParameterSegment("/assets/*filepath", "filepath") == 2);
    let unnamed_wildcard_names = W2::RouteParameterNames("/assets/*");
    assert(A::StringListLen(unnamed_wildcard_names) == 1 && A::StringListAt(unnamed_wildcard_names, 0) == "*");
    assert(W2::RouteParameterSegment("/assets/*", "*") == 2);
    let plus_names = W2::RouteParameterNames("/download/+");
    assert(A::StringListLen(plus_names) == 1 && A::StringListAt(plus_names, 0) == "+");
    assert(W2::RouteParameterSegment("/download/+", "+") == 2);
    let plus_suffix_names = W2::RouteParameterNames("/config/+.json");
    assert(A::StringListLen(plus_suffix_names) == 1 && A::StringListAt(plus_suffix_names, 0) == "+");
    assert(W2::RouteParameterSegment("/config/+.json", "+") == 2);
    let star_suffix_names = W2::RouteParameterNames("/config/*.json");
    assert(A::StringListLen(star_suffix_names) == 1 && A::StringListAt(star_suffix_names, 0) == "*");
    assert(W2::RouteParameterSegment("/config/*.json", "*") == 2);

    let request_text = "GET /users/42 HTTP/1.1\r\nHost: example.test\r\n\r\n";
    let req, status = http::parse(request_text);
    assert(status == 200);
    assert(W2::RouteMatches(req, "GET", "/users/:id"));
    assert(W2::RouteParam(req, "GET", "/users/:id", "id") == "42");
    assert(W2::RouteMatches(req, "GET", "users/:id"));
    assert(W2::RouteParam(req, "GET", "users/:id", "id") == "42");
    let many_capture_req, many_capture_status = http::parse("GET /many/1/2/3/4/5/6/7/8/9 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(many_capture_status == 200);
    assert(W2::RouteMatches(many_capture_req, "GET", "/many/:p1/:p2/:p3/:p4/:p5/:p6/:p7/:p8/:p9"));
    assert(W2::RouteParam(many_capture_req, "GET", "/many/:p1/:p2/:p3/:p4/:p5/:p6/:p7/:p8/:p9", "p9") == "9");
    let max_capture_req, max_capture_status = http::parse("GET /many/1/2/3/4/5/6/7/8/9/10/11/12/13/14/15/16/17/18/19/20/21/22/23/24/25/26/27/28/29/30 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(max_capture_status == 200);
    let max_capture_route = "/many/:p1/:p2/:p3/:p4/:p5/:p6/:p7/:p8/:p9/:p10/:p11/:p12/:p13/:p14/:p15/:p16/:p17/:p18/:p19/:p20/:p21/:p22/:p23/:p24/:p25/:p26/:p27/:p28/:p29/:p30";
    assert(W2::RouteMatches(max_capture_req, "GET", max_capture_route));
    assert(W2::RouteParam(max_capture_req, "GET", max_capture_route, "p30") == "30");
    let over_capture_req, over_capture_status = http::parse("GET /many/1/2/3/4/5/6/7/8/9/10/11/12/13/14/15/16/17/18/19/20/21/22/23/24/25/26/27/28/29/30/31 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(over_capture_status == 200);
    let over_capture_route = "/many/:p1/:p2/:p3/:p4/:p5/:p6/:p7/:p8/:p9/:p10/:p11/:p12/:p13/:p14/:p15/:p16/:p17/:p18/:p19/:p20/:p21/:p22/:p23/:p24/:p25/:p26/:p27/:p28/:p29/:p30/:p31";
    assert(!W2::RouteMatches(over_capture_req, "GET", over_capture_route));
    assert(W2::RouteParameterSegment("users/:id", "id") == 2);
    let slashless_param_names = W2::RouteParameterNames(":section/:id");
    assert(A::StringListLen(slashless_param_names) == 2);
    assert(W2::RouteParameterSegment(":section/:id", "section") == 1);
    assert(W2::RouteParameterSegment(":section/:id", "id") == 2);
    let root_req, root_status = http::parse("GET / HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(root_status == 200 && W2::RouteMatches(root_req, "GET", ""));
    assert(W2::RouteParamU64(req, "GET", "/users/:id", "id") == 42);
    let constrained_int_req, constrained_int_status = http::parse("GET /users/42 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_int_status == 200 && W2::RouteMatches(constrained_int_req, "GET", "/users/:id<int>"));
    assert(W2::RouteParam(constrained_int_req, "GET", "/users/:id<int>", "id") == "42");
    let constrained_int_invalid_req, constrained_int_invalid_status = http::parse("GET /users/nope HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_int_invalid_status == 200 && !W2::RouteMatches(constrained_int_invalid_req, "GET", "/users/:id<int>"));
    let constrained_optional_missing_req, constrained_optional_missing_status = http::parse("GET /users HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_optional_missing_status == 200 && W2::RouteMatches(constrained_optional_missing_req, "GET", "/users/:id<int>?"));
    let constrained_optional_present_req, constrained_optional_present_status = http::parse("GET /users/42 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_optional_present_status == 200 && W2::RouteMatches(constrained_optional_present_req, "GET", "/users/:id<int>?"));
    let constrained_guid_req, constrained_guid_status = http::parse("GET /users/550e8400-e29b-41d4-a716-446655440000 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_guid_status == 200 && W2::RouteMatches(constrained_guid_req, "GET", "/users/:id<guid>"));
    let constrained_guid_raw_req, constrained_guid_raw_status = http::parse("GET /users/550e8400e29b41d4a716446655440000 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_guid_raw_status == 200 && W2::RouteMatches(constrained_guid_raw_req, "GET", "/users/:id<guid>"));
    let constrained_guid_urn_req, constrained_guid_urn_status = http::parse("GET /users/urn:uuid:550e8400-e29b-41d4-a716-446655440000 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_guid_urn_status == 200 && W2::RouteMatches(constrained_guid_urn_req, "GET", "/users/:id<guid>"));
    let constrained_guid_upper_urn_req, constrained_guid_upper_urn_status = http::parse("GET /users/URN:UUID:550e8400-e29b-41d4-a716-446655440000 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_guid_upper_urn_status == 200 && W2::RouteMatches(constrained_guid_upper_urn_req, "GET", "/users/:id<guid>"));
    let constrained_guid_braced_req, constrained_guid_braced_status = http::parse("GET /users/{550e8400-e29b-41d4-a716-446655440000} HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_guid_braced_status == 200 && W2::RouteMatches(constrained_guid_braced_req, "GET", "/users/:id<guid>"));
    let constrained_guid_wrapped_req, constrained_guid_wrapped_status = http::parse("GET /users/x550e8400-e29b-41d4-a716-446655440000y HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_guid_wrapped_status == 200 && W2::RouteMatches(constrained_guid_wrapped_req, "GET", "/users/:id<guid>"));
    let constrained_guid_invalid_req, constrained_guid_invalid_status = http::parse("GET /users/550e8400-e29b-41d4-a716-44665544000z HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_guid_invalid_status == 200 && !W2::RouteMatches(constrained_guid_invalid_req, "GET", "/users/:id<guid>"));
    let constrained_bool_req, constrained_bool_status = http::parse("GET /flags/TRUE HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_bool_status == 200 && W2::RouteMatches(constrained_bool_req, "GET", "/flags/:enabled<bool>"));
    let constrained_bool_invalid_req, constrained_bool_invalid_status = http::parse("GET /flags/yes HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_bool_invalid_status == 200 && !W2::RouteMatches(constrained_bool_invalid_req, "GET", "/flags/:enabled<bool>"));
    let constrained_float_req, constrained_float_status = http::parse("GET /weights/-1.25e3 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_float_status == 200 && W2::RouteMatches(constrained_float_req, "GET", "/weights/:value<float>"));
    let constrained_float_invalid_req, constrained_float_invalid_status = http::parse("GET /weights/none HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_float_invalid_status == 200 && !W2::RouteMatches(constrained_float_invalid_req, "GET", "/weights/:value<float>"));
    let constrained_float_overflow_req, constrained_float_overflow_status = http::parse("GET /weights/1e100 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_float_overflow_status == 200 && !W2::RouteMatches(constrained_float_overflow_req, "GET", "/weights/:value<float>"));
    let constrained_float_underflow_req, constrained_float_underflow_status = http::parse("GET /weights/1e-100 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_float_underflow_status == 200 && W2::RouteMatches(constrained_float_underflow_req, "GET", "/weights/:value<float>"));
    let constrained_float_special_req, constrained_float_special_status = http::parse("GET /weights/NaN HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_float_special_status == 200 && W2::RouteMatches(constrained_float_special_req, "GET", "/weights/:value<float>"));
    let constrained_float_infinity_req, constrained_float_infinity_status = http::parse("GET /weights/-iNfInItY HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_float_infinity_status == 200 && W2::RouteMatches(constrained_float_infinity_req, "GET", "/weights/:value<float>"));
    let constrained_float_signed_nan_req, constrained_float_signed_nan_status = http::parse("GET /weights/+NaN HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_float_signed_nan_status == 200 && !W2::RouteMatches(constrained_float_signed_nan_req, "GET", "/weights/:value<float>"));
    let float32_fixture = L::ReadFile("W2/testdata/fiber_float32_constraint_parity.tsv");
    assert(float32_fixture.len > 0);
    let float32_lines = S::Split(float32_fixture, "\n");
    var float32_cases = 0;
    for line in float32_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        let request_text = str("GET /weights/", fields[1], " HTTP/1.1\r\nHost: example.test\r\n\r\n");
        let float32_req, float32_status = http::parse(request_text);
        assert(float32_status == 200);
        let want = fields[2] == "true";
        let got = W2::RouteMatches(float32_req, "GET", "/weights/:value<float>");
        if got != want { print("Float32 route constraint mismatch: ", fields[0], " value=", fields[1], " got=", got, " want=", want); }
        assert(got == want);
        float32_cases++;
    }
    assert(float32_cases == 40);
    let constrained_range_req, constrained_range_status = http::parse("GET /ages/42 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_range_status == 200 && W2::RouteMatches(constrained_range_req, "GET", "/ages/:age<min(18);max(120)>"));
    let constrained_range_invalid_req, constrained_range_invalid_status = http::parse("GET /ages/17 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_range_invalid_status == 200 && !W2::RouteMatches(constrained_range_invalid_req, "GET", "/ages/:age<min(18);max(120)>"));
    let constrained_datetime_req, constrained_datetime_status = http::parse("GET /dates/2005-11-01 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_datetime_status == 200 && W2::RouteMatches(constrained_datetime_req, "GET", "/dates/:date<datetime(2006\\-01\\-02)>"));
    let constrained_datetime_leap_req, constrained_datetime_leap_status = http::parse("GET /dates/2000-02-29 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_datetime_leap_status == 200 && W2::RouteMatches(constrained_datetime_leap_req, "GET", "/dates/:date<datetime(2006\\-01\\-02)>"));
    let constrained_datetime_invalid_day_req, constrained_datetime_invalid_day_status = http::parse("GET /dates/2023-02-29 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_datetime_invalid_day_status == 200 && !W2::RouteMatches(constrained_datetime_invalid_day_req, "GET", "/dates/:date<datetime(2006\\-01\\-02)>"));
    let constrained_datetime_nonleap_century_req, constrained_datetime_nonleap_century_status = http::parse("GET /dates/1900-02-29 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_datetime_nonleap_century_status == 200 && !W2::RouteMatches(constrained_datetime_nonleap_century_req, "GET", "/dates/:date<datetime(2006\\-01\\-02)>"));
    let constrained_datetime_invalid_format_req, constrained_datetime_invalid_format_status = http::parse("GET /dates/2005-1-01 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_datetime_invalid_format_status == 200 && !W2::RouteMatches(constrained_datetime_invalid_format_req, "GET", "/dates/:date<datetime(2006\\-01\\-02)>"));
    let datetime_fixture = L::ReadFile("W2/testdata/fiber_datetime_constraint_parity.tsv");
    assert(datetime_fixture.len > 0);
    let datetime_lines = S::Split(datetime_fixture, "\n");
    var datetime_cases = 0;
    for line in datetime_lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 4);
        let want = fields[3] == "true";
        if find(fields[2], " ") >= 0 || find(fields[2], "+") >= 0 || find(fields[2], "/") >= 0 {
            let got = W2::RouteDateTimeConstraintMatches(fields[1], fields[2]);
            if got != want { print("DateTime direct constraint mismatch: ", fields[0], " layout=", fields[1], " value=", fields[2], " got=", got, " want=", want); }
            assert(got == want);
            datetime_cases++;
            continue;
        }
        var escaped_layout: u8[>..] = [];
        for byte in fields[1] {
            if byte == '-' || byte == '.' { escaped_layout.push(92); }
            escaped_layout.push(byte);
        }
        let date_route = str("/dates/:date<datetime(", escaped_layout, ")>");
        let request_text = str("GET /dates/", fields[2], " HTTP/1.1\r\nHost: example.test\r\n\r\n");
        let date_req, date_status = http::parse(request_text);
        assert(date_status == 200);
        let got = W2::RouteMatches(date_req, "GET", date_route);
        if got != want { print("DateTime route constraint mismatch: ", fields[0], " layout=", fields[1], " value=", fields[2], " got=", got, " want=", want); }
        assert(got == want);
        datetime_cases++;
    }
    assert(datetime_cases == 135);
    let constrained_regex_req, constrained_regex_status = http::parse("GET /codes/ab123 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_regex_status == 200);
    var compiled_regex_route = W2::CompileFiberRoute("/codes/:code<regex(^[A-Z]{2}[0-9]+$);minLen(5)>");
    assert(compiled_regex_route.Valid);
    assert(W2::RouteMatchesCompiled(constrained_regex_req, "GET", compiled_regex_route));
    assert(W2::RouteParamCompiled(constrained_regex_req, "GET", compiled_regex_route, "code") == "ab123");
    let constrained_regex_bad_prefix_req, constrained_regex_bad_prefix_status = http::parse("GET /codes/xab123 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_regex_bad_prefix_status == 200);
    assert(!W2::RouteMatchesCompiled(constrained_regex_bad_prefix_req, "GET", compiled_regex_route));
    let constrained_regex_bad_suffix_req, constrained_regex_bad_suffix_status = http::parse("GET /codes/ab123x HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_regex_bad_suffix_status == 200);
    assert(!W2::RouteMatchesCompiled(constrained_regex_bad_suffix_req, "GET", compiled_regex_route));
    var slashless_compiled_regex_route = W2::CompileFiberRoute("codes/:code<regex(^[A-Z]{2}[0-9]+$)>");
    assert(slashless_compiled_regex_route.Valid && W2::RouteMatchesCompiled(constrained_regex_req, "GET", slashless_compiled_regex_route));
    let constrained_regex_unanchored_req, constrained_regex_unanchored_status = http::parse("GET /codes/xab123x HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_regex_unanchored_status == 200);
    var unanchored_regex_route = W2::CompileFiberRoute("/codes/:code<regex([A-Z]{2}[0-9]+)>");
    assert(unanchored_regex_route.Valid && W2::RouteMatchesCompiled(constrained_regex_unanchored_req, "GET", unanchored_regex_route));
    let escaped_regex_delimiters_req, escaped_regex_delimiters_status = http::parse("GET /symbols/a>;b HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(escaped_regex_delimiters_status == 200);
    var escaped_regex_delimiters_route = W2::CompileFiberRoute("/symbols/:value<regex(^A\\>\\;B$)>");
    assert(escaped_regex_delimiters_route.Valid && W2::RouteMatchesCompiled(escaped_regex_delimiters_req, "GET", escaped_regex_delimiters_route));
    var invalid_regex_route = W2::CompileFiberRoute("/codes/:code<regex([)>");
    assert(!invalid_regex_route.Valid);
    assert(!W2::RouteMatchesCompiled(constrained_regex_req, "GET", invalid_regex_route));
    var anchored_alternative_regex_route = W2::CompileFiberRoute("/codes/:code<regex(^AB|CD$)>");
    assert(anchored_alternative_regex_route.Valid);
    assert(W2::RouteMatchesCompiled(constrained_regex_req, "GET", anchored_alternative_regex_route));
    let anchored_alternative_suffix_req, anchored_alternative_suffix_status = http::parse("GET /codes/123cd HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(anchored_alternative_suffix_status == 200 && W2::RouteMatchesCompiled(anchored_alternative_suffix_req, "GET", anchored_alternative_regex_route));
    let anchored_alternative_middle_req, anchored_alternative_middle_status = http::parse("GET /codes/xab123x HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(anchored_alternative_middle_status == 200 && !W2::RouteMatchesCompiled(anchored_alternative_middle_req, "GET", anchored_alternative_regex_route));
    var grouped_anchored_alternative_regex_route = W2::CompileFiberRoute("/codes/:code<regex(^(AB|CD)$)>");
    assert(grouped_anchored_alternative_regex_route.Valid);
    let grouped_alternative_req, grouped_alternative_status = http::parse("GET /codes/cd HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(grouped_alternative_status == 200 && W2::RouteMatchesCompiled(grouped_alternative_req, "GET", grouped_anchored_alternative_regex_route));
    var inline_flag_alternative_route = W2::CompileFiberRoute("/codes/:code<regex((?i)^ab$|cd)>");
    assert(inline_flag_alternative_route.Valid);
    let inline_flag_first_req, inline_flag_first_status = http::parse("GET /codes/Ab HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(inline_flag_first_status == 200 && W2::RouteMatchesCompiled(inline_flag_first_req, "GET", inline_flag_alternative_route));
    let inline_flag_second_req, inline_flag_second_status = http::parse("GET /codes/CD HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(inline_flag_second_status == 200 && W2::RouteMatchesCompiled(inline_flag_second_req, "GET", inline_flag_alternative_route));
    let constrained_length_req, constrained_length_status = http::parse("GET /tags/blue HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_length_status == 200 && W2::RouteMatches(constrained_length_req, "GET", "/tags/:tag<minLen(2);maxLen(6)>"));
    let constrained_length_invalid_req, constrained_length_invalid_status = http::parse("GET /tags/x HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_length_invalid_status == 200 && !W2::RouteMatches(constrained_length_invalid_req, "GET", "/tags/:tag<minLen(2);maxLen(6)>"));
    let constrained_length_lower_req, constrained_length_lower_status = http::parse("GET /tags/blue HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_length_lower_status == 200 && W2::RouteMatches(constrained_length_lower_req, "GET", "/tags/:tag<minlen(2);maxlen(6)>"));
    assert(W2::RouteMatches(constrained_length_lower_req, "GET", "/tags/:tag<alpha>"));
    let constrained_alpha_unicode_req, constrained_alpha_unicode_status = http::parse("GET /tags/%E6%9D%B1%E4%BA%AC HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_alpha_unicode_status == 200);
    assert(!W2::RouteMatches(constrained_alpha_unicode_req, "GET", "/tags/:tag<alpha>"));
    let constrained_alpha_supplementary_req, constrained_alpha_supplementary_status = http::parse("GET /tags/%F0%90%90%80 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_alpha_supplementary_status == 200);
    assert(!W2::RouteMatches(constrained_alpha_supplementary_req, "GET", "/tags/:tag<alpha>"));
    let constrained_alpha_nonletter_req, constrained_alpha_nonletter_status = http::parse("GET /tags/blue123 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_alpha_nonletter_status == 200 && !W2::RouteMatches(constrained_alpha_nonletter_req, "GET", "/tags/:tag<alpha>"));
    let constrained_alpha_combining_req, constrained_alpha_combining_status = http::parse("GET /tags/%41%CC%81 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_alpha_combining_status == 200 && !W2::RouteMatches(constrained_alpha_combining_req, "GET", "/tags/:tag<alpha>"));
    let constrained_alpha_invalid_utf8_req, constrained_alpha_invalid_utf8_status = http::parse("GET /tags/%FF HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(constrained_alpha_invalid_utf8_status == 200 && !W2::RouteMatches(constrained_alpha_invalid_utf8_req, "GET", "/tags/:tag<alpha>"));
    let folded_route_req, folded_route_status = http::parse("GET /USERS/42 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(folded_route_status == 200 && W2::RouteMatches(folded_route_req, "GET", "/users/:id"));
    assert(W2::RouteParam(folded_route_req, "GET", "/users/:id", "id") == "42");
    let trailing_route_req, trailing_route_status = http::parse("GET /users/42/ HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(trailing_route_status == 200 && W2::RouteMatches(trailing_route_req, "GET", "/users/:id"));
    assert(W2::RouteParam(trailing_route_req, "GET", "/users/:id", "id") == "42");
    let head_route_req, head_route_status = http::parse("HEAD /users/42 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(head_route_status == 200 && W2::RouteMatches(head_route_req, "GET", "/users/:id"));
    assert(W2::RouteParam(head_route_req, "GET", "/users/:id", "id") == "42");
    let folded_param_req, folded_param_status = http::parse("GET /users/Ada HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(folded_param_status == 200 && W2::RouteParam(folded_param_req, "GET", "/users/:UserID", "userid") == "Ada");
    let optional_missing_req, optional_missing_status = http::parse("GET /users HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(optional_missing_status == 200 && W2::RouteMatches(optional_missing_req, "GET", "/users/:id?"));
    assert(W2::RouteParam(optional_missing_req, "GET", "/users/:id?", "id").len == 0);
    let optional_present_req, optional_present_status = http::parse("GET /users/42 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(optional_present_status == 200 && W2::RouteMatches(optional_present_req, "GET", "/users/:id?"));
    assert(W2::RouteParam(optional_present_req, "GET", "/users/:id?", "id") == "42");
    let optional_middle_req, optional_middle_status = http::parse("GET /users//posts HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(optional_middle_status == 200 && W2::RouteMatches(optional_middle_req, "GET", "/users/:id?/posts"));
    assert(W2::RouteParam(optional_middle_req, "GET", "/users/:id?/posts", "id").len == 0);
    let collapsed_optional_req, collapsed_optional_status = http::parse("GET /users/posts HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(collapsed_optional_status == 200 && !W2::RouteMatches(collapsed_optional_req, "GET", "/users/:id?/posts"));
    let wildcard_req, wildcard_status = http::parse("GET /assets/images/logo.svg HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(wildcard_status == 200 && W2::RouteMatches(wildcard_req, "GET", "/assets/*filepath"));
    assert(W2::RouteParam(wildcard_req, "GET", "/assets/*filepath", "filepath") == "images/logo.svg");
    assert(W2::RouteMatches(wildcard_req, "GET", "assets/*filepath"));
    assert(W2::RouteParam(wildcard_req, "GET", "assets/*filepath", "filepath") == "images/logo.svg");
    assert(W2::RouteMatches(wildcard_req, "GET", "/assets/*"));
    assert(W2::RouteParam(wildcard_req, "GET", "/assets/*", "*") == "images/logo.svg");
    let wildcard_suffix_req, wildcard_suffix_status = http::parse("GET /assets/images/logo.svg/Thumbnail HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(wildcard_suffix_status == 200 && W2::RouteMatches(wildcard_suffix_req, "GET", "/assets/*filepath/thumbnail"));
    assert(W2::RouteParam(wildcard_suffix_req, "GET", "/assets/*filepath/thumbnail", "filepath") == "images/logo.svg");
    assert(W2::RouteMatches(wildcard_suffix_req, "GET", "assets/*filepath/thumbnail"));
    assert(W2::RouteParam(wildcard_suffix_req, "GET", "assets/*filepath/thumbnail", "filepath") == "images/logo.svg");
    assert(W2::RouteParam(wildcard_suffix_req, "GET", "/assets/*filepath/icon", "filepath").len == 0);
    let inline_wildcard_req, inline_wildcard_status = http::parse("GET /foofaselbar HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(inline_wildcard_status == 200 && W2::RouteMatches(inline_wildcard_req, "GET", "/foo*bar"));
    assert(W2::RouteParam(inline_wildcard_req, "GET", "/foo*bar", "*") == "fasel");
    let inline_wildcard_greedy_req, inline_wildcard_greedy_status = http::parse("GET /foo1bar2bar HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(inline_wildcard_greedy_status == 200 && W2::RouteParam(inline_wildcard_greedy_req, "GET", "/foo*bar", "*") == "1bar2");
    let inline_wildcard_empty_req, inline_wildcard_empty_status = http::parse("GET /foobar HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(inline_wildcard_empty_status == 200 && W2::RouteMatches(inline_wildcard_empty_req, "GET", "/foo*bar"));
    assert(W2::RouteParam(inline_wildcard_empty_req, "GET", "/foo*bar", "*").len == 0);
    assert(W2::RouteMatches(inline_wildcard_req, "GET", "/foo+bar"));
    assert(W2::RouteParam(inline_wildcard_req, "GET", "/foo+bar", "+") == "fasel");
    assert(!W2::RouteMatches(inline_wildcard_empty_req, "GET", "/foo+bar"));
    let inline_wildcard_names = W2::RouteParameterNames("/foo*bar");
    assert(A::StringListLen(inline_wildcard_names) == 1 && A::StringListAt(inline_wildcard_names, 0) == "*");
    assert(W2::RouteParameterSegment("/foo*bar", "*") == 1);
    let inline_plus_names = W2::RouteParameterNames("/foo+bar");
    assert(A::StringListLen(inline_plus_names) == 1 && A::StringListAt(inline_plus_names, 0) == "+");
    assert(W2::RouteParameterSegment("/foo+bar", "+") == 1);
    let inline_wildcard_case_req, inline_wildcard_case_status = http::parse("GET /FOOfaselBAR HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(inline_wildcard_case_status == 200 && W2::RouteMatches(inline_wildcard_case_req, "GET", "foo*bar"));
    assert(W2::RouteParam(inline_wildcard_case_req, "GET", "foo*bar", "*") == "fasel");
    let multiple_inline_req, multiple_inline_status = http::parse("GET /abbbcdefffg HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(multiple_inline_status == 200 && W2::RouteMatches(multiple_inline_req, "GET", "/a*cde*g/"));
    assert(W2::RouteParam(multiple_inline_req, "GET", "/a*cde*g/", "*1") == "bbb");
    assert(W2::RouteParam(multiple_inline_req, "GET", "/a*cde*g/", "*2") == "fff");
    let multiple_inline_names = W2::RouteParameterNames("/a*cde*g/");
    assert(A::StringListLen(multiple_inline_names) == 2);
    assert(A::StringListAt(multiple_inline_names, 0) == "*1" && A::StringListAt(multiple_inline_names, 1) == "*2");
    assert(W2::RouteParameterSegment("/a*cde*g/", "*1") == 1 && W2::RouteParameterSegment("/a*cde*g/", "*2") == 1);
    let many_wildcard_req, many_wildcard_status = http::parse("GET /a1b2c3d4e5f6g7h8i9j HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(many_wildcard_status == 200 && W2::RouteMatches(many_wildcard_req, "GET", "/a*b*c*d*e*f*g*h*i*j"));
    assert(W2::RouteParam(many_wildcard_req, "GET", "/a*b*c*d*e*f*g*h*i*j", "*9") == "9");
    let many_wildcard_names = W2::RouteParameterNames("/a*b*c*d*e*f*g*h*i*j");
    assert(A::StringListLen(many_wildcard_names) == 9 && A::StringListAt(many_wildcard_names, 8) == "*9");
    let adjacent_multi_req, adjacent_multi_status = http::parse("GET /customer/v1/cart/proxy HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(adjacent_multi_status == 200 && W2::RouteMatches(adjacent_multi_req, "GET", "/*v1*/proxy"));
    assert(W2::RouteParam(adjacent_multi_req, "GET", "/*v1*/proxy", "*1") == "customer/");
    assert(W2::RouteParam(adjacent_multi_req, "GET", "/*v1*/proxy", "*2") == "/cart");
    let adjacent_multi_empty_req, adjacent_multi_empty_status = http::parse("GET /v1/proxy HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(adjacent_multi_empty_status == 200 && W2::RouteMatches(adjacent_multi_empty_req, "GET", "/*v1*/proxy"));
    assert(W2::RouteParam(adjacent_multi_empty_req, "GET", "/*v1*/proxy", "*1").len == 0);
    assert(W2::RouteParam(adjacent_multi_empty_req, "GET", "/*v1*/proxy", "*2").len == 0);
    let greedy_multi_req, greedy_multi_status = http::parse("GET /a1cde2cde3g HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(greedy_multi_status == 200 && W2::RouteMatches(greedy_multi_req, "GET", "/a*cde*g"));
    assert(W2::RouteParam(greedy_multi_req, "GET", "/a*cde*g", "*1") == "1cde2");
    assert(W2::RouteParam(greedy_multi_req, "GET", "/a*cde*g", "*2") == "3");
    let adjacent_wildcard_req, adjacent_wildcard_status = http::parse("GET /foo*abar HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(adjacent_wildcard_status == 200 && W2::RouteMatches(adjacent_wildcard_req, "GET", "/foo***bar"));
    assert(W2::RouteParam(adjacent_wildcard_req, "GET", "/foo***bar", "*1") == "*a");
    assert(W2::RouteParam(adjacent_wildcard_req, "GET", "/foo***bar", "*2").len == 0);
    assert(W2::RouteParam(adjacent_wildcard_req, "GET", "/foo***bar", "*3").len == 0);
    let mixed_multi_req, mixed_multi_status = http::parse("GET /xAmidBy HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(mixed_multi_status == 200 && W2::RouteMatches(mixed_multi_req, "GET", "/x*mid+y"));
    assert(W2::RouteParam(mixed_multi_req, "GET", "/x*mid+y", "*1") == "A");
    assert(W2::RouteParam(mixed_multi_req, "GET", "/x*mid+y", "+1") == "B");
    let mixed_multi_empty_plus_req, mixed_multi_empty_plus_status = http::parse("GET /xAmidy HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(mixed_multi_empty_plus_status == 200 && !W2::RouteMatches(mixed_multi_empty_plus_req, "GET", "/x*mid+y"));
    let mixed_multi_names = W2::RouteParameterNames("/x*mid+y");
    assert(A::StringListLen(mixed_multi_names) == 2);
    assert(A::StringListAt(mixed_multi_names, 0) == "*1" && A::StringListAt(mixed_multi_names, 1) == "+1");
    assert(W2::RouteParameterSegment("/x*mid+y", "*1") == 1 && W2::RouteParameterSegment("/x*mid+y", "+1") == 1);
    let multiple_wildcard_dynamic_req, multiple_wildcard_dynamic_status = http::parse("GET /customer/v1/cart/proxy/42 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(multiple_wildcard_dynamic_status == 200 && W2::RouteMatches(multiple_wildcard_dynamic_req, "GET", "/*v1*/proxy/:id<int>"));
    assert(W2::RouteParam(multiple_wildcard_dynamic_req, "GET", "/*v1*/proxy/:id<int>", "*1") == "customer/");
    assert(W2::RouteParam(multiple_wildcard_dynamic_req, "GET", "/*v1*/proxy/:id<int>", "*2") == "/cart");
    assert(W2::RouteParam(multiple_wildcard_dynamic_req, "GET", "/*v1*/proxy/:id<int>", "id") == "42");
    assert(W2::RouteMatches(multiple_wildcard_dynamic_req, "GET", "*v1*/proxy/:id<int>"));
    let multiple_wildcard_optional_req, multiple_wildcard_optional_status = http::parse("GET /customer/v1/cart/optional HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(multiple_wildcard_optional_status == 200 && W2::RouteMatches(multiple_wildcard_optional_req, "GET", "/*v1*/optional/:id<int>?"));
    assert(W2::RouteParam(multiple_wildcard_optional_req, "GET", "/*v1*/optional/:id<int>?", "*1") == "customer/");
    assert(W2::RouteParam(multiple_wildcard_optional_req, "GET", "/*v1*/optional/:id<int>?", "*2") == "/cart");
    assert(W2::RouteParam(multiple_wildcard_optional_req, "GET", "/*v1*/optional/:id<int>?", "id") == "");
    let multiple_wildcard_optional_value_req, multiple_wildcard_optional_value_status = http::parse("GET /customer/v1/cart/optional/42 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(multiple_wildcard_optional_value_status == 200 && W2::RouteMatches(multiple_wildcard_optional_value_req, "GET", "/*v1*/optional/:id<int>?"));
    assert(W2::RouteParam(multiple_wildcard_optional_value_req, "GET", "/*v1*/optional/:id<int>?", "id") == "42");
    let multiple_wildcard_optional_bad_req, multiple_wildcard_optional_bad_status = http::parse("GET /customer/v1/cart/optional/nope HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(multiple_wildcard_optional_bad_status == 200 && !W2::RouteMatches(multiple_wildcard_optional_bad_req, "GET", "/*v1*/optional/:id<int>?"));
    let multiple_wildcard_dynamic_names = W2::RouteParameterNames("/*v1*/proxy/:id<int>");
    assert(A::StringListLen(multiple_wildcard_dynamic_names) == 3);
    assert(A::StringListAt(multiple_wildcard_dynamic_names, 0) == "*1");
    assert(A::StringListAt(multiple_wildcard_dynamic_names, 1) == "*2");
    assert(A::StringListAt(multiple_wildcard_dynamic_names, 2) == "id");
    assert(W2::RouteParameterSegment("/*v1*/proxy/:id<int>", "id") == 3);
    let multiple_wildcard_bad_dynamic_req, multiple_wildcard_bad_dynamic_status = http::parse("GET /customer/v1/cart/proxy/nope HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(multiple_wildcard_bad_dynamic_status == 200 && !W2::RouteMatches(multiple_wildcard_bad_dynamic_req, "GET", "/*v1*/proxy/:id<int>"));
    let multiple_wildcard_interleaved_req, multiple_wildcard_interleaved_status = http::parse("GET /alice/customer/v1/7/fixed/cart/proxy/42 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(multiple_wildcard_interleaved_status == 200 && W2::RouteMatches(multiple_wildcard_interleaved_req, "GET", "/:owner/*v1/:middle<int>/fixed*/proxy/:id<int>"));
    assert(W2::RouteParam(multiple_wildcard_interleaved_req, "GET", "/:owner/*v1/:middle<int>/fixed*/proxy/:id<int>", "owner") == "alice");
    assert(W2::RouteParam(multiple_wildcard_interleaved_req, "GET", "/:owner/*v1/:middle<int>/fixed*/proxy/:id<int>", "*1") == "customer/");
    assert(W2::RouteParam(multiple_wildcard_interleaved_req, "GET", "/:owner/*v1/:middle<int>/fixed*/proxy/:id<int>", "middle") == "7");
    assert(W2::RouteParam(multiple_wildcard_interleaved_req, "GET", "/:owner/*v1/:middle<int>/fixed*/proxy/:id<int>", "*2") == "/cart");
    assert(W2::RouteParam(multiple_wildcard_interleaved_req, "GET", "/:owner/*v1/:middle<int>/fixed*/proxy/:id<int>", "id") == "42");
    let multiple_wildcard_interleaved_bad_req, multiple_wildcard_interleaved_bad_status = http::parse("GET /alice/customer/v1/nope/fixed/cart/proxy/42 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(multiple_wildcard_interleaved_bad_status == 200 && !W2::RouteMatches(multiple_wildcard_interleaved_bad_req, "GET", "/:owner/*v1/:middle<int>/fixed*/proxy/:id<int>"));
    let multiple_wildcard_regex_interleaved_req, multiple_wildcard_regex_interleaved_status = http::parse("GET /alice/customer/v1/ab/fixed/cart/proxy/42 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    var multiple_wildcard_regex_interleaved_route = W2::CompileFiberRoute("/:owner/*v1/:middle<regex(^[A-Z]+$)>/fixed*/proxy/:id<int>");
    assert(multiple_wildcard_regex_interleaved_status == 200 && multiple_wildcard_regex_interleaved_route.Valid);
    assert(W2::RouteMatchesCompiled(multiple_wildcard_regex_interleaved_req, "GET", multiple_wildcard_regex_interleaved_route));
    assert(W2::RouteParamCompiled(multiple_wildcard_regex_interleaved_req, "GET", multiple_wildcard_regex_interleaved_route, "middle") == "ab");
    assert(W2::RouteParamCompiled(multiple_wildcard_regex_interleaved_req, "GET", multiple_wildcard_regex_interleaved_route, "*2") == "/cart");
    let multiple_wildcard_regex_interleaved_bad_req, multiple_wildcard_regex_interleaved_bad_status = http::parse("GET /alice/customer/v1/aB/fixed/cart/proxy/42 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(multiple_wildcard_regex_interleaved_bad_status == 200 && !W2::RouteMatchesCompiled(multiple_wildcard_regex_interleaved_bad_req, "GET", multiple_wildcard_regex_interleaved_route));
    let multiple_wildcard_regex_req, multiple_wildcard_regex_status = http::parse("GET /customer/v1/cart/proxy/ab HTTP/1.1\r\nHost: example.test\r\n\r\n");
    var multiple_wildcard_regex_route = W2::CompileFiberRoute("/*v1*/proxy/:code<regex(^[A-Z]{2}$)>");
    assert(multiple_wildcard_regex_status == 200 && multiple_wildcard_regex_route.Valid);
    assert(W2::RouteMatchesCompiled(multiple_wildcard_regex_req, "GET", multiple_wildcard_regex_route));
    assert(W2::RouteParamCompiled(multiple_wildcard_regex_req, "GET", multiple_wildcard_regex_route, "code") == "ab");
    assert(W2::RouteMatches(multiple_wildcard_dynamic_req, "GET", "/:owner/*v1*/proxy/:id<int>"));
    assert(W2::RouteParam(multiple_wildcard_dynamic_req, "GET", "/:owner/*v1*/proxy/:id<int>", "owner") == "customer");
    assert(W2::RouteParam(multiple_wildcard_dynamic_req, "GET", "/:owner/*v1*/proxy/:id<int>", "*1") == "");
    assert(W2::RouteParam(multiple_wildcard_dynamic_req, "GET", "/:owner/*v1*/proxy/:id<int>", "*2") == "/cart");
    let greedy_wildcard_req, greedy_wildcard_status = http::parse("GET /assets/one/thumbnail/two/thumbnail HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(greedy_wildcard_status == 200 && W2::RouteParam(greedy_wildcard_req, "GET", "/assets/*filepath/thumbnail", "filepath") == "one/thumbnail/two");
    let wildcard_param_suffix_req, wildcard_param_suffix_status = http::parse("GET /assets/images/logo.svg/42/thumbnail HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(wildcard_param_suffix_status == 200 && W2::RouteMatches(wildcard_param_suffix_req, "GET", "/assets/*filepath/:version<int>/thumbnail"));
    assert(W2::RouteParam(wildcard_param_suffix_req, "GET", "/assets/*filepath/:version<int>/thumbnail", "filepath") == "images/logo.svg");
    assert(W2::RouteParam(wildcard_param_suffix_req, "GET", "/assets/*filepath/:version<int>/thumbnail", "version") == "42");
    assert(W2::RouteMatches(wildcard_req, "GET", "/assets/*filepath/:version?"));
    assert(W2::RouteParam(wildcard_req, "GET", "/assets/*filepath/:version?", "filepath") == "images/logo.svg");
    assert(W2::RouteParam(wildcard_req, "GET", "/assets/*filepath/:version?", "version").len == 0);
    let plus_suffix_req, plus_suffix_status = http::parse("GET /config/releases/app.JSON HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(plus_suffix_status == 200 && W2::RouteMatches(plus_suffix_req, "GET", "/config/+.json"));
    assert(W2::RouteMatches(plus_suffix_req, "GET", "config/+.json"));
    assert(W2::RouteParam(plus_suffix_req, "GET", "/config/+.json", "+") == "releases/app");
    let plus_suffix_wrong_req, plus_suffix_wrong_status = http::parse("GET /config/releases/app.txt HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(plus_suffix_wrong_status == 200 && !W2::RouteMatches(plus_suffix_wrong_req, "GET", "/config/+.json"));
    let plus_suffix_empty_req, plus_suffix_empty_status = http::parse("GET /config/.json HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(plus_suffix_empty_status == 200 && !W2::RouteMatches(plus_suffix_empty_req, "GET", "/config/+.json"));
    assert(W2::RouteMatches(plus_suffix_req, "GET", "/config/*.json"));
    assert(W2::RouteParam(plus_suffix_req, "GET", "/config/*.json", "*") == "releases/app");
    assert(W2::RouteMatches(plus_suffix_empty_req, "GET", "/config/*.json"));
    assert(W2::RouteParam(plus_suffix_empty_req, "GET", "/config/*.json", "*").len == 0);
    let embedded_flight_req, embedded_flight_status = http::parse("GET /flights/LAX-SFO HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(embedded_flight_status == 200 && W2::RouteMatches(embedded_flight_req, "GET", "/flights/:from-:to"));
    assert(W2::RouteParam(embedded_flight_req, "GET", "/flights/:from-:to", "from") == "LAX");
    assert(W2::RouteParam(embedded_flight_req, "GET", "/flights/:from-:to", "to") == "SFO");
    let embedded_filename_req, embedded_filename_status = http::parse("GET /files/test.PDF HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(embedded_filename_status == 200 && W2::RouteMatches(embedded_filename_req, "GET", "/files/:filename.:extension"));
    assert(W2::RouteParam(embedded_filename_req, "GET", "/files/:filename.:extension", "filename") == "test");
    assert(W2::RouteParam(embedded_filename_req, "GET", "/files/:filename.:extension", "extension") == "PDF");
    let embedded_flight_names = W2::RouteParameterNames("/flights/:from-:to");
    assert(A::StringListLen(embedded_flight_names) == 2);
    assert(A::StringListAt(embedded_flight_names, 0) == "from");
    assert(A::StringListAt(embedded_flight_names, 1) == "to");
    assert(W2::RouteParameterSegment("/flights/:from-:to", "from") == 2);
    assert(W2::RouteParameterSegment("/flights/:from-:to", "to") == 2);
    let embedded_flight_seat_req, embedded_flight_seat_status = http::parse("GET /flights/LAX-SFO/seats/12 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(embedded_flight_seat_status == 200 && W2::RouteMatches(embedded_flight_seat_req, "GET", "/flights/:from-:to/seats/:seat"));
    assert(W2::RouteParam(embedded_flight_seat_req, "GET", "/flights/:from-:to/seats/:seat", "seat") == "12");
    let embedded_flight_bad_req, embedded_flight_bad_status = http::parse("GET /flights/-SFO HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(embedded_flight_bad_status == 200 && !W2::RouteMatches(embedded_flight_bad_req, "GET", "/flights/:from-:to"));
    let embedded_constrained_req, embedded_constrained_status = http::parse("GET /flights/123-456 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(embedded_constrained_status == 200 && W2::RouteMatches(embedded_constrained_req, "GET", "/flights/:from<int>-:to<min(100)>"));
    assert(W2::RouteParam(embedded_constrained_req, "GET", "/flights/:from<int>-:to<min(100)>", "from") == "123");
    assert(W2::RouteParam(embedded_constrained_req, "GET", "/flights/:from<int>-:to<min(100)>", "to") == "456");
    let embedded_constrained_invalid_req, embedded_constrained_invalid_status = http::parse("GET /flights/LAX-456 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(embedded_constrained_invalid_status == 200 && !W2::RouteMatches(embedded_constrained_invalid_req, "GET", "/flights/:from<int>-:to<min(100)>"));
    let embedded_second_constraint_invalid_req, embedded_second_constraint_invalid_status = http::parse("GET /flights/123-99 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(embedded_second_constraint_invalid_status == 200 && !W2::RouteMatches(embedded_second_constraint_invalid_req, "GET", "/flights/:from<int>-:to<min(100)>"));
    let embedded_regex_req, embedded_regex_status = http::parse("GET /flight-codes/lax-sfo HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(embedded_regex_status == 200);
    var embedded_regex_route = W2::CompileFiberRoute("/flight-codes/:from<regex(^[A-Z]{3}$)>-:to<regex(^[A-Z]{3}$)>");
    assert(embedded_regex_route.Valid && W2::RouteMatchesCompiled(embedded_regex_req, "GET", embedded_regex_route));
    let embedded_regex_invalid_req, embedded_regex_invalid_status = http::parse("GET /flight-codes/lax-123 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(embedded_regex_invalid_status == 200 && !W2::RouteMatchesCompiled(embedded_regex_invalid_req, "GET", embedded_regex_route));
    let embedded_flight_optional_path = "/flights/:from-:to?";
    assert(W2::RouteMatches(embedded_flight_req, "GET", embedded_flight_optional_path));
    assert(W2::RouteParam(embedded_flight_req, "GET", embedded_flight_optional_path, "from") == "LAX");
    assert(W2::RouteParam(embedded_flight_req, "GET", embedded_flight_optional_path, "to") == "SFO");
    let embedded_flight_optional_empty_req, embedded_flight_optional_empty_status = http::parse("GET /flights/LAX- HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(embedded_flight_optional_empty_status == 200 && W2::RouteMatches(embedded_flight_optional_empty_req, "GET", embedded_flight_optional_path));
    assert(W2::RouteParam(embedded_flight_optional_empty_req, "GET", embedded_flight_optional_path, "from") == "LAX");
    assert(W2::RouteParam(embedded_flight_optional_empty_req, "GET", embedded_flight_optional_path, "to").len == 0);
    let embedded_flight_optional_int_path = "/flights/:from-:to<int>?";
    assert(W2::RouteMatches(embedded_flight_optional_empty_req, "GET", embedded_flight_optional_int_path));
    let embedded_flight_optional_bad_int_req, embedded_flight_optional_bad_int_status = http::parse("GET /flights/LAX-nope HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(embedded_flight_optional_bad_int_status == 200 && !W2::RouteMatches(embedded_flight_optional_bad_int_req, "GET", embedded_flight_optional_int_path));
    let plus_req, plus_status = http::parse("GET /download/archive/backup.tar HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(plus_status == 200 && W2::RouteMatches(plus_req, "GET", "/download/+"));
    assert(W2::RouteParam(plus_req, "GET", "/download/+", "+") == "archive/backup.tar");
    let plus_empty_req, plus_empty_status = http::parse("GET /download/ HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(plus_empty_status == 200 && !W2::RouteMatches(plus_empty_req, "GET", "/download/+"));
    let json_route_req, json_route_status = http::parse("GET /settings/{\"enabled\":true} HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(json_route_status == 200);
    let route_object_source = W2::RouteParam(json_route_req, "GET", "/settings/:value", "value");
    var route_object_tree = S::JsonTree { .. };
    assert(W2::RouteParamJsonObject(route_object_source, route_object_tree));
    let route_enabled, route_enabled_ok = S::JsonTreeAsBool(S::JsonTreeMember(S::JsonTreeRoot(route_object_tree), "enabled"));
    assert(route_enabled_ok && route_enabled);
    let json_array_route_req, json_array_route_status = http::parse("GET /tags/[\"blue\",\"green\"] HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(json_array_route_status == 200);
    let route_tags = W2::RouteParamJsonStrArr(json_array_route_req, "GET", "/tags/:values", "values");
    assert(A::StringListLen(route_tags) == 2 && A::StringListAt(route_tags, 0) == "blue" && A::StringListAt(route_tags, 1) == "green");
    assert(W2::RouteParamU64(req, "GET", "/users/:id", "missing") == 0);
    let invalid_req, invalid_status = http::parse("GET /users/not-a-number HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(invalid_status == 200);
    assert(W2::RouteParamU64(invalid_req, "GET", "/users/:id", "id") == 0);
    assert(W2::RouteParamInt(invalid_req, "GET", "/users/:id", "id") == 0);
    let typed_route_req, typed_route_status = http::parse("GET /users/12.9/yes HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(typed_route_status == 200);
    assert(W2::RouteParamInt(typed_route_req, "GET", "/users/:id/:active", "id") == 12);
    assert(W2::RouteParamBool(typed_route_req, "GET", "/users/:id/:active", "active"));
    let false_route_req, false_route_status = http::parse("GET /users/42/no HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(false_route_status == 200);
    assert(!W2::RouteParamBool(false_route_req, "GET", "/users/:id/:active", "active"));
    let agent = "W2Test/1";
    let session_prefix = W2::SessionUserAgentPrefix(agent);
    assert(session_prefix == str(S::HashPassword(agent), "|"));
    let session_candidate = W2::SessionTokenCandidate(agent);
    assert(session_candidate.len == session_prefix.len + 88);
    assert(S::StartsWith(session_candidate, session_prefix));
    assert(W2::SessionTokenMatchesUserAgent(session_candidate, agent));
    assert(!W2::SessionTokenMatchesUserAgent(session_candidate, "Other/1"));
    let session_token = str(session_prefix, "random-suffix");
    assert(W2::SessionTokenMatchesUserAgent(session_token, agent));
    assert(!W2::SessionTokenMatchesUserAgent(session_token, "Other/1"));
    assert(!W2::SessionTokenMatchesUserAgent("", agent));
    assert(!W2::RouteMatches(req, "POST", "/users/:id"));
    assert(W2::RouteParam(req, "POST", "/users/:id", "id").len == 0);
    assert(W2::RequestFirstPath(req) == "users");
    assert(!W2::RequestIsAjax(req));
    let ajax_req, ajax_status = http::parse("POST /submit HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(ajax_status == 200);
    assert(W2::RequestIsAjax(ajax_req));
    let head_req, head_status = http::parse("HEAD /submit HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(head_status == 200);
    assert(!W2::RequestIsAjax(head_req));
    let query_path_req, query_path_status = http::parse("GET /users?tab=active HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(query_path_status == 200);
    // FirstPath strips the query before selecting the first path segment.
    assert(W2::RequestFirstPath(query_path_req) == "users");
    assert(W2::RequestURL(query_path_req) == "/users?tab=active");
    let escaped_path_req, escaped_path_status = http::parse("GET /files/a%2Fb?x=a%2Bb HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(escaped_path_status == 200);
    assert(W2::RequestURL(escaped_path_req) == "/files/a%2Fb?x=a%2Bb");
    let typed_query_req, typed_query_status = http::parse("GET /items?count=2.5&ratio=1.25&invalid=wat HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(typed_query_status == 200);
    assert(W2::RequestQueryInt(typed_query_req, "count") == 2);
    assert(W2::RequestQueryFloat(typed_query_req, "ratio") == 1.25);
    assert(W2::RequestQueryInt(typed_query_req, "invalid") == 0);
    assert(W2::RequestQueryFloat(typed_query_req, "missing") == 0.0);

    let metadata_req, metadata_status = http::parse("GET /users?sessionToken=query+token&outputFormat=json&debug=TRUE HTTP/1.1\r\nHost: api.example.test\r\nUser-Agent: W2Test/1\r\nCookie: sid=cookie-token\r\nX-Api-Key: signed\r\n\r\n");
    assert(metadata_status == 200);
    assert(W2::RequestSessionToken(metadata_req, "", "sid") == "cookie-token");
    assert(W2::RequestSessionToken(metadata_req, "{\"sessionToken\":\"body-token\"}", "sid") == "cookie-token");
    assert(W2::RequestOutputFormat(metadata_req, "") == "json");
    assert(W2::RequestDebug(metadata_req, ""));
    assert(W2::RequestUserAgent(metadata_req) == "W2Test/1");
    let metadata_context_config = W2::RequestContextConfig {
        CookieName:            "sid",
        RemoteIP:              "192.0.2.5",
        HeaderName:            "X-Api-Key",
        Action:                "",
        Now:                   1700000000,
        TrustForwardedHeaders: false,
        TransportTLS:          true,
        RequiredHeaderRoute:   false,
        ForceDebug:            false,
    };
    var request_id_generator = W2::RequestIdGenerator { .. };
    W2::InitRequestIdGenerator(request_id_generator);
    var metadata_context = W2::RequestContext { .. };
    W2::BuildRequestContext(metadata_req, "", metadata_context_config, metadata_context);
    assert(metadata_context.RequestId.len == 24 && S::StartsWith(metadata_context.RequestId, "r-"));
    var generator_context = W2::RequestContext { .. };
    W2::BuildRequestContextWithGenerator(metadata_req, "", metadata_context_config, generator_context, request_id_generator);
    assert(S::StartsWith(generator_context.RequestId, "r-") && generator_context.RequestId.len < metadata_context.RequestId.len);
    assert(metadata_context.SessionToken == "cookie-token");
    assert(metadata_context.UserAgent == "W2Test/1");
    assert(metadata_context.IpAddress == "192.0.2.5");
    assert(metadata_context.OutputFormat == "json");
    assert(metadata_context.Action.len == 0 && metadata_context.Lat == 0.0 && metadata_context.Long == 0.0);
    assert(metadata_context.Now == 1700000000);
    assert(metadata_context.Debug && metadata_context.RawBody.len == 0);
    assert(metadata_context.Header == "signed");
    assert(metadata_context.Host == "https://api.example.test");
    assert(metadata_context.StartedAtNs > 0);
    assert(W2::RequestLatency(metadata_context) >= 0.0);
    let now_before = time_ns() / 1000000000;
    var default_context_config = W2::RequestContextConfig { .. };
    var default_context = W2::RequestContext { .. };
    W2::BuildRequestContext(metadata_req, "", default_context_config, default_context);
    let now_after = time_ns() / 1000000000;
    assert(default_context.Now >= now_before && default_context.Now <= now_after);
    var latency_context = W2::RequestContext { .. };
    latency_context.StartedAtNs = clock_ns() - 2000000000;
    let elapsed_seconds = W2::RequestLatency(latency_context);
    assert(elapsed_seconds >= 2.0 && elapsed_seconds < 3.0);
    let raw_req, raw_status = http::parse("POST /webhook HTTP/1.1\r\nHost: api.example.test\r\n\r\n");
    assert(raw_status == 200);
    let route_context_config = W2::RequestContextConfig {
        CookieName:            "sid",
        RemoteIP:              "192.0.2.6",
        HeaderName:            "",
        Action:                "/webhook",
        Now:                   1700000002,
        TrustForwardedHeaders: false,
        TransportTLS:          false,
        RequiredHeaderRoute:   true,
        ForceDebug:            false,
    };
    var route_context = W2::RequestContext { .. };
    route_context.Header = "stale";
    W2::BuildRequestContext(raw_req, "signed payload", route_context_config, route_context);
    assert(!route_context.Debug && route_context.RawBody == "signed payload");
    assert(route_context.Header.len == 0 && route_context.Now == 1700000002);
    assert(route_context.Action == "/webhook" && route_context.Lat == 0.0 && route_context.Long == 0.0);
    var force_debug_config = route_context_config;
    force_debug_config.RequiredHeaderRoute = false;
    force_debug_config.ForceDebug = true;
    var forced_context = W2::RequestContext { .. };
    W2::BuildRequestContext(raw_req, "debug payload", force_debug_config, forced_context);
    assert(forced_context.Debug && forced_context.RawBody == "debug payload");
    let api_key, has_api_key = W2::RequestHeader(metadata_req, "x-api-key");
    assert(has_api_key && api_key == "signed");
    var metadata_header_keys: u8[>..] = [];
    let metadata_headers = W2::RequestHeaders(metadata_req, metadata_header_keys);
    assert(M::GetStr(metadata_headers, "host") == "api.example.test");
    assert(M::GetStr(metadata_headers, "user-agent") == "W2Test/1");
    assert(M::GetStr(metadata_headers, "x-api-key") == "signed");
    let repeated_header_req, repeated_header_status = http::parse("GET / HTTP/1.1\r\nHost: example.test\r\nX-Repeat: first\r\nx-repeat: second\r\n\r\n");
    assert(repeated_header_status == 200);
    var repeated_header_keys: u8[>..] = [];
    let repeated_headers = W2::RequestHeaders(repeated_header_req, repeated_header_keys);
    assert(M::GetStr(repeated_headers, "x-repeat") == "second");
    assert(W2::RequestHost(metadata_req) == "api.example.test");
    assert(W2::RequestProto(metadata_req, false) == "http://");
    assert(W2::RequestProto(metadata_req, true) == "https://");
    assert(W2::RequestHostURL(metadata_req, false) == "http://api.example.test");
    let forwarded_req, forwarded_status = http::parse("GET / HTTP/1.1\r\nHost: api.example.test\r\nX-Forwarded-Proto: https\r\n\r\n");
    assert(forwarded_status == 200);
    assert(W2::RequestProto(forwarded_req, false) == "https://");
    let forwarded_chain_req, forwarded_chain_status = http::parse("GET / HTTP/1.1\r\nHost: api.example.test\r\nX-Forwarded-Host: edge.example.test, internal.example.test\r\nX-Forwarded-Proto: https, http\r\n\r\n");
    assert(forwarded_chain_status == 200);
    assert(W2::RequestHost(forwarded_chain_req) == "edge.example.test");
    assert(W2::RequestHostURL(forwarded_chain_req, false) == "https://edge.example.test");
    let forwarded_protocol_req, forwarded_protocol_status = http::parse("GET / HTTP/1.1\r\nHost: api.example.test\r\nX-Forwarded-Protocol: https, http\r\n\r\n");
    assert(forwarded_protocol_status == 200 && W2::RequestProto(forwarded_protocol_req, false) == "https://");
    let forwarded_ssl_req, forwarded_ssl_status = http::parse("GET / HTTP/1.1\r\nHost: api.example.test\r\nX-Forwarded-Ssl: on\r\n\r\n");
    assert(forwarded_ssl_status == 200 && W2::RequestProto(forwarded_ssl_req, false) == "https://");
    let url_scheme_req, url_scheme_status = http::parse("GET / HTTP/1.1\r\nHost: api.example.test\r\nX-Url-Scheme: wss\r\n\r\n");
    assert(url_scheme_status == 200 && W2::RequestProto(url_scheme_req, false) == "wss://");
    let uppercase_forwarded_req, uppercase_forwarded_status = http::parse("GET / HTTP/1.1\r\nHost: api.example.test\r\nX-Forwarded-Proto: HTTPS\r\n\r\n");
    assert(uppercase_forwarded_status == 200);
    assert(W2::RequestProto(uppercase_forwarded_req, false) == "HTTPS://");
    let id_req, id_req_status = http::parse("GET /users HTTP/1.1\r\nHost: api.example.test\r\nX-Request-ID: req-123\r\n\r\n");
    assert(id_req_status == 200 && W2::RequestId(id_req) == "req-123");
    let generated_id = W2::RequestId(metadata_req);
    assert(generated_id.len == 24 && S::StartsWith(generated_id, "r-"));
    let lexid_first = W2::NextLexidAt(request_id_generator, 1700000000);
    let lexid_second = W2::NextLexidAt(request_id_generator, 1700000000);
    let lexid_next_second = W2::NextLexidAt(request_id_generator, 1700000001);
    assert(lexid_first == str(S::EncodeCB63(1700000000, request_id_generator.MinTimeLength), "~", S::EncodeCB63(1, request_id_generator.MinCounterLength), "~0"));
    assert(lexid_second == str(S::EncodeCB63(1700000000, request_id_generator.MinTimeLength), "~", S::EncodeCB63(2, request_id_generator.MinCounterLength), "~0"));
    assert(lexid_next_second == str(S::EncodeCB63(1700000001, request_id_generator.MinTimeLength), "~", S::EncodeCB63(1, request_id_generator.MinCounterLength), "~0"));
    let generated_lexid_request = W2::RequestIdWithGenerator(metadata_req, request_id_generator);
    assert(S::StartsWith(generated_lexid_request, "r-") && generated_lexid_request.len < generated_id.len);
    assert(request_id_generator.Counter == 1);
    assert(W2::RequestIdWithGenerator(id_req, request_id_generator) == "req-123");
    assert(request_id_generator.Counter == 1);
    assert(W2::RequestClientIP(metadata_req, "192.0.2.5", false) == "192.0.2.5");
    assert(W2::RequestClientIP(metadata_req, "", false) == "0.0.0.0");
    let proxy_req, proxy_status = http::parse("GET / HTTP/1.1\r\nHost: api.example.test\r\nX-Forwarded-For: 203.0.113.11, 10.0.0.2\r\nX-Real-IP: 203.0.113.99\r\n\r\n");
    assert(proxy_status == 200);
    assert(W2::RequestClientIP(proxy_req, "127.0.0.1", true) == "203.0.113.11");
    assert(W2::RequestClientIP(proxy_req, "127.0.0.1", false) == "127.0.0.1");
    let real_ip_req, real_ip_status = http::parse("GET / HTTP/1.1\r\nHost: api.example.test\r\nX-Real-IP: 203.0.113.99\r\n\r\n");
    assert(real_ip_status == 200 && W2::RequestClientIP(real_ip_req, "127.0.0.1", true) == "203.0.113.99");
    let body_preview = W2::RequestRawBody("request body", true, false);
    assert(body_preview == "request body");
    let full_body = W2::RequestRawBody("request body", false, true);
    assert(full_body == "request body");
    var long_body: u8[>..] = [];
    for _ in 5000 { long_body.push('x'); }
    assert(W2::RequestRawBody(long_body, true, false).len == 1024);
    assert(W2::RequestRawBody(long_body, false, true).len == 5000);
    let query_req, query_status = http::parse("GET /users?sessionToken=query%20token HTTP/1.1\r\nHost: api.example.test\r\n\r\n");
    assert(query_status == 200);
    assert(W2::RequestSessionToken(query_req, "", "sid") == "query token");

    let body_req, body_status = http::parse("POST /users?sessionToken=query-token&outputFormat=json&debug=false&count=7&ratio=1.5&enabled=true&fallbackCount=9&fallback=query%20fallback&q=query%20value&lat=8.5&long=120.25 HTTP/1.1\r\nHost: api.example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(body_status == 200);
    let vendor_json_req, vendor_json_status = http::parse("POST /users HTTP/1.1\r\nHost: api.example.test\r\nContent-Type: application/problem+json; charset=utf-8\r\n\r\n");
    assert(vendor_json_status == 200);
    let vendor_json_body = " \r\n{\"count\":42}";
    var vendor_json_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(vendor_json_req, vendor_json_body, vendor_json_input));
    assert(vendor_json_input.json_body && vendor_json_input.json_valid);
    let vendor_count, vendor_count_ok = W2::RequestInputInt(vendor_json_req, vendor_json_input, "count");
    assert(vendor_count_ok && vendor_count == 42);
    let json_body = "{\"sessionToken\":\"body-token\",\"outputFormat\":\"html\",\"debug\":true,\"count\":42,\"ratio\":3.25,\"enabled\":false,\"lat\":-7.25,\"long\":107.5,\"userId\":\"18446744073709551615\",\"display-name\":\"JSON display\",\"tags\":[\"north\",\"south\"],\"counts\":[-2,0,7],\"ratios\":[1.25,-0.5],\"flags\":[true,false],\"metadata\":{\"region\":\"north\",\"quoted\":\"yes\"},\"members\":[{\"name\":\"Ada\",\"age\":37},{\"name\":\"Grace\",\"age\":33}],\"profile\":{\"display\":\"Ada\",\"age\":37,\"score\":1.25,\"active\":true,\"id\":\"18446744073709551615\",\"labels\":[\"nested\",\"json\"],\"counts\":[-1,4],\"scores\":[2.5,-0.25],\"scores32\":[2.5,-0.25],\"flags\":[false,true],\"settings\":{\"theme\":\"dark\",\"lang\":\"en\"},\"members\":[{\"name\":\"Ada\",\"age\":37},{\"name\":\"Grace\",\"age\":33}]}}";
    assert(W2::RequestSessionToken(body_req, json_body, "sid") == "body-token");
    assert(W2::RequestOutputFormat(body_req, json_body) == "html");
    assert(W2::RequestDebug(body_req, json_body));
    let json_count, json_count_ok = W2::RequestInputInt(body_req, json_body, "count");
    let json_ratio, json_ratio_ok = W2::RequestInputFloat(body_req, json_body, "ratio");
    let json_enabled, json_enabled_ok = W2::RequestInputBool(body_req, json_body, "enabled");
    let json_user_id, json_user_id_ok = W2::RequestInputUint(body_req, json_body, "userId");
    let query_fallback, query_fallback_ok = W2::RequestInputInt(body_req, json_body, "fallbackCount");
    let object_count, object_count_ok = W2::RequestInputInt(body_req, "{\"count\":{\"nested\":1}}", "count");
    let array_enabled, array_enabled_ok = W2::RequestInputBool(body_req, "{\"enabled\":[]}", "enabled");
    let object_ratio, object_ratio_ok = W2::RequestInputFloat(body_req, "{\"ratio\":{}}", "ratio");
    let negative_uint, negative_uint_ok = W2::RequestInputUint(body_req, "{\"count\":-1}", "count");
    assert(!object_count_ok && !array_enabled_ok && !object_ratio_ok && !negative_uint_ok);
    let malformed_string = W2::RequestInputString(body_req, "{\"q\":42}", "q");
    assert(malformed_string == "");
    let _, malformed_string_ok = W2::RequestInputStringChecked(body_req, "{\"q\":42}", "q");
    let missing_string = W2::RequestInputString(body_req, "{}", "q");
    let null_string = W2::RequestInputString(body_req, "{\"q\":null}", "q");
    assert(!malformed_string_ok && missing_string == "query value" && null_string == "query value");
    var invalid_json_input = W2::ParsedRequestInput { .. };
    assert(!W2::ParseRequestInput(body_req, "{", invalid_json_input));
    let _, invalid_json_count_ok = W2::RequestInputInt(body_req, invalid_json_input, "count");
    let _, invalid_json_uint_ok = W2::RequestInputUint(body_req, invalid_json_input, "count");
    let _, invalid_json_float_ok = W2::RequestInputFloat(body_req, invalid_json_input, "ratio");
    let _, invalid_json_bool_ok = W2::RequestInputBool(body_req, invalid_json_input, "enabled");
    let _, invalid_json_string_ok = W2::RequestInputStringChecked(body_req, invalid_json_input, "q");
    assert(!invalid_json_count_ok && !invalid_json_uint_ok && !invalid_json_float_ok &&
        !invalid_json_bool_ok && !invalid_json_string_ok);
    var parsed_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, json_body, parsed_input));
    let parsed_count, parsed_count_ok = W2::RequestInputInt(body_req, parsed_input, "count");
    let parsed_ratio, parsed_ratio_ok = W2::RequestInputFloat(body_req, parsed_input, "ratio");
    let parsed_enabled, parsed_enabled_ok = W2::RequestInputBool(body_req, parsed_input, "enabled");
    let parsed_user_id, parsed_user_id_ok = W2::RequestInputUint(body_req, parsed_input, "userId");
    let parsed_fallback, parsed_fallback_ok = W2::RequestInputInt(body_req, parsed_input, "fallbackCount");
    assert(json_count_ok && json_count == 42);
    assert(json_ratio_ok && json_ratio == 3.25);
    assert(json_enabled_ok && !json_enabled);
    assert(json_user_id_ok && json_user_id == 18446744073709551615);
    assert(query_fallback_ok && query_fallback == 9);
    assert(parsed_count_ok && parsed_count == json_count);
    assert(parsed_ratio_ok && parsed_ratio == json_ratio);
    assert(parsed_enabled_ok && parsed_enabled == json_enabled);
    assert(parsed_user_id_ok && parsed_user_id == json_user_id);
    assert(parsed_fallback_ok && parsed_fallback == query_fallback);
    assert(W2::RequestSessionToken(body_req, parsed_input, "sid") == "body-token");
    assert(W2::RequestOutputFormat(body_req, parsed_input) == "html");
    assert(W2::RequestDebug(body_req, parsed_input));
    let body_context_config = W2::RequestContextConfig {
        CookieName:            "sid",
        RemoteIP:              "127.0.0.1",
        HeaderName:            "",
        Action:                "Auth.Login_Url",
        Now:                   1700000001,
        TrustForwardedHeaders: false,
        TransportTLS:          false,
        RequiredHeaderRoute:   false,
        ForceDebug:            false,
    };
    var body_context = W2::RequestContext { .. };
    W2::BuildRequestContext(body_req, json_body, body_context_config, body_context);
    assert(body_context.SessionToken == "body-token");
    assert(body_context.OutputFormat == "html" && body_context.Debug);
    assert(body_context.RawBody == json_body);
    assert(body_context.IpAddress == "127.0.0.1");
    assert(body_context.Host == "http://api.example.test");
    assert(body_context.Action == "Auth.Login_Url");
    assert(body_context.Lat == -7.25 && body_context.Long == 107.5);
    assert(body_context.Now == 1700000001);
    let count_field = W2::StructField { Name: "Count", Type: "int64", Tags: "json:\"count\" form:\"count\" query:\"count\"", .. };
    let count_from_field, count_from_field_ok = W2::RequestFieldInt(body_req, parsed_input, count_field);
    let folded_json_count, folded_json_count_ok = W2::RequestInputInt(body_req, "{\"Count\":43}", "count");
    assert(folded_json_count_ok && folded_json_count == 43);
    let duplicate_json_count, duplicate_json_count_ok = W2::RequestInputInt(body_req, "{\"count\":43,\"COUNT\":44}", "count");
    assert(duplicate_json_count_ok && duplicate_json_count == 44);
    let duplicate_null_json_count, duplicate_null_json_count_ok = W2::RequestInputInt(body_req, "{\"count\":43,\"COUNT\":null}", "count");
    assert(duplicate_null_json_count_ok && duplicate_null_json_count == 43);
    var folded_field_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"COUNT\":45}", folded_field_input));
    let folded_field_count, folded_field_count_ok = W2::RequestFieldInt(body_req, folded_field_input, count_field);
    assert(folded_field_count_ok && folded_field_count == 45);
    let enabled_field = W2::StructField { Name: "Enabled", Type: "bool", Tags: "json:\"enabled\" query:\"enabled\"", .. };
    var duplicate_null_bool_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"enabled\":false,\"ENABLED\":null}", duplicate_null_bool_input));
    let duplicate_null_bool, duplicate_null_bool_ok = W2::RequestFieldBool(body_req, duplicate_null_bool_input, enabled_field);
    assert(duplicate_null_bool_ok && !duplicate_null_bool);
    let small_int_field = W2::StructField { Name: "Small", Type: "int8", Tags: "json:\"small\" query:\"small\"", .. };
    var narrow_int_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"small\":127}", narrow_int_input));
    let max_small_int, max_small_int_ok = W2::RequestFieldInt(body_req, narrow_int_input, small_int_field);
    assert(max_small_int_ok && max_small_int == 127);
    var overflow_narrow_int_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"small\":128}", overflow_narrow_int_input));
    let _, overflow_small_int_ok = W2::RequestFieldInt(body_req, overflow_narrow_int_input, small_int_field);
    assert(!overflow_small_int_ok);
    var narrow_int_array_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"small\":[127,128]}", narrow_int_array_input));
    var narrow_int_values: i64[>..] = [];
    let narrow_int_array_ok = W2::RequestFieldIntArrayInput(body_req, narrow_int_array_input, small_int_field, narrow_int_values);
    assert(!narrow_int_array_ok && narrow_int_values.len == 0);
    let narrow_query_req, narrow_query_status = http::parse("GET /?small=128 HTTP/1.1\r\nHost: api.example.test\r\n\r\n");
    assert(narrow_query_status == 200);
    var overflow_query_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(narrow_query_req, "{}", overflow_query_input));
    let _, overflow_small_query_ok = W2::RequestFieldInt(narrow_query_req, overflow_query_input, small_int_field);
    assert(!overflow_small_query_ok);
    var overflow_query_array_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(narrow_query_req, "{}", overflow_query_array_input));
    var overflow_query_values: i64[>..] = [];
    let overflow_query_array_ok = W2::RequestFieldIntArrayInput(narrow_query_req, overflow_query_array_input, small_int_field, overflow_query_values);
    assert(!overflow_query_array_ok && overflow_query_values.len == 0);
    let small_uint_field = W2::StructField { Name: "Small", Type: "uint8", Tags: "json:\"small\" query:\"small\"", .. };
    var narrow_uint_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"small\":255}", narrow_uint_input));
    let max_small_uint, max_small_uint_ok = W2::RequestFieldUint(body_req, narrow_uint_input, small_uint_field);
    assert(max_small_uint_ok && max_small_uint == 255);
    var overflow_narrow_uint_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"small\":256}", overflow_narrow_uint_input));
    let _, overflow_small_uint_ok = W2::RequestFieldUint(body_req, overflow_narrow_uint_input, small_uint_field);
    assert(!overflow_small_uint_ok);
    let narrow_uint_query_req, narrow_uint_query_status = http::parse("GET /?small=256 HTTP/1.1\r\nHost: api.example.test\r\n\r\n");
    assert(narrow_uint_query_status == 200);
    var overflow_uint_query_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(narrow_uint_query_req, "{}", overflow_uint_query_input));
    let _, overflow_small_uint_query_ok = W2::RequestFieldUint(narrow_uint_query_req, overflow_uint_query_input, small_uint_field);
    assert(!overflow_small_uint_query_ok);
    let count_string_field = W2::StructField { Name: "Count", Type: "int64", Tags: "json:\"count,string\"", .. };
    let _, count_string_tag_number_ok = W2::RequestFieldInt(body_req, parsed_input, count_string_field);
    let ratio_string_field = W2::StructField { Name: "Ratio", Type: "float64", Tags: "json:\"ratio,string\"", .. };
    let _, ratio_string_tag_number_ok = W2::RequestFieldFloat(body_req, parsed_input, ratio_string_field);
    let enabled_string_field = W2::StructField { Name: "Enabled", Type: "bool", Tags: "json:\"enabled,string\"", .. };
    let _, enabled_string_tag_bool_ok = W2::RequestFieldBool(body_req, parsed_input, enabled_string_field);
    let user_id_field = W2::StructField { Name: "UserId", Type: "uint64", Tags: "json:\"userId,string\" form:\"userId\" query:\"userId\"", .. };
    let user_id_from_field, user_id_from_field_ok = W2::RequestFieldUint(body_req, parsed_input, user_id_field);
    let user_id_without_string_field = W2::StructField { Name: "UserId", Type: "uint64", Tags: "json:\"userId\"", .. };
    let _, user_id_string_without_tag_ok = W2::RequestFieldUint(body_req, parsed_input, user_id_without_string_field);
    let display_field = W2::StructField { Name: "DisplayName", Type: "string", Tags: "json:\"display-name\" form:\"displayName\" query:\"q\"", .. };
    let display_from_field = W2::RequestFieldString(body_req, parsed_input, display_field);
    let checked_display, checked_display_ok = W2::RequestFieldStringChecked(body_req, parsed_input, display_field);
    assert(checked_display_ok && checked_display == display_from_field);
    assert(W2::RequestFieldPresent(body_req, parsed_input, display_field));
    let query_field = W2::StructField { Name: "Missing", Type: "string", Tags: "json:\"missing\" query:\"fallback\"", .. };
    let query_from_field = W2::RequestFieldString(body_req, parsed_input, query_field);
    let checked_query, checked_query_ok = W2::RequestFieldStringChecked(body_req, parsed_input, query_field);
    assert(checked_query_ok && checked_query == "query fallback");
    assert(W2::RequestFieldPresent(body_req, parsed_input, query_field));
    let absent_field = W2::StructField { Name: "Absent", Type: "string", Tags: "json:\"absent\"", .. };
    let absent_value, absent_ok = W2::RequestFieldStringChecked(body_req, parsed_input, absent_field);
    assert(absent_ok && absent_value.len == 0 && !W2::RequestFieldPresent(body_req, parsed_input, absent_field));
    let wrong_string_field = W2::StructField { Name: "Count", Type: "string", Tags: "json:\"count\" query:\"q\"", .. };
    let wrong_string_value, wrong_string_ok = W2::RequestFieldStringChecked(body_req, parsed_input, wrong_string_field);
    assert(!wrong_string_ok && wrong_string_value.len == 0 && W2::RequestFieldPresent(body_req, parsed_input, wrong_string_field));
    let query_tag_field = W2::StructField { Name: "FallbackLabel", Type: "string", Tags: "json:\"unused\" query:\"q\"", .. };
    let query_tag_value = W2::RequestFieldString(body_req, parsed_input, query_tag_field);
    let tags_field = W2::StructField { Name: "Tags", Type: "string", Tags: "json:\"tags\"", IsArray: true, .. };
    let counts_field = W2::StructField { Name: "Counts", Type: "int64", Tags: "json:\"counts\"", IsArray: true, .. };
    let ratios_field = W2::StructField { Name: "Ratios", Type: "float64", Tags: "json:\"ratios\"", IsArray: true, .. };
    let flags_field = W2::StructField { Name: "Flags", Type: "bool", Tags: "json:\"flags\"", IsArray: true, .. };
    let metadata_field = W2::StructField { Name: "Metadata", Type: "string", MapKeyType: "string", Tags: "json:\"metadata\"", IsMap: true, .. };
    let profile_field = W2::StructField { Name: "Profile", Type: "profile", Tags: "json:\"profile\"", .. };
    var tags:   const u8[:][>..] = [];
    var counts: i64[>..]         = [];
    var ratios: f64[>..]         = [];
    var flags:  bool[>..]        = [];
    var metadata = dictionary<const u8[:], const u8[:]> {};
    let null_arrays_body = "{\"tags\":null,\"counts\":null,\"ratios\":null,\"flags\":null,\"members\":null}";
    var null_arrays_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, null_arrays_body, null_arrays_input));
    var null_tags:   const u8[:][>..] = ["stale"];
    var null_counts: i64[>..]         = [99];
    var null_ratios: f64[>..]         = [99.0];
    var null_flags:  bool[>..]        = [true];
    assert(W2::RequestFieldStringArray(null_arrays_input, tags_field, null_tags));
    assert(W2::RequestFieldIntArray(null_arrays_input, counts_field, null_counts));
    assert(W2::RequestFieldFloatArray(null_arrays_input, ratios_field, null_ratios));
    assert(W2::RequestFieldBoolArray(null_arrays_input, flags_field, null_flags));
    assert(null_tags.len == 0 && null_counts.len == 0 && null_ratios.len == 0 && null_flags.len == 0);
    var null_array_elements_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"tags\":[null],\"counts\":[null],\"ratios\":[null],\"flags\":[null]}", null_array_elements_input));
    var null_element_tags:   const u8[:][>..] = [];
    var null_element_counts: i64[>..]         = [];
    var null_element_ratios: f64[>..]         = [];
    var null_element_flags:  bool[>..]        = [];
    assert(W2::RequestFieldStringArray(null_array_elements_input, tags_field, null_element_tags));
    assert(W2::RequestFieldIntArray(null_array_elements_input, counts_field, null_element_counts));
    assert(W2::RequestFieldFloatArray(null_array_elements_input, ratios_field, null_element_ratios));
    assert(W2::RequestFieldBoolArray(null_array_elements_input, flags_field, null_element_flags));
    assert(null_element_tags.len == 1 && null_element_tags[0].len == 0);
    assert(null_element_counts.len == 1 && null_element_counts[0] == 0);
    assert(null_element_ratios.len == 1 && null_element_ratios[0] == 0.0);
    assert(null_element_flags.len == 1 && !null_element_flags[0]);
    var null_element_input_list = A::NewStringList();
    let null_element_string_input_ok = W2::RequestFieldStringArrayInput(body_req, null_array_elements_input, tags_field, null_element_input_list);
    assert(null_element_string_input_ok && A::StringListLen(null_element_input_list) == 1 && A::StringListAt(null_element_input_list, 0).len == 0);
    let tags_query_field = W2::StructField { Name: "Tags", Type: "string", Tags: "json:\"tags\" query:\"tags\"", IsArray: true, .. };
    let top_members_field = W2::StructField { Name: "Members", Type: "Member", Tags: "json:\"members\"", IsArray: true, .. };
    var null_top_member_visits = 0;
    let null_top_members_ok = W2::RequestFieldEachModel(null_arrays_input, top_members_field) { item => null_top_member_visits++; };
    let null_top_objects_ok = W2::RequestFieldEachObject(null_arrays_input, top_members_field) { item => null_top_member_visits++; };
    assert(null_top_members_ok && null_top_objects_ok && null_top_member_visits == 0);
    let null_tags_query_req, null_tags_query_status = http::parse("GET /?tags=from-query HTTP/1.1\r\nHost: api.example.test\r\n\r\n");
    assert(null_tags_query_status == 200);
    var null_tags_input_reader = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(null_tags_query_req, "{\"tags\":null}", null_tags_input_reader));
    var null_tag_list = A::NewStringList();
    A::StringListPush(null_tag_list, "stale");
    let null_tags_input_ok = W2::RequestFieldStringArrayInput(null_tags_query_req, null_tags_input_reader, tags_query_field, null_tag_list);
    assert(null_tags_input_ok && A::StringListLen(null_tag_list) == 0);
    assert(W2::RequestFieldStringArray(parsed_input, tags_field, tags));
    assert(W2::RequestFieldIntArray(parsed_input, counts_field, counts));
    assert(W2::RequestFieldFloatArray(parsed_input, ratios_field, ratios));
    assert(W2::RequestFieldBoolArray(parsed_input, flags_field, flags));
    assert(W2::RequestFieldStringMap(parsed_input, metadata_field, metadata));
    assert(tags.len == 2 && tags[0] == "north" && tags[1] == "south");
    assert(counts.len == 3 && counts[0] == -2 && counts[1] == 0 && counts[2] == 7);
    assert(ratios.len == 2 && ratios[0] == 1.25 && ratios[1] == -0.5);
    assert(flags.len == 2 && flags[0] && !flags[1]);
    assert(M::GetStr(metadata, "region") == "north" && M::GetStr(metadata, "quoted") == "yes");

    let ratios32_field = W2::StructField { Name: "Ratios32", Type: "float32", Tags: "json:\"ratios32\" query:\"ratios32\" form:\"ratios32\"", IsArray: true, .. };
    var ratios32_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"ratios32\":[1.25,-0.5,null]}", ratios32_input));
    var ratios32: f32[>..] = [];
    assert(W2::RequestFieldFloat32Array(ratios32_input, ratios32_field, ratios32));
    assert(ratios32.len == 3 && ratios32[0] == 1.25 && ratios32[1] == -0.5 && ratios32[2] == 0.0);
    var ratios32_bound: f32[>..] = [];
    assert(W2::RequestFieldFloat32ArrayInput(body_req, ratios32_input, ratios32_field, ratios32_bound));
    assert(ratios32_bound.len == 3 && ratios32_bound[0] == 1.25 && ratios32_bound[1] == -0.5 && ratios32_bound[2] == 0.0);
    var max_float32_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"ratios32\":[3.4028234663852886e38]}", max_float32_input));
    var max_float32_values: f32[>..] = [];
    assert(W2::RequestFieldFloat32Array(max_float32_input, ratios32_field, max_float32_values));
    assert(max_float32_values.len == 1 && (max_float32_values[0] as! f64) == 3.4028234663852886e38);
    var overflow_float32_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"ratios32\":[3.4028235e38]}", overflow_float32_input));
    var overflow_float32_values: f32[>..] = [1.0];
    assert(!W2::RequestFieldFloat32Array(overflow_float32_input, ratios32_field, overflow_float32_values));
    assert(overflow_float32_values.len == 0);
    let ratio32_field = W2::StructField { Name: "Ratio", Type: "float32", Tags: "json:\"ratio\" query:\"ratio\" form:\"ratio\"", .. };
    var rounded_ratio32_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"ratio\":16777217}", rounded_ratio32_input));
    let rounded_ratio32, rounded_ratio32_ok = W2::RequestFieldFloat32(body_req, rounded_ratio32_input, ratio32_field);
    assert(rounded_ratio32_ok && rounded_ratio32 == 16777216.0);
    var overflow_ratio32_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"ratio\":3.4028235e38}", overflow_ratio32_input));
    let _, overflow_ratio32_ok = W2::RequestFieldFloat32(body_req, overflow_ratio32_input, ratio32_field);
    assert(!overflow_ratio32_ok);
    let float32_query_req, float32_query_status = http::parse("GET /?ratios32=1.25&ratios32=-0.5 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(float32_query_status == 200);
    var float32_query_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(float32_query_req, "", float32_query_input));
    var float32_query_values: f32[>..] = [];
    assert(W2::RequestFieldFloat32ArrayInput(float32_query_req, float32_query_input, ratios32_field, float32_query_values));
    assert(float32_query_values.len == 2 && float32_query_values[0] == 1.25 && float32_query_values[1] == -0.5);
    var invalid_ratios32_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"ratios32\":[1.25,1e100]}", invalid_ratios32_input));
    ratios32 = [9.0];
    assert(!W2::RequestFieldFloat32Array(invalid_ratios32_input, ratios32_field, ratios32));
    assert(ratios32.len == 0);

    let typed_maps_body = "{\"signed\":{\"negative\":-4,\"zero\":0,\"null\":null},\"floats\":{\"fraction\":1.25,\"integer\":2},\"booleans\":{\"yes\":true,\"no\":false,\"null\":null},\"strings\":{\"null\":null,\"present\":\"ok\"},\"profile\":{\"signed\":{\"nested\":9},\"floats\":{\"nested\":3.5},\"booleans\":{\"nested\":false}}}";
    var typed_maps_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, typed_maps_body, typed_maps_input));
    let signed_map_field = W2::StructField { Name: "Signed", Type: "int8", MapKeyType: "string", Tags: "json:\"signed\"", IsMap: true, .. };
    let float_map_field = W2::StructField { Name: "Floats", Type: "float64", MapKeyType: "string", Tags: "json:\"floats\"", IsMap: true, .. };
    let bool_map_field = W2::StructField { Name: "Booleans", Type: "bool", MapKeyType: "string", Tags: "json:\"booleans\"", IsMap: true, .. };
    var signed_values = dictionary<const u8[:], i64> {};
    var float_values = dictionary<const u8[:], f64> {};
    var bool_values = dictionary<const u8[:], bool> {};
    assert(W2::RequestFieldIntMap(typed_maps_input, signed_map_field, signed_values));
    assert(W2::RequestFieldFloatMap(typed_maps_input, float_map_field, float_values));
    assert(W2::RequestFieldBoolMap(typed_maps_input, bool_map_field, bool_values));
    assert(M::GetOr(signed_values, "negative", 0) == -4 && M::GetOr(signed_values, "zero", 1) == 0 && M::GetOr(signed_values, "null", 1) == 0);
    assert(M::GetOr(float_values, "fraction", 0.0) == 1.25 && M::GetOr(float_values, "integer", 0.0) == 2.0);
    assert(M::GetOr(bool_values, "yes", false) && !M::GetOr(bool_values, "no", true) && !M::GetOr(bool_values, "null", true));
    let string_map_field = W2::StructField { Name: "Strings", Type: "string", MapKeyType: "string", Tags: "json:\"strings\"", IsMap: true, .. };
    var string_values = dictionary<const u8[:], const u8[:]> {};
    assert(W2::RequestFieldStringMap(typed_maps_input, string_map_field, string_values));
    assert(M::GetStr(string_values, "null").len == 0 && M::GetStr(string_values, "present") == "ok");
    let typed_profile_node = W2::RequestFieldJsonNode(typed_maps_input, profile_field);
    let nested_signed_field = W2::StructField { Name: "Signed", Type: "int64", Tags: "json:\"signed\"", IsMap: true, .. };
    let nested_floats_field = W2::StructField { Name: "Floats", Type: "float64", Tags: "json:\"floats\"", IsMap: true, .. };
    let nested_booleans_field = W2::StructField { Name: "Booleans", Type: "bool", Tags: "json:\"booleans\"", IsMap: true, .. };
    var nested_signed_values = dictionary<const u8[:], i64> {};
    var nested_float_values = dictionary<const u8[:], f64> {};
    var nested_bool_values = dictionary<const u8[:], bool> {};
    assert(W2::RequestModelIntMap(typed_profile_node, nested_signed_field, nested_signed_values));
    assert(W2::RequestModelFloatMap(typed_profile_node, nested_floats_field, nested_float_values));
    assert(W2::RequestModelBoolMap(typed_profile_node, nested_booleans_field, nested_bool_values));
    assert(M::GetOr(nested_signed_values, "nested", 0) == 9);
    assert(M::GetOr(nested_float_values, "nested", 0.0) == 3.5);
    assert(!M::GetOr(nested_bool_values, "nested", true));

    let invalid_typed_maps_body = "{\"signed\":{\"good\":1,\"bad\":\"2\"}}";
    var invalid_typed_maps_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, invalid_typed_maps_body, invalid_typed_maps_input));
    M::Set(signed_values, "stale", 10);
    assert(!W2::RequestFieldIntMap(invalid_typed_maps_input, signed_map_field, signed_values));
    assert(!M::Has(signed_values, "stale") && !M::Has(signed_values, "good"));

    let out_of_range_body = "{\"signed\":{\"overflow\":128}}";
    var out_of_range_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, out_of_range_body, out_of_range_input));
    assert(!W2::RequestFieldIntMap(out_of_range_input, signed_map_field, signed_values));
    assert(!M::Has(signed_values, "overflow"));

    let null_map_body = "{\"signed\":null}";
    var null_map_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, null_map_body, null_map_input));
    M::Set(signed_values, "stale", 10);
    assert(W2::RequestFieldIntMap(null_map_input, signed_map_field, signed_values));
    assert(!M::Has(signed_values, "stale"));
    let profile_node = W2::RequestFieldJsonNode(parsed_input, profile_field);
    let nested_display_field = W2::StructField { Name: "Display", Type: "string", Tags: "json:\"display\"", .. };
    let nested_age_field = W2::StructField { Name: "Age", Type: "int64", Tags: "json:\"age\"", .. };
    let narrow_nested_age_field = W2::StructField { Name: "Age", Type: "int8", Tags: "json:\"age\"", .. };
    let nested_score_field = W2::StructField { Name: "Score", Type: "float64", Tags: "json:\"score\"", .. };
    let nested_active_field = W2::StructField { Name: "Active", Type: "bool", Tags: "json:\"active\"", .. };
    let nested_id_field = W2::StructField { Name: "Id", Type: "uint64", Tags: "json:\"id,string\"", .. };
    let nested_id_without_string_field = W2::StructField { Name: "Id", Type: "uint64", Tags: "json:\"id\"", .. };
    let nested_age_string_field = W2::StructField { Name: "Age", Type: "int64", Tags: "json:\"age,string\"", .. };
    let nested_score_string_field = W2::StructField { Name: "Score", Type: "float64", Tags: "json:\"score,string\"", .. };
    let nested_active_string_field = W2::StructField { Name: "Active", Type: "bool", Tags: "json:\"active,string\"", .. };
    let nested_labels_field = W2::StructField { Name: "Labels", Type: "string", Tags: "json:\"labels\"", IsArray: true, .. };
    let nested_counts_field = W2::StructField { Name: "Counts", Type: "int64", Tags: "json:\"counts\"", IsArray: true, .. };
    let nested_scores_field = W2::StructField { Name: "Scores", Type: "float64", Tags: "json:\"scores\"", IsArray: true, .. };
    let nested_scores32_field = W2::StructField { Name: "Scores32", Type: "float32", Tags: "json:\"scores32\"", IsArray: true, .. };
    let nested_flags_field = W2::StructField { Name: "Flags", Type: "bool", Tags: "json:\"flags\"", IsArray: true, .. };
    let nested_settings_field = W2::StructField { Name: "Settings", Type: "string", MapKeyType: "string", Tags: "json:\"settings\"", IsMap: true, .. };
    let members_field = W2::StructField { Name: "Members", Type: "Member", Tags: "json:\"members\"", IsArray: true, .. };
    var folded_nested_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"profile\":{\"Age\":48}}", folded_nested_input));
    let folded_nested_profile = W2::RequestFieldJsonNode(folded_nested_input, profile_field);
    let folded_nested_age, folded_nested_age_ok = W2::RequestModelInt(folded_nested_profile, nested_age_field);
    assert(folded_nested_age_ok && folded_nested_age == 48);
    var duplicate_null_nested_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, "{\"profile\":{\"age\":48,\"AGE\":null}}", duplicate_null_nested_input));
    let duplicate_null_nested_profile = W2::RequestFieldJsonNode(duplicate_null_nested_input, profile_field);
    let duplicate_null_nested_age, duplicate_null_nested_age_ok = W2::RequestModelInt(duplicate_null_nested_profile, nested_age_field);
    assert(duplicate_null_nested_age_ok && duplicate_null_nested_age == 48);
    let null_nested_body = "{\"profile\":{\"display\":null,\"age\":null,\"score\":null,\"active\":null,\"id\":null,\"labels\":null,\"counts\":null,\"scores\":null,\"scores32\":null,\"flags\":null,\"settings\":null,\"members\":null}}";
    var null_nested_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, null_nested_body, null_nested_input));
    let null_nested_profile = W2::RequestFieldJsonNode(null_nested_input, profile_field);
    let null_display, null_display_ok = W2::RequestModelString(null_nested_profile, nested_display_field);
    let null_display_view, null_display_view_ok = W2::RequestModelStringView(null_nested_profile, nested_display_field);
    let null_age, null_age_ok = W2::RequestModelInt(null_nested_profile, nested_age_field);
    let null_score, null_score_ok = W2::RequestModelFloat(null_nested_profile, nested_score_field);
    let null_active, null_active_ok = W2::RequestModelBool(null_nested_profile, nested_active_field);
    let null_id, null_id_ok = W2::RequestModelUint(null_nested_profile, nested_id_field);
    let null_string_age, null_string_age_ok = W2::RequestModelInt(null_nested_profile, nested_age_string_field);
    let null_string_score, null_string_score_ok = W2::RequestModelFloat(null_nested_profile, nested_score_string_field);
    let null_string_active, null_string_active_ok = W2::RequestModelBool(null_nested_profile, nested_active_string_field);
    var null_nested_labels:   const u8[:][>..] = [];
    var null_nested_counts:   i64[>..]         = [];
    var null_nested_scores:   f64[>..]         = [];
    var null_nested_scores32: f32[>..]         = [8.0];
    var null_nested_flags:    bool[>..]        = [];
    var null_nested_settings = dictionary<const u8[:], const u8[:]> {};
    M::Set(null_nested_settings, "stale", "value");
    let null_labels_ok = W2::RequestModelStringArray(null_nested_profile, nested_labels_field, null_nested_labels);
    let null_counts_ok = W2::RequestModelIntArray(null_nested_profile, nested_counts_field, null_nested_counts);
    let null_scores_ok = W2::RequestModelFloatArray(null_nested_profile, nested_scores_field, null_nested_scores);
    let null_scores32_ok = W2::RequestModelFloat32Array(null_nested_profile, nested_scores32_field, null_nested_scores32);
    let null_flags_ok = W2::RequestModelBoolArray(null_nested_profile, nested_flags_field, null_nested_flags);
    let null_settings_ok = W2::RequestModelStringMap(null_nested_profile, nested_settings_field, null_nested_settings);
    var null_nested_member_visits = 0;
    let null_nested_models_ok = W2::RequestModelEachModel(null_nested_profile, members_field) { item => null_nested_member_visits++; };
    let null_nested_objects_ok = W2::RequestModelEachObject(null_nested_profile, members_field) { item => null_nested_member_visits++; };
    assert(null_display_ok && null_display.len == 0 && null_age_ok && null_age == 0);
    assert(null_display_view_ok && null_display_view.len == 0);
    assert(null_score_ok && null_score == 0.0 && null_active_ok && !null_active && null_id_ok && null_id == 0);
    assert(null_string_age_ok && null_string_age == 0 && null_string_score_ok && null_string_score == 0.0 && null_string_active_ok && !null_string_active);
    assert(null_labels_ok && null_nested_labels.len == 0 && null_counts_ok && null_nested_counts.len == 0);
    assert(null_scores_ok && null_nested_scores.len == 0 && null_scores32_ok && null_nested_scores32.len == 0 && null_flags_ok && null_nested_flags.len == 0 && null_settings_ok && !M::Has(null_nested_settings, "stale"));
    assert(null_nested_models_ok && null_nested_objects_ok && null_nested_member_visits == 0);
    let null_nested_elements_body = "{\"profile\":{\"labels\":[null],\"counts\":[null],\"scores\":[null],\"flags\":[null]}}";
    var null_nested_elements_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, null_nested_elements_body, null_nested_elements_input));
    let null_nested_elements_profile = W2::RequestFieldJsonNode(null_nested_elements_input, profile_field);
    var nested_null_labels: const u8[:][>..] = [];
    var nested_null_counts: i64[>..]         = [];
    var nested_null_scores: f64[>..]         = [];
    var nested_null_flags:  bool[>..]        = [];
    assert(W2::RequestModelStringArray(null_nested_elements_profile, nested_labels_field, nested_null_labels));
    assert(W2::RequestModelIntArray(null_nested_elements_profile, nested_counts_field, nested_null_counts));
    assert(W2::RequestModelFloatArray(null_nested_elements_profile, nested_scores_field, nested_null_scores));
    assert(W2::RequestModelBoolArray(null_nested_elements_profile, nested_flags_field, nested_null_flags));
    assert(nested_null_labels.len == 1 && nested_null_labels[0].len == 0);
    assert(nested_null_counts.len == 1 && nested_null_counts[0] == 0);
    assert(nested_null_scores.len == 1 && nested_null_scores[0] == 0.0);
    assert(nested_null_flags.len == 1 && !nested_null_flags[0]);
    let nested_display, nested_display_ok = W2::RequestModelString(profile_node, nested_display_field);
    let nested_age, nested_age_ok = W2::RequestModelInt(profile_node, nested_age_field);
    let narrow_nested_body = "{\"profile\":{\"age\":128,\"counts\":[127,128]}}";
    var narrow_nested_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, narrow_nested_body, narrow_nested_input));
    let narrow_profile_node = W2::RequestFieldJsonNode(narrow_nested_input, profile_field);
    let _, narrow_nested_age_ok = W2::RequestModelInt(narrow_profile_node, narrow_nested_age_field);
    var narrow_nested_counts: i64[>..] = [];
    let narrow_nested_counts_field = W2::StructField { Name: "Counts", Type: "int8", Tags: "json:\"counts\"", IsArray: true, .. };
    let narrow_nested_counts_ok = W2::RequestModelIntArray(narrow_profile_node, narrow_nested_counts_field, narrow_nested_counts);
    let nested_score, nested_score_ok = W2::RequestModelFloat(profile_node, nested_score_field);
    let nested_score32_field = W2::StructField { Name: "Score", Type: "float32", Tags: "json:\"score\"", .. };
    let nested_score32, nested_score32_ok = W2::RequestModelFloat32(profile_node, nested_score32_field);
    let nested_active, nested_active_ok = W2::RequestModelBool(profile_node, nested_active_field);
    let nested_id, nested_id_ok = W2::RequestModelUint(profile_node, nested_id_field);
    let _, nested_id_string_without_tag_ok = W2::RequestModelUint(profile_node, nested_id_without_string_field);
    let _, nested_age_string_tag_number_ok = W2::RequestModelInt(profile_node, nested_age_string_field);
    let _, nested_score_string_tag_number_ok = W2::RequestModelFloat(profile_node, nested_score_string_field);
    let _, nested_active_string_tag_bool_ok = W2::RequestModelBool(profile_node, nested_active_string_field);
    var nested_labels: const u8[:][>..] = [];
    var nested_counts: i64[>..]         = [];
    var nested_scores: f64[>..]         = [];
    var nested_flags:  bool[>..]        = [];
    var nested_settings = dictionary<const u8[:], const u8[:]> {};
    let nested_labels_ok = W2::RequestModelStringArray(profile_node, nested_labels_field, nested_labels);
    let nested_counts_ok = W2::RequestModelIntArray(profile_node, nested_counts_field, nested_counts);
    let nested_scores_ok = W2::RequestModelFloatArray(profile_node, nested_scores_field, nested_scores);
    var nested_scores32: f32[>..] = [];
    let nested_scores32_ok = W2::RequestModelFloat32Array(profile_node, nested_scores32_field, nested_scores32);
    let nested_flags_ok = W2::RequestModelBoolArray(profile_node, nested_flags_field, nested_flags);
    let nested_settings_ok = W2::RequestModelStringMap(profile_node, nested_settings_field, nested_settings);
    var root_member_names:   const u8[:][>..] = [];
    var root_member_age_sum: i64              = 0;
    let root_members_ok = W2::RequestFieldEachObject(parsed_input, members_field) { item =>
        let name, name_ok = json::as_string(json::member(item, "name"));
        let age, age_ok = json::as_i64(json::member(item, "age"));
        assert(name_ok && age_ok);
        root_member_names.push(name);
        root_member_age_sum += age;
    };
    var nested_member_names: const u8[:][>..] = [];
    let nested_members_ok = W2::RequestModelEachObject(profile_node, members_field) { item =>
        let name, name_ok = json::as_string(json::member(item, "name"));
        assert(name_ok);
        nested_member_names.push(name);
    };
    let missing_nested_field = W2::StructField { Name: "MissingAge", Type: "int64", Tags: "json:\"missingAge\"", .. };
    let _, missing_nested_ok = W2::RequestModelInt(profile_node, missing_nested_field);
    let json_string_body = "{\"count\":\"42\",\"ratio\":\"3.25\",\"enabled\":\"true\",\"profile\":{\"age\":\"37\",\"score\":\"1.25\",\"active\":\"false\"}}";
    var json_string_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, json_string_body, json_string_input));
    let string_count, string_count_ok = W2::RequestFieldInt(body_req, json_string_input, count_string_field);
    let string_ratio, string_ratio_ok = W2::RequestFieldFloat(body_req, json_string_input, ratio_string_field);
    let ratio32_string_field = W2::StructField { Name: "Ratio", Type: "float32", Tags: "json:\"ratio,string\"", .. };
    let string_ratio32, string_ratio32_ok = W2::RequestFieldFloat32(body_req, json_string_input, ratio32_string_field);
    let string_enabled, string_enabled_ok = W2::RequestFieldBool(body_req, json_string_input, enabled_string_field);
    let string_profile = W2::RequestFieldJsonNode(json_string_input, profile_field);
    let string_age, string_age_ok = W2::RequestModelInt(string_profile, nested_age_string_field);
    let string_score, string_score_ok = W2::RequestModelFloat(string_profile, nested_score_string_field);
    let nested_score32_string_field = W2::StructField { Name: "Score", Type: "float32", Tags: "json:\"score,string\"", .. };
    let string_score32, string_score32_ok = W2::RequestModelFloat32(string_profile, nested_score32_string_field);
    let string_active, string_active_ok = W2::RequestModelBool(string_profile, nested_active_string_field);
    assert(nested_display_ok && nested_display == "Ada");
    assert(nested_age_ok && nested_age == 37);
    assert(!narrow_nested_age_ok && !narrow_nested_counts_ok && narrow_nested_counts.len == 0);
    assert(nested_score_ok && nested_score == 1.25);
    assert(nested_score32_ok && nested_score32 == 1.25);
    assert(nested_active_ok && nested_active);
    assert(nested_id_ok && nested_id == 18446744073709551615);
    assert(!nested_id_string_without_tag_ok && !nested_age_string_tag_number_ok);
    assert(!nested_score_string_tag_number_ok && !nested_active_string_tag_bool_ok);
    assert(nested_labels_ok && nested_labels.len == 2 && nested_labels[0] == "nested" && nested_labels[1] == "json");
    assert(nested_counts_ok && nested_counts.len == 2 && nested_counts[0] == -1 && nested_counts[1] == 4);
    assert(nested_scores_ok && nested_scores.len == 2 && nested_scores[0] == 2.5 && nested_scores[1] == -0.25);
    assert(nested_scores32_ok && nested_scores32.len == 2 && nested_scores32[0] == 2.5 && nested_scores32[1] == -0.25);
    assert(nested_flags_ok && nested_flags.len == 2 && !nested_flags[0] && nested_flags[1]);
    assert(nested_settings_ok && M::GetStr(nested_settings, "theme") == "dark" && M::GetStr(nested_settings, "lang") == "en");

    let string_array_map_body = "{\"filters\":{\"state\":[\"new\",\"active\"],\"empty\":[],\"null\":null,\"withNull\":[\"first\",null,\"last\"]}}";
    var string_array_map_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, string_array_map_body, string_array_map_input));
    let string_array_map_field = W2::StructField { Name: "Filters", Type: "[]string", MapKeyType: "string", Tags: "json:\"filters\"", Comment: "", IsArray: false, IsMap: true };
    var string_array_map = W2::StringArrayMap { .. };
    assert(W2::RequestFieldStringArrayMap(string_array_map_input, string_array_map_field, string_array_map));
    var state_values:     const u8[:][>..] = [];
    var empty_values:     const u8[:][>..] = [];
    var null_values:      const u8[:][>..] = [];
    var with_null_values: const u8[:][>..] = [];
    var state_is_nil = false;
    var empty_is_nil = false;
    var null_is_nil = false;
    var with_null_is_nil = false;
    let state_found = W2::StringArrayMapTryGet(string_array_map, "state", state_values, state_is_nil);
    let empty_found = W2::StringArrayMapTryGet(string_array_map, "empty", empty_values, empty_is_nil);
    let null_found = W2::StringArrayMapTryGet(string_array_map, "null", null_values, null_is_nil);
    let with_null_found = W2::StringArrayMapTryGet(string_array_map, "withNull", with_null_values, with_null_is_nil);
    assert(W2::StringArrayMapLen(string_array_map) == 4);
    assert(state_found && !state_is_nil && state_values.len == 2);
    assert(state_values[0] == "new" && state_values[1] == "active");
    assert(empty_found && !empty_is_nil && empty_values.len == 0 && null_found && null_is_nil && null_values.len == 0);
    assert(with_null_found && !with_null_is_nil && with_null_values.len == 3);
    assert(with_null_values[0] == "first" && with_null_values[1].len == 0 && with_null_values[2] == "last");

    let invalid_string_array_map_body = "{\"filters\":{\"valid\":[\"one\"],\"invalid\":[\"two\",false]}}";
    var invalid_string_array_map_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, invalid_string_array_map_body, invalid_string_array_map_input));
    assert(W2::StringArrayMapSet(string_array_map, "stale", ["stale"], false));
    assert(!W2::RequestFieldStringArrayMap(invalid_string_array_map_input, string_array_map_field, string_array_map));
    assert(W2::StringArrayMapLen(string_array_map) == 0);

    let repeated_string_array_map_body = "{\"filters\":{\"before\":[\"old\"]},\"filters\":null,\"filters\":{\"after\":[\"new\"]}}";
    var repeated_string_array_map_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, repeated_string_array_map_body, repeated_string_array_map_input));
    assert(W2::RequestFieldStringArrayMap(repeated_string_array_map_input, string_array_map_field, string_array_map));
    var before_clear_values: const u8[:][>..] = [];
    var after_clear_values:  const u8[:][>..] = [];
    var before_clear_is_nil = false;
    var after_clear_is_nil = false;
    assert(W2::StringArrayMapLen(string_array_map) == 1);
    assert(!W2::StringArrayMapTryGet(string_array_map, "before", before_clear_values, before_clear_is_nil));
    assert(W2::StringArrayMapTryGet(string_array_map, "after", after_clear_values, after_clear_is_nil));
    assert(after_clear_values.len == 1 && after_clear_values[0] == "new" && !after_clear_is_nil);

    assert(root_members_ok && root_member_names.len == 2 && root_member_names[0] == "Ada" && root_member_names[1] == "Grace" && root_member_age_sum == 70);
    assert(nested_members_ok && nested_member_names.len == 2 && nested_member_names[0] == "Ada" && nested_member_names[1] == "Grace");
    assert(!missing_nested_ok);
    assert(string_count_ok && string_count == 42 && string_ratio_ok && string_ratio == 3.25);
    assert(string_ratio32_ok && string_ratio32 == 3.25);
    assert(string_enabled_ok && string_enabled && string_age_ok && string_age == 37);
    assert(string_score_ok && string_score == 1.25 && string_active_ok && !string_active);
    assert(string_score32_ok && string_score32 == 1.25);
    let invalid_nested_body = "{\"profile\":{\"labels\":[\"ok\",2],\"settings\":{\"flag\":true}}}";
    var invalid_nested_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, invalid_nested_body, invalid_nested_input));
    let invalid_profile_node = W2::RequestFieldJsonNode(invalid_nested_input, profile_field);
    nested_labels = ["stale"];
    assert(!W2::RequestModelStringArray(invalid_profile_node, nested_labels_field, nested_labels));
    assert(nested_labels.len == 0);
    M::Set(nested_settings, "stale", "value");
    assert(!W2::RequestModelStringMap(invalid_profile_node, nested_settings_field, nested_settings));
    assert(M::GetStr(nested_settings, "stale").len == 0);
    let invalid_members_body = "{\"members\":[{\"name\":\"Ada\"},7]}";
    var invalid_members_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, invalid_members_body, invalid_members_input));
    var invalid_member_callbacks = 0;
    assert(!W2::RequestFieldEachObject(invalid_members_input, members_field) { _ => invalid_member_callbacks++; });
    assert(invalid_member_callbacks == 0);
    let empty_members_body = "{\"members\":[]}";
    var empty_members_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, empty_members_body, empty_members_input));
    var empty_member_callbacks = 0;
    assert(W2::RequestFieldEachObject(empty_members_input, members_field) { _ => empty_member_callbacks++; });
    assert(empty_member_callbacks == 0);
    assert(count_from_field_ok && count_from_field == 42);
    assert(!count_string_tag_number_ok && !ratio_string_tag_number_ok && !enabled_string_tag_bool_ok);
    assert(user_id_from_field_ok && user_id_from_field == 18446744073709551615);
    assert(!user_id_string_without_tag_ok);
    assert(display_from_field == "JSON display");
    assert(query_from_field == "query fallback");
    assert(query_tag_value == "query value");
    var empty_tags: const u8[:][>..] = ["stale"];
    let empty_array_input_body = "{\"tags\":[]}";
    var empty_array_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, empty_array_input_body, empty_array_input));
    assert(W2::RequestFieldStringArray(empty_array_input, tags_field, empty_tags));
    assert(empty_tags.len == 0);
    let invalid_array_input_body = "{\"tags\":[\"ok\",2]}";
    var invalid_array_input = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(body_req, invalid_array_input_body, invalid_array_input));
    assert(!W2::RequestFieldStringArray(invalid_array_input, tags_field, empty_tags));
    assert(empty_tags.len == 0);
    let form_req, form_status = http::parse("POST /users?sessionToken=query-token&outputFormat=json HTTP/1.1\r\nHost: api.example.test\r\nContent-Type: application/x-www-form-urlencoded\r\n\r\n");
    assert(form_status == 200);
    let form_body = "sessionToken=form+token&outputFormat=html&debug=1&count=45&ratio=0.75&enabled=false&userId=1845&displayName=form+display&ratios32=0.25&ratios32=-0.125";
    assert(W2::RequestSessionToken(form_req, form_body, "sid") == "form token");
    assert(W2::RequestOutputFormat(form_req, form_body) == "html");
    assert(W2::RequestDebug(form_req, form_body));
    let form_count, form_count_ok = W2::RequestInputInt(form_req, form_body, "count");
    let form_ratio, form_ratio_ok = W2::RequestInputFloat(form_req, form_body, "ratio");
    let form_enabled, form_enabled_ok = W2::RequestInputBool(form_req, form_body, "enabled");
    let form_user_id, form_user_id_ok = W2::RequestInputUint(form_req, form_body, "userId");
    var parsed_form = W2::ParsedRequestInput { .. };
    assert(W2::ParseRequestInput(form_req, form_body, parsed_form));
    var float32_form_values: f32[>..] = [];
    assert(W2::RequestFieldFloat32ArrayInput(form_req, parsed_form, ratios32_field, float32_form_values));
    assert(float32_form_values.len == 2 && float32_form_values[0] == 0.25 && float32_form_values[1] == -0.125);
    let parsed_form_count, parsed_form_count_ok = W2::RequestInputInt(form_req, parsed_form, "count");
    let form_display = W2::RequestFieldString(form_req, parsed_form, display_field);
    let checked_form_display, checked_form_display_ok = W2::RequestFieldStringChecked(form_req, parsed_form, display_field);
    assert(form_count_ok && form_count == 45);
    assert(form_ratio_ok && form_ratio == 0.75);
    assert(form_enabled_ok && !form_enabled);
    assert(form_user_id_ok && form_user_id == 1845);
    assert(parsed_form_count_ok && parsed_form_count == form_count);
    assert(form_display == "form display");
    assert(checked_form_display_ok && checked_form_display == form_display);
    assert(W2::RequestFieldPresent(form_req, parsed_form, display_field));
    let form_context_config = W2::RequestContextConfig {
        CookieName:            "sid",
        RemoteIP:              "127.0.0.1",
        HeaderName:            "",
        Action:                "Auth.Form_Url",
        Now:                   1700000003,
        TrustForwardedHeaders: false,
        TransportTLS:          false,
        RequiredHeaderRoute:   false,
        ForceDebug:            false,
    };
    let geo_form_body = "lat=-6.2&long=106.8";
    var form_context = W2::RequestContext { .. };
    W2::BuildRequestContext(form_req, geo_form_body, form_context_config, form_context);
    assert(form_context.Action == "Auth.Form_Url");
    assert(form_context.Lat == -6.2 && form_context.Long == 106.8);
    let plain_req, plain_status = http::parse("POST /users?count=5 HTTP/1.1\r\nHost: api.example.test\r\nContent-Type: text/plain\r\n\r\n");
    assert(plain_status == 200);
    let plain_count, plain_count_ok = W2::RequestInputInt(plain_req, "count=99", "count");
    assert(plain_count_ok && plain_count == 5);

    var response = W2::ResponseCommon { .. };
    W2::SetRequestId(response, W2::RequestId(id_req));
    assert(response.RequestId == "req-123");
    assert(!W2::HasError(response));
    W2::SetError(response, 400, "bad request");
    assert(W2::HasError(response) && response.StatusCode == 400 && response.Error == "bad request");
    W2::SetRedirect(response, "/login");
    assert(response.StatusCode == 302 && response.Redirect == "/login");
    var see_other = W2::ResponseCommon { .. };
    W2::SetRedirect(see_other, "/continue", 303);
    assert(see_other.StatusCode == 303 && see_other.Redirect == "/continue");
    var traced = W2::ResponseCommon { .. };
    assert(W2::Traces(traced) == "");
    var debug_response = W2::ResponseCommon { .. };
    assert(W2::SetDebugJson(debug_response, "{\"count\":7,\"html\":\"<>&\"}"));
    let debug_body, debug_body_ok = W2::ResponseJsonWithDebug(debug_response, "{\"ok\":true}");
    assert(debug_body_ok && debug_body == "{\"ok\":true,\"debug\":{\"count\":7,\"html\":\"\\u003c\\u003e\\u0026\"}}");
    let empty_debug_body, empty_debug_body_ok = W2::ResponseJsonWithDebug(debug_response, "{}");
    assert(empty_debug_body_ok && empty_debug_body == "{\"debug\":{\"count\":7,\"html\":\"\\u003c\\u003e\\u0026\"}}");
    let debug_any, debug_any_ok = X::AnyFromJson("{\"html\":\"<>&\",\"profile\":[1,18446744073709551615]}");
    assert(debug_any_ok && W2::SetDebugAny(debug_response, debug_any));
    let debug_any_body, debug_any_body_ok = W2::ResponseJsonWithDebug(debug_response, "{\"ok\":true}");
    assert(debug_any_body_ok && debug_any_body == "{\"ok\":true,\"debug\":{\"html\":\"\\u003c\\u003e\\u0026\",\"profile\":[1,18446744073709551615]}}");
    let debug_any_before_failure = debug_response.DebugJson;
    let unsupported_debug_any = X::AnyExtension(-7, "\x01\x02");
    assert(!W2::SetDebugAny(debug_response, unsupported_debug_any));
    assert(debug_response.DebugJson == debug_any_before_failure);
    assert(!W2::SetDebugJson(debug_response, "{\"broken\":}"));
    assert(debug_response.DebugJson == debug_any_before_failure);
    let _, non_object_debug_body_ok = W2::ResponseJsonWithDebug(debug_response, "[]");
    let _, duplicate_debug_body_ok = W2::ResponseJsonWithDebug(debug_response, "{\"debug\":false}");
    assert(!non_object_debug_body_ok && !duplicate_debug_body_ok);
    var no_debug_response = W2::ResponseCommon { .. };
    let unchanged_response_body, unchanged_response_body_ok = W2::ResponseJsonWithDebug(no_debug_response, "{\"ok\":true}");
    assert(unchanged_response_body_ok && unchanged_response_body == "{\"ok\":true}");
    W2::AddTrace(traced, "signed in");
    W2::AddDbChange(traced, "display name", "old", "new");
    assert(W2::Traces(traced) == "[\"signed in\",[\"display name\",\"old\",\"new\"]]");
    W2::AddTrace(traced, "quoted \"action\"");
    assert(W2::Traces(traced) == "[\"signed in\",[\"display name\",\"old\",\"new\"],\"quoted \\\"action\\\"\"]");
    let changes: W2::DbChangeEntry[2] = [
        W2::DbChangeEntry { Field: "email", Old: "old@example.test", New: "new@example.test" },
        W2::DbChangeEntry { Field: "active", Old: "false", New: "true" },
    ];
    var batch_traces = W2::ResponseCommon { .. };
    W2::AddDbChangeLogs(batch_traces, changes);
    assert(W2::Traces(batch_traces) == "[[\"email\",\"old@example.test\",\"new@example.test\"],[\"active\",\"false\",\"true\"]]");

    let typed_changes: W2::DbChangeValueEntry[5] = [
        W2::DbChangeValueEntry { Field: "balance", Old: W2::DbTraceIntValue(-7), New: W2::DbTraceUIntValue(18446744073709551615) },
        W2::DbChangeValueEntry { Field: "active", Old: W2::DbTraceBoolValue(false), New: W2::DbTraceBoolValue(true) },
        W2::DbChangeValueEntry { Field: "rate", Old: W2::DbTraceFloatValue(1.25), New: W2::DbTraceNullValue() },
        W2::DbChangeValueEntry { Field: "label", Old: W2::DbTraceStringValue("old\n"), New: W2::DbTraceStringValue("quoted \"value\"") },
        W2::DbChangeValueEntry { Field: "profile", Old: W2::DbTraceNullValue(), New: W2::DbTraceRawJsonValue("{ \"value\" : \"a b <>&\", \"children\": [null, {\"ok\":true}] }") },
    ];
    var typed_traces = W2::ResponseCommon { .. };
    assert(W2::AddDbChangeValueLogs(typed_traces, typed_changes));
    assert(W2::Traces(typed_traces) == "[[\"balance\",-7,18446744073709551615],[\"active\",false,true],[\"rate\",1.25,null],[\"label\",\"old\\n\",\"quoted \\\"value\\\"\"],[\"profile\",null,{\"value\":\"a b \\u003c\\u003e\\u0026\",\"children\":[null,{\"ok\":true}]}]]");
    var any_traces = W2::ResponseCommon { .. };
    let trace_any, trace_any_ok = X::AnyFromJson("{\"profile\":{\"scores\":[1,18446744073709551615],\"label\":\"<>&\"}}");
    assert(trace_any_ok && W2::AddAnyTrace(any_traces, trace_any));
    assert(W2::Traces(any_traces) == "[{\"profile\":{\"label\":\"\\u003c\\u003e\\u0026\",\"scores\":[1,18446744073709551615]}}]");
    let trace_null, trace_null_ok = X::AnyFromJson("null");
    assert(trace_null_ok && W2::AddAnyTrace(any_traces, trace_null));
    assert(W2::Traces(any_traces) == "[{\"profile\":{\"label\":\"\\u003c\\u003e\\u0026\",\"scores\":[1,18446744073709551615]}},null]");
    let old_any_trace, old_any_trace_ok = X::AnyFromJson("{\"state\":[true,18446744073709551615],\"label\":\"<old>\"}");
    let new_any_trace, new_any_trace_ok = X::AnyFromJson("[null,{\"max\":18446744073709551615}]");
    assert(old_any_trace_ok && new_any_trace_ok);
    assert(W2::AddDbChangeAnyValues(any_traces, "profile", old_any_trace, new_any_trace));
    assert(W2::Traces(any_traces) == "[{\"profile\":{\"label\":\"\\u003c\\u003e\\u0026\",\"scores\":[1,18446744073709551615]}},null,[\"profile\",{\"label\":\"\\u003cold\\u003e\",\"state\":[true,18446744073709551615]},[null,{\"max\":18446744073709551615}]]]");
    let unsupported_trace_any = X::AnyExtension(-7, "\x01\x02");
    let before_unsupported_trace = W2::Traces(any_traces);
    assert(!W2::AddAnyTrace(any_traces, unsupported_trace_any));
    assert(!W2::AddDbChangeAnyValues(any_traces, "unsupported", unsupported_trace_any, new_any_trace));
    assert(W2::Traces(any_traces) == before_unsupported_trace);
    let before_invalid_trace = W2::Traces(typed_traces);
    let invalid_change: W2::DbChangeValueEntry[1] = [
        W2::DbChangeValueEntry { Field: "invalid", Old: W2::DbTraceValue { Kind: 255, .. }, New: W2::DbTraceNullValue() },
    ];
    assert(!W2::AddDbChangeValueLogs(typed_traces, invalid_change));
    assert(W2::Traces(typed_traces) == before_invalid_trace);
    let non_finite: f64 = 1.0e308 * 2.0;
    assert(!W2::AddDbChangeValues(typed_traces, "invalid float", W2::DbTraceNullValue(), W2::DbTraceFloatValue(non_finite)));
    assert(W2::Traces(typed_traces) == before_invalid_trace);
    assert(!W2::AddDbChangeValues(
        typed_traces, "invalid raw JSON", W2::DbTraceNullValue(), W2::DbTraceRawJsonValue("{\"broken\":}"),
    ));
    assert(!W2::AddDbChangeValues(
        typed_traces, "trailing raw JSON", W2::DbTraceNullValue(), W2::DbTraceRawJsonValue("{\"ok\":true} false"),
    ));
    assert(W2::Traces(typed_traces) == before_invalid_trace);
    let invalid_raw_batch: W2::DbChangeValueEntry[2] = [
        W2::DbChangeValueEntry { Field: "valid", Old: W2::DbTraceNullValue(), New: W2::DbTraceRawJsonValue("{\"ok\":true}") },
        W2::DbChangeValueEntry { Field: "invalid", Old: W2::DbTraceRawJsonValue("{"), New: W2::DbTraceNullValue() },
    ];
    assert(!W2::AddDbChangeValueLogs(typed_traces, invalid_raw_batch));
    assert(W2::Traces(typed_traces) == before_invalid_trace);
    var unicode_trace = W2::ResponseCommon { .. };
    assert(W2::AddDbChangeValues(
        unicode_trace, "line separators", W2::DbTraceNullValue(),
        W2::DbTraceRawJsonValue("{\"line\":\"a b c\"}"),
    ));
    assert(W2::Traces(unicode_trace) == "[[\"line separators\",null,{\"line\":\"a\\u2028b\\u2029c\"}]]");
    response.SessionToken = "newtoken";
    var response_buf: u8[>..] = [];
    var keep_alive = true;
    var stream = http::Stream { .. };
    var reply = http::Reply { buf: response_buf, common: "", keep_alive: keep_alive, minor: 1, head: false, stream: stream, .. };
    let response_status = W2::BeginResponse(reply, response, W2::CookieConfig {
        Name: "sid", Logout: "LOGOUT", Days: 30, Path: "/", HttpOnly: true, SameSite: "Lax", ..
    });
    http::finish(reply, http::NO_TYPE, "");
    assert(response_status == 302);
    assert(find(response_buf, "Location: /login\r\n") >= 0);
    assert(find(response_buf, "X-Request-Id: req-123\r\n") >= 0);
    assert(find(response_buf, "Set-Cookie: sid=newtoken; Path=/; Max-Age=2592000; HttpOnly; SameSite=Lax\r\n") >= 0);

    var renewed_session = W2::ResponseCommon {
        SessionToken: "renewed-token",
        ..
    };
    W2::SetSessionMaxAge(renewed_session, 120);
    var renewed_buf: u8[>..] = [];
    var renewed_keep_alive = true;
    var renewed_stream = http::Stream { .. };
    var renewed_reply = http::Reply { buf: renewed_buf, common: "", keep_alive: renewed_keep_alive, minor: 1, head: false, stream: renewed_stream, .. };
    W2::BeginResponse(renewed_reply, renewed_session, W2::CookieConfig {
        Name: "sid", Logout: "LOGOUT", Days: 30, Path: "/", ..
    });
    http::finish(renewed_reply, http::NO_TYPE, "");
    assert(find(renewed_buf, "Set-Cookie: sid=renewed-token; Path=/; Max-Age=120\r\n") >= 0);

    var logout_response = W2::ResponseCommon { SessionToken: "LOGOUT", .. };
    W2::SetSessionMaxAge(logout_response, 120);
    var logout_buf: u8[>..] = [];
    var logout_keep_alive = true;
    var logout_stream = http::Stream { .. };
    var logout_reply = http::Reply { buf: logout_buf, common: "", keep_alive: logout_keep_alive, minor: 1, head: false, stream: logout_stream, .. };
    W2::BeginResponse(logout_reply, logout_response, W2::CookieConfig {
        Name: "sid", Logout: "LOGOUT", Days: 30, Path: "/", ..
    });
    http::finish(logout_reply, http::NO_TYPE, "");
    assert(find(logout_buf, "Set-Cookie: sid=; Path=/; Max-Age=0\r\n") >= 0);

    var inputs: W2::StructField[>..] = [];
    inputs.push(W2::StructField { Name: "UserId", Type: "uint64", Tags: "json:\",string\"", Comment: "path id", .. });
    inputs.push(W2::StructField { Name: "Password", Type: "string", Tags: "graphql:\"-\"", .. });
    inputs.push(W2::StructField { Name: "Name", Type: "string", .. });
    inputs.push(W2::StructField { Name: "Count32", Type: "int32", .. });
    inputs.push(W2::StructField { Name: "Ratio32", Type: "float32", .. });
    inputs.push(W2::StructField { Name: "CompactId", Type: "uint16", .. });
    inputs.push(W2::StructField { Name: "Count8", Type: "int8", .. });
    inputs.push(W2::StructField { Name: "Count16", Type: "int16", .. });
    inputs.push(W2::StructField { Name: "Count64", Type: "int64", .. });
    inputs.push(W2::StructField { Name: "CountU", Type: "uint", .. });
    inputs.push(W2::StructField { Name: "CountU8", Type: "uint8", .. });
    inputs.push(W2::StructField { Name: "CountU16", Type: "uint16", .. });
    inputs.push(W2::StructField { Name: "CountU32", Type: "uint32", .. });
    inputs.push(W2::StructField { Name: "CountU64", Type: "uint64", .. });
    inputs.push(W2::StructField { Name: "ByteCount", Type: "byte", .. });
    inputs.push(W2::StructField { Name: "RuneCount", Type: "rune", .. });
    inputs.push(W2::StructField { Name: "Address", Type: "uintptr", .. });
    inputs.push(W2::StructField { Name: "Ratio64", Type: "float64", .. });
    inputs.push(W2::StructField { Name: "OwnerBy", Type: "int8", .. });
    inputs.push(W2::StructField { Name: "CountValues", Type: "int16", IsArray: true, .. });
    inputs.push(W2::StructField { Name: "Tags", Type: "string", IsArray: true, .. });
    inputs.push(W2::StructField { Name: "TagGroups", Type: "string", MapKeyType: "string", IsArray: true, IsMap: true, .. });
    inputs.push(W2::StructField { Name: "Metadata", Type: "string", MapKeyType: "string", IsMap: true, .. });
    inputs.push(W2::StructField { Name: "MetadataCount", Type: "int64", MapKeyType: "string", IsMap: true, .. });
    inputs.push(W2::StructField { Name: "CountGroups", Type: "int32", MapKeyType: "string", IsArray: true, IsMap: true, .. });
    inputs.push(W2::StructField { Name: "SessionToken", Type: "string", .. });
    var outputs: W2::StructField[>..] = [];
    outputs.push(W2::StructField { Name: "Ok", Type: "bool", .. });
    outputs.push(W2::StructField { Name: "Ok", Type: "bool", .. });
    outputs.push(W2::StructField { Name: "AccessToken", Type: "string", Tags: "graphql:\"-\"", .. });
    outputs.push(W2::StructField { Name: "Profile", Type: "rqAuth.User", .. });
    outputs.push(W2::StructField { Name: "SessionToken", Type: "string", .. });
    var model_fields: W2::StructField[>..] = [];
    model_fields.push(W2::StructField { Name: "DisplayName", Type: "string", .. });
    model_fields.push(W2::StructField { Name: "RefreshToken", Type: "string", Tags: "graphql:\"-\"", .. });
    model_fields.push(W2::StructField { Name: "Adapter", Type: "any", .. });
    var reads: const u8[:][>..] = [];
    reads.push("Auth.Users");
    var writes: const u8[:][>..] = [];
    writes.push("Auth.Users");
    var stats: const u8[:][>..] = [];
    stats.push("Auth.LoginStat");
    var dependencies: const u8[:][>..] = [];
    dependencies.push("mailer");
    var errors: W2::ErrorSpec[>..] = [];
    errors.push(W2::ErrorSpec { Code: 400, Message: "bad request" });
    let route = W2::RouteSpec {
        Name:         "Login",
        Method:       "*",
        Path:         "/login/:userId",
        Handler:      "handleLogin",
        InputFields:  inputs,
        OutputFields: outputs,
        Reads:        reads,
        Writes:       writes,
        Statistics:   stats,
        Dependencies: dependencies,
        Errors:       errors,
    };
    var routes: W2::RouteSpec[>..] = [];
    routes.push(route);
    routes.push(W2::RouteSpec { Name: "Code", Method: "GET", Path: "/codes/:code<regex(^[A-Z]{2}[0-9]+$)>", Handler: "handleCode", .. });
    routes.push(W2::RouteSpec { Name: "InvalidRegex", Method: "GET", Path: "/bad/:code<regex([)>", Handler: "handleBadCode", .. });
    routes.push(W2::RouteSpec { Name: "RegexAlternatives", Method: "GET", Path: "/regex-alternatives/:code<regex(^AB|CD$)>", Handler: "handleCode", .. });
    routes.push(W2::RouteSpec { Name: "RegexWordBoundary", Method: "GET", Path: "/words/:value<regex(\\bfoo\\b)>", Handler: "handleCode", .. });
    routes.push(W2::RouteSpec { Name: "RegexInternalWordBoundary", Method: "GET", Path: "/words-internal/:value<regex(foo\\b-bar)>", Handler: "handleCode", .. });
    routes.push(W2::RouteSpec { Name: "RegexNestedAlternativeWordBoundary", Method: "GET", Path: "/words-nested-alternative/:value<regex(foo(a|ab)\\b-bar)>", Handler: "handleCode", .. });
    routes.push(W2::RouteSpec { Name: "RegexLazyWordBoundary", Method: "GET", Path: "/words-lazy/:value<regex(^a+?\\b)>", Handler: "handleCode", .. });
    routes.push(W2::RouteSpec { Name: "RegexInternalLazyWordBoundary", Method: "GET", Path: "/words-internal-lazy/:value<regex(a+?\\b-b)>", Handler: "handleCode", .. });
    routes.push(W2::RouteSpec { Name: "XXX", Method: "*", Path: "/internal", Handler: "ignoredHandler", .. });
    routes.push(W2::RouteSpec { Name: "Upload", Method: "POST", Path: "/upload", Handler: "handleUpload", UploadField: "rawFile", .. });
    var models: W2::ModelSpec[>..] = [];
    models.push(W2::ModelSpec { Name: "rqAuth.User", Fields: model_fields });
    var third_parties: const u8[:][>..] = [];
    third_parties.push("mailer");
    let config = W2::GeneratorConfig {
        ProjectName:     "gotro",
        GooseImportPath: "example.org/gotro/W2",
        ApiPrefix:       "/api",
        UpdatedAt:       1700000000,
        Port:            8080,
        Routes:          routes,
        Models:          models,
        ThirdParties:    third_parties,
    };

    let docs = W2::BuildApiDocs(config);
    assert(find(docs, "LastUpdatedAt = 1700000000") >= 0);
    assert(find(docs, "Login: {") >= 0);
    assert(find(docs, "XXX: {") == -1);
    assert(CountOccurrences(docs, "ok: false") == 1);
    assert(find(docs, "userId: '', //uint64 | path id") >= 0);
    assert(find(docs, "userId: '' //uint64 | path id,") == -1);
    assert(find(docs, "tags: [], // []string") >= 0);
    assert(find(docs, "metadata: {key: 'value'}, // map[string]string") >= 0);
    assert(find(docs, "profile: {") >= 0);
    assert(find(docs, "displayName: '', // string") >= 0);
    assert(find(docs, "\"Auth.Users\"") >= 0);
    assert(find(docs, "\"Auth.LoginStat\"") >= 0);
    assert(find(docs, "\"mailer\"") >= 0);
    assert(find(docs, "[400, \"bad request\"]") >= 0);

    let web = W2::BuildWebRoutes(config);
    assert(find(web, "github.com/kaitk/goose-http@v0.5.10") >= 0);
    assert(find(web, "import W2 from \"example.org/gotro/W2\";") >= 0);
    assert(CountOccurrences(web, "import W2 from \"example.org/gotro/W2\";") == 1);
    assert(find(web, "import W2Http from \"example.org/gotro/W2/http\";") >= 0);
    assert(find(web, "struct W2RouteMatcher") >= 0);
    assert(find(web, "fn w2_route_match(router: W2RouteMatcher&") >= 0);
    assert(find(web, "fn w2_route_on(router: http::Router&,") >= 0);
    assert(find(web, "fn w2_route_param(req: const http::Request&") >= 0);
    assert(find(web, "w2_route_parameter_count(normalized_pattern) > 30") >= 0);
    assert(find(web, "fn w2_inline_wildcard_match(") >= 0);
    assert(find(web, "w2_inline_wildcard_match(router, original_path, normalized_pattern, actual_method)") >= 0);
    assert(find(web, "recursive fn w2_multiple_wildcard_match_at(") >= 0);
    assert(find(web, "fn w2_multiple_wildcard_dynamic_suffix_match(") >= 0);
    assert(find(web, "w2_multiple_wildcard_match(router, original_path, pattern, normalized_pattern, actual_method)") == -1);
    assert(find(web, "fn w2_route_params_match_constraints(pattern: const u8[:],") >= 0);
    assert(find(web, "w2_route_params_match_constraints(pattern, router.params)") >= 0);
    assert(find(web, "W2::RouteFloat32ConstraintMatches(value)") >= 0);
    assert(find(web, "W2::RouteDateTimeConstraintMatches(data, value)") >= 0);
    assert(find(web, "import regex;") >= 0);
    assert(find(web, "let w2_route_regex_0 = regex::compile(\"[a-z]{2}[0-9]+\")") >= 0);
    assert(find(web, "regex::compile(\"ab\")") >= 0 && find(web, "regex::compile(\"cd\")") >= 0);
    assert(find(web, "pattern == \"^[A-Z]{2}[0-9]+$\"") >= 0);
    assert(find(web, "fn w2_regex_boundary_matches(") >= 0);
    assert(find(web, "fn w2_regex_find_match(") >= 0);
    assert(find(web, "fn w2_regex_exact_match(") >= 0);
    assert(find(web, "regex::find(compiled, value[start..])") >= 0);
    assert(find(web, "regex::compile(\"foo\")") >= 0);
    assert(find(web, "regex::compile(\"fooa\")") >= 0);
    assert(find(web, "regex::compile(\"fooab\")") >= 0);
    assert(find(web, "let w2_route_regex_parts_") >= 0);
    assert(find(web, "= [regex::compile(\"foo\"), regex::compile(\"-bar\")]") >= 0);
    assert(find(web, "regex::compile(\"a+\")") >= 0);
    assert(find(web, "W2 warning: invalid or unsupported regex constraint") >= 0);
    assert(find(web, "w2_route_on(r, req.method, \"/api/login/:userId\")") >= 0);
    assert(find(web, "handleLogin(req, body, out, r);") >= 0);
    assert(find(web, "W2::RequestMultipartFile(req, body, \"rawFile\", w2_uploaded_file)") >= 0);
    assert(find(web, "http::start(out, 400);") >= 0);
    assert(find(web, "handleUpload(req, body, out, r, w2_uploaded_file);") >= 0);
    assert(find(web, "http::otherwise(r, out);") >= 0);
    assert(find(web, "inline fn w2_route(req: const http::Request&") >= 0);
    assert(find(web, "http::serve(cfg, w2_route)") >= 0);

    let cli = W2::BuildCliArgs(config);
    assert(find(cli, "args[0] == \"Login\"") >= 0);
    assert(find(cli, "handleLoginCli(args[1..]);") >= 0);

    var no_upload_routes: W2::RouteSpec[>..] = [];
    no_upload_routes.push(W2::RouteSpec { Name: "PlainDate", Method: "GET", Path: "/dates/:date<datetime(20060102)>", Handler: "handle_plain_date", .. });
    let no_upload_web = W2::BuildWebRoutes(W2::GeneratorConfig { GooseImportPath: config.GooseImportPath, Routes: no_upload_routes, .. });
    assert(find(no_upload_web, "import W2 from \"example.org/gotro/W2\";") >= 0);
    assert(CountOccurrences(no_upload_web, "import W2 from \"example.org/gotro/W2\";") == 1);
    for dependency in ["A", "B", "F", "I", "L", "M", "S", "X"] {
        assert(find(no_upload_web, str("import ", dependency, " from \"example.org/gotro/", dependency, "\";")) >= 0);
    }
    assert(find(no_upload_web, "import hash from \"github.com/kaitk/goose-hash@v0.0.4\";") >= 0);
    assert(find(no_upload_web, "import W2Http from \"example.org/gotro/W2/http\";") >= 0);
    assert(find(no_upload_web, "W2::RouteDateTimeConstraintMatches(data, value)") >= 0);

    let graphql = W2::BuildGraphqlSDL(config);
    assert(find(graphql, "type Mutation {") >= 0);
    assert(find(graphql, "Login(userId: ID, name: String, count32: Int, ratio32: Float, compactId: ID,") >= 0);
    assert(find(graphql, "tags: [String], tagGroups: [String], metadata: String, metadataCount: String, countGroups: [String], sessionToken: String): LoginOut!") >= 0);
    for graphql_field in ["count8: Int", "count16: Int", "count64: Int", "countU: Int", "countU8: Int", "countU16: Int", "countU32: Int", "countU64: Int", "byteCount: Int", "runeCount: Int", "address: Int", "ratio64: Float", "ownerBy: ID", "countValues: [Int]"] {
        assert(find(graphql, graphql_field) >= 0);
    }
    assert(find(graphql, "password") == -1);
    assert(find(graphql, "accessToken") == -1);
    assert(find(graphql, "refreshToken") == -1);
    assert(CountOccurrences(graphql, "sessionToken: String") == 1);
    assert(find(graphql, "type LoginOut {") >= 0);
    assert(CountOccurrences(graphql, "ok: Boolean") == 1);
    assert(find(graphql, "profile: rqAuth_User") >= 0);
    assert(find(graphql, "type rqAuth_User {") >= 0);
    assert(find(graphql, "displayName: String") >= 0);

    var no_routes: W2::RouteSpec[>..] = [];
    var no_models: W2::ModelSpec[>..] = [];
    let empty_config = W2::GeneratorConfig { Routes: no_routes, Models: no_models, .. };
    let empty_web = W2::BuildWebRoutes(empty_config);
    assert(find(empty_web, "http::otherwise(r, out);") >= 0);
    assert(find(empty_web, "import W2 from") == -1);
    assert(find(empty_web, "W2::RouteFloat32ConstraintMatches") == -1);
    assert(find(empty_web, "W2::RouteDateTimeConstraintMatches") == -1);
    assert(find(empty_web, "let multiple_wildcard_match = w2_multiple_wildcard_match") == -1);
    assert(find(empty_web, "else { http::otherwise") == -1);
    let empty_graphql = W2::BuildGraphqlSDL(empty_config);
    assert(find(empty_graphql, "_empty: Boolean") >= 0);

    assert(W2::LowerFirstLetter("UserId") == "userId");
    assert(S::ToU(W2::RouteParam(req, "GET", "/users/:id", "id")) == W2::RouteParamU64(req, "GET", "/users/:id", "id"));
    assert(W2::ApiComment(W2::StructField { Type: "int64", .. }) == "// int64");
    assert(W2::ApiComment(W2::StructField { Type: "int64", Comment: "id", .. }) == "//int64 | id");
    assert(W2::ApiComment(W2::StructField { Type: "string", MapKeyType: "string", IsMap: true, .. }) == "// map[string]string");
    assert(W2::GraphqlModelName("rqAuth.User") == "rqAuth_User");

    let upload_req, upload_req_status = http::parse("POST /upload HTTP/1.1\r\nHost: api.example.test\r\nContent-Type: multipart/form-data; boundary=gotro-boundary\r\n\r\n");
    assert(upload_req_status == 200);
    let upload_body = "--gotro-boundary\r\nContent-Disposition: form-data; name=\"rawFile\"; filename=\"note.txt\"\r\nContent-Type: text/plain\r\n\r\nhello upload\r\n--gotro-boundary--\r\n";
    var uploaded_file = W2::UploadedFile { .. };
    assert(W2::RequestMultipartFile(upload_req, upload_body, "rawFile", uploaded_file));
    assert(uploaded_file.FileName == "note.txt");
    assert(uploaded_file.Mime == "text/plain");
    assert(uploaded_file.Size == 12 && uploaded_file.Content == "hello upload");

    let context_text_body = "--gotro-boundary\r\nContent-Disposition: form-data; name=\"rawFile\"; filename=\"Note.TXT\"\r\nContent-Type: image/png\r\n\r\nsmall text upload\r\n--gotro-boundary--\r\n";
    var context_upload = W2::ContextUploadedFile { .. };
    assert(W2::RequestContextUploadedFile(upload_req, context_text_body, "rawFile", context_upload));
    assert(context_upload.FileName == "Note.TXT" && context_upload.Extension == ".txt");
    assert(context_upload.ContentType == "text/plain; charset=utf-8");
    assert(context_upload.Size == 17 && context_upload.Content == "small text upload");

    let context_png_body = str(
        "--gotro-boundary\r\nContent-Disposition: form-data; name=\"rawFile\"; filename=\"Image.PNG\"\r\n",
        "Content-Type: text/plain\r\n\r\n\x89PNG\r\n\x1a\nmore bytes\r\n--gotro-boundary--\r\n",
    );
    assert(W2::RequestContextUploadedFile(upload_req, context_png_body, "rawFile", context_upload));
    assert(context_upload.FileName == "Image.PNG" && context_upload.Extension == ".png");
    assert(context_upload.ContentType == "image/png");

    let context_empty_body = "--gotro-boundary\r\nContent-Disposition: form-data; name=\"rawFile\"; filename=\"Empty.DAT\"\r\nContent-Type: image/png\r\n\r\n\r\n--gotro-boundary--\r\n";
    assert(W2::RequestContextUploadedFile(upload_req, context_empty_body, "rawFile", context_upload));
    assert(context_upload.FileName == "Empty.DAT" && context_upload.Extension == ".dat");
    assert(context_upload.ContentType == "text/plain; charset=utf-8");
    assert(context_upload.Size == 0 && context_upload.Content.len == 0);

    let upload_path = str("/tmp/gotro-w2-upload-", time_ns(), ".txt");
    assert(W2::SaveUploadedFile(uploaded_file, upload_path));
    assert(L::ReadFile(upload_path) == "hello upload");
    assert(delete_file(upload_path));

    let text_then_file_body = "--gotro-boundary\r\nContent-Disposition: form-data; name=\"rawFile\"\r\n\r\nplain field\r\n--gotro-boundary\r\nContent-Disposition: form-data; name=\"rawFile\"; filename=\"actual.txt\"\r\nContent-Type: text/plain\r\n\r\nactual file\r\n--gotro-boundary--\r\n";
    assert(W2::RequestMultipartFile(upload_req, text_then_file_body, "rawFile", uploaded_file));
    assert(uploaded_file.FileName == "actual.txt" && uploaded_file.Content == "actual file");
    let missing_body = "--gotro-boundary\r\nContent-Disposition: form-data; name=\"other\"; filename=\"other.txt\"\r\n\r\nother\r\n--gotro-boundary--\r\n";
    assert(!W2::RequestMultipartFile(upload_req, missing_body, "rawFile", uploaded_file));
    assert(uploaded_file.FileName.len == 0 && uploaded_file.Content.len == 0 && uploaded_file.Size == 0);
    let malformed_tail_body = str(upload_body[..find(upload_body, "--gotro-boundary--")], "--gotro-boundary\r\nX-Other: value\r\n\r\nignored\r\n--gotro-boundary--\r\n");
    assert(!W2::RequestMultipartFile(upload_req, malformed_tail_body, "rawFile", uploaded_file));
    let wrong_type_req, wrong_type_status = http::parse("POST /upload HTTP/1.1\r\nHost: api.example.test\r\nContent-Type: application/octet-stream\r\n\r\n");
    assert(wrong_type_status == 200);
    assert(!W2::RequestMultipartFile(wrong_type_req, upload_body, "rawFile", uploaded_file));
    print("Gotro Goose W2 tests: ok");
}

fn legacy_fixture_digest_text(value: const u8[:]) -> u8[>..] {
    let digest = hash::sha256(value);
    let digits = "0123456789abcdef";
    var output: u8[>..] = [];
    for byte in digest {
        output.push(digits[(byte >> 4) as i64]);
        output.push(digits[(byte & 0x0F) as i64]);
    }
    return output;
}

fn verify_legacy_globals_parity_fixture() {
    let fixture = L::ReadFile("W/legacy_globals_parity.tsv");
    assert(fixture.len > 0);
    var youtube_types = A::NewStringList();
    W2::LegacyYouTubeMimeTypes(youtube_types);
    assert(A::StringListLen(youtube_types) == 9);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line_index in lines.len {
        let line = lines[line_index];
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 3);
        if fields[0] == "error" {
            let code, ok = parse_int(fields[1]);
            assert(ok && W2::LegacyErrorTitle(code) == fields[2]);
        } else if fields[0] == "mime" {
            assert(W2::LegacyMimeExtension(fields[1]) == fields[2]);
        } else if fields[0] == "youtube" {
            assert(W2::LegacyYouTubeMimeExtension(fields[1]) == fields[2]);
            var found = false;
            for index in A::StringListLen(youtube_types) {
                if A::StringListAt(youtube_types, index) == fields[1] { found = true; }
            }
            assert(found == (fields[2].len > 0));
        } else if fields[0] == "constant" {
            if fields[1] == "PUBLIC_SUBDIR" { assert(W2::LegacyPublicSubdir() == fields[2]); }
            else if fields[1] == "VIEWS_SUBDIR" { assert(W2::LegacyViewsSubdir() == fields[2]); }
            else if fields[1] == "LOG_SUBDIR" { assert(W2::LegacyLogSubdir() == fields[2]); }
            else if fields[1] == "NS2SEC" {
                let value, ok = parse_int(fields[2]);
                assert(ok && W2::LegacyNanosecondsPerSecond() == value);
            }
            else { assert(false); }
        } else if fields[0] == "session_default" {
            assert(fields[1] == "SESS_KEY");
            assert(W2::LegacyDefaultSessionKey() == fields[2]);
        } else if fields[0] == "session_duration" {
            let inputs = S::Split(fields[1], ",");
            let expected = S::Split(fields[2], ",");
            assert(inputs.len == 2 && expected.len == 2);
            let expire_ns, expire_ok = parse_int(inputs[0]);
            let renew_ns, renew_ok = parse_int(inputs[1]);
            let expected_expire, expected_expire_ok = parse_int(expected[0]);
            let expected_renew, expected_renew_ok = parse_int(expected[1]);
            assert(expire_ok && renew_ok && expected_expire_ok && expected_renew_ok);
            let options = W2::SessionOptionsFromNanoseconds(expire_ns, renew_ns);
            assert(options.ExpireSeconds == expected_expire && options.RenewSeconds == expected_renew);
        } else if fields[0] == "permission" {
            assert(fields[1] == "DEFAULT_FILEDIR_PERM");
            assert(W2::LegacyDefaultFileDirPerm() == 493);
        } else if fields[0] == "template" {
            let content: u8[>..] = if fields[1] == "ERROR_DEFAULT_CONTENT" { W2::LegacyDefaultErrorContent() }
                else if fields[1] == "LAYOUT_DEFAULT_CONTENT" { W2::LegacyDefaultLayoutContent() }
                else { assert(false); "" };
            let actual_digest = legacy_fixture_digest_text(content);
            if actual_digest != fields[2] {
                print(fields[1], " digest mismatch");
                assert(false);
            }
        } else { assert(false); }
        cases++;
    }
    assert(cases == 45);
    for index in A::StringListLen(youtube_types) {
        let content_type = A::StringListAt(youtube_types, index);
        assert(W2::LegacyYouTubeMimeExtension(content_type).len > 0);
        assert(W2::LegacyMimeExtension(content_type) == W2::LegacyYouTubeMimeExtension(content_type));
        for earlier in index { assert(A::StringListAt(youtube_types, earlier) != content_type); }
    }
}
