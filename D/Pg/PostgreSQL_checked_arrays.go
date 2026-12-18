package Pg

import (
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"strconv"
	"strings"

	"github.com/jmoiron/sqlx"
)

type postgresQueryx interface {
	Queryx(query string, args ...any) (*sqlx.Rows, error)
}

// QIntArrChecked collects the first column from every row as int64 values.
// NULL or invalid cells retain their position as zero and make valid false;
// an empty result is valid. Query and row errors are returned separately, and
// values read before a row error are preserved.
func (db *RDBMS) QIntArrChecked(query string, params ...any) ([]int64, bool, error) {
	if db == nil || db.Adapter == nil {
		return []int64{}, false, errors.New(`PostgreSQL connection is nil`)
	}
	return qIntArrChecked(db.Adapter, query, params...)
}

// QStrArrChecked collects the first column from every row as owned strings.
// NULL or invalid cells retain their position as empty strings and make valid
// false; an empty result is valid. Query and row errors are returned
// separately, and values read before a row error are preserved.
func (db *RDBMS) QStrArrChecked(query string, params ...any) ([]string, bool, error) {
	if db == nil || db.Adapter == nil {
		return []string{}, false, errors.New(`PostgreSQL connection is nil`)
	}
	return qStrArrChecked(db.Adapter, query, params...)
}

// QJsonIntArrChecked reads the first column of the first row as a JSON array
// and converts its scalar members like Goose's X::ToI. Missing rows, NULL,
// malformed JSON, and non-array JSON return valid=false. An empty JSON array
// is valid. Later rows are drained for driver errors but do not affect values.
func (db *RDBMS) QJsonIntArrChecked(query string, params ...any) ([]int64, bool, error) {
	if db == nil || db.Adapter == nil {
		return []int64{}, false, errors.New(`PostgreSQL connection is nil`)
	}
	return qJsonIntArrChecked(db.Adapter, query, params...)
}

// QIntArrChecked collects the first column from every row as int64 values.
// NULL or invalid cells retain their position as zero and make valid false;
// an empty result is valid. Query and row errors are returned separately, and
// values read before a row error are preserved.
func (tx *Tx) QIntArrChecked(query string, params ...any) ([]int64, bool, error) {
	if tx == nil || tx.Trans == nil {
		return []int64{}, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return qIntArrChecked(tx.Trans, query, params...)
}

// QStrArrChecked collects the first column from every row as owned strings.
// NULL or invalid cells retain their position as empty strings and make valid
// false; an empty result is valid. Query and row errors are returned
// separately, and values read before a row error are preserved.
func (tx *Tx) QStrArrChecked(query string, params ...any) ([]string, bool, error) {
	if tx == nil || tx.Trans == nil {
		return []string{}, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return qStrArrChecked(tx.Trans, query, params...)
}

// QJsonIntArrChecked reads the first column of the first row as a JSON array
// and converts its scalar members like Goose's X::ToI. Missing rows, NULL,
// malformed JSON, and non-array JSON return valid=false. An empty JSON array
// is valid. Later rows are drained for driver errors but do not affect values.
func (tx *Tx) QJsonIntArrChecked(query string, params ...any) ([]int64, bool, error) {
	if tx == nil || tx.Trans == nil {
		return []int64{}, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return qJsonIntArrChecked(tx.Trans, query, params...)
}

func qIntArrChecked(queryer postgresQueryx, query string, params ...any) ([]int64, bool, error) {
	values, valid, err := collectFirstColumnChecked(queryer, query, `integer array`, params, func(rows *sqlx.Rows, columns int) (int64, bool, error) {
		var value sql.NullInt64
		if err := scanFirstColumn(rows, columns, &value); err != nil {
			return 0, false, nil // Cell conversion failures are validity failures, like Goose Int64.
		}
		return value.Int64, value.Valid, nil
	})
	return values, valid, err
}

func qStrArrChecked(queryer postgresQueryx, query string, params ...any) ([]string, bool, error) {
	values, valid, err := collectFirstColumnChecked(queryer, query, `string array`, params, func(rows *sqlx.Rows, columns int) (string, bool, error) {
		cells, err := postgresCells(rows, columns, 1, false)
		if err != nil {
			return ``, false, nil // Cell conversion failures are validity failures, like Goose Text.
		}
		value, valid := postgresText(cells[0])
		return value, valid, nil
	})
	return values, valid, err
}

func qJsonIntArrChecked(queryer postgresQueryx, query string, params ...any) ([]int64, bool, error) {
	values := []int64{}
	rows, err := queryer.Queryx(query, params...)
	if err != nil {
		return values, false, fmt.Errorf(`query PostgreSQL JSON integer array: %w`, err)
	}

	seen := false
	valid := false
	var metadataErr error
	if rows.Next() {
		seen = true
		columns, columnsErr := rows.Columns()
		if columnsErr != nil {
			metadataErr = columnsErr
		} else if len(columns) > 0 {
			cells, scanErr := postgresCells(rows, len(columns), 1, false)
			if scanErr == nil {
				if text, textValid := postgresText(cells[0]); textValid {
					values, valid = gooseJSONIntArray(text)
				}
			}
		}
	}
	for rows.Next() {
		// Goose consumes all result rows even though this helper reads only the first.
	}
	if !seen {
		values = []int64{}
	}
	readErr := finishCheckedRows(rows, `JSON integer array`)
	if joined := errors.Join(metadataErr, readErr); joined != nil {
		return values, false, fmt.Errorf(`read PostgreSQL JSON integer array: %w`, joined)
	}
	return values, seen && valid, nil
}

func collectFirstColumnChecked[T any](
	queryer postgresQueryx,
	query string,
	label string,
	params []any,
	scan func(*sqlx.Rows, int) (T, bool, error),
) ([]T, bool, error) {
	values := []T{}
	rows, err := queryer.Queryx(query, params...)
	if err != nil {
		return values, false, fmt.Errorf(`query PostgreSQL %s: %w`, label, err)
	}

	valid := true
	var metadataErr error
	for rows.Next() {
		var value T
		columns, columnsErr := rows.Columns()
		itemValid := false
		if columnsErr != nil {
			valid = false
			metadataErr = errors.Join(metadataErr, columnsErr)
		} else if len(columns) == 0 {
			valid = false
		} else {
			value, itemValid, err = scan(rows, len(columns))
			if err != nil {
				valid = false
				metadataErr = errors.Join(metadataErr, err)
			}
		}
		values = append(values, value)
		valid = valid && itemValid
	}
	readErr := finishCheckedRows(rows, label)
	if joined := errors.Join(metadataErr, readErr); joined != nil {
		return values, false, fmt.Errorf(`read PostgreSQL %s: %w`, label, joined)
	}
	return values, valid, nil
}

func scanFirstColumn(rows *sqlx.Rows, columns int, first any) error {
	if columns == 0 {
		return errors.New(`PostgreSQL result has no columns`)
	}
	destinations := make([]any, columns)
	destinations[0] = first
	for index := 1; index < columns; index++ {
		destinations[index] = new(any)
	}
	return rows.Scan(destinations...)
}

func finishCheckedRows(rows *sqlx.Rows, label string) error {
	readErr := rows.Err()
	closeErr := rows.Close()
	if joined := errors.Join(readErr, closeErr); joined != nil {
		return fmt.Errorf(`read PostgreSQL %s: %w`, label, joined)
	}
	return nil
}

func gooseJSONIntArray(text string) ([]int64, bool) {
	values := []int64{}
	decoder := json.NewDecoder(strings.NewReader(text))
	decoder.UseNumber()
	var items []any
	if err := decoder.Decode(&items); err != nil || items == nil || !strings.HasPrefix(strings.TrimSpace(text), `[`) {
		return values, false
	}
	var trailing any
	if err := decoder.Decode(&trailing); err != io.EOF {
		return values, false
	}
	values = make([]int64, 0, len(items))
	for _, item := range items {
		switch value := item.(type) {
		case json.Number:
			values = append(values, gooseJSONInt(value.String()))
		case string:
			values = append(values, gooseJSONInt(value))
		case bool:
			if value {
				values = append(values, 1)
			} else {
				values = append(values, 0)
			}
		default:
			values = append(values, 0)
		}
	}
	return values, true
}

func gooseJSONInt(text string) int64 {
	if value, err := strconv.ParseInt(text, 10, 64); err == nil {
		return value
	}
	if value, err := strconv.ParseFloat(text, 64); err == nil {
		return int64(value)
	}
	return 0
}
