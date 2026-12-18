package Pg

import (
	"database/sql"
	"errors"
	"fmt"

	"github.com/jmoiron/sqlx"
)

// QIntStrChecked reads int64 and string values from the first row's first two
// columns. Missing rows, NULL values, malformed integer text, or a column
// count other than two return zero values and valid=false. Query and later row
// errors are returned separately; values from the first row are retained if a
// later row fails.
func (db *RDBMS) QIntStrChecked(query string, params ...any) (int64, string, bool, error) {
	if db == nil || db.Adapter == nil {
		return 0, ``, false, errors.New(`PostgreSQL connection is nil`)
	}
	return qIntStrChecked(db.Adapter, query, params...)
}

// QStrIntChecked reads string and int64 values from the first row's first two
// columns. Missing rows, NULL values, malformed integer text, or a column
// count other than two return zero values and valid=false. Query and later row
// errors are returned separately; values from the first row are retained if a
// later row fails.
func (db *RDBMS) QStrIntChecked(query string, params ...any) (string, int64, bool, error) {
	if db == nil || db.Adapter == nil {
		return ``, 0, false, errors.New(`PostgreSQL connection is nil`)
	}
	return qStrIntChecked(db.Adapter, query, params...)
}

// QStrStrChecked reads two strings from the first row's first two columns.
// Missing rows, NULL values, or a column count other than two return empty
// strings and valid=false. Query and later row errors are returned separately;
// values from the first row are retained if a later row fails.
func (db *RDBMS) QStrStrChecked(query string, params ...any) (string, string, bool, error) {
	if db == nil || db.Adapter == nil {
		return ``, ``, false, errors.New(`PostgreSQL connection is nil`)
	}
	return qStrStrChecked(db.Adapter, query, params...)
}

// QIntStrChecked reads int64 and string values from the first row's first two
// columns. Missing rows, NULL values, malformed integer text, or a column
// count other than two return zero values and valid=false. Query and later row
// errors are returned separately; values from the first row are retained if a
// later row fails.
func (tx *Tx) QIntStrChecked(query string, params ...any) (int64, string, bool, error) {
	if tx == nil || tx.Trans == nil {
		return 0, ``, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return qIntStrChecked(tx.Trans, query, params...)
}

// QStrIntChecked reads string and int64 values from the first row's first two
// columns. Missing rows, NULL values, malformed integer text, or a column
// count other than two return zero values and valid=false. Query and later row
// errors are returned separately; values from the first row are retained if a
// later row fails.
func (tx *Tx) QStrIntChecked(query string, params ...any) (string, int64, bool, error) {
	if tx == nil || tx.Trans == nil {
		return ``, 0, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return qStrIntChecked(tx.Trans, query, params...)
}

// QStrStrChecked reads two strings from the first row's first two columns.
// Missing rows, NULL values, or a column count other than two return empty
// strings and valid=false. Query and later row errors are returned separately;
// values from the first row are retained if a later row fails.
func (tx *Tx) QStrStrChecked(query string, params ...any) (string, string, bool, error) {
	if tx == nil || tx.Trans == nil {
		return ``, ``, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return qStrStrChecked(tx.Trans, query, params...)
}

func qIntStrChecked(queryer postgresQueryx, query string, params ...any) (int64, string, bool, error) {
	return collectFirstPairChecked(queryer, query, `integer/string pair`, params, func(rows *sqlx.Rows, columns int) (int64, string, bool) {
		var integer sql.NullInt64
		var text sql.NullString
		if scanFirstTwoColumns(rows, columns, &integer, &text) != nil || !integer.Valid || !text.Valid {
			return 0, ``, false
		}
		return integer.Int64, text.String, true
	})
}

func qStrIntChecked(queryer postgresQueryx, query string, params ...any) (string, int64, bool, error) {
	return collectFirstPairChecked(queryer, query, `string/integer pair`, params, func(rows *sqlx.Rows, columns int) (string, int64, bool) {
		var text sql.NullString
		var integer sql.NullInt64
		if scanFirstTwoColumns(rows, columns, &text, &integer) != nil || !text.Valid || !integer.Valid {
			return ``, 0, false
		}
		return text.String, integer.Int64, true
	})
}

func qStrStrChecked(queryer postgresQueryx, query string, params ...any) (string, string, bool, error) {
	return collectFirstPairChecked(queryer, query, `string/string pair`, params, func(rows *sqlx.Rows, columns int) (string, string, bool) {
		var first sql.NullString
		var second sql.NullString
		if scanFirstTwoColumns(rows, columns, &first, &second) != nil || !first.Valid || !second.Valid {
			return ``, ``, false
		}
		return first.String, second.String, true
	})
}

func collectFirstPairChecked[T1, T2 any](
	queryer postgresQueryx,
	query string,
	label string,
	params []any,
	scan func(*sqlx.Rows, int) (T1, T2, bool),
) (T1, T2, bool, error) {
	var first T1
	var second T2
	rows, err := queryer.Queryx(query, params...)
	if err != nil {
		return first, second, false, fmt.Errorf(`query PostgreSQL %s: %w`, label, err)
	}

	seen := false
	valid := false
	var metadataErr error
	if rows.Next() {
		seen = true
		columns, columnsErr := rows.Columns()
		if columnsErr != nil {
			metadataErr = columnsErr
		} else if len(columns) == 2 {
			first, second, valid = scan(rows, len(columns))
		}
	}
	for rows.Next() {
		// Goose consumes the complete result to expose errors after the first row.
	}
	readErr := finishCheckedRows(rows, label)
	if joined := errors.Join(metadataErr, readErr); joined != nil {
		return first, second, false, fmt.Errorf(`read PostgreSQL %s: %w`, label, joined)
	}
	return first, second, seen && valid, nil
}

func scanFirstTwoColumns(rows *sqlx.Rows, columns int, first, second any) error {
	if columns != 2 {
		return errors.New(`PostgreSQL result does not have two columns`)
	}
	return rows.Scan(first, second)
}
