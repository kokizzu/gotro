package Pg

import (
	"errors"
	"fmt"
)

func postgresFirstTextRowChecked(queryer postgresQueryer, query string, params ...any) (values []string, found, valid bool, err error) {
	values = []string{}
	rows, err := queryer.Queryx(query, params...)
	if err != nil {
		return values, false, false, fmt.Errorf(`query PostgreSQL first text row: %w`, err)
	}

	columns, columnsErr := rows.Columns()
	if columnsErr != nil {
		closeErr := rows.Close()
		return values, false, false, fmt.Errorf(`read PostgreSQL first text row columns: %w`, errors.Join(columnsErr, closeErr))
	}

	valid = true // No row is a valid empty lookup; found reports its absence.
	var scanErr error
	for rows.Next() {
		if found {
			continue // Match Goose QFirstStrArr: consume later rows only for errors.
		}
		found = true
		if len(columns) == 0 {
			valid = false
			continue
		}
		cells, err := postgresCells(rows, len(columns), len(columns), true)
		if err != nil {
			valid = false
			scanErr = fmt.Errorf(`scan PostgreSQL first text row: %w`, err)
			continue
		}
		values = make([]string, len(cells))
		for index, cell := range cells {
			text, cellValid := postgresText(cell)
			if cellValid {
				values[index] = text
			} else {
				valid = false
			}
		}
	}

	rowsErr := rows.Err()
	closeErr := rows.Close()
	if scanErr != nil || rowsErr != nil || closeErr != nil {
		return values, found, false, fmt.Errorf(`read PostgreSQL first text row: %w`, errors.Join(scanErr, rowsErr, closeErr))
	}
	return values, found, valid, nil
}

// QFirstStrArrChecked reads the first row as owned PostgreSQL text values.
// NULL cells become empty strings and set valid=false. found distinguishes a
// missing row from an empty result, and query/scan/iteration errors are
// returned separately. Later rows are drained only to detect errors.
func (db *RDBMS) QFirstStrArrChecked(query string, params ...any) ([]string, bool, bool, error) {
	if db == nil || db.Adapter == nil {
		return []string{}, false, false, errors.New(`PostgreSQL connection is nil`)
	}
	return postgresFirstTextRowChecked(db.Adapter, query, params...)
}

// QFirstStrArrChecked is the transaction-backed form of the first text row.
func (tx *Tx) QFirstStrArrChecked(query string, params ...any) ([]string, bool, bool, error) {
	if tx == nil || tx.Trans == nil {
		return []string{}, false, false, errors.New(`PostgreSQL transaction is nil`)
	}
	return postgresFirstTextRowChecked(tx.Trans, query, params...)
}
