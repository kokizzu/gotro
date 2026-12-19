import std;
import A from "../A";
import B from "../B";
import F from "../F";
import http from "github.com/kaitk/goose-http@v0.5.10";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import I from "../I";
import L from "../L";
import M from "../M";
import S from "../S";
import X from "../X";
import W2 from "../W2";
import W2Http from "./http";

fn main() {
    let fixture = L::ReadFile("W/request_model_parity.tsv");
    assert(fixture.len > 0);
    let lines = S::Split(fixture, "\n");
    var cases = 0;
    for line in lines {
        if line.len == 0 || line[0] == '#' { continue; }
        let fields = S::Split(line, "|");
        assert(fields.len == 8);

        var ajax = X::AnyInvalid();
        if fields[5] != "-" {
            var builder = X::AnyMapBegin();
            var info = X::AnyString(fields[5]);
            assert(X::AnyMapAppendString(builder, "info", info));
            ajax = X::AnyMapFinish(builder);
        }

        var model = W2::RequestModel { .. };
        if fields[1] == "id" {
            W2::NewRequestModel_ById_ByDbActor_ByAjax(model, fields[2], fields[4], ajax);
            assert(model.Id == fields[2] && model.Uniq.len == 0);
        } else if fields[1] == "uniq" {
            W2::NewRequestModel_ByUniq_ByDbActor_ByAjax(model, fields[3], fields[4], ajax);
            assert(model.Uniq == fields[3] && model.Id.len == 0);
        } else {
            assert(false);
        }
        assert(model.DbActor == fields[4]);
        assert(!X::AnyIsValid(model.Posts) && !X::AnyIsValid(model.Level));
        let ajax_count, ajax_valid = X::AnyMapLen(model.Ajax);
        assert(ajax_valid);
        if fields[5] == "-" {
            assert(ajax_count == 0);
        } else {
            assert(ajax_count == 1);
            assert(X::AnyMapGetStringValue(model.Ajax, "info") == fields[5]);
        }
        assert(W2::RequestModelIdInt(model) == S::ToI(fields[7]));

        let request_text = str(fields[6], " /model HTTP/1.1\r\nHost: example.test\r\n\r\n");
        let req, status = http::parse(request_text);
        assert(status == 200);
        let config = W2::RequestContextConfig { Action: "/model", Now: 1700000000, .. };
        var context = W2::RequestContext { .. };
        W2::BuildRequestContext(req, "", config, context);
        assert(context.IsAjax == (fields[6] == "POST"));
        W2::RequestModelSetContext(model, context);
        assert(W2::RequestModelIsAjax(model) == (fields[6] == "POST"));
        cases++;
    }
    assert(cases == 6);
    print("Gotro Goose W.RequestModel parity: ok");
}
