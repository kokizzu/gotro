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
    UserId:   u64,
    Slug:     u8[>..] = [],
    Count:    i64,
    Enabled:  bool,
    Tags:     const u8[:][>..] = [],
    Counts:   i64[>..]         = [],
    Ratios:   f64[>..]         = [],
    Flags:    bool[>..]        = [],
    Metadata: dictionary<const u8[:], const u8[:]>,
}

fn BindEchoInput(req: const http::Request&, body: const u8[:], out: EchoGooseInput&, storage: W2::ParsedRequestInput&) -> bool {
    out.UserId = 0;
    out.Slug = [];
    out.Count = 0;
    out.Enabled = false;
    out.Tags = [];
    out.Counts = [];
    out.Ratios = [];
    out.Flags = [];
    M::Clear(out.Metadata);
    if !W2::ParseRequestInput(req, body, storage) { return false; }

    let field_0 = W2::StructField { Name: "UserId", Type: "uint64", MapKeyType: "", Tags: "json:\"userId,string\" query:\"userId\"", Comment: "", IsArray: false, IsMap: false };
    let value_0, ok_0 = W2::RequestFieldUint(req, storage, field_0);
    if W2::RequestFieldPresent(req, storage, field_0) && !ok_0 { return false; }
    out.UserId = value_0;

    let field_1 = W2::StructField { Name: "Slug", Type: "string", MapKeyType: "", Tags: "json:\"slug\" form:\"slug\" query:\"slug\"", Comment: "", IsArray: false, IsMap: false };
    let value_1, ok_1 = W2::RequestFieldStringChecked(req, storage, field_1);
    if W2::RequestFieldPresent(req, storage, field_1) && !ok_1 { return false; }
    out.Slug = copy(value_1);

    let field_2 = W2::StructField { Name: "Count", Type: "int64", MapKeyType: "", Tags: "json:\"count\" query:\"count\"", Comment: "", IsArray: false, IsMap: false };
    let value_2, ok_2 = W2::RequestFieldInt(req, storage, field_2);
    if W2::RequestFieldPresent(req, storage, field_2) && !ok_2 { return false; }
    out.Count = value_2;

    let field_3 = W2::StructField { Name: "Enabled", Type: "bool", MapKeyType: "", Tags: "json:\"enabled\" query:\"enabled\"", Comment: "", IsArray: false, IsMap: false };
    let value_3, ok_3 = W2::RequestFieldBool(req, storage, field_3);
    if W2::RequestFieldPresent(req, storage, field_3) && !ok_3 { return false; }
    out.Enabled = value_3;

    let field_4 = W2::StructField { Name: "Tags", Type: "string", MapKeyType: "", Tags: "json:\"tags\" query:\"tags\"", Comment: "", IsArray: true, IsMap: false };
    var values_4: const u8[:][>..] = [];
    let ok_4 = W2::RequestFieldStringArray(storage, field_4, values_4);
    if W2::RequestFieldPresent(req, storage, field_4) && !ok_4 { return false; }
    out.Tags = copy(values_4);

    let field_5 = W2::StructField { Name: "Counts", Type: "int64", MapKeyType: "", Tags: "json:\"counts\" query:\"counts\"", Comment: "", IsArray: true, IsMap: false };
    var values_5: i64[>..] = [];
    let ok_5 = W2::RequestFieldIntArray(storage, field_5, values_5);
    if W2::RequestFieldPresent(req, storage, field_5) && !ok_5 { return false; }
    out.Counts = copy(values_5);

    let field_6 = W2::StructField { Name: "Ratios", Type: "float64", MapKeyType: "", Tags: "json:\"ratios\" query:\"ratios\"", Comment: "", IsArray: true, IsMap: false };
    var values_6: f64[>..] = [];
    let ok_6 = W2::RequestFieldFloatArray(storage, field_6, values_6);
    if W2::RequestFieldPresent(req, storage, field_6) && !ok_6 { return false; }
    out.Ratios = copy(values_6);

    let field_7 = W2::StructField { Name: "Flags", Type: "bool", MapKeyType: "", Tags: "json:\"flags\" query:\"flags\"", Comment: "", IsArray: true, IsMap: false };
    var values_7: bool[>..] = [];
    let ok_7 = W2::RequestFieldBoolArray(storage, field_7, values_7);
    if W2::RequestFieldPresent(req, storage, field_7) && !ok_7 { return false; }
    out.Flags = copy(values_7);

    let field_8 = W2::StructField { Name: "Metadata", Type: "string", MapKeyType: "string", Tags: "json:\"metadata\" query:\"metadata\"", Comment: "", IsArray: false, IsMap: true };
    let ok_8 = W2::RequestFieldStringMap(storage, field_8, out.Metadata);
    if W2::RequestFieldPresent(req, storage, field_8) && !ok_8 { return false; }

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
    var storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(request, "{\"userId\":\"9\",\"slug\":\"body\",\"count\":41,\"enabled\":true,\"tags\":[\"up\",\"down\"],\"counts\":[2,4],\"ratios\":[1.25,2.5],\"flags\":[true,false],\"metadata\":{\"region\":\"east\"}}", input, storage));
    assert(input.UserId == 7 && input.Slug == "from-path");
    assert(input.Count == 41 && input.Enabled);
    assert(input.Tags.len == 2 && input.Tags[0] == "up" && input.Tags[1] == "down");
    assert(input.Counts.len == 2 && input.Counts[0] == 2 && input.Counts[1] == 4);
    assert(input.Ratios.len == 2 && input.Ratios[0] == 1.25 && input.Ratios[1] == 2.5);
    assert(input.Flags.len == 2 && input.Flags[0] && !input.Flags[1]);
    let region = input.Metadata.get("region");
    assert(region && region == "east");

    let invalid_request, invalid_status = http::parse("POST /api/echo/7/from-path?count=99 HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(invalid_status == 200);
    var invalid_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_request, "{\"count\":\"wrong\"}", input, invalid_storage));

    let absent_request, absent_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(absent_status == 200);
    var absent_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(absent_request, "{}", input, absent_storage));
    assert(input.Count == 0 && !input.Enabled);
    let absent_region = input.Metadata.get("region");
    assert(input.Tags.len == 0 && input.Counts.len == 0 && input.Ratios.len == 0 && input.Flags.len == 0 && !absent_region);

    let invalid_collection_request, invalid_collection_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(invalid_collection_status == 200);
    var invalid_collection_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_collection_request, "{\"tags\":[\"valid\",4]}", input, invalid_collection_storage));
    assert(input.Tags.len == 0);

    let query_collection_request, query_collection_status = http::parse("POST /api/echo/7/from-path?tags=unsupported HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(query_collection_status == 200);
    var query_collection_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(query_collection_request, "", input, query_collection_storage));
    print("Gotro Goose W2 generated input binding tests: ok");
}
