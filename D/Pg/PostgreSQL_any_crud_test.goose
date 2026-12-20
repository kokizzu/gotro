import std;
import A from "../../A";
import B from "../../B";
import C from "../../C";
import F from "../../F";
import I from "../../I";
import L from "../../L";
import S from "../../S";
import Dummy from "../Dummy";
import T from "../../T";
import X from "../../X";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import pg from "github.com/kaitk/goose-postgres@v0.0.10";
import tls from "SorinS/tlsgoose@v0.9.5";
import entropy from "SorinS/entropygoose@v0.9.5";
import bignum from "SorinS/bigmongoose@v0.9.5";
import asn1 from "SorinS/asn1goose@v0.9.5";
import x509 from "SorinS/x509goose@v0.9.5";
import tls.handshake;
import tls.record;
import x509.pool;
import PgTls from "./PgTls";
import Pg from ".";
import PgSession from "./Session";
import .PostgreSQL_model;
import .PostgreSQL_query_params;
import .PostgreSQL_row;
import M from "../../M";
import RamCache from "../RamCache";
import os;
import W2 from "../../W2";
import W2Http from "../../W2/http";

fn assert_any_crud_rejected(values: X::Any&) {
    var adapter = Pg::Adapter { .. };
    let insert_id, inserted, insert_errors = Pg::DoInsertAny(adapter, "records", 7, values);
    assert(insert_id == 0 && !inserted && insert_errors.len == 0);
    let forced_id, forced, forced_errors = Pg::DoForcedInsertAny(adapter, "records", 7, values);
    assert(forced_id == 0 && !forced && forced_errors.len == 0);
    let updated, update_errors = Pg::DoUpdateAny(adapter, "records", 1, 7, values);
    assert(!updated && update_errors.len == 0);
    let upsert_id, upserted, upsert_errors = Pg::DoUpsertAny(adapter, "records", 7, values);
    assert(upsert_id == 0 && !upserted && upsert_errors.len == 0);
}

fn main() {
    var invalid_key_builder = X::AnyMapBegin();
    let integer_key = X::AnyInt(1);
    let string_value = X::AnyString("invalid key");
    assert(X::AnyMapAppend(invalid_key_builder, integer_key, string_value));
    var invalid_key_values = X::AnyMapFinish(invalid_key_builder);
    assert_any_crud_rejected(invalid_key_values);

    var duplicate_builder = X::AnyMapBegin();
    let duplicate_first = X::AnyString("first");
    let duplicate_second = X::AnyString("second");
    assert(X::AnyMapAppendString(duplicate_builder, "name", duplicate_first));
    assert(X::AnyMapAppendString(duplicate_builder, "name", duplicate_second));
    var duplicate_values = X::AnyMapFinish(duplicate_builder);
    assert_any_crud_rejected(duplicate_values);

    var extension_builder = X::AnyMapBegin();
    let unsupported_extension = X::AnyExtension(42, "payload");
    assert(X::AnyMapAppendString(extension_builder, "custom", unsupported_extension));
    var unsupported_values = X::AnyMapFinish(extension_builder);
    assert_any_crud_rejected(unsupported_values);

    print("Gotro Goose PostgreSQL Any CRUD tests: ok");
}
