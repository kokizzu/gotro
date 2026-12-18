package Pg

import (
	"bytes"
	"database/sql"
	"time"

	"github.com/jmoiron/sqlx"
	"github.com/kokizzu/gotro/W"

	"github.com/kokizzu/gotro/A"
	"github.com/kokizzu/gotro/I"
	"github.com/kokizzu/gotro/L"
	"github.com/kokizzu/gotro/M"
	"github.com/kokizzu/gotro/S"
	"github.com/kokizzu/gotro/X"
)

type Tx struct {
	Trans *sqlx.Tx
}

// query 2 colums of integer-integer as map
func (tx *Tx) QIntIntMap(query string, params ...any) M.II {
	res := M.II{}
	rows := tx.QAll(query, params...)
	defer rows.Close()
	for rows.Next() {
		key := int64(0)
		val := key
		rows.Scan(&key, &val)
		res[key] = val
	}
	return res
}

// query 2 colums of integer-string as map
func (tx *Tx) QIntStrMap(query string, params ...any) M.IS {
	res := M.IS{}
	rows := tx.QAll(query, params...)
	defer rows.Close()
	for rows.Next() {
		key := int64(0)
		var val postgresTextScanner
		rows.Scan(&key, &val)
		res[key] = string(val)
	}
	return res
}

// query 1 colums of string as map
// SELECT unique_id
func (tx *Tx) QStrBoolMap(query string, params ...any) M.SB {
	res := M.SB{}
	rows := tx.QAll(query, params...)
	defer rows.Close()
	var key postgresTextScanner
	for rows.Next() {
		rows.Scan(&key)
		res[string(key)] = true
	}
	return res
}

// query single column int64, return with true value
func (tx *Tx) QIntBoolMap(query string, params ...any) M.IB {
	res := M.IB{}
	rows := tx.QAll(query, params...)
	defer rows.Close()
	key := int64(0)
	for rows.Next() {
		rows.Scan(&key)
		res[key] = true
	}
	return res
}

// query 2 colums of string-string as map
func (tx *Tx) QStrStrMap(query string, params ...any) M.SS {
	res := M.SS{}
	rows := tx.QAll(query, params...)
	defer rows.Close()
	for rows.Next() {
		var key postgresTextScanner
		var val postgresTextScanner
		rows.Scan(&key, &val)
		res[string(key)] = string(val)
	}
	return res
}

// query 1+N colums of string-[]any as map
func (tx *Tx) QStrArrMap(query string, params ...any) M.SAX {
	res, err := postgresDynamicArrayMap(tx.Trans, postgresJSONIndexedArrayMapQuery(0, 2, query), params...)
	L.PanicIf(err, `Tx.QStrArrMap failed: %s %#v`, query, params)
	return M.SAX(res)
}

// query 2 colums of string-integer as map
func (tx *Tx) QStrIntMap(query string, params ...any) M.SI {
	res := M.SI{}
	rows := tx.QAll(query, params...)
	defer rows.Close()
	for rows.Next() {
		var key postgresTextScanner
		val := int64(0)
		rows.Scan(&key, &val)
		res[string(key)] = val
	}
	return res
}

// query 1 colums of integer
func (tx *Tx) QIntCountMap(query string, params ...any) M.II {
	res := M.II{}
	rows := tx.QAll(query, params...)
	defer rows.Close()
	for rows.Next() {
		val := int64(0)
		rows.Scan(&val)
		res[val] += 1
	}
	return res
}

// query 1 colums of string
func (tx *Tx) QStrCountMap(query string, params ...any) M.SI {
	res := M.SI{}
	rows := tx.QAll(query, params...)
	defer rows.Close()
	for rows.Next() {
		var val postgresTextScanner
		rows.Scan(&val)
		res[string(val)] += 1
	}
	return res
}

// query 1 colums of integer
func (tx *Tx) QIntArr(query string, params ...any) []int64 {
	res := []int64{}
	rows := tx.QAll(query, params...)
	defer rows.Close()
	for rows.Next() {
		val := int64(0)
		rows.Scan(&val)
		res = append(res, val)
	}
	return res
}

// query one cell [1,2,3,...] and return array of int64
func (tx *Tx) QJsonIntArr(query string, params ...any) []int64 {
	str := tx.QStr(query, params...)
	ax := S.JsonToArr(str)
	ai := []int64{}
	for _, v := range ax {
		ai = append(ai, X.ToI(v))
	}
	return ai
}

// query 1 colums of string
func (tx *Tx) QStrArr(query string, params ...any) []string {
	res := []string{}
	rows := tx.QAll(query, params...)
	defer rows.Close()
	for rows.Next() {
		var val postgresTextScanner
		rows.Scan(&val)
		res = append(res, string(val))
	}
	return res
}

// do query all, also calls DoPrepare, don't forget to close the rows
func (tx *Tx) QAll(query string, params ...any) (rows Records) {
	var start time.Time
	if DEBUG {
		start = time.Now()
	}
	var err error
	rs, err := tx.Trans.Queryx(query, params...)
	L.PanicIf(err, `failed to QAll: %s %# v`, query, params)
	rows = Records{rs, query, params}
	if DEBUG {
		L.TimeTrack(start, query)
	}
	return
}

// execute a select single value query, convert to string
func (tx *Tx) QStr(query string, params ...any) (dest string) {
	var text postgresTextScanner
	err := tx.Trans.Get(&text, query, params...)
	L.PanicIf(err, `failed to QStr: %s %# v`, query, params)
	return string(text)
}

// execute a select single value query, convert to bool
func (tx *Tx) QBool(query string, params ...any) (dest bool) {
	var err error
	dest, _, err = tx.QBoolChecked(query, params...)
	L.PanicIf(err, `failed to QBool: %s %# v`, query, params)
	return
}

// check non-zero if unique exists
func (tx *Tx) QId(table, uniq string) (id int64) {
	var err error
	id, _, err = tx.QIdChecked(table, uniq)
	tx.legacyMetadataQueryError(`Tx.QId`, table, err)
	return
}

// check if id exists
func (tx *Tx) QExists(table string, id int64) bool {
	exists, _, err := tx.QExistsChecked(table, id)
	tx.legacyMetadataQueryError(`Tx.QExists`, table, err)
	return exists
}

// return non-empty string if id exists
func (tx *Tx) QUniq(table string, id int64) (uniq string) {
	var err error
	uniq, _, err = tx.QUniqChecked(table, id)
	tx.legacyMetadataQueryError(`Tx.QUniq`, table, err)
	return
}

// execute a select pair value query, convert to int64 and string
func (tx *Tx) QIntStr(query string, params ...any) (i int64, s string) {
	rows := tx.QAll(query, params...)
	defer rows.Close()
	for rows.Next() {
		var integer int64
		var text postgresTextScanner
		if rows.Scan(&integer, &text) {
			i = integer
			s = string(text)
		}
		return
	}
	return
}

// execute a select pair value query, convert to string and int
func (tx *Tx) QStrInt(query string, params ...any) (s string, i int64) {
	rows := tx.QAll(query, params...)
	defer rows.Close()
	for rows.Next() {
		var integer int64
		var text postgresTextScanner
		if rows.Scan(&text, &integer) {
			s = string(text)
			i = integer
		}
		return
	}
	return
}

// execute a select pair value query, convert to string and string
func (tx *Tx) QStrStr(query string, params ...any) (s string, ss string) {
	rows := tx.QAll(query, params...)
	defer rows.Close()
	for rows.Next() {
		var first postgresTextScanner
		var second postgresTextScanner
		if rows.Scan(&first, &second) {
			s = string(first)
			ss = string(second)
		}
		return
	}
	return
}

// execute a select single value query, convert to int64
func (tx *Tx) QInt(query string, params ...any) (dest int64) {
	err := tx.Trans.Get(&dest, query, params...)
	L.PanicIf(err, `failed to QInt: %s %# v`, query, params)
	return
}

// query count from a row-returning query
func (tx *Tx) QCount(query string) (dest int64) {
	var err error
	dest, _, err = tx.QCountChecked(query)
	L.PanicIf(err, `failed to QCount: %s`, query)
	return
}

func (tx *Tx) QFloat(query string, params ...any) (dest float64) {
	err := tx.Trans.Get(&dest, query, params...)
	L.PanicIf(err, `failed to QFloat: %s %# v`, query, params)
	return
}

// fetch a row to as Base struct
func (tx *Tx) QBase(table string, id int64) (base Base) {
	query := `SELECT * FROM ` + S.ZZ(table) + ` WHERE id = ` + I.ToS(id)
	rows := tx.QAll(query)
	defer rows.Close()
	if rows.Next() {
		rows.ScanStruct(&base)
		base.DataToMap()
	}
	base.Table = table
	return
}

// fetch a row to Base struct by unique_id
func (tx *Tx) QBaseUniq(table, uid string) (base Base) {
	query := `SELECT * FROM ` + ZZ(table) + ` WHERE unique_id = ` + Z(uid)
	rows := tx.QAll(query)
	defer rows.Close()
	if rows.Next() {
		rows.ScanStruct(&base)
		base.DataToMap()
	}
	return
}

// execute anything that doesn't need LastInsertId or RowsAffected
func (tx *Tx) DoExec(query string, params ...any) sql.Result {
	res, err := tx.Trans.Exec(query, params...)
	L.PanicIf(err, query)
	return res
}

// generate insert command and execute it
func (tx *Tx) DoInsert(actor int64, table string, kvparams M.SX) (id int64) {
	uniq, ok := kvparams[`unique_id`].(string)
	id = tx.QId(table, uniq)
	if ok && id > 0 {
		// already exists, cancel insert
		id = 0
		return
	}
	id = tx.DoForcedInsert(actor, table, kvparams)
	return
}

// do insert without checking
func (tx *Tx) DoForcedInsert(actor int64, table string, kvparams M.SX) (id int64) {
	kvparams[`created_by`] = actor
	query, params := GenInsert(table, kvparams)
	//L.Describe(query, params)
	rows := tx.QAll(query, params...)
	defer rows.Close()
	if rows.Next() {
		rows.Scan(&id)
	} else {
		L.PanicIf(rows.Err(), `failed to insert on %s: %s; %# v`, table, query, params)
	}
	return
}

// generate insert or update command and execute it
func (tx *Tx) DoUpsert(actor int64, table string, kvparams M.SX) (id int64) {
	id, ok := kvparams[`id`].(int64)
	exists := false
	if ok && id > 0 {
		exists = tx.QExists(table, id)
	} else {
		uniq, ok := kvparams[`unique_id`].(string)
		id = tx.QId(table, uniq)
		exists = (ok && id > 0)
	}
	if exists {
		// update
		tx.DoUpdate(actor, table, id, kvparams)
	} else {
		// insert
		if id == 0 {
			delete(kvparams, `id`)
		}
		id = tx.DoForcedInsert(actor, table, kvparams)
	}
	return
}

// generate update command and execute it, returns number of updated records
func (tx *Tx) DoUpdate(actor int64, table string, id int64, kvparams M.SX) (ra int64) {
	defer func() {
		if err := recover(); err != nil {
			L.Describe(`Duplicate unique constraint violated: `+table+`: `+X.ToS(kvparams[`unique_id`]), err)
		}
	}()
	if id > 0 {
		kvparams[`updated_by`] = actor
		query, params := GenUpdateId(table, id, kvparams)
		rs := tx.DoExec(query, params...)
		ra, _ = rs.RowsAffected()
		return
	}
	// when id not given, find the id first
	uniq, ok := kvparams[`unique_id`].(string)
	if !ok {
		// doesn't exists, cancel update
		ra = 0
		return
	}
	id = tx.QId(table, uniq)
	if id == 0 {
		// doesn't exists, cancel update
		ra = 0
		return
	}
	return tx.DoUpdate(actor, table, id, kvparams) // try again with given ID
}

// execute delete (is_deleted = true)
func (tx *Tx) DoDelete(actor int64, table string, id int64) bool {
	kvparams := M.SX{}
	kvparams[`is_deleted`] = true
	kvparams[`deleted_by`] = actor
	query, params := GenUpdateId(table, id, kvparams)
	rs := tx.DoExec(query, params...)
	ra, _ := rs.RowsAffected()
	return ra > 0
}

// execute delete (is_deleted = false)
func (tx *Tx) DoRestore(actor int64, table string, id int64) bool {
	kvparams := M.SX{}
	kvparams[`is_deleted`] = false
	kvparams[`restored_by`] = actor
	query, params := GenUpdateId(table, id, kvparams)
	rs := tx.DoExec(query, params...)
	ra, _ := rs.RowsAffected()
	return ra > 0
}

// delete or restore
func (tx *Tx) DoWipeUnwipe(a string, actor int64, table string, id int64) bool {
	if a == `save` || a == `` {
		return false
	}
	switch a {
	case `restore`:
		return tx.DoRestore(actor, table, id)
	case `delete`:
		return tx.DoDelete(actor, table, id)
	default:
		if S.StartsWith(a, `restore_`) {
			return tx.DoRestore(actor, table, id)
		} else if S.StartsWith(a, `delete_`) {
			return tx.DoDelete(actor, table, id)
		}
	}
	return false
}

// execute delete (is_deleted = true)
func (tx *Tx) DoDelete2(actor int64, table string, id int64, lambda func(base *Base) string, ajax W.Ajax) bool {
	base := tx.QBase(table, id)
	err_msg := lambda(&base)
	if err_msg == `` {
		return base.Delete(actor)
	}
	ajax.Error(err_msg)
	return false
}

// execute delete (is_deleted = false)
func (tx *Tx) DoRestore2(actor int64, table string, id int64, lambda func(base *Base) string, ajax W.Ajax) bool {
	base := tx.QBase(table, id)
	err_msg := lambda(&base)
	if err_msg == `` {
		return base.Restore(actor)
	}
	ajax.Error(err_msg)
	return false
}

// fetch json data as map
func (tx *Tx) DataJsonMapUniqAndIsDeleted_ById(table string, id int64) (res M.SX, uniq string, is_deleted bool) {
	res = M.SX{}
	if id <= 0 {
		return res, ``, false
	}
	query := `SELECT data, COALESCE(unique_id,''), is_deleted FROM ` + table + ` WHERE id = ` + I.ToS(id)
	rows := tx.QAll(query)
	str := ``
	defer rows.Close()
	if rows.Next() {
		rows.Scan(&str, &uniq, &is_deleted)
		res = S.JsonToMap(str)
	}
	return
}

// fecth json data as map by unique id
func (tx *Tx) DataJsonMapIdAndIsDeleted_ByUniq(table, unique_id string) (res M.SX, id int64, is_deleted bool) {
	res = M.SX{}
	id = 0
	if unique_id == `` {
		return
	}
	query := `SELECT data, id, is_deleted FROM ` + table + ` WHERE unique_id = ` + Z(unique_id)
	rows := tx.QAll(query)
	str := ``
	defer rows.Close()
	if rows.Next() {
		rows.Scan(&str, &id, &is_deleted)
		res = S.JsonToMap(str)
	}
	return
}

// query any number of columns, returns first line of line
func (tx *Tx) QFirstMap(query string, params ...any) M.SX {
	res, err := postgresDynamicJSONObject(tx.Trans, postgresJSONFirstMapQuery(query), params...)
	L.PanicIf(err, `Tx.QFirstMap failed: %s %#v`, query, params)
	return M.SX(res)
}

// QTsv writes a header and tab-delimited PostgreSQL text rows.
func (tx *Tx) QTsv(header, query string, params ...any) bytes.Buffer {
	result, err := tx.QTsvChecked(header, query, params...)
	L.PanicIf(err, `Tx.QTsv failed: %s %#v`, query, params)
	return result
}

// QArray returns all rows in SELECT-column order, preserving nested JSON values.
func (tx *Tx) QArray(query string, params ...any) A.X {
	res, err := postgresDynamicJSONArray(tx.Trans, postgresJSONArrayRowsQuery(query), params...)
	L.PanicIf(err, `Tx.QArray failed: %s %#v`, query, params)
	return A.X(res)
}

// QFirstArray returns the first row in SELECT-column order.
func (tx *Tx) QFirstArray(query string, params ...any) A.X {
	res, err := postgresDynamicJSONArray(tx.Trans, postgresJSONFirstArrayQuery(query), params...)
	L.PanicIf(err, `Tx.QFirstArray failed: %s %#v`, query, params)
	return A.X(res)
}

// QMapArray returns all rows as maps, preserving nested JSON values.
func (tx *Tx) QMapArray(query string, params ...any) A.MSX {
	res, err := postgresDynamicMapArray(tx.Trans, postgresJSONRowsQuery(query), params...)
	L.PanicIf(err, `Tx.QMapArray failed: %s %#v`, query, params)
	return A.MSX(res)
}

// QStrIdxArrMap keys each full row array by a selected zero-based column index.
func (tx *Tx) QStrIdxArrMap(keyIndex int64, query string, params ...any) M.SAX {
	res, err := postgresDynamicArrayMap(tx.Trans, postgresJSONIndexedArrayMapQuery(keyIndex, 1, query), params...)
	L.PanicIf(err, `Tx.QStrIdxArrMap failed: key index %d, %s %#v`, keyIndex, query, params)
	return M.SAX(res)
}

// QStrShiftArrMap keys each row by its first column and returns remaining columns.
func (tx *Tx) QStrShiftArrMap(query string, params ...any) M.SAX {
	res, err := postgresDynamicArrayMap(tx.Trans, postgresJSONIndexedArrayMapQuery(0, 2, query), params...)
	L.PanicIf(err, `Tx.QStrShiftArrMap failed: %s %#v`, query, params)
	return M.SAX(res)
}

// QStrMapMap keys full row maps by the selected column.
func (tx *Tx) QStrMapMap(keyColumn, query string, params ...any) M.SX {
	res, err := postgresDynamicMapMap(tx.Trans, postgresJSONMapMapQuery(keyColumn, query), params...)
	L.PanicIf(err, `Tx.QStrMapMap failed: key column %q, %s %#v`, keyColumn, query, params)
	return M.SX(res)
}
