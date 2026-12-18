package Pg

import (
	"database/sql"
	"errors"

	"github.com/jmoiron/sqlx"
	"github.com/kokizzu/gotro/M"
)

// QIntCountMapChecked counts values in the first column of each one-column
// row. Invalid, NULL, or wrong-column-count rows increment key zero and make
// valid false. Empty results are valid; query errors are returned with partial
// counts.
func (db *RDBMS) QIntCountMapChecked(query string, params ...any) (M.II, bool, error) {
	if db == nil || db.Adapter == nil {
		return M.II{}, false, errors.New(`PostgreSQL connection is nil`)
	}
	return qIntCountMapChecked(db.Adapter, query, params...)
}

// QStrCountMapChecked counts values in the first column of each one-column
// row. Invalid, NULL, or wrong-column-count rows increment the empty-string key
// and make valid false. Empty results are valid; query errors are returned
// with partial counts.
func (db *RDBMS) QStrCountMapChecked(query string, params ...any) (M.SI, bool, error) {
	if db == nil || db.Adapter == nil {
		return M.SI{}, false, errors.New(`PostgreSQL connection is nil`)
	}
	return qStrCountMapChecked(db.Adapter, query, params...)
}

// QIntBoolMapChecked builds a set from the first column. Invalid, NULL, or
// wrong-column-count rows reuse the previous key (initially zero) and make
// valid false, matching Go's ignored Scan errors and Goose's explicit status.
// Empty results are valid; query errors are returned with the partial set.
func (db *RDBMS) QIntBoolMapChecked(query string, params ...any) (M.IB, bool, error) {
	if db == nil || db.Adapter == nil {
		return M.IB{}, false, errors.New(`PostgreSQL connection is nil`)
	}
	return qIntBoolMapChecked(db.Adapter, query, params...)
}

// QStrBoolMapChecked builds a set from the first column. Invalid, NULL, or
// wrong-column-count rows reuse the previous key (initially empty) and make
// valid false. Empty results are valid; query errors are returned with the
// partial set.
func (db *RDBMS) QStrBoolMapChecked(query string, params ...any) (M.SB, bool, error) {
	if db == nil || db.Adapter == nil {
		return M.SB{}, false, errors.New(`PostgreSQL connection is nil`)
	}
	return qStrBoolMapChecked(db.Adapter, query, params...)
}

// QIntCountMapChecked counts values in the first column of each one-column
// row. Invalid, NULL, or wrong-column-count rows increment key zero and make
// valid false. Empty results are valid; query errors are returned with partial
// counts.
func (tx *Tx) QIntCountMapChecked(query string, params ...any) (M.II, bool, error) {
	if tx == nil || tx.Trans == nil {
		return M.II{}, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return qIntCountMapChecked(tx.Trans, query, params...)
}

// QStrCountMapChecked counts values in the first column of each one-column
// row. Invalid, NULL, or wrong-column-count rows increment the empty-string key
// and make valid false. Empty results are valid; query errors are returned
// with partial counts.
func (tx *Tx) QStrCountMapChecked(query string, params ...any) (M.SI, bool, error) {
	if tx == nil || tx.Trans == nil {
		return M.SI{}, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return qStrCountMapChecked(tx.Trans, query, params...)
}

// QIntBoolMapChecked builds a set from the first column. Invalid, NULL, or
// wrong-column-count rows reuse the previous key (initially zero) and make
// valid false. Empty results are valid; query errors are returned with the
// partial set.
func (tx *Tx) QIntBoolMapChecked(query string, params ...any) (M.IB, bool, error) {
	if tx == nil || tx.Trans == nil {
		return M.IB{}, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return qIntBoolMapChecked(tx.Trans, query, params...)
}

// QStrBoolMapChecked builds a set from the first column. Invalid, NULL, or
// wrong-column-count rows reuse the previous key (initially empty) and make
// valid false. Empty results are valid; query errors are returned with the
// partial set.
func (tx *Tx) QStrBoolMapChecked(query string, params ...any) (M.SB, bool, error) {
	if tx == nil || tx.Trans == nil {
		return M.SB{}, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return qStrBoolMapChecked(tx.Trans, query, params...)
}

func qIntCountMapChecked(queryer postgresQueryx, query string, params ...any) (M.II, bool, error) {
	keys, valid, err := collectFirstColumnChecked(queryer, query, `integer count map`, params, func(rows *sqlx.Rows, columns int) (int64, bool, error) {
		if columns != 1 {
			return 0, false, nil
		}
		var value sql.NullInt64
		if scanFirstColumn(rows, columns, &value) != nil || !value.Valid {
			return 0, false, nil
		}
		return value.Int64, true, nil
	})
	result := M.II{}
	for _, key := range keys {
		result[key]++
	}
	return result, valid, err
}

func qStrCountMapChecked(queryer postgresQueryx, query string, params ...any) (M.SI, bool, error) {
	keys, valid, err := collectFirstColumnChecked(queryer, query, `string count map`, params, func(rows *sqlx.Rows, columns int) (string, bool, error) {
		if columns != 1 {
			return ``, false, nil
		}
		var value sql.NullString
		if scanFirstColumn(rows, columns, &value) != nil || !value.Valid {
			return ``, false, nil
		}
		return value.String, true, nil
	})
	result := M.SI{}
	for _, key := range keys {
		result[key]++
	}
	return result, valid, err
}

func qIntBoolMapChecked(queryer postgresQueryx, query string, params ...any) (M.IB, bool, error) {
	key := int64(0)
	keys, valid, err := collectFirstColumnChecked(queryer, query, `integer set`, params, func(rows *sqlx.Rows, columns int) (int64, bool, error) {
		if columns != 1 {
			return key, false, nil
		}
		var value sql.NullInt64
		if scanFirstColumn(rows, columns, &value) != nil || !value.Valid {
			return key, false, nil
		}
		key = value.Int64
		return key, true, nil
	})
	result := M.IB{}
	for _, value := range keys {
		result[value] = true
	}
	return result, valid, err
}

func qStrBoolMapChecked(queryer postgresQueryx, query string, params ...any) (M.SB, bool, error) {
	key := ``
	keys, valid, err := collectFirstColumnChecked(queryer, query, `string set`, params, func(rows *sqlx.Rows, columns int) (string, bool, error) {
		if columns != 1 {
			return key, false, nil
		}
		var value sql.NullString
		if scanFirstColumn(rows, columns, &value) != nil || !value.Valid {
			return key, false, nil
		}
		key = value.String
		return key, true, nil
	})
	result := M.SB{}
	for _, value := range keys {
		result[value] = true
	}
	return result, valid, err
}
