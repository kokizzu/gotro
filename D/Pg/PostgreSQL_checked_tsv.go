package Pg

import (
	"bytes"
	"errors"
	"fmt"
)

func postgresTSVHeader(header string) bytes.Buffer {
	var result bytes.Buffer
	result.WriteString(header)
	return result
}

func postgresTSVChecked(queryer postgresQueryer, header, query string, params ...any) (bytes.Buffer, error) {
	result := postgresTSVHeader(header)
	rows, err := queryer.Queryx(query, params...)
	if err != nil {
		return result, fmt.Errorf(`query PostgreSQL TSV: %w`, err)
	}

	columns, columnsErr := rows.Columns()
	if columnsErr != nil {
		closeErr := rows.Close()
		return result, fmt.Errorf(`read PostgreSQL TSV columns: %w`, errors.Join(columnsErr, closeErr))
	}

	var scanErr error
	for rows.Next() {
		cells, err := postgresCells(rows, len(columns), len(columns), true)
		if err != nil {
			scanErr = fmt.Errorf(`scan PostgreSQL TSV row: %w`, err)
			break
		}
		for _, cell := range cells {
			text, valid := postgresText(cell)
			if valid {
				result.WriteString(text)
			}
			result.WriteByte('\t')
		}
		result.WriteByte('\n')
	}

	rowsErr := rows.Err()
	closeErr := rows.Close()
	if scanErr != nil || rowsErr != nil || closeErr != nil {
		return result, fmt.Errorf(`read PostgreSQL TSV rows: %w`, errors.Join(scanErr, rowsErr, closeErr))
	}
	return result, nil
}

// QTsvChecked writes the header and PostgreSQL text values, returning partial
// output together with query, scan, iteration, or close errors.
func (db *RDBMS) QTsvChecked(header, query string, params ...any) (bytes.Buffer, error) {
	if db == nil || db.Adapter == nil {
		return postgresTSVHeader(header), errors.New(`PostgreSQL connection is nil`)
	}
	return postgresTSVChecked(db.Adapter, header, query, params...)
}

// QTsvChecked is the transaction-backed form of the PostgreSQL TSV export.
func (tx *Tx) QTsvChecked(header, query string, params ...any) (bytes.Buffer, error) {
	if tx == nil || tx.Trans == nil {
		return postgresTSVHeader(header), errors.New(`PostgreSQL transaction is nil`)
	}
	return postgresTSVChecked(tx.Trans, header, query, params...)
}
