package Pg

import "github.com/kokizzu/gotro/L"

func postgresCountQuery(query string) string {
	return `
SELECT COUNT(*)
FROM (
	` + query + `
) count_sq0`
}

// QCountChecked wraps a row query in SELECT COUNT(*) and returns the count,
// row-presence flag, and any database error.
func (db *RDBMS) QCountChecked(query string) (int64, bool, error) {
	return db.QIntChecked(postgresCountQuery(query))
}

// QCountChecked is the transaction-backed form of the PostgreSQL row count.
func (tx *Tx) QCountChecked(query string) (int64, bool, error) {
	return tx.QIntChecked(postgresCountQuery(query))
}

// QIdChecked returns the ID for a unique_id lookup and binds the value as a
// parameter. Table names remain trusted SQL identifiers.
func (db *RDBMS) QIdChecked(table, uniqueID string) (int64, bool, error) {
	return db.QIntChecked(`SELECT id FROM `+table+` WHERE unique_id = $1`, uniqueID)
}

// QIdChecked is the transaction-backed form of QIdChecked.
func (tx *Tx) QIdChecked(table, uniqueID string) (int64, bool, error) {
	return tx.QIntChecked(`SELECT id FROM `+table+` WHERE unique_id = $1`, uniqueID)
}

// QExistsChecked reports whether an ID exists, whether the count row was
// returned, and any database error. Table names remain trusted identifiers.
func (db *RDBMS) QExistsChecked(table string, id int64) (bool, bool, error) {
	count, found, err := db.QIntChecked(`SELECT COUNT(*) FROM `+table+` WHERE id = $1`, id)
	return count != 0, found, err
}

// QExistsChecked is the transaction-backed form of QExistsChecked.
func (tx *Tx) QExistsChecked(table string, id int64) (bool, bool, error) {
	count, found, err := tx.QIntChecked(`SELECT COUNT(*) FROM `+table+` WHERE id = $1`, id)
	return count != 0, found, err
}

// QUniqChecked returns the unique_id for a row ID and binds the value as a
// parameter. Table names remain trusted SQL identifiers.
func (db *RDBMS) QUniqChecked(table string, id int64) (string, bool, error) {
	return db.QStrChecked(`SELECT unique_id FROM `+table+` WHERE id = $1`, id)
}

// QUniqChecked is the transaction-backed form of QUniqChecked.
func (tx *Tx) QUniqChecked(table string, id int64) (string, bool, error) {
	return tx.QStrChecked(`SELECT unique_id FROM `+table+` WHERE id = $1`, id)
}

func (db *RDBMS) legacyMetadataQueryError(method, table string, err error) {
	L.PanicIf(err, `%s failed for table %q`, method, table)
}

func (tx *Tx) legacyMetadataQueryError(method, table string, err error) {
	L.PanicIf(err, `%s failed for table %q`, method, table)
}
