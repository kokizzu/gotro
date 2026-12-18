package Pg

import (
	"github.com/kokizzu/gotro/A"
	"github.com/kokizzu/gotro/M"
)

// QArrayChecked returns all rows in SELECT-column order, a validity flag, and
// any database error. JSON numbers use json.Number to preserve integer values.
func (db *RDBMS) QArrayChecked(query string, params ...any) (A.X, bool, error) {
	values, valid, err := postgresDynamicJSONArrayChecked(db.Adapter, postgresJSONArrayRowsQuery(query), params...)
	return A.X(values), valid, err
}

// QFirstMapChecked returns the first row as a dynamic map, a validity flag,
// and any database error.
func (db *RDBMS) QFirstMapChecked(query string, params ...any) (M.SX, bool, error) {
	values, valid, err := postgresDynamicJSONObjectChecked(db.Adapter, postgresJSONFirstMapQuery(query), params...)
	return M.SX(values), valid, err
}

// QFirstArrayChecked returns the first row in SELECT-column order, a validity
// flag, and any database error.
func (db *RDBMS) QFirstArrayChecked(query string, params ...any) (A.X, bool, error) {
	values, valid, err := postgresDynamicJSONArrayChecked(db.Adapter, postgresJSONFirstArrayQuery(query), params...)
	return A.X(values), valid, err
}

// QMapArrayChecked returns all rows as dynamic maps, a validity flag, and any
// database error.
func (db *RDBMS) QMapArrayChecked(query string, params ...any) (A.MSX, bool, error) {
	values, valid, err := postgresDynamicMapArrayChecked(db.Adapter, postgresJSONRowsQuery(query), params...)
	return A.MSX(values), valid, err
}

// QStrIdxArrMapChecked keys full row arrays by a selected zero-based column
// index and returns a validity flag and any database error.
func (db *RDBMS) QStrIdxArrMapChecked(keyIndex int64, query string, params ...any) (M.SAX, bool, error) {
	values, valid, err := postgresDynamicArrayMapChecked(
		db.Adapter, postgresJSONIndexedArrayMapQuery(keyIndex, 1, query), params...,
	)
	return M.SAX(values), valid, err
}

// QStrShiftArrMapChecked keys by the first column and returns the remaining
// columns as arrays, a validity flag, and any database error.
func (db *RDBMS) QStrShiftArrMapChecked(query string, params ...any) (M.SAX, bool, error) {
	values, valid, err := postgresDynamicArrayMapChecked(
		db.Adapter, postgresJSONIndexedArrayMapQuery(0, 2, query), params...,
	)
	return M.SAX(values), valid, err
}

// QStrArrMapChecked is the Go-name alias for QStrShiftArrMapChecked.
func (db *RDBMS) QStrArrMapChecked(query string, params ...any) (M.SAX, bool, error) {
	return db.QStrShiftArrMapChecked(query, params...)
}

// QStrMapMapChecked keys full row maps by the selected column and returns a
// validity flag and any database error.
func (db *RDBMS) QStrMapMapChecked(keyColumn, query string, params ...any) (M.SX, bool, error) {
	values, valid, err := postgresDynamicMapMapChecked(
		db.Adapter, postgresJSONMapMapQuery(keyColumn, query), params...,
	)
	return M.SX(values), valid, err
}

// QFirstMapChecked is the checked dynamic-map reader for a PostgreSQL Tx.
func (tx *Tx) QFirstMapChecked(query string, params ...any) (M.SX, bool, error) {
	values, valid, err := postgresDynamicJSONObjectChecked(tx.Trans, postgresJSONFirstMapQuery(query), params...)
	return M.SX(values), valid, err
}

// QArrayChecked is the checked all-rows array reader for a PostgreSQL Tx.
func (tx *Tx) QArrayChecked(query string, params ...any) (A.X, bool, error) {
	values, valid, err := postgresDynamicJSONArrayChecked(tx.Trans, postgresJSONArrayRowsQuery(query), params...)
	return A.X(values), valid, err
}

// QFirstArrayChecked is the checked first-row array reader for a PostgreSQL Tx.
func (tx *Tx) QFirstArrayChecked(query string, params ...any) (A.X, bool, error) {
	values, valid, err := postgresDynamicJSONArrayChecked(tx.Trans, postgresJSONFirstArrayQuery(query), params...)
	return A.X(values), valid, err
}

// QMapArrayChecked is the checked all-rows map reader for a PostgreSQL Tx.
func (tx *Tx) QMapArrayChecked(query string, params ...any) (A.MSX, bool, error) {
	values, valid, err := postgresDynamicMapArrayChecked(tx.Trans, postgresJSONRowsQuery(query), params...)
	return A.MSX(values), valid, err
}

// QStrIdxArrMapChecked keys arrays by a selected zero-based index on a Tx.
func (tx *Tx) QStrIdxArrMapChecked(keyIndex int64, query string, params ...any) (M.SAX, bool, error) {
	values, valid, err := postgresDynamicArrayMapChecked(
		tx.Trans, postgresJSONIndexedArrayMapQuery(keyIndex, 1, query), params...,
	)
	return M.SAX(values), valid, err
}

// QStrShiftArrMapChecked keys by the first column and returns remaining columns on a Tx.
func (tx *Tx) QStrShiftArrMapChecked(query string, params ...any) (M.SAX, bool, error) {
	values, valid, err := postgresDynamicArrayMapChecked(
		tx.Trans, postgresJSONIndexedArrayMapQuery(0, 2, query), params...,
	)
	return M.SAX(values), valid, err
}

// QStrArrMapChecked is the checked shifted-array-map reader for a PostgreSQL Tx.
func (tx *Tx) QStrArrMapChecked(query string, params ...any) (M.SAX, bool, error) {
	return tx.QStrShiftArrMapChecked(query, params...)
}

// QStrMapMapChecked keys maps by a selected column on a PostgreSQL Tx.
func (tx *Tx) QStrMapMapChecked(keyColumn, query string, params ...any) (M.SX, bool, error) {
	values, valid, err := postgresDynamicMapMapChecked(
		tx.Trans, postgresJSONMapMapQuery(keyColumn, query), params...,
	)
	return M.SX(values), valid, err
}
