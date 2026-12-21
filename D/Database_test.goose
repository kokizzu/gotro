import std;
import dictionary;
import A from "../A";
import B from "../B";
import D from "../D";
import F from "../F";
import I from "../I";
import M from "../M";
import X from "../X";
import S from "../S";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import json;
import os;

fn main() {
    assert(D::REDIS == "Rd");
    assert(D::SCYLLA == "Sc");
    assert(D::POSTGRE == "Pg");
    assert(D::DUMMY == "Du");
    assert(D::ARANGO == "Ar");
    assert(D::AEROSP == "As");
    assert(D::Z(" <tag> ") == "'&lt;tag&gt;'");
    assert(D::ZZ(" \"quoted\" ") == "\"&quot;quoted&quot;\"");
    assert(D::ZJ("a\"b\n") == "\"a\\\"b\\n\"");
    assert(D::ZI(-42) == "'-42'");
    assert(D::ZLIKE(" 50% <x> ") == "'%50\\% &lt;x&gt;%'");
    assert(D::ZS(" <x> ") == "' &lt;x&gt; '");
    assert(D::WhereIn(["a", "b"]) == " IN ('a','b')");
    assert(D::WhereIn(["O'Brien"]) == " IN ('O&apos;Brien')");
    assert(D::WhereInStrIds(["1", "2"]) == " IN ('1','2')");
    assert(D::WhereInIds([1, 2]) == " IN ('1','2')");

    var insert_values = dictionary<const u8[:], i64> {};
    M::Put(insert_values, "age", 42);
    M::Put(insert_values, "level", 7);
    let insert_query, insert_params = D::GenInsert("users", insert_values);
    assert(S::StartsWith(insert_query, "INSERT INTO users( "));
    assert(S::Contains(insert_query, "age") && S::Contains(insert_query, "level"));
    assert(S::Contains(insert_query, "$1, $2") && S::EndsWith(insert_query, " ) RETURNING id"));
    assert(insert_params.len == 2 && contains(insert_params, 42) && contains(insert_params, 7));

    var update_values = dictionary<const u8[:], const u8[:]> {};
    M::Put(update_values, "display_name", "Maya");
    let update_id_query, update_id_params = D::GenUpdateId("users", 42, update_values);
    assert(update_id_query == "UPDATE users SET display_name = $1 WHERE id = 42");
    assert(update_id_params.len == 1 && update_id_params[0] == "Maya");

    var update_count_values = dictionary<const u8[:], i64> {};
    M::Put(update_count_values, "count", 3);
    let update_where_generic_query, update_where_generic_params = D::GenUpdateWhere("users", "active = true", update_count_values);
    assert(update_where_generic_query == "UPDATE users SET count = $1 WHERE active = true");
    assert(update_where_generic_params.len == 1 && update_where_generic_params[0] == 3);

    var update_where_values = dictionary<const u8[:], const u8[:]> {};
    M::Put(update_where_values, "unique_id", "");
    M::Put(update_where_values, "display_name", "Maya");
    let update_where_query, update_where_params = D::GenUpdateWhereStrings("users", "id = 7", update_where_values);
    assert(update_where_query == "UPDATE users SET display_name = $1 WHERE id = 7");
    assert(update_where_params.len == 1 && update_where_params[0] == "Maya");
    let update_id_strings_query, update_id_strings_params = D::GenUpdateIdStrings("users", 42, update_where_values);
    assert(update_id_strings_query == "UPDATE users SET display_name = $1 WHERE id = 42");
    assert(update_id_strings_params.len == 1 && update_id_strings_params[0] == "Maya");

    var no_strings:  const u8[:][>..] = [];
    var no_integers: i64[>..]         = [];
    assert(D::WhereIn(no_strings) == " IN ('')");
    assert(D::WhereInStrIds(no_strings) == " IN ('0')");
    assert(D::WhereInIds(no_integers) == " IN ('0')");
    print("Gotro Goose D query helper tests: ok");
}
