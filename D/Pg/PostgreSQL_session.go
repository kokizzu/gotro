package Pg

import (
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"strconv"
	"strings"
	"time"

	"github.com/kokizzu/gotro/D"
	"github.com/kokizzu/gotro/L"
	"github.com/kokizzu/gotro/M"
	"github.com/kokizzu/gotro/T"
)

var SESSION_DBACTOR_ID = int64(1)
var SESSION_VALUE_KEY = `value`
var SESSION_EXPIRY_KEY = `expired_at`

type PostgreSession struct {
	Pool  *RDBMS
	Table string
}

func NewSession(conn *RDBMS, table, users_table string) *PostgreSession {
	sess, err := NewSessionChecked(conn, table, users_table)
	L.PanicIf(err, `PostgreSession.NewSession failed`)
	return sess
}

// NewSessionChecked initializes the shared PostgreSQL helper functions and
// session/audit tables, returning database errors instead of panicking.
func NewSessionChecked(conn *RDBMS, table, users_table string) (*PostgreSession, error) {
	if conn == nil || conn.Adapter == nil {
		return nil, errors.New(`PostgreSQL connection is nil`)
	}
	sess := &PostgreSession{
		Pool:  conn,
		Table: table,
	}
	if err := InitFunctionsChecked(sess.Pool); err != nil {
		return nil, fmt.Errorf(`initialize PostgreSQL session helper functions: %w`, err)
	}
	if err := sess.Pool.CreateBaseTableChecked(table, users_table); err != nil {
		return nil, fmt.Errorf(`initialize PostgreSQL session tables: %w`, err)
	}
	return sess, nil
}

func (sess PostgreSession) Product() string {
	return D.POSTGRE
}
func (sess PostgreSession) Del(key string) {
	_, err := sess.DelChecked(key)
	L.PanicIf(err, `PostgreSession.Del failed`)
}

// DelChecked soft-deletes an active session row and reports whether a row was
// changed. Database errors are returned for callers that need to handle them.
func (sess PostgreSession) DelChecked(key string) (deleted bool, err error) {
	query := `UPDATE ` + ZZ(sess.Table) + ` SET deleted_by = $1, is_deleted = TRUE WHERE unique_id = $2 AND NOT is_deleted`
	result, err := sess.Pool.Adapter.Exec(query, SESSION_DBACTOR_ID, key)
	if err != nil {
		return false, err
	}
	affected, err := result.RowsAffected()
	if err != nil {
		return false, err
	}
	return affected > 0, nil
}

func (sess PostgreSession) Expiry(key string) int64 {
	dm := sess.Pool.QBaseUniq(sess.Table, key)
	if dm.Id < 1 || dm.IsDeleted {
		return 0
	}
	expired_at := dm.GetInt(SESSION_EXPIRY_KEY)
	if expired_at < 1 {
		return 0
	}
	return expired_at - T.Epoch()
}

// ExpiryChecked reads the remaining whole seconds before expiration. It returns
// found=false for a missing or deleted session and propagates database or JSON
// decoding errors.
func (sess PostgreSession) ExpiryChecked(key string) (expiry int64, found bool, err error) {
	data, found, err := sess.sessionDataChecked(key)
	if err != nil || !found {
		return 0, found, err
	}
	expiredAt := data.GetInt(SESSION_EXPIRY_KEY)
	if expiredAt < 1 {
		return 0, true, nil
	}
	return expiredAt - T.Epoch(), true, nil
}

func (sess PostgreSession) FadeVal(key string, val any, sec int64) {
	_, _, err := sess.FadeValChecked(key, val, sec)
	L.PanicIf(err, `PostgreSession.FadeVal failed`)
}

// FadeValChecked stores a value and expiration while preserving other session
// fields. It returns the row ID, whether PostgreSQL returned a row, and any
// encoding or database error.
func (sess PostgreSession) FadeValChecked(key string, val any, sec int64) (id int64, found bool, err error) {
	encoded, err := json.Marshal(val)
	if err != nil {
		return 0, false, err
	}
	expiresAt := T.EpochAfter(time.Second * time.Duration(sec))
	return sess.setValueJSONChecked(key, encoded, &expiresAt)
}

func (sess PostgreSession) FadeStr(key, val string, sec int64) {
	_, _, err := sess.FadeStrChecked(key, val, sec)
	L.PanicIf(err, `PostgreSession.FadeStr failed`)
}

func (sess PostgreSession) FadeInt(key string, val int64, sec int64) {
	_, _, err := sess.FadeIntChecked(key, val, sec)
	L.PanicIf(err, `PostgreSession.FadeInt failed`)
}

func (sess PostgreSession) FadeFloat(key string, val float64, sec int64) {
	_, _, err := sess.FadeFloatChecked(key, val, sec)
	L.PanicIf(err, `PostgreSession.FadeFloat failed`)
}

func (sess PostgreSession) FadeBool(key string, val bool, sec int64) {
	_, _, err := sess.FadeBoolChecked(key, val, sec)
	L.PanicIf(err, `PostgreSession.FadeBool failed`)
}

func (sess PostgreSession) FadeMSX(key string, val M.SX, sec int64) {
	sess.FadeVal(key, val, sec)
}

func (sess PostgreSession) GetStr(key string) string {
	dm := sess.Pool.QBaseUniq(sess.Table, key)
	if dm.Id < 1 || dm.IsDeleted || dm.XData == nil {
		return ``
	}
	return dm.GetStr(SESSION_VALUE_KEY)
}

// GetStrChecked returns the session value using M.SX.GetStr conversions. The
// found flag reports whether an active session row exists; a missing value
// within an existing row returns an empty string with found=true.
func (sess PostgreSession) GetStrChecked(key string) (value string, found bool, err error) {
	data, found, err := sess.sessionDataChecked(key)
	if err != nil || !found {
		return ``, found, err
	}
	return data.GetStr(SESSION_VALUE_KEY), true, nil
}

func (sess PostgreSession) GetInt(key string) int64 {
	dm := sess.Pool.QBaseUniq(sess.Table, key)
	if dm.Id < 1 || dm.IsDeleted || dm.XData == nil {
		return 0
	}
	return dm.GetInt(SESSION_VALUE_KEY)
}

// GetIntChecked returns the session value using M.SX.GetInt conversions. The
// found flag reports whether an active session row exists; a missing value
// within an existing row returns zero with found=true.
func (sess PostgreSession) GetIntChecked(key string) (value int64, found bool, err error) {
	data, found, err := sess.sessionDataChecked(key)
	if err != nil || !found {
		return 0, found, err
	}
	return data.GetInt(SESSION_VALUE_KEY), true, nil
}

func (sess PostgreSession) GetMSX(key string) M.SX {
	dm := sess.Pool.QBaseUniq(sess.Table, key)
	if dm.Id < 1 || dm.IsDeleted || dm.XData == nil {
		return M.SX{}
	}
	return dm.GetMSX(SESSION_VALUE_KEY)
}

// GetMSXChecked returns the session value only when it is a JSON object. Its
// found flag is false for missing, null, scalar, or array values, matching
// Goose PgSession.GetJson; PostgreSQL errors and invalid stored JSON are
// returned to the caller.
func (sess PostgreSession) GetMSXChecked(key string) (value M.SX, found bool, err error) {
	data, rowFound, err := sess.sessionDataChecked(key)
	if err != nil || !rowFound {
		return M.SX{}, false, err
	}
	value, found = data[SESSION_VALUE_KEY].(map[string]any)
	if !found {
		return M.SX{}, false, nil
	}
	return value, true, nil
}

// sessionDataChecked reads the active session's JSONB data using Go's JSON
// decoding semantics (including float64 numbers), while safely treating valid
// non-object JSON roots as empty session maps like PostgreSQL's JSON accessors.
func (sess PostgreSession) sessionDataChecked(key string) (data M.SX, found bool, err error) {
	query := `SELECT COALESCE(data::text,'') FROM ` + ZZ(sess.Table) + ` WHERE unique_id = $1 AND NOT is_deleted`
	var encoded string
	if err = sess.Pool.Adapter.Get(&encoded, query, key); err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return M.SX{}, false, nil
		}
		return M.SX{}, false, err
	}
	if encoded == `` {
		return M.SX{}, true, nil
	}
	var decoded any
	if err = json.Unmarshal([]byte(encoded), &decoded); err != nil {
		return M.SX{}, true, err
	}
	if object, ok := decoded.(map[string]any); ok {
		return M.SX(object), true, nil
	}
	return M.SX{}, true, nil
}

// GetAnyChecked reads any JSON-compatible session value, including scalars,
// arrays, objects, and null. JSON integers retain signed or unsigned 64-bit
// types, matching Goose PgSession.GetAny; decimal and exponent numbers are
// float64. Missing values return found=false without an error.
func (sess PostgreSession) GetAnyChecked(key string) (value any, found bool, err error) {
	query := `SELECT COALESCE((data->'value')::text,'') FROM ` + ZZ(sess.Table) + ` WHERE unique_id = $1 AND NOT is_deleted`
	var encoded string
	if err = sess.Pool.Adapter.Get(&encoded, query, key); err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return nil, false, nil
		}
		return nil, false, err
	}
	if encoded == `` {
		return nil, false, nil
	}
	value, found = sessionAnyFromJSON(encoded)
	return value, found, nil
}

func sessionAnyFromJSON(encoded string) (any, bool) {
	decoder := json.NewDecoder(strings.NewReader(encoded))
	decoder.UseNumber()
	var value any
	if err := decoder.Decode(&value); err != nil {
		return nil, false
	}
	var trailing any
	if err := decoder.Decode(&trailing); err != io.EOF {
		return nil, false
	}
	return normalizeSessionAnyNumbers(value)
}

func normalizeSessionAnyNumbers(value any) (any, bool) {
	switch value := value.(type) {
	case json.Number:
		raw := value.String()
		if !strings.ContainsAny(raw, `.eE`) {
			if signed, err := strconv.ParseInt(raw, 10, 64); err == nil {
				return signed, true
			}
			if unsigned, err := strconv.ParseUint(raw, 10, 64); err == nil {
				return unsigned, true
			}
			return nil, false
		}
		floating, err := strconv.ParseFloat(raw, 64)
		if err != nil {
			return nil, false
		}
		return floating, true
	case []any:
		for index, child := range value {
			normalized, valid := normalizeSessionAnyNumbers(child)
			if !valid {
				return nil, false
			}
			value[index] = normalized
		}
		return value, true
	case map[string]any:
		for key, child := range value {
			normalized, valid := normalizeSessionAnyNumbers(child)
			if !valid {
				return nil, false
			}
			value[key] = normalized
		}
		return value, true
	default:
		return value, true
	}
}

func (sess PostgreSession) Inc(key string) (ival int64) {
	ival, err := sess.IncChecked(key)
	if L.IsError(err, `Inc failed RETURNING`) {
		return 0
	}
	return ival
}

// IncChecked atomically increments a session value and returns PostgreSQL
// query or transaction errors to callers that need to handle them.
func (sess PostgreSession) IncChecked(key string) (ival int64, err error) {
	ival, _, err = sess.IncCheckedWithStatus(key)
	return
}

// IncCheckedWithStatus atomically increments a session value and reports
// successful completion separately from database errors, matching Goose
// PgSession.Inc.
func (sess PostgreSession) IncCheckedWithStatus(key string) (ival int64, found bool, err error) {
	table := ZZ(sess.Table)
	query := `INSERT INTO ` + table + ` (unique_id, data) VALUES ($1, jsonb_build_object($2::text, 1)) ` +
		`ON CONFLICT (unique_id) DO UPDATE SET data = jsonb_merge(` + table + `.data, ` +
		`jsonb_build_object($2::text, COALESCE((` + table + `.data->>$2)::BIGINT + 1, 1))), ` +
		`updated_by = $3 WHERE ` + table + `.unique_id = $1 ` +
		`RETURNING (` + table + `.data->>$2)::BIGINT`
	tx, err := sess.Pool.Adapter.Beginx()
	if err != nil {
		return 0, false, err
	}
	if err = tx.QueryRow(query, key, SESSION_VALUE_KEY, SESSION_DBACTOR_ID).Scan(&ival); err != nil {
		_ = tx.Rollback()
		if errors.Is(err, sql.ErrNoRows) {
			return 0, false, nil
		}
		return 0, false, err
	}
	if err = tx.Commit(); err != nil {
		return ival, false, err
	}
	return ival, true, nil
}

func (sess PostgreSession) SetVal(key string, val any) {
	_, _, err := sess.SetValChecked(key, val)
	L.PanicIf(err, `PostgreSession.SetVal failed`)
}

// SetValChecked stores a JSON-compatible value while preserving other session
// fields such as expiry. It returns the row ID, whether PostgreSQL returned a
// row, and any encoding or database error.
func (sess PostgreSession) SetValChecked(key string, val any) (id int64, found bool, err error) {
	encoded, err := json.Marshal(val)
	if err != nil {
		return 0, false, err
	}
	return sess.setValueJSONChecked(key, encoded, nil)
}

func (sess PostgreSession) setValueJSONChecked(key string, encoded []byte, expiresAt *int64) (id int64, found bool, err error) {
	table := ZZ(sess.Table)
	valueObject := `jsonb_build_object($2::text, $3::jsonb`
	args := []any{key, SESSION_VALUE_KEY, string(encoded), SESSION_DBACTOR_ID}
	if expiresAt != nil {
		valueObject += `, $5::text, $6::bigint`
		args = append(args, SESSION_EXPIRY_KEY)
		args = append(args, *expiresAt)
	}
	valueObject += `)`
	query := `INSERT INTO ` + table + ` (unique_id, data, created_by) VALUES ($1, ` + valueObject + `, $4) ` +
		`ON CONFLICT (unique_id) DO UPDATE SET data = COALESCE(data, '{}'::jsonb) || ` + valueObject + `, updated_by = $4 RETURNING id`
	if err = sess.Pool.Adapter.Get(&id, query, args...); err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return 0, false, nil
		}
		return 0, false, err
	}
	return id, true, nil
}

func (sess PostgreSession) SetStr(key, val string) {
	_, _, err := sess.SetStrChecked(key, val)
	L.PanicIf(err, `PostgreSession.SetStr failed`)
}

func (sess PostgreSession) SetInt(key string, val int64) {
	_, _, err := sess.SetIntChecked(key, val)
	L.PanicIf(err, `PostgreSession.SetInt failed`)
}

func (sess PostgreSession) SetFloat(key string, val float64) {
	_, _, err := sess.SetFloatChecked(key, val)
	L.PanicIf(err, `PostgreSession.SetFloat failed`)
}

func (sess PostgreSession) SetBool(key string, val bool) {
	_, _, err := sess.SetBoolChecked(key, val)
	L.PanicIf(err, `PostgreSession.SetBool failed`)
}

func (sess PostgreSession) SetMSX(key string, val M.SX) {
	sess.SetVal(key, val)
}

// SetStrChecked stores a string session value and returns the row ID, whether
// PostgreSQL returned a row, and any database error.
func (sess PostgreSession) SetStrChecked(key, val string) (id int64, found bool, err error) {
	return sess.SetValChecked(key, val)
}

// SetIntChecked stores an integer session value and returns the row ID, whether
// PostgreSQL returned a row, and any database error.
func (sess PostgreSession) SetIntChecked(key string, val int64) (id int64, found bool, err error) {
	return sess.SetValChecked(key, val)
}

// SetFloatChecked stores a float session value and returns the row ID, whether
// PostgreSQL returned a row, and any encoding or database error.
func (sess PostgreSession) SetFloatChecked(key string, val float64) (id int64, found bool, err error) {
	return sess.SetValChecked(key, val)
}

// SetBoolChecked stores a boolean session value and returns the row ID, whether
// PostgreSQL returned a row, and any database error.
func (sess PostgreSession) SetBoolChecked(key string, val bool) (id int64, found bool, err error) {
	return sess.SetValChecked(key, val)
}

// FadeStrChecked stores a string session value with an expiration in seconds
// and returns the row ID, row-found status, and database error.
func (sess PostgreSession) FadeStrChecked(key, val string, sec int64) (id int64, found bool, err error) {
	return sess.FadeValChecked(key, val, sec)
}

// FadeIntChecked stores an integer session value with an expiration in seconds
// and returns the row ID, row-found status, and database error.
func (sess PostgreSession) FadeIntChecked(key string, val, sec int64) (id int64, found bool, err error) {
	return sess.FadeValChecked(key, val, sec)
}

// FadeFloatChecked stores a float session value with an expiration in seconds
// and returns the row ID, row-found status, and encoding or database error.
func (sess PostgreSession) FadeFloatChecked(key string, val float64, sec int64) (id int64, found bool, err error) {
	return sess.FadeValChecked(key, val, sec)
}

// FadeBoolChecked stores a boolean session value with an expiration in seconds
// and returns the row ID, row-found status, and database error.
func (sess PostgreSession) FadeBoolChecked(key string, val bool, sec int64) (id int64, found bool, err error) {
	return sess.FadeValChecked(key, val, sec)
}
