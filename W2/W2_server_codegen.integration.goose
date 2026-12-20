import std;
import A from "../A";
import B from "../B";
import F from "../F";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import I from "../I";
import json;
import L from "../L";
import M from "../M";
import S from "../S";
import X from "../X";
import W2 from ".";
import W2Http from "./http";

fn main() {
    var web_path:       u8[>..] = [];
    var cli_path:       u8[>..] = [];
    var plain_web_path: u8[>..] = [];
    var port_text:      u8[>..] = [];
    assert(env("GOTRO_W2_WEB_PATH", web_path));
    assert(env("GOTRO_W2_CLI_PATH", cli_path));
    assert(env("GOTRO_W2_PLAIN_WEB_PATH", plain_web_path));
    assert(env("GOTRO_W2_HTTP_PORT", port_text));
    var port: i64 = 0;
    for byte in port_text {
        assert(byte >= '0' && byte <= '9');
        port = port * 10 + (byte - '0');
    }
    assert(port > 0 && port < 65536);

    var routes: W2::RouteSpec[>..] = [];
    routes.push(W2::RouteSpec {
        Name: "Health", Method: "GET", Path: "/health", Handler: "health_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name:        "Upload", Method: "POST", Path: "/upload", Handler: "upload_handler",
        UploadField: "rawFile", ..
    });
    var many_capture_path: u8[>..] = [];
    many_capture_path.append("/many");
    for index in 30 { many_capture_path.append("/:p"); many_capture_path.append(str(index + 1)); }
    routes.push(W2::RouteSpec {
        Name: "ManyCaptures", Method: "GET", Path: many_capture_path, Handler: "many_capture_handler", ..
    });
    var over_capture_path: u8[>..] = [];
    over_capture_path.append("/too-many");
    for index in 31 { over_capture_path.append("/:p"); over_capture_path.append(str(index + 1)); }
    routes.push(W2::RouteSpec {
        Name: "OverCaptures", Method: "GET", Path: over_capture_path, Handler: "health_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "Optional", Method: "GET", Path: "/optional/:id?", Handler: "health_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "OptionalMiddle", Method: "GET", Path: "/middle/:id?/posts", Handler: "optional_middle_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "Assets", Method: "GET", Path: "/assets/*", Handler: "asset_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "AssetThumbnail", Method: "GET", Path: "/thumbs/*filepath/thumbnail", Handler: "asset_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "VersionedAsset", Method: "GET", Path: "/files/*filepath/:version<int>/thumbnail", Handler: "asset_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "JsonPackage", Method: "GET", Path: "/package/+.json", Handler: "download_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "OptionalJsonPackage", Method: "GET", Path: "/optional-package/*.json", Handler: "download_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "Download", Method: "GET", Path: "/download/+", Handler: "download_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "InlineWildcard", Method: "GET", Path: "/inline*bar", Handler: "asset_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "InlineRequiredWildcard", Method: "GET", Path: "/required+bar", Handler: "asset_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "MultipleInlineWildcards", Method: "GET", Path: "/a*cde*g", Handler: "multiple_wildcard_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "MultipleWildcardsOptional", Method: "GET", Path: "/*v1*/optional/:id<int>?", Handler: "multiple_wildcard_optional_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "MultipleSegmentWildcards", Method: "GET", Path: "/*v1*/proxy", Handler: "multiple_wildcard_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "MultipleWildcardsInterleaved", Method: "GET", Path: "/:owner/*v1/:middle<int>/fixed*/proxy/:id<int>", Handler: "multiple_wildcard_interleaved_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "MultipleWildcardsRegexInterleaved", Method: "GET", Path: "/:owner/*v1/:middle<regex(^[A-Z]+$)>/fixed*/proxy/:id<int>", Handler: "multiple_wildcard_regex_interleaved_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "MultipleWildcardsDynamic", Method: "GET", Path: "/*v1*/proxy/:id<int>", Handler: "multiple_wildcard_dynamic_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "MultipleWildcardsRegex", Method: "GET", Path: "/*v1*/proxy/:code<regex(^[A-Z]{2}$)>", Handler: "multiple_wildcard_regex_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "EmbeddedFlight", Method: "GET", Path: "/flights/:from-:to", Handler: "embedded_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "EmbeddedFilename", Method: "GET", Path: "/files/:filename.:extension", Handler: "embedded_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "EmbeddedConstrained", Method: "GET", Path: "/flight-ids/:from<int>-:to<min(100)>", Handler: "embedded_constrained_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "EmbeddedOptionalConstrained", Method: "GET", Path: "/flight-optional-ids/:from<int>-:to<min(100)>?", Handler: "embedded_constrained_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "EmbeddedRegex", Method: "GET", Path: "/flight-codes/:from<regex(^[A-Z]{3}$)>-:to<regex(^[A-Z]{3}$)>", Handler: "embedded_constrained_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "Constrained", Method: "GET", Path: "/constrained/:id<int>", Handler: "constrained_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "RangeArgument", Method: "GET", Path: "/range-arguments/:value<range(1, 4)>", Handler: "constrained_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "LengthArgument", Method: "GET", Path: "/length-arguments/:value<minLen(2,99)>", Handler: "constrained_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "ConstraintWhitespace", Method: "GET", Path: "/constraint-space/:value<int; minLen(2)>", Handler: "constrained_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "RelativePath", Method: "GET", Path: "relative/:id<int>", Handler: "constrained_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "Date", Method: "GET", Path: "/dates/:date<datetime(2006\\-01\\-02)>", Handler: "constrained_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "CompactDate", Method: "GET", Path: "/dates/compact/:date<datetime(20060102)>", Handler: "constrained_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "DayFirstDate", Method: "GET", Path: "/dates/day-first/:date<datetime(02\\-01\\-2006)>", Handler: "constrained_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "MonthNameDate", Method: "GET", Path: "/dates/month/:date<datetime(Jan2,2006)>", Handler: "constrained_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "RFC3339Timestamp", Method: "GET", Path: "/timestamps/:value<datetime(2006-01-02T15:04:05Z07:00)>", Handler: "constrained_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "Weight", Method: "GET", Path: "/weights/:value<float>", Handler: "weight_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "OptionalInt", Method: "GET", Path: "/optional-int/:id<int>?", Handler: "optional_constrained_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "Alpha", Method: "GET", Path: "/letters/:value<alpha>", Handler: "weight_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "Guid", Method: "GET", Path: "/guids/:value<guid>", Handler: "weight_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "Bool", Method: "GET", Path: "/booleans/:value<bool>", Handler: "weight_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "Regex", Method: "GET", Path: "/codes/:value<regex(^[A-Z]{2}[0-9]+$)>", Handler: "regex_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "RegexCaseInsensitive", Method: "GET", Path: "/regex-insensitive/:value<regex((?i)^abc$)>", Handler: "regex_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "RegexInlineFlagAlternatives", Method: "GET", Path: "/regex-inline-alternatives/:value<regex((?i)^ab$|cd)>", Handler: "regex_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "RegexAlternatives", Method: "GET", Path: "/regex-alternatives/:value<regex(^AB|CD$)>", Handler: "regex_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "RegexEscapedDelimiters", Method: "GET", Path: "/symbols/:value<regex(^A\\>\\;B$)>", Handler: "regex_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "RegexWordBoundary", Method: "GET", Path: "/words/:value<regex(\\bfoo\\b)>", Handler: "regex_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "RegexInternalWordBoundary", Method: "GET", Path: "/words-internal/:value<regex(foo\\b-bar)>", Handler: "regex_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "RegexGroupedWordBoundary", Method: "GET", Path: "/words-group/:value<regex(foo(\\b)-bar)>", Handler: "regex_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "RegexInternalWordBoundaryBacktrack", Method: "GET", Path: "/words-internal-backtrack/:value<regex(foo(-bar)?\\b-bar)>", Handler: "regex_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "RegexLazyWordBoundary", Method: "GET", Path: "/words-lazy/:value<regex(^a+?\\b)>", Handler: "regex_handler", ..
    });
    routes.push(W2::RouteSpec {
        Name: "RegexInternalLazyWordBoundary", Method: "GET", Path: "/words-internal-lazy/:value<regex(a+?\\b-b)>", Handler: "regex_handler", ..
    });
    let config = W2::GeneratorConfig {
        ProjectName:     "w2-http-smoke",
        ApiPrefix:       "/api",
        GooseImportPath: "..",
        Port:            port,
        Routes:          routes,
        ..
    };
    assert(W2::GenerateGooseHttpAndCli(config, web_path, cli_path));

    var plain_routes: W2::RouteSpec[>..] = [];
    plain_routes.push(W2::RouteSpec {
        Name: "Plain", Method: "GET", Path: "/plain-date", Handler: "plain_date_handler", ..
    });
    let plain_config = W2::GeneratorConfig {
        ProjectName:     "w2-http-plain-smoke",
        ApiPrefix:       "/api",
        GooseImportPath: "..",
        Port:            port,
        Routes:          plain_routes,
        ..
    };
    assert(L::CreateFile(plain_web_path, W2::BuildWebRoutes(plain_config)));
}
