package Tt

import (
	"context"
	"fmt"
	"log"
	"os"
	"sync/atomic"
	"testing"
	"time"

	"github.com/alitto/pond"
	"github.com/kokizzu/gotro/L"
	"github.com/kokizzu/gotro/S"
	"github.com/kokizzu/gotro/X"
	"github.com/ory/dockertest/v3"
	"github.com/stretchr/testify/assert"
	"github.com/tarantool/go-iproto"
	"github.com/tarantool/go-tarantool/v2"
)

var globalPool *dockertest.Pool

func prepareDb(onReady func(db *tarantool.Connection) int) {
	const dockerRepo = `tarantool/tarantool`
	const imageVer = LatestTarantoolDockerTag
	const ttPort = `3301/tcp`
	const dbConnStr = `127.0.0.1:%s`
	const dbUser = `guest`
	const dbPass = ``
	var err error
	if globalPool == nil {
		globalPool, err = dockertest.NewPool("")
		if err != nil {
			log.Printf("Could not connect to docker: %s\n", err)
			os.Exit(onReady(nil))
		}
	}
	resource, err := globalPool.Run(dockerRepo, imageVer, []string{
		`TT_READAHEAD=1632000`,       // 10x
		`TT_VINYL_MEMORY=1717986918`, // 16x
		`TT_VINYL_CACHE=536870912`,   // 2x
		`TT_NET_MSG_MAX=76800`,       // 100x
		`TT_MEMTX_MEMORY=900000000`,  // ~3x
		`TT_VINYL_PAGE_SIZE=8192`,    // 1x
	})
	if err != nil {
		log.Printf("Could not start resource: %s\n", err)
		os.Exit(onReady(nil))
	}
	var db *tarantool.Connection
	if err := globalPool.Retry(func() error {
		var err error
		connStr := fmt.Sprintf(dbConnStr, resource.GetPort(ttPort))
		reconnect = func() *tarantool.Connection {
			db, err = tarantool.Connect(context.Background(), tarantool.NetDialer{
				Address:  connStr,
				User:     dbUser,
				Password: dbPass,
			}, tarantool.Opts{
				Timeout: 8 * time.Second,
			})
			if err != nil && !S.Contains(err.Error(), `failed to read greeting: EOF`) {
				L.IsError(err, `tarantool.Connect`)
			}
			return db
		}
		reconnect()
		if err != nil {
			return err
		}
		_, err = db.Do(tarantool.NewPingRequest()).Get()
		return err
	}); err != nil {
		log.Printf("Could not connect to docker: %s\n", err)
		os.Exit(onReady(nil))
	}
	code := onReady(db)
	if err := globalPool.Purge(resource); err != nil {
		log.Fatalf("Could not purge resource: %s", err)
	}
	os.Exit(code)
}

var reconnect func() *tarantool.Connection
var dbConn *tarantool.Connection

func TestMain(m *testing.M) {
	prepareDb(func(db *tarantool.Connection) int {
		dbConn = db
		return m.Run()
	})
}

func TestMigration(t *testing.T) {
	if dbConn == nil {
		t.Skip(`docker unavailable`)
	}
	a := &Adapter{dbConn, reconnect}
	const tableName = `test1`
	dummyTable := &TableProp{
		Fields: []Field{
			{`id`, Unsigned},
			{`name`, String},
		},
		Unique1: `id`,
		Engine:  Vinyl,
	}
	t.Run(`check tables must panic because doesnt exists yet`, func(t *testing.T) {
		defer func() {
			if r := recover(); r != nil {
				assert.Contains(t, fmt.Sprint(r), "Procedure 'box.space.test1:format' is not defined")
			}
		}()
		CheckTarantoolTables(a, map[TableName]*TableProp{
			tableName: dummyTable,
		})
	})
	t.Run(`create test table`, func(t *testing.T) {
		ok := a.UpsertTable(tableName, dummyTable)
		assert.True(t, ok)

		t.Run(`check tables must not panic because it matches`, func(t *testing.T) {
			defer func() {
				if r := recover(); r != nil {
					t.Fail()
				}
			}()
			CheckTarantoolTables(a, map[TableName]*TableProp{
				tableName: dummyTable,
			})
		})

		t.Run(`check tables must panic if columns changed`, func(t *testing.T) {
			defer func() {
				if r := recover(); r != nil {
					assert.Contains(t, fmt.Sprint(r), `please run FIELD_TYPE name migration on test1 for tarantool: string <> integer`)
				}
			}()
			CheckTarantoolTables(a, map[TableName]*TableProp{
				tableName: {
					Fields: []Field{
						{`id`, Unsigned},
						{`name`, Integer},
					},
					Unique1: `id`,
					Engine:  Vinyl,
				},
			})
		})

		t.Run(`add column test table`, func(t *testing.T) {
			ok := a.UpsertTable(tableName, &TableProp{
				Fields: []Field{
					{`id`, Unsigned},
					{`name`, String},
					{`age`, Integer},
				},
				Unique1: `id`,
				Engine:  Vinyl,
			})
			assert.True(t, ok)

			t.Run(`add 2 columns test table`, func(t *testing.T) {
				ok := a.UpsertTable(tableName, &TableProp{
					Fields: []Field{
						{`id`, Unsigned},
						{`name`, String},
						{`age`, Integer},
						{`a`, Unsigned},
						{`b`, Integer},
					},
					Unique1: `id`,
					Engine:  Vinyl,
				})
				assert.True(t, ok)

				t.Run(`auto increment`, func(t *testing.T) {
					ok := a.UpsertTable(tableName, &TableProp{
						Fields: []Field{
							{`id`, Unsigned},
							{`name`, String},
							{`age`, Integer},
							{`a`, Unsigned},
							{`b`, Integer},
						},
						Unique1:         `id`,
						Engine:          Vinyl,
						AutoIncrementId: true,
					})
					assert.True(t, ok)

					t.Run(`auto increment again`, func(t *testing.T) {
						ok := a.UpsertTable(tableName, &TableProp{
							Fields: []Field{
								{`id`, Unsigned},
								{`name`, String},
								{`age`, Integer},
								{`a`, Unsigned},
								{`b`, Integer},
							},
							Unique1:         `id`,
							Engine:          Vinyl,
							Uniques:         []string{`a`, `b`},
							AutoIncrementId: true,
						})
						assert.True(t, ok)
					})
				})
			})
		})
	})
}

func TestMigrationBig(t *testing.T) {
	if dbConn == nil {
		t.Skip(`docker unavailable`)
	}
	a := Adapter{dbConn, reconnect}
	const tableName = `test2`
	const insertCount = 4_000_000 / 10 // increase TT_MEMTX_MEMORY if needed
	const threadCount = 32
	oldTable := &TableProp{
		Fields: []Field{
			{`id`, Unsigned},
			{`name`, String},
			{`age`, Integer},
			{`a`, Unsigned},
			{`b`, Integer},
			{`c`, String},
			{`d`, Boolean},
			{`e`, Double},
			{`f`, Array},
		},
		AutoIncrementId: true,
		Unique1:         `age`, // just for example
		Engine:          Memtx,
	}
	t.Run(`create test table`, func(t *testing.T) {
		a.MigrateTables(map[TableName]*TableProp{
			tableName: oldTable,
		})

		t.Run(`insert rows`, func(t *testing.T) {
			DEBUG = false
			pool := pond.New(threadCount, insertCount)
			inserted := uint64(0)
			const printEvery = 100_000
			for i := 0; i < insertCount; i++ {
				pool.Submit(func() {
					age := atomic.AddUint64(&inserted, 1)
					row, err := a.Connection.Do(tarantool.NewInsertRequest(tableName).Tuple([]any{nil, `name`, age, 1, 2, `c`, true, 1.2, []any{}})).Get()
					if !L.IsError(err, `insert failed`) {
						if age%printEvery == 0 {
							if len(row) > 0 {
								if tup, ok := row[0].([]any); ok {
									lastId := X.ToU(tup[0])
									fmt.Println(`lastId`, lastId)
								}
							}
						}
					}
				})
			}
			pool.StopAndWait()
			DEBUG = true

			t.Run(`alter table add 6 more columns`, func(t *testing.T) {
				defer L.TimeTrack(time.Now(), `alter table completed`)
				newTable := oldTable // mutate oldTable
				newTable.Fields = append(newTable.Fields, []Field{
					{`g`, Unsigned},
					{`h`, Integer},
					{`i`, String},
					{`j`, Boolean},
					{`k`, Double},
					{`l`, Array},
				}...)
				a.MigrateTables(map[TableName]*TableProp{
					tableName: newTable,
				})
			})
		})
	})
}

func TestMigrationHookOrder(t *testing.T) {
	if dbConn == nil {
		t.Skip(`docker unavailable`)
	}
	const tableName TableName = `test_migration_hook_order`
	a := &Adapter{dbConn, reconnect}
	defer a.DropTable(string(tableName))

	var got []string
	props := &TableProp{
		Fields:                   []Field{{Name: `name`, Type: String}},
		Engine:                   Memtx,
		PreReformatMigrationHook: func(*Adapter) { got = append(got, `reformat`) },
		PreUnique1MigrationHook:  func(*Adapter) { got = append(got, `unique1`) },
		PreUnique2MigrationHook:  func(*Adapter) { got = append(got, `unique2`) },
		PreUnique3MigrationHook:  func(*Adapter) { got = append(got, `unique3`) },
		PreUniquesMigrationHook:  func(*Adapter) { got = append(got, `uniques`) },
		PreSpatialMigrationHook:  func(*Adapter) { got = append(got, `spatial`) },
	}
	if !a.UpsertTable(tableName, props) {
		t.Fatal(`UpsertTable failed`)
	}
	assert.Equal(t, []string{`reformat`, `unique1`, `unique2`, `unique3`, `uniques`, `spatial`}, got)
}

func TestTarantoolIndexReconcileValidation(t *testing.T) {
	fields := []Field{
		{Name: `id`, Type: Unsigned},
		{Name: `name`, Type: String},
		{Name: `age`, Type: Integer},
		{Name: `tag`, Type: String},
		{Name: `obsolete`, Type: String},
	}
	previous := &TableProp{
		Fields: append([]Field(nil), fields...), Engine: Memtx,
		AutoIncrementId: true, Unique1: `name`, Indexes: []string{`age`, `obsolete`},
	}
	desired := &TableProp{
		Fields: append([]Field(nil), fields...), Engine: Memtx,
		AutoIncrementId: true, Unique1: `name`, Unique3: `age`, Indexes: []string{`tag`},
	}

	if err := TarantoolValidateIndexReconcile(previous, desired); err != nil {
		t.Fatalf(`valid secondary-index change rejected: %v`, err)
	}

	clone := func(props *TableProp) *TableProp {
		copy := *props
		copy.Fields = append([]Field(nil), props.Fields...)
		copy.Uniques = append([]string(nil), props.Uniques...)
		copy.Indexes = append([]string(nil), props.Indexes...)
		return &copy
	}
	assertErrorContains := func(name string, oldProps, newProps *TableProp, want string) {
		t.Helper()
		err := TarantoolValidateIndexReconcile(oldProps, newProps)
		if assert.Error(t, err, name) {
			assert.Contains(t, err.Error(), want, name)
		}
	}

	changedFields := clone(desired)
	changedFields.Fields[2].Type = String
	assertErrorContains(`changed fields`, previous, changedFields, `unchanged fields`)

	changedEngine := clone(desired)
	changedEngine.Engine = Vinyl
	assertErrorContains(`changed engine`, previous, changedEngine, `unchanged engine`)

	changedPrimary := clone(desired)
	changedPrimary.AutoIncrementId = false
	assertErrorContains(`changed primary`, previous, changedPrimary, `primary index changes`)

	compoundPrimary := clone(desired)
	compoundPrimary.AutoIncrementId = false
	compoundPrimary.Unique1 = ""
	compoundPrimary.Unique3 = ""
	compoundPrimary.Indexes = nil
	compoundPrimary.Uniques = []string{`name`, `age`}
	compoundPrimary.Fields = append(compoundPrimary.Fields, Field{Name: `name__age`, Type: String})
	aliasedPrimary := clone(compoundPrimary)
	aliasedPrimary.Uniques = nil
	aliasedPrimary.Unique1 = `name__age`
	assertErrorContains(`changed primary definition`, compoundPrimary, aliasedPrimary, `primary index changes`)

	duplicateName := clone(desired)
	duplicateName.Indexes = append(duplicateName.Indexes, `name`)
	assertErrorContains(`duplicate index name`, previous, duplicateName, `index names must be unique`)

	unsafeName := clone(desired)
	unsafePrevious := clone(previous)
	unsafeName.Fields = append(unsafeName.Fields, Field{Name: `bad-name`, Type: String})
	unsafePrevious.Fields = append(unsafePrevious.Fields, Field{Name: `bad-name`, Type: String})
	unsafeName.Indexes = append(unsafeName.Indexes, `bad-name`)
	assertErrorContains(`unsafe index name`, unsafePrevious, unsafeName, `Lua identifiers`)

	unknownField := clone(desired)
	unknownField.Indexes = append(unknownField.Indexes, `missing`)
	assertErrorContains(`unknown index field`, previous, unknownField, `unknown field`)

	if err := TarantoolValidateIndexReconcile(nil, desired); err == nil {
		t.Fatal(`nil previous properties were accepted`)
	}
}

func TestIsNoSuchTarantoolIndex(t *testing.T) {
	for _, code := range []iproto.Error{
		iproto.ER_NO_SUCH_INDEX_ID,
		iproto.ER_NO_SUCH_INDEX_NAME,
		iproto.ER_NO_SUCH_PROC,
	} {
		if !isNoSuchTarantoolIndex(tarantool.Error{Code: code}) {
			t.Errorf("Tarantool error %v was not recognized as a missing index", code)
		}
	}
	if isNoSuchTarantoolIndex(nil) {
		t.Fatal("nil error was recognized as a missing index")
	}
}

func TestTarantoolTableOperations(t *testing.T) {
	if dbConn == nil {
		t.Skip(`docker unavailable`)
	}
	const tableName TableName = `test_tarantool_table_operations`
	a := &Adapter{dbConn, reconnect}
	tableExists := false
	defer func() {
		if tableExists {
			a.DropTable(string(tableName))
		}
	}()

	props := &TableProp{
		Fields:          []Field{{Name: IdCol, Type: Unsigned}, {Name: `value`, Type: String}},
		Engine:          Memtx,
		AutoIncrementId: true,
	}
	if !a.UpsertTable(tableName, props) {
		t.Fatal(`failed to create the test table`)
	}
	tableExists = true
	if _, err := a.Connection.Do(tarantool.NewInsertRequest(string(tableName)).Tuple([]any{nil, `row`})).Get(); err != nil {
		t.Fatalf(`insert test row: %v`, err)
	}
	if !a.TruncateTable(string(tableName)) {
		t.Fatal(`truncate table failed`)
	}
	count := int64(-1)
	a.QuerySql(`SELECT COUNT(*) FROM "`+string(tableName)+`"`, func(row []any) {
		count = X.ToI(row[0])
	})
	if count != 0 {
		t.Fatalf(`TruncateTable left %d rows`, count)
	}
	if !a.DropTable(string(tableName)) {
		t.Fatal(`drop table failed`)
	}
	tableExists = false
	if _, err := a.Connection.Do(tarantool.NewCallRequest(BoxSpacePrefix + string(tableName) + `:format`).Args([]any{})).Get(); err == nil {
		t.Fatal(`DropTable left the space available`)
	}
}

func TestTarantoolReconcileIndexes(t *testing.T) {
	if dbConn == nil {
		t.Skip(`docker unavailable`)
	}
	const tableName TableName = `test_tarantool_index_reconcile`
	a := &Adapter{dbConn, reconnect}
	defer a.DropTable(string(tableName))

	fields := []Field{
		{Name: `id`, Type: Unsigned},
		{Name: `name`, Type: String},
		{Name: `age`, Type: Integer},
		{Name: `tag`, Type: String},
		{Name: `obsolete`, Type: String},
	}
	previous := &TableProp{
		Fields: append([]Field(nil), fields...), Engine: Memtx,
		AutoIncrementId: true, Unique1: `name`, Indexes: []string{`age`, `obsolete`},
	}
	desired := &TableProp{
		Fields: append([]Field(nil), fields...), Engine: Memtx,
		AutoIncrementId: true, Unique1: `name`, Unique3: `age`, Indexes: []string{`tag`},
	}

	if !a.UpsertTable(tableName, previous) {
		t.Fatal(`failed to create the old index layout`)
	}
	if err := TarantoolReconcileIndexes(a, tableName, previous, desired); err != nil {
		t.Fatalf(`reconcile indexes: %v`, err)
	}
	if err := TarantoolReconcileIndexes(a, tableName, previous, desired); err != nil {
		t.Fatalf(`repeat reconciliation after the stale index was removed: %v`, err)
	}

	_, err := a.Connection.Do(tarantool.NewInsertRequest(string(tableName)).Tuple([]any{nil, `first`, int64(7), `a`, `old`})).Get()
	if err != nil {
		t.Fatalf(`insert first row: %v`, err)
	}
	_, err = a.Connection.Do(tarantool.NewInsertRequest(string(tableName)).Tuple([]any{nil, `second`, int64(7), `b`, `old`})).Get()
	if err == nil {
		t.Fatal(`altered age index did not enforce uniqueness`)
	}

	_, err = a.RetryDo(tarantool.NewCallRequest(BoxSpacePrefix + string(tableName) + `:create_index`).Args([]any{
		`obsolete`, Index{Parts: []string{`obsolete`}},
	}))
	if err != nil {
		t.Fatalf(`obsolete index was not dropped: %v`, err)
	}
}
