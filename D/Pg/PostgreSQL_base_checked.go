package Pg

import (
	"encoding/json"
	"errors"
	"fmt"

	"github.com/kokizzu/gotro/M"
)

const postgresBaseSelectColumns = "id, unique_id, created_at, updated_at, deleted_at, restored_at, modified_at, created_by, updated_by, deleted_by, restored_by, COALESCE(is_deleted, false) AS is_deleted, COALESCE(data::text, '') AS data"

func postgresBaseDataToMapChecked(base *Base) bool {
	if base.DataStr == `` {
		return true
	}
	var data M.SX
	if err := json.Unmarshal([]byte(base.DataStr), &data); err != nil {
		base.XData = M.SX{}
		return false
	}
	base.XData = data
	return true
}

func postgresBaseChecked(queryer postgresQueryer, table, predicate string, value any) (base Base, found, valid bool, err error) {
	base.Table = table
	query := `SELECT ` + postgresBaseSelectColumns + ` FROM ` + table + ` WHERE ` + predicate
	rows, err := queryer.Queryx(query, value)
	if err != nil {
		return base, false, false, fmt.Errorf(`query PostgreSQL Base: %w`, err)
	}

	columns, columnsErr := rows.Columns()
	if columnsErr != nil {
		closeErr := rows.Close()
		return base, false, false, fmt.Errorf(`read PostgreSQL Base columns: %w`, errors.Join(columnsErr, closeErr))
	}

	valid = true // An empty result is a valid lookup with found=false.
	var scanErr error
	for rows.Next() {
		if found {
			continue // Goose's Base loaders interpret only the first row.
		}
		found = true
		if len(columns) != 13 {
			valid = false
			continue
		}
		if err := rows.StructScan(&base); err != nil {
			valid = false
			scanErr = fmt.Errorf(`scan PostgreSQL Base row: %w`, err)
			continue
		}
		valid = postgresBaseDataToMapChecked(&base)
	}

	rowsErr := rows.Err()
	closeErr := rows.Close()
	if scanErr != nil || rowsErr != nil || closeErr != nil {
		return base, found, false, fmt.Errorf(`read PostgreSQL Base rows: %w`, errors.Join(scanErr, rowsErr, closeErr))
	}
	return base, found, valid, nil
}

// QBaseChecked loads a PostgreSQL Base by ID and reports row presence,
// row validity, and database/scan errors separately. A nonpositive ID is a
// valid missing lookup and does not issue a query. Table names are trusted SQL
// identifiers. Invalid or non-object JSON marks valid=false and leaves an
// empty XData map, matching Goose's Base loader.
func (db *RDBMS) QBaseChecked(table string, id int64) (base Base, found, valid bool, err error) {
	base.Table = table
	base.Connection = db
	if db == nil || db.Adapter == nil {
		return base, false, false, errors.New(`PostgreSQL connection is nil`)
	}
	if id <= 0 {
		return base, false, true, nil
	}
	base, found, valid, err = postgresBaseChecked(db.Adapter, table, `id = $1`, id)
	base.Connection = db
	return
}

// QBaseChecked is the transaction-backed form of RDBMS.QBaseChecked.
func (tx *Tx) QBaseChecked(table string, id int64) (base Base, found, valid bool, err error) {
	base.Table = table
	if tx == nil || tx.Trans == nil {
		return base, false, false, errors.New(`PostgreSQL transaction is nil`)
	}
	if id <= 0 {
		return base, false, true, nil
	}
	return postgresBaseChecked(tx.Trans, table, `id = $1`, id)
}

// QBaseUniqChecked loads a PostgreSQL Base by unique_id and reports row
// presence, row validity, and database/scan errors separately. An empty key is
// a valid missing lookup and does not issue a query. Table names are trusted
// SQL identifiers.
func (db *RDBMS) QBaseUniqChecked(table, uniqueID string) (base Base, found, valid bool, err error) {
	base.Table = table
	base.Connection = db
	if db == nil || db.Adapter == nil {
		return base, false, false, errors.New(`PostgreSQL connection is nil`)
	}
	if uniqueID == `` {
		return base, false, true, nil
	}
	base, found, valid, err = postgresBaseChecked(db.Adapter, table, `unique_id = $1`, uniqueID)
	base.Connection = db
	return
}

// QBaseUniqChecked is the transaction-backed form of RDBMS.QBaseUniqChecked.
func (tx *Tx) QBaseUniqChecked(table, uniqueID string) (base Base, found, valid bool, err error) {
	base.Table = table
	if tx == nil || tx.Trans == nil {
		return base, false, false, errors.New(`PostgreSQL transaction is nil`)
	}
	if uniqueID == `` {
		return base, false, true, nil
	}
	return postgresBaseChecked(tx.Trans, table, `unique_id = $1`, uniqueID)
}
