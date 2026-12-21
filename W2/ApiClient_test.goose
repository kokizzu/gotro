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

fn main() {
    var input_fields: W2::StructField[>..] = [];
    input_fields.push(W2::StructField { Name: "UserId", Type: "uint64", Tags: "json:\"userId,string\"", .. });
    input_fields.push(W2::StructField { Name: "Filter", Type: "string", Tags: "json:\"filter,omitempty\"", IsPointer: true, .. });
    input_fields.push(W2::StructField { Name: "LocalProfile", Type: "LocalProfile", Tags: "json:\"localProfile\"", .. });

    var output_fields: W2::StructField[>..] = [];
    output_fields.push(W2::StructField { Name: "Profile", Type: "example.Profile", Tags: "json:\"profile\"", .. });
    output_fields.push(W2::StructField { Name: "Hidden", Type: "string", Tags: "json:\"-\"", .. });

    var profile_fields: W2::StructField[>..] = [];
    profile_fields.push(W2::StructField { Name: "DisplayName", Type: "string", Tags: "json:\"displayName,omitempty\"", .. });
    profile_fields.push(W2::StructField { Name: "Count", Type: "int64", Tags: "json:\"count,string\"", .. });
    profile_fields.push(W2::StructField { Name: "Aliases", Type: "string", Tags: "json:\"aliases\"", IsArray: true, ArrayElementIsPointer: true, .. });
    profile_fields.push(W2::StructField { Name: "OptionalAliases", Type: "string", Tags: "json:\"optionalAliases\"", IsArray: true, IsPointer: true, .. });

    var models: W2::ModelSpec[>..] = [];
    models.push(W2::ModelSpec { Name: "example.Profile", Fields: profile_fields });
    var api_client_models: W2::ModelSpec[>..] = [];
    api_client_models.push(W2::ModelSpec { Name: "LocalProfile", Fields: profile_fields, IsDomain: true });
    var routes: W2::RouteSpec[>..] = [];
    let no_strings:       const u8[:][>..]   = [];
    let no_errors:        W2::ErrorSpec[>..] = [];
    let no_third_parties: const u8[:][>..]   = [];
    routes.push(W2::RouteSpec { Name: "GetProfile", Method: "*", Path: "/profiles/:userId/:slug?", Handler: "getProfile", InputFields: input_fields, OutputFields: output_fields, ApiClientInputFields: input_fields, Reads: no_strings, Writes: no_strings, Statistics: no_strings, Dependencies: no_strings, Errors: no_errors });
    let config = W2::GeneratorConfig { ProjectName: "example", ApiPrefix: "/api", UpdatedAt: 0, Port: 8080, Routes: routes, Models: models, ApiClientModels: api_client_models, ThirdParties: no_third_parties };

    let javascript = W2::BuildApiClient(config);
    assert(find(javascript, "\"GetProfile\": \"/profiles/:userId/:slug?\"") >= 0);
    assert(find(javascript, "function parseLosslessJSON") >= 0);
    assert(find(javascript, "function stringifyApiInput") >= 0);
    assert(find(javascript, "credentials: \"same-origin\"") >= 0);

    let declarations = W2::BuildApiClientTypes(config);
    assert(find(declarations, "userId: string;") >= 0);
    assert(find(declarations, "slug?: string | number | bigint;") >= 0);
    assert(find(declarations, "filter?: string | null;") >= 0);
    assert(find(declarations, "profile: ApiModel_example_Profile;") >= 0);
    assert(find(declarations, "localProfile?: ApiDomain_LocalProfileInput;") >= 0);
    assert(find(declarations, "hidden") < 0);
    assert(find(declarations, "displayName?: string;") >= 0);
    assert(find(declarations, "count: string;") >= 0);
    assert(find(declarations, "aliases: (string | null)[];") >= 0);
    assert(find(declarations, "optionalAliases: string[] | null;") >= 0);
    assert(find(declarations, "export interface ApiDomain_LocalProfileInput") >= 0);
    assert(find(declarations, "GetProfile(input: ApiGetProfileInput") >= 0);
    assert(W2::GenerateApiClient(config, "/tmp/gotro-w2-api-client-01a11528.js", "/tmp/gotro-w2-api-client-01a11528.d.ts"));
    print("Gotro Goose W2 API client codegen: ok");
}
