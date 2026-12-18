package Pg

import (
	"errors"
	"fmt"

	"github.com/kokizzu/gotro/M"
)

// QIntIntMapChecked reads integer key/value rows. Invalid, NULL, or
// wrong-column-count rows still contribute Goose-compatible zero-value map
// entries and set valid=false. Duplicate keys keep the last row. Query and
// row errors are returned separately with any values read so far.
func (db *RDBMS) QIntIntMapChecked(query string, params ...any) (M.II, bool, error) {
	if db == nil || db.Adapter == nil {
		return M.II{}, false, errors.New(`PostgreSQL connection is nil`)
	}
	return qIntIntMapChecked(db.Adapter, query, params...)
}

// QIntStrMapChecked reads integer keys and text values. Invalid keys use zero
// and an empty value; invalid values retain a valid key with an empty value,
// matching Goose's reader. Duplicate keys keep the last row.
func (db *RDBMS) QIntStrMapChecked(query string, params ...any) (M.IS, bool, error) {
	if db == nil || db.Adapter == nil {
		return M.IS{}, false, errors.New(`PostgreSQL connection is nil`)
	}
	return qIntStrMapChecked(db.Adapter, query, params...)
}

// QStrIntMapChecked reads text keys and integer values. Invalid keys use the
// empty string and zero value; invalid values retain a valid key with value
// zero. Duplicate keys keep the last row.
func (db *RDBMS) QStrIntMapChecked(query string, params ...any) (M.SI, bool, error) {
	if db == nil || db.Adapter == nil {
		return M.SI{}, false, errors.New(`PostgreSQL connection is nil`)
	}
	return qStrIntMapChecked(db.Adapter, query, params...)
}

// QStrStrMapChecked reads text key/value rows. Invalid keys use empty strings
// for both fields; invalid values retain a valid key and use an empty value.
// Duplicate keys keep the last row.
func (db *RDBMS) QStrStrMapChecked(query string, params ...any) (M.SS, bool, error) {
	if db == nil || db.Adapter == nil {
		return M.SS{}, false, errors.New(`PostgreSQL connection is nil`)
	}
	return qStrStrMapChecked(db.Adapter, query, params...)
}

// QIntIntMapChecked reads integer key/value rows through the active
// transaction. Its validity and partial-result behavior matches the RDBMS
// method.
func (tx *Tx) QIntIntMapChecked(query string, params ...any) (M.II, bool, error) {
	if tx == nil || tx.Trans == nil {
		return M.II{}, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return qIntIntMapChecked(tx.Trans, query, params...)
}

// QIntStrMapChecked reads integer keys and text values through the active
// transaction. Its validity and partial-result behavior matches the RDBMS
// method.
func (tx *Tx) QIntStrMapChecked(query string, params ...any) (M.IS, bool, error) {
	if tx == nil || tx.Trans == nil {
		return M.IS{}, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return qIntStrMapChecked(tx.Trans, query, params...)
}

// QStrIntMapChecked reads text keys and integer values through the active
// transaction. Its validity and partial-result behavior matches the RDBMS
// method.
func (tx *Tx) QStrIntMapChecked(query string, params ...any) (M.SI, bool, error) {
	if tx == nil || tx.Trans == nil {
		return M.SI{}, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return qStrIntMapChecked(tx.Trans, query, params...)
}

// QStrStrMapChecked reads text key/value rows through the active transaction.
// Its validity and partial-result behavior matches the RDBMS method.
func (tx *Tx) QStrStrMapChecked(query string, params ...any) (M.SS, bool, error) {
	if tx == nil || tx.Trans == nil {
		return M.SS{}, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return qStrStrMapChecked(tx.Trans, query, params...)
}

func qIntIntMapChecked(queryer postgresQueryx, query string, params ...any) (M.II, bool, error) {
	values, valid, err := collectTwoColumnMapChecked(queryer, query, `integer/integer map`, params, func(row []any) (int64, int64, bool) {
		key, keyOK := postgresInt64(row[0])
		if !keyOK {
			return 0, 0, false
		}
		value, valueOK := postgresInt64(row[1])
		return key, value, valueOK
	})
	return M.II(values), valid, err
}

func qIntStrMapChecked(queryer postgresQueryx, query string, params ...any) (M.IS, bool, error) {
	values, valid, err := collectTwoColumnMapChecked(queryer, query, `integer/string map`, params, func(row []any) (int64, string, bool) {
		key, keyOK := postgresInt64(row[0])
		if !keyOK {
			return 0, ``, false
		}
		value, valueOK := postgresText(row[1])
		return key, value, valueOK
	})
	return M.IS(values), valid, err
}

func qStrIntMapChecked(queryer postgresQueryx, query string, params ...any) (M.SI, bool, error) {
	values, valid, err := collectTwoColumnMapChecked(queryer, query, `string/integer map`, params, func(row []any) (string, int64, bool) {
		key, keyOK := postgresText(row[0])
		if !keyOK {
			return ``, 0, false
		}
		value, valueOK := postgresInt64(row[1])
		return key, value, valueOK
	})
	return M.SI(values), valid, err
}

func qStrStrMapChecked(queryer postgresQueryx, query string, params ...any) (M.SS, bool, error) {
	values, valid, err := collectTwoColumnMapChecked(queryer, query, `string/string map`, params, func(row []any) (string, string, bool) {
		key, keyOK := postgresText(row[0])
		if !keyOK {
			return ``, ``, false
		}
		value, valueOK := postgresText(row[1])
		return key, value, valueOK
	})
	return M.SS(values), valid, err
}

func collectTwoColumnMapChecked[K comparable, V any](
	queryer postgresQueryx,
	query string,
	label string,
	params []any,
	scan func([]any) (K, V, bool),
) (map[K]V, bool, error) {
	values := make(map[K]V)
	rows, err := queryer.Queryx(query, params...)
	if err != nil {
		return values, false, fmt.Errorf(`query PostgreSQL %s: %w`, label, err)
	}
	columns, err := rows.Columns()
	if err != nil {
		for rows.Next() {
			// Drain the result so row and close errors are still observed.
		}
		readErr := finishCheckedRows(rows, label)
		return values, false, fmt.Errorf(`read PostgreSQL %s: %w`, label, errors.Join(err, readErr))
	}

	valid := true
	for rows.Next() {
		var key K
		var value V
		rowValid := false
		if len(columns) == 2 {
			cells, scanErr := rows.SliceScan()
			if scanErr == nil && len(cells) == 2 {
				key, value, rowValid = scan(cells)
			}
		}
		values[key] = value
		if !rowValid {
			valid = false
		}
	}
	if readErr := finishCheckedRows(rows, label); readErr != nil {
		return values, false, fmt.Errorf(`read PostgreSQL %s: %w`, label, readErr)
	}
	return values, valid, nil
}
