package Pg

import (
	"database/sql"
	"errors"
	"fmt"
	"math"
	"strconv"

	"github.com/jmoiron/sqlx"
)

func postgresInt64(value any) (int64, bool) {
	var result sql.NullInt64
	if err := result.Scan(value); err != nil || !result.Valid {
		return 0, false
	}
	return result.Int64, true
}

func postgresText(value any) (string, bool) {
	if value == nil {
		return ``, false
	}
	if boolean, ok := value.(bool); ok {
		if boolean {
			return `t`, true
		}
		return `f`, true
	}
	var result sql.NullString
	if err := result.Scan(value); err != nil || !result.Valid {
		return ``, false
	}
	return result.String, true
}

type postgresTextScanner string

func (value *postgresTextScanner) Scan(source any) error {
	if boolean, ok := source.(bool); ok {
		if boolean {
			*value = `t`
		} else {
			*value = `f`
		}
		return nil
	}
	var text sql.NullString
	if err := text.Scan(source); err != nil {
		return err
	}
	if !text.Valid {
		return errors.New(`converting NULL to string is unsupported`)
	}
	*value = postgresTextScanner(text.String)
	return nil
}

type postgresQueryer interface {
	Queryx(query string, args ...any) (*sqlx.Rows, error)
}

func postgresFirstTextChecked(queryer postgresQueryer, query string, params ...any) (value string, found bool, err error) {
	rows, err := queryer.Queryx(query, params...)
	if err != nil {
		return ``, false, fmt.Errorf(`query PostgreSQL scalar: %w`, err)
	}
	if !rows.Next() {
		rowsErr := rows.Err()
		closeErr := rows.Close()
		if rowsErr != nil || closeErr != nil {
			return ``, false, fmt.Errorf(`read PostgreSQL scalar: %w`, errors.Join(rowsErr, closeErr))
		}
		return ``, false, nil
	}
	columns, columnsErr := rows.Columns()
	if columnsErr != nil {
		closeErr := rows.Close()
		return ``, false, fmt.Errorf(`scan PostgreSQL scalar: %w`, errors.Join(columnsErr, closeErr))
	}
	cells, scanErr := postgresCells(rows, len(columns), 1, false)
	if scanErr != nil {
		closeErr := rows.Close()
		return ``, false, fmt.Errorf(`scan PostgreSQL scalar: %w`, errors.Join(scanErr, closeErr))
	}
	value, found = postgresText(cells[0])
	for rows.Next() {
		// Goose's Query callback consumes all rows even though scalar helpers
		// only interpret the first one.
	}
	rowsErr := rows.Err()
	closeErr := rows.Close()
	if rowsErr != nil || closeErr != nil {
		return value, found, fmt.Errorf(`read PostgreSQL scalar: %w`, errors.Join(rowsErr, closeErr))
	}
	if !found {
		return ``, false, nil
	}
	return value, true, nil
}

func postgresCheckedInt(text string, found bool, err error) (int64, bool, error) {
	if !found {
		return 0, found, err
	}
	value, parseErr := strconv.ParseInt(text, 10, 64)
	if parseErr != nil {
		return 0, false, err
	}
	return value, true, err
}

func postgresCheckedFloat(text string, found bool, err error) (float64, bool, error) {
	if !found {
		return 0, found, err
	}
	switch text {
	case `NaN`:
		return math.NaN(), true, err
	case `Infinity`, `+Infinity`:
		return math.Inf(1), true, err
	case `-Infinity`:
		return math.Inf(-1), true, err
	}
	value, parseErr := strconv.ParseFloat(text, 64)
	if parseErr != nil {
		return 0, true, err
	}
	return value, true, err
}

func postgresCheckedBool(text string, found bool, err error) (bool, bool, error) {
	if !found {
		return false, found, err
	}
	return text == `t`, true, err
}

func (db *RDBMS) qFirstTextChecked(query string, params ...any) (string, bool, error) {
	if db == nil || db.Adapter == nil {
		return ``, false, errors.New(`PostgreSQL connection is nil`)
	}
	return postgresFirstTextChecked(db.Adapter, query, params...)
}

func (tx *Tx) qFirstTextChecked(query string, params ...any) (string, bool, error) {
	if tx == nil || tx.Trans == nil {
		return ``, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return postgresFirstTextChecked(tx.Trans, query, params...)
}

// QStrChecked reads the first column of the first row as text.
func (tx *Tx) QStrChecked(query string, params ...any) (string, bool, error) {
	return tx.qFirstTextChecked(query, params...)
}

// QIntChecked reads the first column of the first row as a signed 64-bit integer.
func (tx *Tx) QIntChecked(query string, params ...any) (int64, bool, error) {
	text, found, err := tx.qFirstTextChecked(query, params...)
	return postgresCheckedInt(text, found, err)
}

// QFloatChecked reads the first column of the first row as a float64.
func (tx *Tx) QFloatChecked(query string, params ...any) (float64, bool, error) {
	text, found, err := tx.qFirstTextChecked(query, params...)
	return postgresCheckedFloat(text, found, err)
}

// QBoolChecked reads the first column of the first row as a PostgreSQL boolean.
func (tx *Tx) QBoolChecked(query string, params ...any) (bool, bool, error) {
	text, found, err := tx.qFirstTextChecked(query, params...)
	return postgresCheckedBool(text, found, err)
}

func postgresCells(rows *sqlx.Rows, columns, expected int, exact bool) ([]any, error) {
	if columns < expected || (exact && columns != expected) {
		return nil, errors.New(`PostgreSQL result has an unexpected column count`)
	}
	values, err := rows.SliceScan()
	if err != nil {
		return nil, err
	}
	if len(values) != columns {
		return nil, errors.New(`PostgreSQL row column count changed`)
	}
	return values, nil
}
