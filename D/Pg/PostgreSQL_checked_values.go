package Pg

import (
	"database/sql"
	"errors"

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
