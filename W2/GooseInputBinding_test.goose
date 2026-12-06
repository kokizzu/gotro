import std;
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import json;
import A from "../A";
import B from "../B";
import F from "../F";
import I from "../I";
import M from "../M";
import S from "../S";
import W2 from "../W2";
import X from "../X";

root struct EchoGooseInput {
    UserId:  u64,
    Slug:    u8[>..] = [],
    Count:   i64,
    Enabled: bool,
}

fn BindEchoInput(req: const http::Request&, body: const u8[:], out: EchoGooseInput&) -> bool {
    out.UserId = 0;
    out.Slug = [];
    out.Count = 0;
    out.Enabled = false;
    var parsed = W2::ParsedRequestInput { .. };
    if !W2::ParseRequestInput(req, body, parsed) { return false; }

    let field_0 = W2::StructField { Name: "UserId", Type: "uint64", MapKeyType: "", Tags: "json:\"userId,string\" query:\"userId\"", Comment: "", IsArray: false, IsMap: false };
    let value_0, ok_0 = W2::RequestFieldUint(req, parsed, field_0);
    if W2::RequestFieldPresent(req, parsed, field_0) && !ok_0 { return false; }
    out.UserId = value_0;

    let field_1 = W2::StructField { Name: "Slug", Type: "string", MapKeyType: "", Tags: "json:\"slug\" form:\"slug\" query:\"slug\"", Comment: "", IsArray: false, IsMap: false };
    let value_1, ok_1 = W2::RequestFieldStringChecked(req, parsed, field_1);
    if W2::RequestFieldPresent(req, parsed, field_1) && !ok_1 { return false; }
    out.Slug = copy(value_1);

    let field_2 = W2::StructField { Name: "Count", Type: "int64", MapKeyType: "", Tags: "json:\"count\" query:\"count\"", Comment: "", IsArray: false, IsMap: false };
    let value_2, ok_2 = W2::RequestFieldInt(req, parsed, field_2);
    if W2::RequestFieldPresent(req, parsed, field_2) && !ok_2 { return false; }
    out.Count = value_2;

    let field_3 = W2::StructField { Name: "Enabled", Type: "bool", MapKeyType: "", Tags: "json:\"enabled\" query:\"enabled\"", Comment: "", IsArray: false, IsMap: false };
    let value_3, ok_3 = W2::RequestFieldBool(req, parsed, field_3);
    if W2::RequestFieldPresent(req, parsed, field_3) && !ok_3 { return false; }
    out.Enabled = value_3;

    if W2::RouteMatches(req, "*", "/api/echo/:userId/:slug") {
        out.UserId = W2::RouteParamU64(req, "*", "/api/echo/:userId/:slug", "userId");
        out.Slug = W2::RouteParam(req, "*", "/api/echo/:userId/:slug", "slug");
    }
    return true;
}

fn main() {
    let request, status = http::parse("POST /api/echo/7/from-path?userId=8&slug=query&count=3&enabled=false HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(status == 200);
    var input = EchoGooseInput { .. };
    assert(BindEchoInput(request, "{\"userId\":\"9\",\"slug\":\"body\",\"count\":41,\"enabled\":true}", input));
    assert(input.UserId == 7 && input.Slug == "from-path");
    assert(input.Count == 41 && input.Enabled);

    let invalid_request, invalid_status = http::parse("POST /api/echo/7/from-path?count=99 HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(invalid_status == 200);
    assert(!BindEchoInput(invalid_request, "{\"count\":\"wrong\"}", input));

    let absent_request, absent_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(absent_status == 200);
    assert(BindEchoInput(absent_request, "{}", input));
    assert(input.Count == 0 && !input.Enabled);
    print("Gotro Goose W2 generated input binding tests: ok");
}
