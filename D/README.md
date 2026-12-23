
# Service glossary

These short names identify database and service test/dev helpers in this
directory. This is not a list of implemented Go client adapters; several
entries have Docker fixtures only. Names may change as the helpers are split
into separate packages.

- As = Aerospike (inmem, row-based)
- Ca = Cassandra (columnar)
- Ch = Clickhouse (columnar)
- Co = Cockroachdb (row-based)
- Dg = DragonflyDB (inmem, key-value)
- Es = ElasticSearch (search-engine)
- In = Influxdb (time-series)
- Ma = MariaDB (row-based)
- Mi = Minio (blob-storage)
- Mo = MongoDB (document-based)
- Ms = MeiliSearch (search-engine)
- My = MySQL (row-based)
- Pg = PostgreSQL (row-based)
- Ql = QLDB (retired ledger; the Go adapter is historical because AWS fully shut down QLDB on 2025-07-31; [AWS shutdown list](https://docs.aws.amazon.com/general/latest/gr/full_shutdown_services.html))
- Ra = RabbitMQ (queue)
- Rd = Redis (key-value)
- Rp = RedPanda (message-queue)
- Rq = Rqlite (row-based)
- Sc = ScyllaDB (columnar)
- Su = SurrealDB (row-based)
- Ts = Typesense (search-engine)
- Tt = Tarantool (key-value, row-based)
