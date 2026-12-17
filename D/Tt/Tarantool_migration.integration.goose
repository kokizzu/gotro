import std;
import B from "../../B";
import F from "../../F";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import http.socket;
import A from "../../A";
import I from "../../I";
import S from "../../S";
import Tt from "../Tt";
import X from "../../X";

fn main() {
    var port_text: u8[>..] = [];
    assert(env("GOTRO_TARANTOOL_MIGRATION_TEST_PORT", port_text));
    var port: i64 = 0;
    for byte in port_text {
        assert(byte >= '0' && byte <= '9');
        port = port * 10 + (byte - '0');
    }
    assert(port > 0 && port < 65536);

    const fields: const Tt::TarantoolSchemaField[3] = [
        Tt::TarantoolSchemaField { name: "id", type_name: "unsigned" },
        Tt::TarantoolSchemaField { name: "name", type_name: "string" },
        Tt::TarantoolSchemaField { name: "age", type_name: "integer" },
    ];
    const changed_fields: const Tt::TarantoolSchemaField[2] = [
        Tt::TarantoolSchemaField { name: "id", type_name: "unsigned" },
        Tt::TarantoolSchemaField { name: "name", type_name: "integer" },
    ];
    const signed_fields: const Tt::TarantoolSchemaField[2] = [
        Tt::TarantoolSchemaField { name: "id", type_name: "integer" },
        Tt::TarantoolSchemaField { name: "value", type_name: "string" },
    ];
    const id_changed_fields: const Tt::TarantoolSchemaField[2] = [
        Tt::TarantoolSchemaField { name: "id", type_name: "unsigned" },
        Tt::TarantoolSchemaField { name: "value", type_name: "string" },
    ];
    const id_renamed_fields: const Tt::TarantoolSchemaField[2] = [
        Tt::TarantoolSchemaField { name: "id", type_name: "unsigned" },
        Tt::TarantoolSchemaField { name: "value", type_name: "string" },
    ];
    const indexes: const u8[:][1] = ["age"];
    const uniques: const u8[:][2] = ["name", "age"];
    let props = Tt::TarantoolTableProp {
        fields:            fields,
        engine:            "vinyl",
        unique1:           "name",
        uniques:           uniques,
        indexes:           indexes,
        auto_increment_id: true,
    };
    let changed_props = Tt::TarantoolTableProp { fields: changed_fields, engine: "vinyl" };
    let signed_props = Tt::TarantoolTableProp { fields: signed_fields, engine: "vinyl" };
    let id_changed_props = Tt::TarantoolTableProp { fields: id_changed_fields, engine: "vinyl" };
    let id_renamed_props = Tt::TarantoolTableProp { fields: id_renamed_fields, engine: "vinyl" };
    const tables: const Tt::TarantoolTableMigration[6] = [
        Tt::TarantoolTableMigration { name: "songs", props: props },
        Tt::TarantoolTableMigration { name: "fresh", props: props },
        Tt::TarantoolTableMigration { name: "changed", props: changed_props },
        Tt::TarantoolTableMigration { name: "signed", props: signed_props },
        Tt::TarantoolTableMigration { name: "idchanged", props: id_changed_props },
        Tt::TarantoolTableMigration { name: "idrenamed", props: id_renamed_props },
    ];
    var client = Tt::Client { .. };
    let connect_error = Tt::TarantoolConnect(client, "127.0.0.1", port, "", "", 2000);
    assert(connect_error.code == 0);
    var hook_count: i64 = 0;
    let migration_error = Tt::TarantoolMigrateTablesWithHooks(client, tables) { stage, space_name, _ =>
        assert(space_name.len > 0);
        assert(hook_count % 6 + 1 == stage as! i64);
        hook_count += 1;
    };
    assert(migration_error.code == 0);
    assert(hook_count == tables.len * 6);
    let check_error = Tt::TarantoolCheckTables(client, tables);
    assert(check_error.code == 0);
    const previous_indexes: const u8[:][1] = ["age"];
    let previous_index_props = Tt::TarantoolTableProp {
        fields:  fields, engine: "vinyl", unique1: "name", uniques: uniques,
        indexes: previous_indexes, auto_increment_id: true,
    };
    let desired_index_props = Tt::TarantoolTableProp {
        fields:            fields, engine: "vinyl", unique1: "name", unique3: "age",
        auto_increment_id: true,
    };
    let index_reconcile_error = Tt::TarantoolReconcileIndexes(
        client, "songs", previous_index_props, desired_index_props,
    );
    assert(index_reconcile_error.code == 0);
    let repeat_index_reconcile_error = Tt::TarantoolReconcileIndexes(
        client, "songs", previous_index_props, desired_index_props,
    );
    assert(repeat_index_reconcile_error.code == 0);
    const wrong_type_fields: const Tt::TarantoolSchemaField[3] = [
        Tt::TarantoolSchemaField { name: "id", type_name: "unsigned" },
        Tt::TarantoolSchemaField { name: "name", type_name: "string" },
        Tt::TarantoolSchemaField { name: "age", type_name: "string" },
    ];
    let wrong_type_props = Tt::TarantoolTableProp { fields: wrong_type_fields, engine: "vinyl" };
    let wrong_type_error = Tt::TarantoolCheckTable(client, "songs", wrong_type_props);
    assert(wrong_type_error.code == 22 && wrong_type_error.call == "Tarantool schema field type mismatch");
    const missing_fields: const Tt::TarantoolSchemaField[4] = [
        Tt::TarantoolSchemaField { name: "id", type_name: "unsigned" },
        Tt::TarantoolSchemaField { name: "name", type_name: "string" },
        Tt::TarantoolSchemaField { name: "age", type_name: "integer" },
        Tt::TarantoolSchemaField { name: "country", type_name: "string" },
    ];
    let missing_props = Tt::TarantoolTableProp { fields: missing_fields, engine: "vinyl" };
    let missing_error = Tt::TarantoolCheckTable(client, "songs", missing_props);
    assert(missing_error.code == 22 && missing_error.call == "Tarantool schema field missing");
    let truncate_error = Tt::TarantoolTruncateTable(client, "fresh");
    assert(truncate_error.code == 0);
    let drop_error = Tt::TarantoolDropTable(client, "fresh");
    assert(drop_error.code == 0);
    let invalid_space_error = Tt::TarantoolDropTable(client, "fresh:drop");
    assert(invalid_space_error.code == 22);
    Tt::TarantoolClose(client);
    print("Gotro Goose Tarantool migration integration test: ok");
}
