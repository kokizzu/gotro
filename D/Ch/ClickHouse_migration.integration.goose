import std;
import A from "../../A";
import hash from "github.com/kaitk/goose-hash@v0.0.4";
import http from "github.com/kaitk/goose-http@v0.5.10";
import tls from "github.com/kaitk/goose-tls@v0.0.6";
import http.client;
import S from "../../S";
import Ch from "../Ch";

fn main() {
    var port_text: u8[>..] = [];
    assert(env("GOTRO_CLICKHOUSE_HTTP_TEST_PORT", port_text));
    var port: i64 = 0;
    for byte in port_text {
        assert(byte >= '0' && byte <= '9');
        port = port * 10 + (byte - '0');
    }
    assert(port > 0 && port < 65536);

    let fields = [
        Ch::ClickHouseField { name: "id", type_name: "UInt64" },
        Ch::ClickHouseField { name: "created_at", type_name: "DateTime" },
        Ch::ClickHouseField { name: "user_id", type_name: "UInt32" },
    ];
    const orders: const u8[:][>..] = ["id"];
    let props = Ch::ClickHouseTableProp { fields: fields, orders: orders };
    const direct_orders: const u8[:][>..] = ["id"];
    let direct_props = Ch::ClickHouseTableProp {
        fields:        fields,
        engine:        "MergeTree",
        orders:        direct_orders,
        default_codec: "CODEC(LZ4)",
    };
    const tables: const Ch::ClickHouseTableMigration[2] = [
        Ch::ClickHouseTableMigration { name: "songs", props: props },
        Ch::ClickHouseTableMigration { name: "after_error", props: props },
    ];

    var session = http::session(2000);
    let direct_create_error = Ch::ClickHouseCreateTable(
        session, false, "127.0.0.1", port, "analytics", "tester", "secret", "direct", direct_props,
    );
    assert(direct_create_error.code == 0);
    let migration_error = Ch::ClickHouseMigrateTables(
        session, false, "127.0.0.1", port, "analytics", "tester", "secret", tables,
    );
    assert(migration_error.code == 62 && migration_error.call == "ClickHouse ALTER TABLE");
    let check_error = Ch::ClickHouseCheckTables(
        session, false, "127.0.0.1", port, "analytics", "tester", "secret", tables,
    );
    assert(check_error.code == 0);

    const source_columns: const u8[:][>..] = ["toDate(created_at) AS event_date", "count() AS total"];
    const partitions:     const u8[:][>..] = ["event_date"];
    let view_props = Ch::ClickHouseMaterializedViewProp {
        source_table:   "songs",
        source_columns: source_columns,
        engine:         "AggregatingMergeTree",
        partitions:     partitions,
        orders:         partitions,
    };
    let view_error = Ch::ClickHouseCreateMaterializedView(
        session, false, "127.0.0.1", port, "analytics", "tester", "secret", "daily_songs", view_props,
    );
    assert(view_error.code == 0);

    let create_error = Ch::ClickHouseUpsertTable(
        session, false, "127.0.0.1", port, "analytics", "tester", "secret", "broken", props,
    );
    assert(create_error.code == 62 && create_error.call == "ClickHouse CREATE TABLE");
    Ch::ClickHouseClose(session);
    print("Gotro Goose ClickHouse migration integration test: ok");
}
