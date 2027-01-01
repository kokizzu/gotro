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
import W2 from "../W2";
import W2Http from "./http";
import X from "../X";

struct EchoGooseModel_rqAuth_Location {
    City: const u8[:],
}

fn BindEchoGooseModel_rqAuth_Location(node: json::Node?, out: EchoGooseModel_rqAuth_Location&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    out.City = "";
    return BindEchoGooseModel_rqAuth_LocationPatch(node, out);
}

fn BindEchoGooseModel_rqAuth_LocationPatch(node: json::Node?, out: EchoGooseModel_rqAuth_Location&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    let model_field_0 = W2::StructField { Name: "City", Type: "string", MapKeyType: "", Tags: "json:\"city\"", Comment: "", IsArray: false, IsMap: false };
    let model_value_node_0 = W2::RequestModelScalarFieldNode(node, model_field_0);
    if model_value_node_0 && !W2::RequestModelFieldIsNull(node, model_field_0) {
        let model_value_0, model_ok_0 = W2::RequestModelStringView(node, model_field_0);
        if !model_ok_0 { return false; }
        out.City = model_value_0;
    }
    return true;
}

struct EchoGooseModel_rqAuth_Preferences {
    Metadata: dictionary<const u8[:], const u8[:]>,
}

fn BindEchoGooseModel_rqAuth_Preferences(node: json::Node?, out: EchoGooseModel_rqAuth_Preferences&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    M::Clear(out.Metadata);
    return BindEchoGooseModel_rqAuth_PreferencesPatch(node, out);
}

fn BindEchoGooseModel_rqAuth_PreferencesPatch(node: json::Node?, out: EchoGooseModel_rqAuth_Preferences&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    let model_field_0 = W2::StructField { Name: "Metadata", Type: "string", MapKeyType: "string", Tags: "json:\"metadata\"", Comment: "", IsArray: false, IsMap: true };
    var valid_0 = true;
    let map_ok_0, _ = W2::RequestModelEachFieldValue(node, model_field_0) { map_node_0 =>
        if !W2::RequestModelStringMapValue(map_node_0, out.Metadata) { valid_0 = false; }
    };
    if !map_ok_0 || !valid_0 { M::Clear(out.Metadata); return false; }
    return true;
}

struct EchoGooseModel_rqAuth_FilterOptions {
    Filters: W2::StringArrayMap,
}

fn BindEchoGooseModel_rqAuth_FilterOptions(node: json::Node?, out: EchoGooseModel_rqAuth_FilterOptions&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    W2::StringArrayMapReset(out.Filters);
    return BindEchoGooseModel_rqAuth_FilterOptionsPatch(node, out);
}

fn BindEchoGooseModel_rqAuth_FilterOptionsPatch(node: json::Node?, out: EchoGooseModel_rqAuth_FilterOptions&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    let model_field_0 = W2::StructField { Name: "Filters", Type: "[]string", MapKeyType: "string", Tags: "json:\"filters\"", Comment: "", IsArray: false, IsMap: true };
    let map_ok_0 = W2::RequestModelStringArrayMap(node, model_field_0, out.Filters);
    if !map_ok_0 { return false; }
    return true;
}

struct EchoGooseModel_rqAuth_Stats {
    Counts: dictionary<const u8[:], u64>,
}

fn BindEchoGooseModel_rqAuth_Stats(node: json::Node?, out: EchoGooseModel_rqAuth_Stats&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    M::Clear(out.Counts);
    let model_field_0 = W2::StructField { Name: "Counts", Type: "uint64", MapKeyType: "string", Tags: "json:\"counts\"", Comment: "", IsArray: false, IsMap: true };
    let model_ok_0 = W2::RequestModelUintMap(node, model_field_0, out.Counts);
    if W2::RequestModelFieldNode(node, model_field_0) && !W2::RequestModelFieldIsNull(node, model_field_0) && !model_ok_0 { return false; }
    return true;
}

struct EchoGooseModel_rqAuth_Identifiers {
    Values: u64[>..],
}

fn BindEchoGooseModel_rqAuth_Identifiers(node: json::Node?, out: EchoGooseModel_rqAuth_Identifiers&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    out.Values = [];
    let model_field_0 = W2::StructField { Name: "Values", Type: "uint16", MapKeyType: "", Tags: "json:\"values\"", Comment: "", IsArray: true, IsMap: false };
    let model_ok_0 = W2::RequestModelUintArray(node, model_field_0, out.Values);
    if W2::RequestModelFieldNode(node, model_field_0) && !W2::RequestModelFieldIsNull(node, model_field_0) && !model_ok_0 { return false; }
    return true;
}

struct EchoGooseModel_rqAuth_Binary {
    Payload: u8[>..],
}

fn BindEchoGooseModel_rqAuth_Binary(node: json::Node?, out: EchoGooseModel_rqAuth_Binary&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    out.Payload = [];
    return BindEchoGooseModel_rqAuth_BinaryPatch(node, out);
}

fn BindEchoGooseModel_rqAuth_BinaryPatch(node: json::Node?, out: EchoGooseModel_rqAuth_Binary&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    let model_field_0 = W2::StructField { Name: "Payload", Type: "byte", MapKeyType: "", Tags: "json:\"payload\"", Comment: "", IsArray: true, IsMap: false };
    let model_ok_0 = W2::RequestModelBytesArray(node, model_field_0, out.Payload);
    if W2::RequestModelFieldNode(node, model_field_0) && !W2::RequestModelFieldIsNull(node, model_field_0) && !model_ok_0 { return false; }
    return true;
}

struct EchoGooseModel_rqAuth_Float32Holder {
    Values: f32[>..],
}

fn BindEchoGooseModel_rqAuth_Float32Holder(node: json::Node?, out: EchoGooseModel_rqAuth_Float32Holder&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    out.Values = [];
    return BindEchoGooseModel_rqAuth_Float32HolderPatch(node, out);
}

fn BindEchoGooseModel_rqAuth_Float32HolderPatch(node: json::Node?, out: EchoGooseModel_rqAuth_Float32Holder&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    let model_field_0 = W2::StructField { Name: "Values", Type: "float32", MapKeyType: "", Tags: "json:\"values\"", Comment: "", IsArray: true, IsMap: false };
    let model_ok_0 = W2::RequestModelFloat32Array(node, model_field_0, out.Values);
    if W2::RequestModelFieldNode(node, model_field_0) && !W2::RequestModelFieldIsNull(node, model_field_0) && !model_ok_0 { return false; }
    return true;
}

struct EchoGooseModel_rqAuth_Labels {
    Tags: const u8[:][>..],
}

fn BindEchoGooseModel_rqAuth_Labels(node: json::Node?, out: EchoGooseModel_rqAuth_Labels&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    out.Tags = [];
    let model_field_0 = W2::StructField { Name: "Tags", Type: "string", MapKeyType: "", Tags: "json:\"tags\"", Comment: "", IsArray: true, IsMap: false };
    let model_ok_0 = W2::RequestModelStringArray(node, model_field_0, out.Tags);
    if W2::RequestModelFieldNode(node, model_field_0) && !W2::RequestModelFieldIsNull(node, model_field_0) && !model_ok_0 { return false; }
    return true;
}

struct EchoGooseModel_rqAuth_Hierarchy {
    Locations: EchoGooseModel_rqAuth_Location[>..],
}

fn BindEchoGooseModel_rqAuth_Hierarchy(node: json::Node?, out: EchoGooseModel_rqAuth_Hierarchy&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    out.Locations = [];
    let model_field_0 = W2::StructField { Name: "Locations", Type: "rqAuth.Location", MapKeyType: "", Tags: "json:\"locations\"", Comment: "", IsArray: true, IsMap: false };
    var valid_0 = true;
    let model_ok_0 = W2::RequestModelEachModel(node, model_field_0) { item_node_0 =>
        var item_0 = EchoGooseModel_rqAuth_Location { .. };
        if !BindEchoGooseModel_rqAuth_Location(item_node_0, item_0) { valid_0 = false; } else { out.Locations.push(item_0); }
    };
    if W2::RequestModelFieldNode(node, model_field_0) && !W2::RequestModelFieldIsNull(node, model_field_0) && (!model_ok_0 || !valid_0) { out.Locations = []; return false; }
    return true;
}

struct EchoGooseModel_rqAuth_Directory {
    Name:      const u8[:],
    Hierarchy: EchoGooseModel_rqAuth_Hierarchy,
}

fn BindEchoGooseModel_rqAuth_Directory(node: json::Node?, out: EchoGooseModel_rqAuth_Directory&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    out.Name = "";
    out.Hierarchy = EchoGooseModel_rqAuth_Hierarchy { .. };
    let model_field_0 = W2::StructField { Name: "Name", Type: "string", MapKeyType: "", Tags: "json:\"name\"", Comment: "", IsArray: false, IsMap: false };
    let model_value_0, model_ok_0 = W2::RequestModelStringView(node, model_field_0);
    if W2::RequestModelFieldNode(node, model_field_0) && !W2::RequestModelFieldIsNull(node, model_field_0) && !model_ok_0 { return false; }
    out.Name = model_value_0;
    let model_field_1 = W2::StructField { Name: "Hierarchy", Type: "rqAuth.Hierarchy", MapKeyType: "", Tags: "json:\"hierarchy\"", Comment: "", IsArray: false, IsMap: false };
    let nested_node_1 = W2::RequestModelFieldNode(node, model_field_1);
    if nested_node_1 && !W2::RequestModelFieldIsNull(node, model_field_1) && !BindEchoGooseModel_rqAuth_Hierarchy(nested_node_1, out.Hierarchy) { return false; }
    return true;
}

struct EchoGooseModel_rqAuth_User {
    Name:     const u8[:],
    Age:      i64,
    Location: EchoGooseModel_rqAuth_Location,
}

fn BindEchoGooseModel_rqAuth_User(node: json::Node?, out: EchoGooseModel_rqAuth_User&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    out.Name = "";
    out.Age = 0;
    out.Location = EchoGooseModel_rqAuth_Location { .. };
    return BindEchoGooseModel_rqAuth_UserPatch(node, out);
}

fn BindEchoGooseModel_rqAuth_UserPatch(node: json::Node?, out: EchoGooseModel_rqAuth_User&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    let model_field_0 = W2::StructField { Name: "Name", Type: "string", MapKeyType: "", Tags: "json:\"name\"", Comment: "", IsArray: false, IsMap: false };
    let model_value_node_0 = W2::RequestModelScalarFieldNode(node, model_field_0);
    if model_value_node_0 && !W2::RequestModelFieldIsNull(node, model_field_0) {
        let model_value_0, model_ok_0 = W2::RequestModelStringView(node, model_field_0);
        if !model_ok_0 { return false; }
        out.Name = model_value_0;
    }
    let model_field_1 = W2::StructField { Name: "Age", Type: "int64", MapKeyType: "", Tags: "json:\"age\"", Comment: "", IsArray: false, IsMap: false };
    let model_value_node_1 = W2::RequestModelScalarFieldNode(node, model_field_1);
    if model_value_node_1 && !W2::RequestModelFieldIsNull(node, model_field_1) {
        let model_value_1, model_ok_1 = W2::RequestModelInt(node, model_field_1);
        if !model_ok_1 { return false; }
        out.Age = model_value_1;
    }
    let model_field_2 = W2::StructField { Name: "Location", Type: "rqAuth.Location", MapKeyType: "", Tags: "json:\"location\"", Comment: "", IsArray: false, IsMap: false };
    var valid_2 = true;
    let nested_ok_2, _ = W2::RequestModelEachFieldObject(node, model_field_2) { nested_node_2 =>
        if !BindEchoGooseModel_rqAuth_LocationPatch(nested_node_2, out.Location) { valid_2 = false; }
    };
    if !nested_ok_2 || !valid_2 { return false; }
    return true;
}

root struct EchoGooseInput {
    UserId:        u64,
    Slug:          u8[>..] = [],
    Count:         i64,
    Enabled:       bool,
    Tags:          A::StringList = A::NewStringList(),
    Counts:        i64[>..]      = [],
    Ratios:        f64[>..]      = [],
    Flags:         bool[>..]     = [],
    Metadata:      dictionary<const u8[:], const u8[:]>,
    Profile:       EchoGooseModel_rqAuth_User,
    Profiles:      EchoGooseModel_rqAuth_User[>..] = [],
    Preferences:   EchoGooseModel_rqAuth_Preferences,
    Labels:        EchoGooseModel_rqAuth_Labels,
    Hierarchy:     EchoGooseModel_rqAuth_Hierarchy,
    Directory:     EchoGooseModel_rqAuth_Directory,
    Stats:         EchoGooseModel_rqAuth_Stats,
    Counters:      dictionary<const u8[:], i64>,
    Weights:       dictionary<const u8[:], f64>,
    ActiveByName:  dictionary<const u8[:], bool>,
    IDs:           u64[>..] = [],
    Quotas:        dictionary<const u8[:], u64>,
    Ratios32:      dictionary<const u8[:], f32>,
    Identifiers:   EchoGooseModel_rqAuth_Identifiers,
    Payload:       u8[>..] = [],
    Binary:        EchoGooseModel_rqAuth_Binary,
    Ratios32Array: f32[>..] = [],
    Float32Holder: EchoGooseModel_rqAuth_Float32Holder,
    Filters:       W2::StringArrayMap,
    FilterOptions: EchoGooseModel_rqAuth_FilterOptions,
}

fn BindEchoInput(req: const http::Request&, body: const u8[:], out: EchoGooseInput&, storage: W2::ParsedRequestInput&) -> bool {
    out.UserId = 0;
    out.Slug = [];
    out.Count = 0;
    out.Enabled = false;
    out.Tags = A::NewStringList();
    out.Counts = [];
    out.Ratios = [];
    out.Flags = [];
    M::Clear(out.Metadata);
    out.Profile = EchoGooseModel_rqAuth_User { .. };
    out.Profiles = [];
    out.Preferences = EchoGooseModel_rqAuth_Preferences { .. };
    out.Labels = EchoGooseModel_rqAuth_Labels { .. };
    out.Hierarchy = EchoGooseModel_rqAuth_Hierarchy { .. };
    out.Directory = EchoGooseModel_rqAuth_Directory { .. };
    out.Stats = EchoGooseModel_rqAuth_Stats { .. };
    M::Clear(out.Counters);
    M::Clear(out.Weights);
    M::Clear(out.ActiveByName);
    out.IDs = [];
    M::Clear(out.Quotas);
    M::Clear(out.Ratios32);
    out.Identifiers = EchoGooseModel_rqAuth_Identifiers { .. };
    out.Payload = [];
    out.Ratios32Array = [];
    out.Float32Holder = EchoGooseModel_rqAuth_Float32Holder { .. };
    out.Binary = EchoGooseModel_rqAuth_Binary { .. };
    W2::StringArrayMapReset(out.Filters);
    out.FilterOptions = EchoGooseModel_rqAuth_FilterOptions { .. };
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

    let field_4 = W2::StructField { Name: "Tags", Type: "string", MapKeyType: "", Tags: "json:\"tags\" form:\"tags\" query:\"tags\"", Comment: "", IsArray: true, IsMap: false };
    let ok_4 = W2::RequestFieldStringArrayInput(req, storage, field_4, out.Tags);
    if W2::RequestFieldPresent(req, storage, field_4) && !ok_4 { return false; }

    let field_5 = W2::StructField { Name: "Counts", Type: "int64", MapKeyType: "", Tags: "json:\"counts\" form:\"counts\" query:\"counts\"", Comment: "", IsArray: true, IsMap: false };
    var values_5: i64[>..] = [];
    let ok_5 = W2::RequestFieldIntArrayInput(req, storage, field_5, values_5);
    if W2::RequestFieldPresent(req, storage, field_5) && !ok_5 { return false; }
    out.Counts = copy(values_5);

    let field_6 = W2::StructField { Name: "Ratios", Type: "float64", MapKeyType: "", Tags: "json:\"ratios\" form:\"ratios\" query:\"ratios\"", Comment: "", IsArray: true, IsMap: false };
    var values_6: f64[>..] = [];
    let ok_6 = W2::RequestFieldFloatArrayInput(req, storage, field_6, values_6);
    if W2::RequestFieldPresent(req, storage, field_6) && !ok_6 { return false; }
    out.Ratios = copy(values_6);

    let field_7 = W2::StructField { Name: "Flags", Type: "bool", MapKeyType: "", Tags: "json:\"flags\" form:\"flags\" query:\"flags\"", Comment: "", IsArray: true, IsMap: false };
    var values_7: bool[>..] = [];
    let ok_7 = W2::RequestFieldBoolArrayInput(req, storage, field_7, values_7);
    if W2::RequestFieldPresent(req, storage, field_7) && !ok_7 { return false; }
    out.Flags = copy(values_7);

    let field_8 = W2::StructField { Name: "Metadata", Type: "string", MapKeyType: "string", Tags: "json:\"metadata\" query:\"metadata\"", Comment: "", IsArray: false, IsMap: true };
    let ok_8 = W2::RequestFieldStringMap(storage, field_8, out.Metadata);
    if W2::RequestFieldPresent(req, storage, field_8) && !ok_8 { return false; }

    let field_9 = W2::StructField { Name: "Profile", Type: "rqAuth.User", MapKeyType: "", Tags: "json:\"profile\"", Comment: "", IsArray: false, IsMap: false };
    if W2::RequestFieldPresent(req, storage, field_9) {
        var valid_9 = true;
        let nested_ok_9, nested_present_9 = W2::RequestFieldEachFieldObject(storage, field_9) { nested_node_9 =>
            if !BindEchoGooseModel_rqAuth_UserPatch(nested_node_9, out.Profile) { valid_9 = false; }
        };
        if !nested_ok_9 || !nested_present_9 || !valid_9 { return false; }
    }

    let field_10 = W2::StructField { Name: "Profiles", Type: "rqAuth.User", MapKeyType: "", Tags: "json:\"profiles\"", Comment: "", IsArray: true, IsMap: false };
    var valid_10 = true;
    let ok_10 = W2::RequestFieldEachModel(storage, field_10) { item_node_10 =>
        var item_10 = EchoGooseModel_rqAuth_User { .. };
        if !BindEchoGooseModel_rqAuth_User(item_node_10, item_10) { valid_10 = false; } else { out.Profiles.push(item_10); }
    };
    if W2::RequestFieldPresent(req, storage, field_10) && (!ok_10 || !valid_10) { out.Profiles = []; return false; }

    let field_11 = W2::StructField { Name: "Preferences", Type: "rqAuth.Preferences", MapKeyType: "", Tags: "json:\"preferences\"", Comment: "", IsArray: false, IsMap: false };
    if W2::RequestFieldPresent(req, storage, field_11) {
        var valid_11 = true;
        let nested_ok_11, nested_present_11 = W2::RequestFieldEachFieldObject(storage, field_11) { nested_node_11 =>
            if !BindEchoGooseModel_rqAuth_PreferencesPatch(nested_node_11, out.Preferences) { valid_11 = false; }
        };
        if !nested_ok_11 || !nested_present_11 || !valid_11 { return false; }
    }

    let field_12 = W2::StructField { Name: "Labels", Type: "rqAuth.Labels", MapKeyType: "", Tags: "json:\"labels\"", Comment: "", IsArray: false, IsMap: false };
    if W2::RequestFieldPresent(req, storage, field_12) {
        let nested_node_12 = W2::RequestFieldJsonNode(storage, field_12);
        guard nested_node_12 else { return false; }
        if !BindEchoGooseModel_rqAuth_Labels(nested_node_12, out.Labels) { return false; }
    }

    let field_13 = W2::StructField { Name: "Hierarchy", Type: "rqAuth.Hierarchy", MapKeyType: "", Tags: "json:\"hierarchy\"", Comment: "", IsArray: false, IsMap: false };
    if W2::RequestFieldPresent(req, storage, field_13) {
        let nested_node_13 = W2::RequestFieldJsonNode(storage, field_13);
        guard nested_node_13 else { return false; }
        if !BindEchoGooseModel_rqAuth_Hierarchy(nested_node_13, out.Hierarchy) { return false; }
    }

    let field_14 = W2::StructField { Name: "Directory", Type: "rqAuth.Directory", MapKeyType: "", Tags: "json:\"directory\"", Comment: "", IsArray: false, IsMap: false };
    if W2::RequestFieldPresent(req, storage, field_14) {
        let nested_node_14 = W2::RequestFieldJsonNode(storage, field_14);
        guard nested_node_14 else { return false; }
        if !BindEchoGooseModel_rqAuth_Directory(nested_node_14, out.Directory) { return false; }
    }

    let field_15 = W2::StructField { Name: "Stats", Type: "rqAuth.Stats", MapKeyType: "", Tags: "json:\"stats\"", Comment: "", IsArray: false, IsMap: false };
    if W2::RequestFieldPresent(req, storage, field_15) {
        let nested_node_15 = W2::RequestFieldJsonNode(storage, field_15);
        guard nested_node_15 else { return false; }
        if !BindEchoGooseModel_rqAuth_Stats(nested_node_15, out.Stats) { return false; }
    }

    let field_16 = W2::StructField { Name: "Counters", Type: "int8", MapKeyType: "string", Tags: "json:\"counters\"", Comment: "", IsArray: false, IsMap: true };
    let ok_16 = W2::RequestFieldIntMap(storage, field_16, out.Counters);
    if W2::RequestFieldPresent(req, storage, field_16) && !ok_16 { return false; }

    let field_17 = W2::StructField { Name: "Weights", Type: "float64", MapKeyType: "string", Tags: "json:\"weights\"", Comment: "", IsArray: false, IsMap: true };
    let ok_17 = W2::RequestFieldFloatMap(storage, field_17, out.Weights);
    if W2::RequestFieldPresent(req, storage, field_17) && !ok_17 { return false; }

    let field_18 = W2::StructField { Name: "ActiveByName", Type: "bool", MapKeyType: "string", Tags: "json:\"activeByName\"", Comment: "", IsArray: false, IsMap: true };
    let ok_18 = W2::RequestFieldBoolMap(storage, field_18, out.ActiveByName);
    if W2::RequestFieldPresent(req, storage, field_18) && !ok_18 { return false; }

    let field_19 = W2::StructField { Name: "IDs", Type: "uint64", MapKeyType: "", Tags: "json:\"ids\" form:\"ids\" query:\"ids\"", Comment: "", IsArray: true, IsMap: false };
    var values_19: u64[>..] = [];
    let ok_19 = W2::RequestFieldUintArrayInput(req, storage, field_19, values_19);
    if W2::RequestFieldPresent(req, storage, field_19) && !ok_19 { return false; }
    out.IDs = copy(values_19);

    let field_20 = W2::StructField { Name: "Quotas", Type: "uint32", MapKeyType: "string", Tags: "json:\"quotas\"", Comment: "", IsArray: false, IsMap: true };
    let ok_20 = W2::RequestFieldUintMap(storage, field_20, out.Quotas);
    if W2::RequestFieldPresent(req, storage, field_20) && !ok_20 { return false; }

    let field_21 = W2::StructField { Name: "Ratios32", Type: "float32", MapKeyType: "string", Tags: "json:\"ratios32\"", Comment: "", IsArray: false, IsMap: true };
    let ok_21 = W2::RequestFieldFloat32Map(storage, field_21, out.Ratios32);
    if W2::RequestFieldPresent(req, storage, field_21) && !ok_21 { return false; }

    let field_22 = W2::StructField { Name: "Identifiers", Type: "rqAuth.Identifiers", MapKeyType: "", Tags: "json:\"identifiers\"", Comment: "", IsArray: false, IsMap: false };
    if W2::RequestFieldPresent(req, storage, field_22) {
        let nested_node_22 = W2::RequestFieldJsonNode(storage, field_22);
        guard nested_node_22 else { return false; }
        if !BindEchoGooseModel_rqAuth_Identifiers(nested_node_22, out.Identifiers) { return false; }
    }

    let field_23 = W2::StructField { Name: "Payload", Type: "byte", MapKeyType: "", Tags: "json:\"payload\" form:\"payload\" query:\"payload\"", Comment: "", IsArray: true, IsMap: false };
    var values_23: u8[>..] = [];
    let ok_23 = W2::RequestFieldBytesArrayInput(req, storage, field_23, values_23);
    if W2::RequestFieldPresent(req, storage, field_23) && !ok_23 { return false; }
    out.Payload = copy(values_23);

    let field_24 = W2::StructField { Name: "Binary", Type: "rqAuth.Binary", MapKeyType: "", Tags: "json:\"binary\"", Comment: "", IsArray: false, IsMap: false };
    if W2::RequestFieldPresent(req, storage, field_24) {
        let nested_node_24 = W2::RequestFieldJsonNode(storage, field_24);
        guard nested_node_24 else { return false; }
        if !BindEchoGooseModel_rqAuth_BinaryPatch(nested_node_24, out.Binary) { return false; }
    }

    let field_25 = W2::StructField { Name: "Ratios32Array", Type: "float32", MapKeyType: "", Tags: "json:\"ratios32Array\" form:\"ratios32Array\" query:\"ratios32Array\"", Comment: "", IsArray: true, IsMap: false };
    var values_25: f32[>..] = [];
    let ok_25 = W2::RequestFieldFloat32ArrayInput(req, storage, field_25, values_25);
    if W2::RequestFieldPresent(req, storage, field_25) && !ok_25 { return false; }
    out.Ratios32Array = copy(values_25);

    let field_26 = W2::StructField { Name: "Float32Holder", Type: "rqAuth.Float32Holder", MapKeyType: "", Tags: "json:\"float32Holder\"", Comment: "", IsArray: false, IsMap: false };
    if W2::RequestFieldPresent(req, storage, field_26) {
        let nested_node_26 = W2::RequestFieldJsonNode(storage, field_26);
        guard nested_node_26 else { return false; }
        if !BindEchoGooseModel_rqAuth_Float32HolderPatch(nested_node_26, out.Float32Holder) { return false; }
    }

    let field_27 = W2::StructField { Name: "Filters", Type: "[]string", MapKeyType: "string", Tags: "json:\"filters\"", Comment: "", IsArray: false, IsMap: true };
    let ok_27 = W2::RequestFieldStringArrayMap(storage, field_27, out.Filters);
    if W2::RequestFieldPresent(req, storage, field_27) && !ok_27 { return false; }

    let field_28 = W2::StructField { Name: "FilterOptions", Type: "rqAuth.FilterOptions", MapKeyType: "", Tags: "json:\"filterOptions\"", Comment: "", IsArray: false, IsMap: false };
    if W2::RequestFieldPresent(req, storage, field_28) {
        var valid_28 = true;
        let nested_ok_28, nested_present_28 = W2::RequestFieldEachFieldObject(storage, field_28) { nested_node_28 =>
            if !BindEchoGooseModel_rqAuth_FilterOptionsPatch(nested_node_28, out.FilterOptions) { valid_28 = false; }
        };
        if !nested_ok_28 || !nested_present_28 || !valid_28 { return false; }
    }

    if W2::RouteMatches(req, "*", "/api/echo/:userId/:slug") {
        out.UserId = W2::RouteParamU64(req, "*", "/api/echo/:userId/:slug", "userId");
        out.Slug = W2::RouteParam(req, "*", "/api/echo/:userId/:slug", "slug");
    }
    return true;
}

struct EchoDynamicGooseModel_rqAuth_User {
    Name:        const u8[:],
    Preferences: X::Any,
}

fn BindEchoDynamicGooseModel_rqAuth_User(node: json::Node?, out: EchoDynamicGooseModel_rqAuth_User&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    out.Name = "";
    out.Preferences = X::AnyInvalid();
    return BindEchoDynamicGooseModel_rqAuth_UserPatch(node, out);
}

fn BindEchoDynamicGooseModel_rqAuth_UserPatch(node: json::Node?, out: EchoDynamicGooseModel_rqAuth_User&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    let model_field_0 = W2::StructField { Name: "Name", Type: "string", MapKeyType: "", Tags: "json:\"name\"", Comment: "", IsArray: false, IsMap: false };
    let model_value_node_0 = W2::RequestModelScalarFieldNode(node, model_field_0);
    if model_value_node_0 && !W2::RequestModelFieldIsNull(node, model_field_0) {
        let model_value_0, model_ok_0 = W2::RequestModelStringView(node, model_field_0);
        if !model_ok_0 { return false; }
        out.Name = model_value_0;
    }
    let model_field_1 = W2::StructField { Name: "Preferences", Type: "rqAuth.Preferences", MapKeyType: "", Tags: "json:\"preferences\"", Comment: "", IsArray: false, IsMap: false };
    var any_value_1 = X::AnyInvalid();
    var any_valid_1 = true;
    var any_found_1 = false;
    let any_ok_1, _ = W2::RequestModelEachFieldObject(node, model_field_1) { any_node_1 =>
        match any_node_1.val {
            Null => {},
            Obj => {
                any_found_1 = true;
                let parsed_any_value_1, any_node_ok_1 = X::AnyFromJsonNode(any_node_1);
                if any_node_ok_1 { any_value_1 = copy(parsed_any_value_1); } else { any_valid_1 = false; }
            },
            _ => { any_valid_1 = false; },
        }
    };
    if !any_ok_1 || !any_valid_1 { return false; }
    if any_found_1 { out.Preferences = copy(any_value_1); }
    return true;
}

root struct EchoDynamicGooseInput {
    Profile: EchoDynamicGooseModel_rqAuth_User,
    Items:   X::Any,
}

fn BindEchoDynamicInput(req: const http::Request&, body: const u8[:], out: EchoDynamicGooseInput&, storage: W2::ParsedRequestInput&) -> bool {
    out.Profile = EchoDynamicGooseModel_rqAuth_User { .. };
    out.Items = X::AnyInvalid();
    if !W2::ParseRequestInput(req, body, storage) { return false; }
    let field_0 = W2::StructField { Name: "Profile", Type: "rqAuth.User", MapKeyType: "", Tags: "json:\"profile\"", Comment: "", IsArray: false, IsMap: false };
    let field_1 = W2::StructField { Name: "Items", Type: "rqAuth.Label", MapKeyType: "", Tags: "json:\"items\"", Comment: "", IsArray: true, IsMap: false };
    if W2::RequestFieldPresent(req, storage, field_0) {
        var nested_value_0 = copy(out.Profile);
        var valid_0 = true;
        let nested_ok_0, nested_present_0 = W2::RequestFieldEachFieldObject(storage, field_0) { nested_node_0 =>
            if !BindEchoDynamicGooseModel_rqAuth_UserPatch(nested_node_0, nested_value_0) { valid_0 = false; }
        };
        if !nested_ok_0 || !nested_present_0 || !valid_0 { return false; }
        out.Profile = copy(nested_value_0);
    }
    var any_value_1 = X::AnyInvalid();
    var any_found_1 = false;
    {
        let any_node_1 = W2::RequestFieldJsonNode(storage, field_1);
        if any_node_1 {
            let parsed_any_value_1, any_ok_1 = X::AnyFromJsonNode(any_node_1);
            if !any_ok_1 { return false; }
            any_value_1 = copy(parsed_any_value_1);
            any_found_1 = true;
        }
    }
    if any_found_1 { out.Items = copy(any_value_1); }
    return true;
}

struct RecursiveEchoGooseModel_rqAuth_Node {
    Value: const u8[:],
    Child: X::Any,
}

root struct RecursiveEchoGooseInput {
    Node: RecursiveEchoGooseModel_rqAuth_Node,
}

fn BindRecursiveEchoGooseModel_rqAuth_NodePatch(node: json::Node?, out: RecursiveEchoGooseModel_rqAuth_Node&) -> bool {
    guard node else { return false; }
    match node.val { Obj => {}, Null => { return true; }, _ => { return false; } }
    let model_field_0 = W2::StructField { Name: "Value", Type: "string", MapKeyType: "", Tags: "json:\"value\"", Comment: "", IsArray: false, IsMap: false };
    let model_value_node_0 = W2::RequestModelScalarFieldNode(node, model_field_0);
    if model_value_node_0 && !W2::RequestModelFieldIsNull(node, model_field_0) {
        let model_value_0, model_ok_0 = W2::RequestModelStringView(node, model_field_0);
        if !model_ok_0 { return false; }
        out.Value = model_value_0;
    }
    let model_field_1 = W2::StructField { Name: "Child", Type: "rqAuth.Node", MapKeyType: "", Tags: "json:\"child\"", Comment: "", IsArray: false, IsMap: false };
    var any_value_1 = X::AnyInvalid();
    var any_valid_1 = true;
    var any_found_1 = false;
    let any_ok_1, _ = W2::RequestModelEachFieldObject(node, model_field_1) { any_node_1 =>
        match any_node_1.val {
            Null => {},
            Obj => {
                any_found_1 = true;
                let parsed_any_value_1, any_node_ok_1 = X::AnyFromJsonNode(any_node_1);
                if any_node_ok_1 { any_value_1 = copy(parsed_any_value_1); } else { any_valid_1 = false; }
            },
            _ => { any_valid_1 = false; },
        }
    };
    if !any_ok_1 || !any_valid_1 { return false; }
    if any_found_1 { out.Child = copy(any_value_1); }
    return true;
}

fn BindRecursiveEchoInput(
    req: const http::Request&, body: const u8[:], out: RecursiveEchoGooseInput&, storage: W2::ParsedRequestInput&,
) -> bool {
    out.Node = RecursiveEchoGooseModel_rqAuth_Node { .. };
    if !W2::ParseRequestInput(req, body, storage) { return false; }
    let field_0 = W2::StructField { Name: "Node", Type: "rqAuth.Node", MapKeyType: "", Tags: "json:\"node\"", Comment: "", IsArray: false, IsMap: false };
    if W2::RequestFieldPresent(req, storage, field_0) {
        var nested_value_0 = copy(out.Node);
        var valid_0 = true;
        let nested_ok_0, nested_present_0 = W2::RequestFieldEachFieldObject(storage, field_0) { nested_node_0 =>
            if !BindRecursiveEchoGooseModel_rqAuth_NodePatch(nested_node_0, nested_value_0) { valid_0 = false; }
        };
        if !nested_ok_0 || !nested_present_0 || !valid_0 { return false; }
        out.Node = copy(nested_value_0);
    }
    return true;
}

fn main() {
    let request, status = http::parse("POST /api/echo/7/from-path?userId=8&slug=query&count=3&enabled=false HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(status == 200);
    var input = EchoGooseInput { .. };
    var storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(request, "{\"userId\":\"9\",\"slug\":\"body\",\"count\":41,\"enabled\":true,\"tags\":[\"up\",\"down\"],\"counts\":[2,4],\"ratios\":[1.25,2.5],\"flags\":[true,false],\"metadata\":{\"region\":\"east\"},\"profile\":{\"name\":\"Ada\",\"age\":37,\"location\":{\"city\":\"Bali\"}},\"profiles\":[{\"name\":\"Grace\",\"age\":29,\"location\":{\"city\":\"Bandung\"}},null],\"preferences\":{\"metadata\":{\"role\":\"admin\"}},\"labels\":{\"tags\":[\"one\",\"two\"]},\"hierarchy\":{\"locations\":[{\"city\":\"Jakarta\"},null]},\"directory\":{\"name\":\"main\",\"hierarchy\":{\"locations\":[{\"city\":\"Surabaya\"}]}},\"stats\":{\"counts\":{\"nested\":5}},\"identifiers\":{\"values\":[4,65535,null]},\"counters\":{\"up\":3,\"null\":null},\"weights\":{\"score\":1.25},\"activeByName\":{\"hero\":true},\"ids\":[0,65535,null],\"quotas\":{\"daily\":4294967295,\"empty\":null},\"ratios32\":{\"score\":1.25,\"empty\":null},\"payload\":\"AAEC/w==\",\"binary\":{\"payload\":\"BAUG\"},\"ratios32Array\":[1.25,-0.5,null],\"float32Holder\":{\"values\":[2.5,-0.25]},\"filters\":{\"state\":[\"open\",\"closed\"],\"empty\":[],\"null\":null},\"filterOptions\":{\"filters\":{\"nested\":[\"one\",\"two\"],\"empty\":[]}}}", input, storage));
    assert(input.UserId == 7 && input.Slug == "from-path");
    assert(input.Count == 41 && input.Enabled);
    var filter_state: const u8[:][>..] = [];
    var filter_state_is_nil = false;
    var filter_null: const u8[:][>..] = [];
    var filter_null_is_nil = false;
    assert(W2::StringArrayMapLen(input.Filters) == 3);
    assert(W2::StringArrayMapTryGet(input.Filters, "state", filter_state, filter_state_is_nil));
    assert(filter_state.len == 2 && filter_state[0] == "open" && filter_state[1] == "closed" && !filter_state_is_nil);
    assert(W2::StringArrayMapTryGet(input.Filters, "null", filter_null, filter_null_is_nil) && filter_null.len == 0 && filter_null_is_nil);
    var nested_filter_values: const u8[:][>..] = [];
    var nested_filter_is_nil = false;
    assert(W2::StringArrayMapLen(input.FilterOptions.Filters) == 2);
    assert(W2::StringArrayMapTryGet(input.FilterOptions.Filters, "nested", nested_filter_values, nested_filter_is_nil));
    assert(nested_filter_values.len == 2 && nested_filter_values[0] == "one" && nested_filter_values[1] == "two" && !nested_filter_is_nil);

    assert(input.Payload.len == 4 && input.Payload[0] == 0 && input.Payload[1] == 1 && input.Payload[2] == 2 && input.Payload[3] == 255);
    assert(input.Binary.Payload.len == 3 && input.Binary.Payload[0] == 4 && input.Binary.Payload[1] == 5 && input.Binary.Payload[2] == 6);
    assert(A::StringListLen(input.Tags) == 2 && A::StringListAt(input.Tags, 0) == "up" && A::StringListAt(input.Tags, 1) == "down");
    assert(input.Counts.len == 2 && input.Counts[0] == 2 && input.Counts[1] == 4);
    assert(input.Ratios.len == 2 && input.Ratios[0] == 1.25 && input.Ratios[1] == 2.5);
    assert(input.Ratios32Array.len == 3 && input.Ratios32Array[0] == 1.25 && input.Ratios32Array[1] == -0.5 && input.Ratios32Array[2] == 0.0);
    assert(input.Float32Holder.Values.len == 2 && input.Float32Holder.Values[0] == 2.5 && input.Float32Holder.Values[1] == -0.25);
    assert(input.Flags.len == 2 && input.Flags[0] && !input.Flags[1]);
    let region = input.Metadata.get("region");
    assert(region && region == "east");
    assert(input.Profile.Name == "Ada" && input.Profile.Age == 37 && input.Profile.Location.City == "Bali");
    assert(input.Profiles.len == 2 && input.Profiles[0].Name == "Grace" && input.Profiles[0].Age == 29 && input.Profiles[0].Location.City == "Bandung");
    assert(input.Profiles[1].Name.len == 0 && input.Profiles[1].Age == 0 && input.Profiles[1].Location.City.len == 0);
    assert(input.Labels.Tags.len == 2 && input.Labels.Tags[0] == "one" && input.Labels.Tags[1] == "two");
    assert(input.Hierarchy.Locations.len == 2 && input.Hierarchy.Locations[0].City == "Jakarta" && input.Hierarchy.Locations[1].City.len == 0);
    assert(input.Directory.Name == "main" && input.Directory.Hierarchy.Locations.len == 1 && input.Directory.Hierarchy.Locations[0].City == "Surabaya");
    let role = input.Preferences.Metadata.get("role");
    assert(role && role == "admin");
    let nested_count = input.Stats.Counts.get("nested");
    assert(nested_count && nested_count == 5);
    let visits = input.Counters.get("up");
    let null_visits = input.Counters.get("null");
    let weight = input.Weights.get("score");
    let active = input.ActiveByName.get("hero");
    let daily_quota = input.Quotas.get("daily");
    let empty_quota = input.Quotas.get("empty");
    let float32_score = input.Ratios32.get("score");
    let empty_float32 = input.Ratios32.get("empty");
    assert(visits && visits == 3 && null_visits && null_visits == 0);
    assert(weight && weight == 1.25 && active && active);
    assert(input.IDs.len == 3 && input.IDs[0] == 0 && input.IDs[1] == 65535 && input.IDs[2] == 0);
    assert(daily_quota && daily_quota == 4294967295 && empty_quota && empty_quota == 0);
    assert(float32_score && float32_score == 1.25 && empty_float32 && empty_float32 == 0.0);
    assert(input.Identifiers.Values.len == 3 && input.Identifiers.Values[0] == 4 && input.Identifiers.Values[1] == 65535 && input.Identifiers.Values[2] == 0);
    assert(input.Profiles[1].Location.City.len == 0);

    var duplicate_nested_string_array_map_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(request, "{\"filterOptions\":{\"filters\":{\"first\":[\"one\"]}},\"filterOptions\":{\"filters\":{\"second\":[\"two\"]}}}", input, duplicate_nested_string_array_map_storage));
    var first_nested_filter: const u8[:][>..] = [];
    var first_nested_filter_is_nil = false;
    var second_nested_filter: const u8[:][>..] = [];
    var second_nested_filter_is_nil = false;
    assert(W2::StringArrayMapLen(input.FilterOptions.Filters) == 2);
    assert(W2::StringArrayMapTryGet(input.FilterOptions.Filters, "first", first_nested_filter, first_nested_filter_is_nil));
    assert(W2::StringArrayMapTryGet(input.FilterOptions.Filters, "second", second_nested_filter, second_nested_filter_is_nil));
    assert(first_nested_filter.len == 1 && first_nested_filter[0] == "one" && !first_nested_filter_is_nil);
    assert(second_nested_filter.len == 1 && second_nested_filter[0] == "two" && !second_nested_filter_is_nil);

    var empty_nested_string_array_map_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(request, "{\"filterOptions\":{}}", input, empty_nested_string_array_map_storage));
    assert(W2::StringArrayMapLen(input.FilterOptions.Filters) == 0);

    let streamed_models_request, streamed_models_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(streamed_models_status == 200);
    var streamed_models_input = EchoGooseInput { .. };
    var streamed_models_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(
        streamed_models_request,
        "{\"items\":[{\"tags\":[\"red\",\"blue\"]},{\"tags\":[]},null]}",
        streamed_models_input, streamed_models_storage,
    ));
    let streamed_models_field = W2::StructField {
        Name:    "Items", Type: "rqAuth.Labels", MapKeyType: "", Tags: "json:\"items\"",
        Comment: "", IsArray: true, IsMap: false,
    };
    var streamed_model_count = 0;
    var streamed_models_valid = true;
    let streamed_models_ok = W2::RequestFieldEachModel(streamed_models_storage, streamed_models_field) { item_node =>
        var item = EchoGooseModel_rqAuth_Labels { .. };
        if !BindEchoGooseModel_rqAuth_Labels(item_node, item) {
            streamed_models_valid = false;
        } else if streamed_model_count == 0 {
            if item.Tags.len != 2 || item.Tags[0] != "red" || item.Tags[1] != "blue" { streamed_models_valid = false; }
        } else if streamed_model_count == 1 {
            if item.Tags.len != 0 { streamed_models_valid = false; }
        } else if item.Tags.len != 0 {
            streamed_models_valid = false;
        }
        streamed_model_count++;
    };
    assert(streamed_models_ok && streamed_models_valid && streamed_model_count == 3);

    var invalid_streamed_models_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(
        streamed_models_request, "{\"items\":[{\"tags\":[\"valid\"]},7]}",
        streamed_models_input, invalid_streamed_models_storage,
    ));
    var invalid_streamed_model_visits = 0;
    let invalid_streamed_models_ok = W2::RequestFieldEachModel(invalid_streamed_models_storage, streamed_models_field) { _ =>
        invalid_streamed_model_visits++;
    };
    assert(!invalid_streamed_models_ok && invalid_streamed_model_visits == 0);

    var duplicate_profile_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(request, "{\"profile\":{\"name\":\"Ada\",\"age\":31,\"location\":{\"city\":\"Bali\"}},\"profile\":{\"age\":32,\"location\":{\"city\":\"Jakarta\"}}}", input, duplicate_profile_storage));
    assert(input.Profile.Name == "Ada" && input.Profile.Age == 32 && input.Profile.Location.City == "Jakarta");
    var duplicate_null_profile_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(request, "{\"profile\":{\"age\":33},\"profile\":{\"age\":null}}", input, duplicate_null_profile_storage));
    assert(input.Profile.Age == 33);
    var duplicate_map_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(request, "{\"counters\":{\"first\":1},\"counters\":{\"second\":2}}", input, duplicate_map_storage));
    let first_counter = input.Counters.get("first");
    let second_counter = input.Counters.get("second");
    assert(first_counter && first_counter == 1 && second_counter && second_counter == 2);
    var duplicate_nested_map_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(request, "{\"preferences\":{\"metadata\":{\"first\":\"one\"}},\"preferences\":{\"metadata\":{\"second\":\"two\"}}}", input, duplicate_nested_map_storage));
    let first_metadata = input.Preferences.Metadata.get("first");
    let second_metadata = input.Preferences.Metadata.get("second");
    assert(first_metadata && first_metadata == "one" && second_metadata && second_metadata == "two");
    var null_nested_map_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(request, "{\"preferences\":{\"metadata\":{\"first\":\"one\"}},\"preferences\":{\"metadata\":null}}", input, null_nested_map_storage));
    assert(!M::Has(input.Preferences.Metadata, "first"));

    let null_override_request, null_override_status = http::parse("POST /api/echo/7/from-path?slug=from-query&count=12&enabled=true HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(null_override_status == 200);
    var null_override_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(null_override_request, "{\"slug\":null,\"count\":null,\"enabled\":null}", input, null_override_storage));
    assert(input.Slug == "from-path" && input.Count == 12 && input.Enabled);
    let null_string_field = W2::StructField { Name: "Slug", Type: "string", MapKeyType: "", Tags: "json:\"slug\" form:\"slug\" query:\"slug\"", Comment: "", IsArray: false, IsMap: false };
    let null_string_value, null_string_ok = W2::RequestFieldStringChecked(null_override_request, null_override_storage, null_string_field);
    assert(null_string_ok && null_string_value == "from-query");

    let invalid_request, invalid_status = http::parse("POST /api/echo/7/from-path?count=99 HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(invalid_status == 200);
    var invalid_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_request, "{\"count\":\"wrong\"}", input, invalid_storage));

    var invalid_map_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_request, "{\"counters\":{\"valid\":1,\"wrong\":\"2\"}}", input, invalid_map_storage));
    assert(!M::Has(input.Counters, "valid"));

    var invalid_uint_map_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_request, "{\"quotas\":{\"valid\":2,\"overflow\":4294967296}}", input, invalid_uint_map_storage));
    assert(!M::Has(input.Quotas, "valid"));

    var invalid_uint_array_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_request, "{\"ids\":[1,-1]}", input, invalid_uint_array_storage));
    assert(input.IDs.len == 0);

    var oversized_uint64_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_request, "{\"stats\":{\"counts\":{\"valid\":1,\"tooLarge\":9223372036854775808}}}", input, oversized_uint64_storage));
    assert(!M::Has(input.Stats.Counts, "valid"));

    var invalid_float32_map_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_request, "{\"ratios32\":{\"valid\":1.25,\"overflow\":1e100}}", input, invalid_float32_map_storage));
    assert(!M::Has(input.Ratios32, "valid"));

    var invalid_string_array_map_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_request, "{\"filters\":{\"valid\":[\"one\"],\"invalid\":[false]}}", input, invalid_string_array_map_storage));
    assert(W2::StringArrayMapLen(input.Filters) == 0);

    var invalid_nested_string_array_map_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_request, "{\"filterOptions\":{\"filters\":{\"invalid\":[false]}}}", input, invalid_nested_string_array_map_storage));
    assert(W2::StringArrayMapLen(input.FilterOptions.Filters) == 0);

    let absent_request, absent_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(absent_status == 200);
    var absent_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(absent_request, "{}", input, absent_storage));
    assert(input.Count == 0 && !input.Enabled && W2::StringArrayMapLen(input.Filters) == 0 && W2::StringArrayMapLen(input.FilterOptions.Filters) == 0);
    let absent_region = input.Metadata.get("region");
    assert(A::StringListLen(input.Tags) == 0 && input.Counts.len == 0 && input.Ratios.len == 0 && input.Flags.len == 0 && !absent_region);
    assert(input.Profile.Name.len == 0 && input.Profile.Age == 0 && input.Profile.Location.City.len == 0);
    assert(input.Profiles.len == 0);
    assert(input.Labels.Tags.len == 0 && input.Hierarchy.Locations.len == 0);
    assert(input.Directory.Name.len == 0 && input.Directory.Hierarchy.Locations.len == 0);
    assert(input.Identifiers.Values.len == 0);
    let absent_profile_role = input.Preferences.Metadata.get("role");
    assert(!absent_profile_role);
    assert(input.IDs.len == 0 && !M::Has(input.Quotas, "daily") && !M::Has(input.Ratios32, "score"));

    let query_ids_request, query_ids_status = http::parse("POST /api/echo/7/from-path?ids=5&ids=&ids=18446744073709551615&payload=65&payload=255 HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(query_ids_status == 200);
    var query_ids_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(query_ids_request, "{}", input, query_ids_storage));
    assert(input.IDs.len == 3 && input.IDs[0] == 5 && input.IDs[1] == 0 && input.IDs[2] == 18446744073709551615);
    assert(input.Payload.len == 2 && input.Payload[0] == 65 && input.Payload[1] == 255);

    let invalid_query_bytes_request, invalid_query_bytes_status = http::parse("POST /api/echo/7/from-path?payload=256 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(invalid_query_bytes_status == 200);
    var invalid_query_bytes_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_query_bytes_request, "{}", input, invalid_query_bytes_storage));
    assert(input.Payload.len == 0);

    let form_ids_request, form_ids_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: 11\r\n\r\nids=8&ids=9");
    assert(form_ids_status == 200);
    var form_ids_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(form_ids_request, "ids=8&ids=9&payload=12&payload=34", input, form_ids_storage));
    assert(input.IDs.len == 2 && input.IDs[0] == 8 && input.IDs[1] == 9);
    assert(input.Payload.len == 2 && input.Payload[0] == 12 && input.Payload[1] == 34);

    let invalid_nested_bytes_request, invalid_nested_bytes_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(invalid_nested_bytes_status == 200);
    var invalid_nested_bytes_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_nested_bytes_request, "{\"binary\":{\"payload\":\"BAU*\"}}", input, invalid_nested_bytes_storage));
    assert(input.Binary.Payload.len == 0);

    let invalid_collection_request, invalid_collection_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(invalid_collection_status == 200);
    var invalid_collection_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_collection_request, "{\"tags\":[\"valid\",4]}", input, invalid_collection_storage));
    assert(A::StringListLen(input.Tags) == 0);

    let invalid_model_collection_request, invalid_model_collection_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(invalid_model_collection_status == 200);
    var invalid_model_collection_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_model_collection_request, "{\"profiles\":[{\"name\":\"valid\"},7]}", input, invalid_model_collection_storage));
    assert(input.Profiles.len == 0);

    let invalid_model_field_request, invalid_model_field_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(invalid_model_field_status == 200);
    var invalid_model_field_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_model_field_request, "{\"profiles\":[{\"name\":\"valid\"},{\"age\":\"wrong\"}]}", input, invalid_model_field_storage));
    assert(input.Profiles.len == 0);

    let invalid_nested_array_request, invalid_nested_array_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(invalid_nested_array_status == 200);
    var invalid_nested_array_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_nested_array_request, "{\"hierarchy\":{\"locations\":[{\"city\":\"valid\"},7]}}", input, invalid_nested_array_storage));
    assert(input.Hierarchy.Locations.len == 0);

    let invalid_nested_primitive_array_request, invalid_nested_primitive_array_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(invalid_nested_primitive_array_status == 200);
    var invalid_nested_primitive_array_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_nested_primitive_array_request, "{\"labels\":{\"tags\":[\"valid\",4]}}", input, invalid_nested_primitive_array_storage));
    assert(input.Labels.Tags.len == 0);

    let invalid_nested_uint_array_request, invalid_nested_uint_array_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(invalid_nested_uint_array_status == 200);
    var invalid_nested_uint_array_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_nested_uint_array_request, "{\"identifiers\":{\"values\":[1,65536]}}", input, invalid_nested_uint_array_storage));
    assert(input.Identifiers.Values.len == 0);

    let null_model_collection_request, null_model_collection_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(null_model_collection_status == 200);
    var null_model_collection_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(null_model_collection_request, "{\"profiles\":null}", input, null_model_collection_storage));
    assert(input.Profiles.len == 0);

    let invalid_nested_request, invalid_nested_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(invalid_nested_status == 200);
    var invalid_nested_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoInput(invalid_nested_request, "{\"profile\":7}", input, invalid_nested_storage));

    let null_nested_request, null_nested_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(null_nested_status == 200);
    var null_nested_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(null_nested_request, "{\"profile\":{\"name\":null,\"age\":null}}", input, null_nested_storage));
    assert(input.Profile.Name.len == 0 && input.Profile.Age == 0 && input.Profile.Location.City.len == 0);

    let null_profile_request, null_profile_status = http::parse("POST /api/echo/7/from-path HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(null_profile_status == 200);
    var null_profile_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(null_profile_request, "{\"profile\":null}", input, null_profile_storage));
    assert(input.Profile.Name.len == 0 && input.Profile.Age == 0 && input.Profile.Location.City.len == 0);

    let query_collection_request, query_collection_status = http::parse("POST /api/echo/7/from-path?tags=first&tags[]=second&counts=3&counts=4&ratios=1.5&ratios=2.5&flags=true&flags=0 HTTP/1.1\r\nHost: example.test\r\n\r\n");
    assert(query_collection_status == 200);
    var query_collection_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(query_collection_request, "", input, query_collection_storage));
    assert(A::StringListLen(input.Tags) == 2 && A::StringListAt(input.Tags, 0) == "first" && A::StringListAt(input.Tags, 1) == "second");
    assert(input.Counts.len == 2 && input.Counts[0] == 3 && input.Counts[1] == 4);
    assert(input.Ratios.len == 2 && input.Ratios[0] == 1.5 && input.Ratios[1] == 2.5);
    assert(input.Flags.len == 2 && input.Flags[0] && !input.Flags[1]);

    let form_request, form_status = http::parse("POST /api/echo/7/from-path?tags=query&counts=1&ratios=9.5&flags=true HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/x-www-form-urlencoded\r\n\r\n");
    assert(form_status == 200);
    var form_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoInput(form_request, "tags=form+one&tags[]=form%2Btwo&counts=7&counts=8&ratios=3.5&ratios=4.5&flags=0&flags=true", input, form_storage));
    assert(A::StringListLen(input.Tags) == 2 && A::StringListAt(input.Tags, 0) == "form one" && A::StringListAt(input.Tags, 1) == "form+two");
    assert(input.Counts.len == 2 && input.Counts[0] == 7 && input.Counts[1] == 8);
    assert(input.Ratios.len == 2 && input.Ratios[0] == 3.5 && input.Ratios[1] == 4.5);
    assert(input.Flags.len == 2 && !input.Flags[0] && input.Flags[1]);

    let dynamic_request, dynamic_status = http::parse("POST /api/echo-dynamic HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(dynamic_status == 200);
    var dynamic_input = EchoDynamicGooseInput { .. };
    var dynamic_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoDynamicInput(
        dynamic_request,
        "{\"profile\":{\"name\":\"Ada\",\"tags\":[\"guitar\",\"drums\"],\"preferences\":{\"flags\":[true,false],\"metadata\":{\"theme\":\"dark\"}}},\"items\":[{\"tags\":[\"one\",\"two\"]}]}",
        dynamic_input, dynamic_storage,
    ));
    assert(dynamic_input.Profile.Name == "Ada");
    let preferences = dynamic_input.Profile.Preferences;
    assert(X::AnyKind(preferences) == X::AnyKindMap);
    let preferences_found = X::AnyKind(preferences) == X::AnyKindMap;
    let flags, flags_found = X::AnyMapGetString(preferences, "flags");
    let second_flag_value, second_flag_found = X::AnyArrayAt(flags, 1);
    let second_flag, second_flag_ok = X::AnyAsBool(second_flag_value);
    let metadata, metadata_found = X::AnyMapGetString(preferences, "metadata");
    let theme_value, theme_found = X::AnyMapGetString(metadata, "theme");
    let theme, theme_ok = X::AnyAsString(theme_value);
    assert(preferences_found && flags_found && second_flag_found && second_flag_ok && !second_flag);
    assert(metadata_found && theme_found && theme_ok && theme == "dark");
    let item_count, items_ok = X::AnyArrayLen(dynamic_input.Items);
    let first_item, first_item_found = X::AnyArrayAt(dynamic_input.Items, 0);
    let item_tags, item_tags_found = X::AnyMapGetString(first_item, "tags");
    let item_tag_count, item_tags_ok = X::AnyArrayLen(item_tags);
    assert(items_ok && item_count == 1 && first_item_found && item_tags_found && item_tags_ok && item_tag_count == 2);

    var merged_dynamic_input = EchoDynamicGooseInput { .. };
    var merged_dynamic_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoDynamicInput(dynamic_request, "{\"profile\":{\"preferences\":{\"theme\":\"dark\"}},\"profile\":{\"name\":\"Grace\"},\"profile\":{\"preferences\":null}}", merged_dynamic_input, merged_dynamic_storage));
    assert(merged_dynamic_input.Profile.Name == "Grace");
    let merged_theme_value, merged_theme_found = X::AnyMapGetString(merged_dynamic_input.Profile.Preferences, "theme");
    let merged_theme, merged_theme_ok = X::AnyAsString(merged_theme_value);
    assert(merged_theme_found && merged_theme_ok && merged_theme == "dark");

    var invalid_dynamic_input = EchoDynamicGooseInput { .. };
    var invalid_dynamic_storage = W2::ParsedRequestInput { .. };
    assert(!BindEchoDynamicInput(dynamic_request, "{\"profile\":7}", invalid_dynamic_input, invalid_dynamic_storage));
    var null_dynamic_input = EchoDynamicGooseInput { .. };
    var null_dynamic_storage = W2::ParsedRequestInput { .. };
    assert(BindEchoDynamicInput(dynamic_request, "{\"profile\":null}", null_dynamic_input, null_dynamic_storage));
    assert(null_dynamic_input.Profile.Name == "" && X::AnyKind(null_dynamic_input.Profile.Preferences) == X::AnyKindInvalid);

    let recursive_request, recursive_status = http::parse("POST /api/echo HTTP/1.1\r\nHost: example.test\r\nContent-Type: application/json\r\n\r\n");
    assert(recursive_status == 200);
    var recursive_input = RecursiveEchoGooseInput { .. };
    var recursive_storage = W2::ParsedRequestInput { .. };
    assert(BindRecursiveEchoInput(
        recursive_request,
        "{\"node\":{\"value\":\"root\",\"child\":{\"value\":\"leaf\",\"child\":{\"value\":\"deep\"}}}}",
        recursive_input, recursive_storage,
    ));
    assert(recursive_input.Node.Value == "root");
    let recursive_child_value, recursive_child_found = X::AnyMapGetString(recursive_input.Node.Child, "value");
    let recursive_child_text, recursive_child_text_ok = X::AnyAsString(recursive_child_value);
    let recursive_grandchild, recursive_grandchild_found = X::AnyMapGetString(recursive_input.Node.Child, "child");
    let recursive_grandchild_value, recursive_grandchild_value_found = X::AnyMapGetString(recursive_grandchild, "value");
    let recursive_grandchild_text, recursive_grandchild_text_ok = X::AnyAsString(recursive_grandchild_value);
    assert(recursive_child_found && recursive_child_text_ok && recursive_child_text == "leaf");
    assert(recursive_grandchild_found && recursive_grandchild_value_found && recursive_grandchild_text_ok && recursive_grandchild_text == "deep");
    print("Gotro Goose W2 generated input binding tests: ok");
}
