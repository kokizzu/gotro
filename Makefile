.PHONY: verify-tarantool-stack verify-core test-clickhouse-pool test-clickhouse-native-json-parity test-redis-any-map-parity test-redis-get-int-parity test-map-accessor-parity test-map-pretty-parity test-map-float-json-parity test-m-from-json-number-parity test-m-any-key-parity test-m-any-set-parity test-l test-goose-struct-mapper test-goose-struct-mapper-raw-message update-goose-struct-mapper-fixtures test-w2-graphql test-w2-parity test-w2-net-http test-w2-ajax-parity test-w2-posts-parity test-w2-args-parity test-w2-session test-w2-diagnostics-parity test-w2-api-client-codegen test-w2-float32-constraint-parity test-w2-datetime-constraint-parity test-w2-http-client-redirect test-w2-http-client-socks5 test-w2-legacy-globals-parity test-x-any-array-conversion-parity test-x-any-array-set-parity test-x-any-object-array-parity test-x-any-map-decoder-parity test-x-any-array-decoder-parity test-x-any-yaml-parity test-x-any-json-pretty-parity test-x-any-json-parity test-x-any-json-parse-parity test-x-any-json-node-parity test-x-any-json5-parity test-x-any-msgp-decode-parity test-json-number-parity test-go-any-array-benchmark test-crypto-aes-gcm test-w2-js-client test-w2-example-api-client verify-goose-port verify-dependency-security status-changed-files commit-push pullpush goose-version goose-fetch goose-check goose-test goose-test-file goose-test-integration goose-test-tarantool-pool goose-test-w2-http goose-test-clickhouse-native-integration goose-test-clickhouse-http-pool goose-test-postgres-integration goose-test-postgres-pool test-postgres-array-params test-postgres-base test-postgres-metadata-queries test-postgres-model test-postgres-query-params test-postgres-row goose-test-redis goose-test-redis-cluster goose-test-redis-cluster-pool goose-test-redis-pool goose-format goose-format-file goose-format-check goose-check-any-array-benchmark goose-check-any-array-set-benchmark goose-repo-state goose-fetch-primary goose-publish-check goose-stage goose-review goose-commit goose-push generate-goose-unicode-case benchmark-z-go benchmark-z-goose benchmark-z-template benchmark-goose-any benchmark-go-any-array benchmark-goose-any-array-set benchmark-go-any-array-set benchmark-goose-any-array-set
.NOTPARALLEL: benchmark-z-template
.PHONY: test-x-any-time-parity
.PHONY: test-x-any-msgp-typed-map-array-parity test-x-any-msgp-typed-slice-parity test-x-any-msgp-nested-slice-parity test-x-any-msgp-slice-map-parity test-x-any-msgp-fixed-array-parity
.PHONY: test-x-any-msgp-typed-map-array-decode-parity
.PHONY: test-x-any-json-typed-map-array-parity
.PHONY: test-time-iso-parity
.PHONY: test-dummy-session-parity
.PHONY: test-d-adapter-names-parity
.PHONY: test-d-quote-alias-parity
.PHONY: test-postgres-session-parity test-postgres-query-cache-parity
.PHONY: test-postgres-any-crud-parity
.PHONY: test-ramcache-prefix-parity
.PHONY: test-ramcache-ttl-parity
.PHONY: test-ramcache-parity
.PHONY: test-meili-task-terminal-parity
.PHONY: test-string-numeric-parity
.PHONY: test-s-quotes-parity
.PHONY: test-a-array-parity
.PHONY: test-i-integer-parity
.PHONY: test-basic-formatting-parity
.PHONY: test-l-file-parity
# Go/Goose parity for the in-memory Dummy session's typed value helpers.
test-dummy-session-parity:
	go test -count=1 ./D -run '^TestDummySession'
	$(MAKE) -s goose-test-file TEST_FILE=D/Dummy/Dummy_test.goose

# Match Go's exported adapter-name constants in Goose D.
test-d-adapter-names-parity:
	go test -count=1 ./D -run '^TestAdapterNameConstants$$'
	$(MAKE) -s goose-test-file TEST_FILE=D/Database_test.goose

# Verify Goose D's default SQL-escape aliases against Go D's public aliases.
test-d-quote-alias-parity:
	go test -count=1 ./D -run '^TestQuoteAliases$$'
	$(MAKE) -s goose-test-file TEST_FILE=D/Database_test.goose

# Full focused Go/Goose parity check for RamCache behavior.
test-ramcache-parity:
	go test -count=1 ./D -run '^TestRamCache(DebugEvents|DebugToggleConcurrent|DeletePrefix|DeleteWhere|PerEntryTTL|ExpiredEntryRemainsUntilRead|TypedHelpers|KeyLengthBoundary|ShardedCapacityEviction|OverwriteEvictionGeneration|DeleteMarkerConsumesShardCapacity|ShardRingWrapGap|ShardRingWrapAfterGrowth|OversizedMarkerEvictsShard)$$'
	$(MAKE) -s goose-test-file TEST_FILE=D/ramcache_test.goose

# Backward-compatible focused target names run the complete parity check.
test-ramcache-prefix-parity test-ramcache-ttl-parity: test-ramcache-parity

# Go SDK reference and Goose status parsing for terminal Meilisearch failures.
test-meili-task-terminal-parity:
	go test -count=1 ./D/Ms -run '^TestWaitForTaskReturnsFailedTerminalTask$$'
	$(MAKE) -s goose-test-file TEST_FILE=D/Ms/Meilisearch_test.goose

.PHONY: test-meili-typed-input-parity
# Compare Go SDK wire behavior with Goose typed inputs and the local HTTP peer.
test-meili-typed-input-parity:
	go test -count=1 ./D/Ms -run '^TestMeiliTypedInputSDKBehavior$$'
	$(MAKE) -s goose-test-file TEST_FILE=D/Ms/Meilisearch_test.goose
	$(MAKE) -s goose-test-meili-integration

.PHONY: test-elasticsearch-ping-parity
# Verify Go Connect1 and Goose EsPing against local Elasticsearch peers.
test-elasticsearch-ping-parity:
	go test -count=1 ./D/Es/parity
	$(MAKE) -s goose-test-file TEST_FILE=D/Es/Elasticsearch_test.goose
	$(MAKE) -s goose-test-elasticsearch-integration

# Shared Go/Goose regression tests for array helper edge cases.
test-a-array-parity:
	go test -count=1 ./A
	$(MAKE) -s goose-test-file TEST_FILE=A/Array_test.goose

# Go/Goose parity for integer conversion and formatting boundaries.
test-i-integer-parity:
	go test -count=1 ./I
	$(MAKE) -s goose-test-file TEST_FILE=I/Integer_test.goose

# Go/Goose parity for boolean, character, and floating-point format helpers.
test-basic-formatting-parity:
	go test -count=1 ./B ./C ./F
	$(MAKE) -s goose-test-file TEST_FILE=B/Bool_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=C/Char_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=F/Float_test.goose

# Go/Goose parity for file helpers and chunked line scanning.
test-l-file-parity:
	go test -count=1 ./L
	$(MAKE) -s goose-test-file TEST_FILE=L/File_test.goose

# Go oracle and Goose coverage for numeric string parser boundaries.
test-string-numeric-parity:
	go test -count=1 ./S -run '^TestNumericAndJsonHelpers$$'
	$(MAKE) -s goose-test-file TEST_FILE=S/String_test.goose

# Go/Goose parity for SQL/JSON quoting across invalid UTF-8 and Unicode separators.
test-s-quotes-parity:
	go test -count=1 ./S -run '^(TestJsonQuotes|TestQuoteEscapingPreservesInvalidUTF8AndSeparators|TestSanitizeHelpers)$$'
	$(MAKE) -s goose-test-file TEST_FILE=S/String_test.goose

.PHONY: test-w2-mail
.PHONY: test-w2-session
.PHONY: test-w2-query-parity
.PHONY: test-w2-args-parity
verify-tarantool-stack:
	bash ./scripts/verify-tarantool-stack.sh

.PHONY: test-tarantool-migration-hooks
# Focused Go migration-hook order test against the disposable Tarantool container.
test-tarantool-migration-hooks:
	go test -count=1 ./D/Tt -run '^TestMigrationHookOrder$$'

.PHONY: test-tarantool-index-reconcile
# Focused Go index reconciliation validation and disposable-database integration tests.
test-tarantool-index-reconcile:
	go test -count=1 ./D/Tt -run '^Test(IsNoSuchTarantoolIndex|TarantoolIndexReconcileValidation|TarantoolReconcileIndexes)$$'

.PHONY: test-tarantool-table-operations
# Go DropTable/TruncateTable integration coverage against disposable Tarantool.
test-tarantool-table-operations:
	go test -count=1 ./D/Tt -run '^TestTarantoolTableOperations$$'

.PHONY: test-tarantool-column-metadata-parity
test-tarantool-column-metadata-parity:
	go test -count=1 ./D/Tt -run '^TestTarantoolColumnMetadataRejectsEmptyMap$$'
	$(MAKE) -s goose-test-file TEST_FILE=D/Tt/Tarantool_test.goose

.PHONY: test-tarantool-call-any-parity
test-tarantool-call-any-parity:
	go test -count=1 ./X -run '^TestGoTarantoolCallArgumentArrayWireFixture$$'
	$(MAKE) -s goose-test-file TEST_FILE=D/Tt/Tarantool_test.goose

verify-core:
	bash ./scripts/verify-core.sh

# Service-free tests for the Go ClickHouse pool adapter.
test-clickhouse-pool:
	go test D/Ch/clickhouse_adapter.go D/Ch/clickhouse_adapter_test.go

# Go/Goose JSON parity for nested ClickHouse JSON result values.
test-clickhouse-native-json-parity:
	go test -count=1 ./D/Ch -run '^TestClickHouse(NestedTupleMap|ArrayMapTuple|ArrayMapNested|ArrayMapTupleArrays|ArrayMapTupleFieldArrays|ArrayMapNestedTupleFields|ArrayTupleNestedArrayTuple|DeepArrayTuple|FourLevelArrayTuple|FiveLevelArrayTuple)JSONParity$$'

# Time, Redis, W2, and template tests are grouped in make modules.
include make/time.mk
include make/redis.mk
include make/z.mk
include make/w2.mk
include make/cache-cleanup.mk
include make/goose-test-fixtures.mk

# Shared Go/Goose coverage for scalar, nested map, and array getters.
test-map-accessor-parity:
	go test -count=1 ./M -run '^TestSX(PrimitiveGettersMoreBranches|NestedAndArrayGetters|NestedAndArrayGettersMoreBranches|GetIntArrJSONFixture)$$'
	$(MAKE) -s goose-test-file TEST_FILE=M/Map_test.goose

# Go/Goose parity for dynamic SX.FromJson number types and merge behavior.
test-m-from-json-number-parity:
	go test -count=1 ./M -run '^TestSX(_FromJson|FromJsonDynamicNumberKinds)$$'
	$(MAKE) -s goose-test-file TEST_FILE=M/Map_test.goose

# Go/Goose parity for typed and dynamic-map key listing and integer-key conversion.
test-m-any-key-parity:
	go test -count=1 ./M -run '^(TestSXKeyCollections|TestTypedMapKeys|TestIXToSXKeyBoundaries|TestIntegerMapKeysConcatParity)$$'
	$(MAKE) -s goose-test-file TEST_FILE=M/Map_test.goose

# Go/Goose parity for setting values in explicit dynamic maps.
test-m-any-set-parity:
	go test -count=1 ./M -run '^TestSXSet$$'
	$(MAKE) -s goose-test-file TEST_FILE=M/Map_test.goose

# Go oracle and Goose tests for M.SX.Pretty and custom dynamic formatting.
test-map-pretty-parity:
	go test -count=1 ./M -run '^TestSXPretty(Fixture|TimestampFixture|Func)$$'
	$(MAKE) -s goose-test-file TEST_FILE=M/Map_test.goose

# Go/Goose error behavior for non-finite JSON float-map values.
test-map-float-json-parity:
	go test -count=1 ./X -run '^TestNonFiniteJSONMapConverters$$'
	$(MAKE) -s goose-test-file TEST_FILE=M/Map_test.goose

.PHONY: test-map-json-escaping-parity
# Go/Goose string escaping parity for typed map JSON serializers.
test-map-json-escaping-parity:
	go test -count=1 ./M -run '^TestSSJSONStringEscaping$$'
	$(MAKE) -s goose-test-file TEST_FILE=M/Map_test.goose

.PHONY: test-map-scylla-parity
# Go/Goose deterministic Scylla string-map serialization order.
test-map-scylla-parity:
	go test -count=1 ./M -run '^TestSSAndSBUtilities$$'
	$(MAKE) -s goose-test-file TEST_FILE=M/Map_test.goose

# Go logging and caller inspection helpers.
test-l:
	go test ./L
	$(MAKE) -s goose-test-file TEST_FILE=L/File_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=L/CallSite_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=L/log_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=L/Process_test.goose

# Go generator and compiled Goose tests for reflection-free struct mapper tags.
test-goose-struct-mapper:
	go test ./M -run '^(TestGenerateGooseStructMapperSourceOmitZeroTypedSlices|TestGooseStructMapperJSONOmitZeroTypedSlicesOracle|TestGenerateGooseStructMapperSourceRawMessageOptions|TestGooseStructMapperJSONRawMessageOmitOracle|TestGenerateGooseStructMapperSourcePointerChainOmitOptions|TestGenerateGooseStructMapperSourcePointerChainOmitZeroIgnoresInnerMethods|TestGooseStructMapperJSONPointerChainOmitOracle)'
	go test ./M -run '^(TestGenerateGooseStructMapperSourceOmitZeroSliceCollections|TestGooseStructMapperJSONOmitZeroSliceCollectionsOracle)'
	go test ./M -run '^(TestGenerateGooseStructMapperSource|TestGenerateGooseStructMapperSourcePointerChains|TestGenerateGooseStructMapperSourceOmitEmpty|TestGenerateGooseStructMapperSourceStringOption|TestGooseStructMapperJSONStringOptionOracle|TestGenerateGooseStructMapperSourceOmitZero|TestGenerateGooseStructMapperSourceOmitZeroStructs|TestGenerateGooseStructMapperSourceOmitZeroCompositeArrays|TestGooseStructMapperJSONOmitZeroCompositeArraysOracle|TestGooseStructMapperJSONOmitZeroPointerArraysOracle|TestGooseStructMapperJSONOmitZeroNullablePointerArraysOracle|TestGooseStructMapperJSONOmitZeroNativeSliceArraysOracle|TestGenerateGooseStructMapperSourceRejectsUnsupportedOmitZero|TestGenerateGooseStructMapperSourceOmitZeroNamedTypes|TestGenerateGooseStructMapperSourceOmitZeroArrays|TestGenerateGooseStructMapperSourceTimeTime|TestGooseStructMapperJSONOmitZeroOracle|TestGooseStructMapperJSONCaseInsensitiveFieldOracle|TestGenerateGooseStructMapperJSONCaseInsensitiveCollision|TestGenerateGooseStructMapperSourceRejectsUnsupportedInput|TestGenerateGooseStructMapperIntegerMapKeys|TestGenerateGooseStructMapperIntegerMapKeyWidths|TestGoStructMapperEmbeddedFieldOracle|TestGoStructMapperIntegerMapKeyOracle)'
	$(MAKE) -s goose-test-file TEST_FILE=M/StructMapper_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=M/StructMapperStringOption_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=M/StructMapperOmitZero_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=M/StructMapperOmitZeroStruct_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=M/StructMapperOmitZeroArray_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=X/Conversion_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=M/StructMapperCollections_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=M/StructMapperMsgpack_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=M/StructMapperCrypto_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=M/StructMapperTime_test.goose

# Focused Go/Goose verification for direct json.RawMessage nil and omit semantics.
test-goose-struct-mapper-raw-message:
	go test ./M -run '^(TestGenerateGooseStructMapperSourceRawMessageOptions|TestGooseStructMapperJSONRawMessageOmitOracle|TestGenerateGooseStructMapperSourceTimeTime)'
	$(MAKE) -s goose-test-file TEST_FILE=M/StructMapperTime_test.goose

# Goose PostgreSQL array parameter text matches lib/pq's pq.Array encodings.
test-postgres-array-params:
	go test -count=1 ./D/Pg -run '^TestPQArrayParameterTextOracle$$'
	$(MAKE) -s goose-test-file TEST_FILE=D/Pg/PostgreSQL_test.goose

.PHONY: test-postgres-numeric-parity
# Go and Goose exact PostgreSQL NUMERIC query helpers and wire integration.
test-postgres-numeric-parity:
	go test -count=1 ./D/Pg -run '^TestPostgreSQLNumeric(Text|Checked)$$'
	$(MAKE) -s goose-test-file TEST_FILE=D/Pg/PostgreSQL_test.goose
	$(MAKE) -s goose-test-postgres-integration

# Go oracle and Goose tests for PostgreSQL Base JSON data accessors.
test-postgres-base:
	go test -count=1 ./D/Pg
	$(MAKE) -s goose-test-file TEST_FILE=D/Pg/PostgreSQL_test.goose

# Go/Goose PostgreSQL parameter and CRUD parity for heterogeneous X::Any values.
test-postgres-any-crud-parity:
	go test -count=1 ./D/Pg -run '^(TestPostgreSQLDynamicCRUDValues|TestPQTimestampParameterTextOracle)$$'
	$(MAKE) -s goose-test-file TEST_FILE=D/Pg/PostgreSQL_any_crud_test.goose
	$(MAKE) -s goose-test-postgres-integration

.PHONY: test-postgres-tx-dynamic-projections
# Focused transaction tests for PostgreSQL dynamic projection parity.
test-postgres-tx-dynamic-projections:
	go test -count=1 ./D/Pg -run '^TestPostgreSQLTxDynamicProjectionAllShapes$$'

.PHONY: test-postgres-dynamic-projection-parity
# Go's json.Number oracle and Goose JSON-tree/X::Any PostgreSQL projection integration.
test-postgres-dynamic-projection-parity:
	go test -count=1 ./D/Pg -run '^TestPostgreSQLDynamicProjection'
	$(MAKE) -s goose-test-file TEST_FILE=X/Conversion_test.goose
	$(MAKE) -s goose-test-file TEST_FILE=D/Pg/PostgreSQL_test.goose
	$(MAKE) -s goose-test-postgres-integration

.PHONY: test-postgres-tsv
# Focused PostgreSQL TSV output and error-contract tests.
test-postgres-tsv:
	go test -count=1 ./D/Pg -run '^TestPostgreSQLTSVHelpers$$'

# Focused Go regression tests for PostgreSQL metadata lookups and wrappers.
test-postgres-metadata-queries:
	go test -count=1 ./D/Pg -run '^(TestPostgreSQL(MetadataQueriesChecked|TxMetadataQueriesChecked|TxLegacyScalarHelpers|MetadataLegacyWrappersUseBoundQueries)|TestRowNonDataSQLNullBindings)$$'

# Go/Goose PostgreSQL session conversion, increment, and error-contract parity.
test-postgres-session-parity:
	go test -count=1 ./D/Pg -run '^TestPostgreSession'
	$(MAKE) -s goose-test-postgres-integration

test-postgres-query-cache-parity:
	go test -count=1 ./D/Pg -run '^TestPostgreSQL(CachedScalar|CustomTTLScalar)CheckedParity$$|^TestPostgreSQLCachedCollectionCacheKeysParity$$|^TestPostgreSQLCachedTypedCollectionsCheckedParity$$|^TestPostgreSQLCachedDynamicProjectionCheckedParity$$'
	$(MAKE) -s goose-test-file TEST_FILE=D/Pg/PostgreSQL_test.goose

# Go oracle and Goose tests for PostgreSQL field/table query metadata.
test-postgres-model:
	go test -count=1 ./D/Pg -run 'Test(FieldModel|TableModel)'
	$(MAKE) -s goose-test-file TEST_FILE=D/Pg/PostgreSQL_model_test.goose

# Go oracle and Goose tests for PostgreSQL query parameter SQL builders.
test-postgres-query-params:
	go test -count=1 ./D/Pg -run '^TestQueryParams'
	$(MAKE) -s goose-test-file TEST_FILE=D/Pg/PostgreSQL_query_params_test.goose

# Go/Goose parity for explicit PostgreSQL Row state and field mutations.
test-postgres-row:
	go test -count=1 ./D/Pg -run '^TestRow'
	$(MAKE) -s goose-test-file TEST_FILE=D/Pg/PostgreSQL_row_test.goose

# Regenerate the checked-in Goose fixtures from the struct mapper.
update-goose-struct-mapper-fixtures:
	UPDATE_GOOSE_MAPPER_FIXTURES=1 go test ./M -run '^TestUpdateGooseStructMapperFixtures$$'
	$(MAKE) -s goose-format-file GOOSE_FILE=M/StructMapper_test.goose
	$(MAKE) -s goose-format-file GOOSE_FILE=M/StructMapperStringOption_test.goose
	$(MAKE) -s goose-format-file GOOSE_FILE=M/StructMapperOmitZero_test.goose
	$(MAKE) -s goose-format-file GOOSE_FILE=M/StructMapperOmitZeroStruct_test.goose
	$(MAKE) -s goose-format-file GOOSE_FILE=M/StructMapperOmitZeroArray_test.goose
	$(MAKE) -s goose-format-file GOOSE_FILE=M/StructMapperCollections_test.goose
	$(MAKE) -s goose-format-file GOOSE_FILE=M/StructMapperMsgpack_test.goose
	$(MAKE) -s goose-format-file GOOSE_FILE=M/StructMapperCrypto_test.goose
	$(MAKE) -s goose-format-file GOOSE_FILE=M/StructMapperTime_test.goose

# Exact JSON number tokens are checked against Go and Goose from one fixture.
test-json-number-parity:
	go test -count=1 ./S
	$(MAKE) -s goose-test-file TEST_FILE=S/JsonNumberParity_test.goose

.PHONY: test-s-json-string-parity
# Go/Goose decoding parity for invalid UTF-8 and unpaired JSON surrogates.
test-s-json-string-parity:
	go test -count=1 ./S -run '^TestJSONUnicodeStringDecodingCompatibility$$'
	$(MAKE) -s goose-test-file TEST_FILE=S/String_test.goose

.PHONY: test-s-json-numeric-parity
# Go/Goose typed JSON numeric boundary behavior.
test-s-json-numeric-parity:
	go test -count=1 ./S -run '^TestJSONNumericArrayBoundaries$$'
	$(MAKE) -s goose-test-file TEST_FILE=S/String_test.goose

.PHONY: test-s-json-error-parity
# Go/Goose checked JSON decode results after type errors.
test-s-json-error-parity:
	go test -count=1 ./S -run '^TestJSONDecodePartialResults$$'
	$(MAKE) -s goose-test-file TEST_FILE=S/String_test.goose

.PHONY: test-s-json5-parity
# Go json5b oracle and Goose JSON5 typed-array parsing, including quoted integers.
test-s-json5-parity:
	go test -count=1 ./S -run '^TestJSON5TypedArrayCompatibility$$'
	$(MAKE) -s goose-test-file TEST_FILE=S/String_test.goose

.PHONY: test-cb63-parity
# Go and Goose signed CB63 helper behavior.
test-cb63-parity: goose-fetch
	go test -count=1 ./S -run '^(TestCB63SignedHelpers|TestCB63GeneratorParity)$$'
	$(MAKE) -s goose-test-file TEST_FILE=S/CB63_test.goose

# Go/Goose parity and cross-language interoperability for authenticated AES-GCM envelopes.
test-crypto-aes-gcm: goose-fetch
	go test -count=1 ./S
	$(MAKE) -s goose-test-file TEST_FILE=S/Crypto_test.goose
	node scripts/goose.mjs test-crypto-interoperability

# Go/Goose parity for X scalar, dynamic-array, and map-array conversions.
test-x-any-array-conversion-parity:
	go test -count=1 ./X -run '^(TestNumericConverters|TestStringBoolAndArrayConverters|TestTimeMsgpackAndMapConverters|TestToJsonStringEscaping|TestNarrowNumericConversions)$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/Conversion_test.goose

# Goose packed AnyArray mutation semantics and adjacent payload preservation.
test-x-any-array-set-parity:
	$(MAKE) -s goose-test-file TEST_FILE=X/Any_array_test.goose

# Go and Goose checked generic-object-array JSON and MessagePack decoding parity.
test-x-any-object-array-parity:
	go test -count=1 ./S ./X
	$(MAKE) -s goose-test-file TEST_FILE=X/Any_object_array_test.goose

# Go-compatible owned Goose string-map decoders alongside generic X::Any maps.
test-x-any-map-decoder-parity:
	go test -count=1 ./S -run '^TestDynamicMapDecoderGoContract$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/Any_map_decoder_test.goose

# Go and Goose dynamic-array decoder contract parity.
test-x-any-array-decoder-parity:
	go test -count=1 ./S -run '^TestDynamicArrayDecoderGoContract$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/Any_array_decoder_parity_test.goose

# Go/Goose parity for X::Any date-time text and MessagePack timestamps.
test-x-any-time-parity:
	go test -count=1 ./X
	$(MAKE) -s goose-test-file TEST_FILE=X/Conversion_test.goose

# Go/Goose YAML parity for X::Any, native typed containers, and packed arrays/maps/strings.
test-x-any-yaml-parity:
	go test -count=1 ./X -run '^Test(AnyYamlParityFixture|ToYamlTypedSliceParity|ToYamlTypedMapParity|ToYamlTypedMapArrayValuesParity)$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/AnyYamlParity_test.goose

# Go/Goose MessagePack wire parity for native typed maps.
test-x-any-msgp-parity:
	go test -count=1 ./X -run '^TestToMsgpTypedMapParity$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/AnyMsgpTypedMapParity_test.goose

# Go/Goose MessagePack parity for native typed-map array values.
test-x-any-msgp-typed-map-array-parity:
	go test -count=1 ./X -run '^TestToMsgpTypedMapArrayValuesParity$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/AnyMsgpTypedMapArrayParity_test.goose

# Go/Goose MessagePack decoding parity for native typed-map array values.
test-x-any-msgp-typed-map-array-decode-parity:
	go test -count=1 ./X -run '^TestFromMsgpTypedMap(ArrayValues|FixedArrayShape|NestedFixedArray)Parity$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/AnyFromMsgpTypedMapArrayParity_test.goose

# Go/Goose MessagePack decoding parity for top-level native typed slices.
test-x-any-msgp-typed-slice-parity:
	go test -count=1 ./X -run '^TestFromMsgpTypedSliceParity$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/AnyFromMsgpTypedSliceParity_test.goose

# Go/Goose MessagePack decoding parity for nested typed slices backed by caller-owned flat storage.
test-x-any-msgp-nested-slice-parity:
	go test -count=1 ./X -run '^TestFromMsgpNestedTypedSlicesParity$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/AnyFromMsgpNestedSliceParity_test.goose

# Go/Goose MessagePack decoding parity for native maps with caller-backed typed-slice values.
test-x-any-msgp-slice-map-parity:
	go test -count=1 ./X -run '^TestFromMsgpTypedSliceMapParity$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/AnyFromMsgpSliceMapParity_test.goose

# Go/Goose MessagePack decoding parity for top-level fixed arrays.
test-x-any-msgp-fixed-array-parity:
	go test -count=1 ./X -run '^TestFromMsgpFixedArrayParity$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/AnyFromMsgpFixedArrayParity_test.goose

# Go/Goose MessagePack typed-map decode and partial-failure parity.
test-x-any-msgp-decode-parity:
	go test -count=1 ./X -run '^TestFromMsgpTypedMap(Parity|NilAndFailureParity)$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/AnyFromMsgpTypedMapParity_test.goose

# Go/Goose pretty JSON serialization parity for X::Any, maps, and typed slices.
test-x-any-json-pretty-parity:
	go test -count=1 ./X -run '^Test(AnyJsonPrettyParityFixture|ToJsonPrettyTypedMapParity|ToJsonPrettyTypedSliceParity)$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/AnyJsonPrettyParity_test.goose

# Go/Goose compact JSON serialization parity for X::Any, native maps, and typed slices.
test-x-any-json-parity:
	go test -count=1 ./X -run '^Test(AnyJsonParityFixture|ToJsonTypedMapParity|ToJsonTypedSliceParity)$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/AnyJsonParity_test.goose

# Go/Goose compact JSON, JSON5, and pretty JSON parity for typed-map arrays.
test-x-any-json-typed-map-array-parity:
	go test -count=1 ./X -run '^TestToJsonTypedMapArray(ValuesParity|RejectsNonFiniteFloat)$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/AnyJsonTypedMapArrayParity_test.goose

# Go/Goose JSON decoding parity for duplicate keys and invalid UTF-8.
test-x-any-json-parse-parity:
	go test -count=1 ./X -run '^TestAnyJsonParseParityFixture$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/AnyJsonParseParity_test.goose

# Convert an existing Goose JSON node tree to the owned dynamic X::Any form.
test-x-any-json-node-parity:
	$(MAKE) -s goose-test-file TEST_FILE=X/AnyJsonNode_test.goose

# Go/Goose JSON5 serialization parity for X::Any, native maps, and typed slices.
test-x-any-json5-parity:
	go test -count=1 ./X -run '^Test(AnyJson5ParityFixture|ToJson5TypedMapParity|ToJson5TypedSliceParity)$$'
	$(MAKE) -s goose-test-file TEST_FILE=X/AnyJson5Parity_test.goose

verify-goose-port:
	bash ./scripts/verify-goose-port.sh

# Goose port checks and benchmarks.
goose-version:
	node scripts/goose.mjs version

goose-fetch:
	node scripts/goose.mjs fetch

goose-check: goose-fetch
	node scripts/goose.mjs check

goose-test: goose-fetch
	node scripts/goose.mjs test

goose-test-file: goose-fetch
	@test -n "$(TEST_FILE)" || (echo 'Usage: make goose-test-file TEST_FILE=path/to/test.goose' && exit 1)
	node scripts/goose.mjs test-file "$(TEST_FILE)"

generate-goose-unicode-case:
	go run ./scripts/generate_goose_unicode_case.go

benchmark-z-go:
	go test Z/ZTemplate.go Z/ZTemplate_bench_test.go -run '^$$' -bench 'BenchmarkGoZTemplate32' -benchmem -benchtime=300ms -count=5

benchmark-z-goose: goose-fetch
	node scripts/goose.mjs benchmark-z

benchmark-goose-any: goose-fetch
	node scripts/goose.mjs benchmark-any

goose-check-any-array-benchmark: goose-fetch
	node scripts/goose.mjs check-any-array-benchmark

# Paired measurements for Go []any and Goose's packed dynamic array.
test-go-any-array-benchmark:
	go test -count=1 ./X -run '^TestAnyArrayBenchmarkWorkload$$'

benchmark-go-any-array:
	go test -v ./X -run '^TestAnyArrayBenchmarkWorkload$$' -bench '^BenchmarkGoAnyArray' -benchmem -benchtime=1x -count=15

benchmark-goose-any-array: goose-fetch
	node scripts/goose.mjs benchmark-any-array

goose-check-any-array-set-benchmark: goose-fetch
	node scripts/goose.mjs check-any-array-set-benchmark

# Matched scalar AnyArray assignment and legacy-rebuild measurements.
benchmark-go-any-array-set:
	go test -v ./X -run '^$$' -bench '^BenchmarkGoAnyArrayScalarSet$$' -benchmem -benchtime=65536x -count=5

benchmark-goose-any-array-set: goose-fetch
	node scripts/goose.mjs benchmark-any-array-set

# Compare pre-span-copy and current payload-backed AnyArray edits.
.PHONY: goose-check-any-array-payload-edit-benchmark benchmark-goose-any-array-payload-edit
goose-check-any-array-payload-edit-benchmark: goose-fetch
	node scripts/goose.mjs check-any-array-payload-edit-benchmark

benchmark-goose-any-array-payload-edit: goose-fetch
	node scripts/goose.mjs benchmark-any-array-payload-edit

benchmark-z-template: benchmark-z-go benchmark-z-goose

goose-test-integration: goose-fetch
	node scripts/goose.mjs test-integration

goose-test-tarantool-pool: goose-fetch
	node scripts/goose.mjs test-tarantool-pool

.PHONY: goose-test-tarantool-migration
# Focused Goose Tarantool schema-migration protocol-peer integration test.
goose-test-tarantool-migration: goose-fetch
	node scripts/goose.mjs test-tarantool-migration

goose-test-w2-http: goose-fetch
	node scripts/goose.mjs test-w2-http

goose-test-clickhouse-native-integration: goose-fetch
	node scripts/goose.mjs test-clickhouse-native-integration

.PHONY: goose-test-clickhouse-migration
# Focused Goose ClickHouse HTTP schema-migration peer integration test.
goose-test-clickhouse-migration: goose-fetch
	node scripts/goose.mjs test-clickhouse-http-migration

goose-test-clickhouse-http-pool: goose-fetch
	node scripts/goose.mjs test-clickhouse-http-pool

goose-test-postgres-integration: goose-fetch
	node scripts/goose.mjs test-postgres-integration

goose-test-postgres-pool: goose-fetch
	node scripts/goose.mjs test-postgres-pool

.PHONY: goose-test-meili-integration
# Focused Meilisearch local HTTP peer integration for the Goose adapter.
goose-test-meili-integration: goose-fetch
	node scripts/goose.mjs test-meili-integration

.PHONY: goose-test-elasticsearch-integration
# Focused Elasticsearch root-ping and search local HTTP peer integration.
goose-test-elasticsearch-integration: goose-fetch
	node scripts/goose.mjs test-elasticsearch-integration

goose-format:
	node scripts/goose.mjs format

goose-format-file:
	@test -n "$(GOOSE_FILE)" || (echo 'Usage: make goose-format-file GOOSE_FILE=path/to/file.goose' && exit 1)
	node scripts/goose.mjs format-file "$(GOOSE_FILE)"

goose-format-check:
	node scripts/goose.mjs format-check

goose-repo-state:
	bash ./scripts/goose-repo-state.sh

goose-fetch-primary:
	bash ./scripts/goose-fetch-primary.sh

goose-publish-check:
	bash ./scripts/goose-publish.sh check

goose-stage:
	bash ./scripts/goose-publish.sh stage

goose-review:
	bash ./scripts/goose-publish.sh review

goose-commit:
	bash ./scripts/goose-publish.sh commit "$(msg)"

goose-push:
	bash ./scripts/goose-publish.sh push

verify-dependency-security:
	bash ./scripts/verify-dependency-security.sh

status-changed-files:
	bash ./scripts/status-changed-files.sh

commit-push:
	@test -n "$(msg)" || (echo 'Usage: make commit-push msg="the commit message"' && exit 1)
	bash ./scripts/commit-push.sh "$(msg)"

pullpush:
	@test -n "$(msg)" || (echo 'Usage: make pullpush msg="the commit message"' && exit 1)
	./pullpush.sh "$(msg)"
