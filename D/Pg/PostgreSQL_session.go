package Pg

import (
	"database/sql"
	"encoding/json"
	"errors"
	"io"
	"strconv"
	"strings"
	"time"

	"github.com/kokizzu/gotro/D"
	"github.com/kokizzu/gotro/I"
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
	sess := &PostgreSession{
		Pool:  conn,
		Table: table,
	}
	InitFunctions(sess.Pool)
	sess.Pool.CreateBaseTable(table, users_table)
	return sess
}

func (sess PostgreSession) Product() string {
	return D.POSTGRE
}
func (sess PostgreSession) Del(key string) {
	sess.Pool.DoTransaction(func(tx *Tx) string {
		dm := tx.QBaseUniq(sess.Table, key)
		if dm.Id < 1 || dm.IsDeleted {
			return ``
		}
		dm.Delete(SESSION_DBACTOR_ID)
		return ``
	})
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

func (sess PostgreSession) FadeVal(key string, val any, sec int64) {
	sess.Pool.DoTransaction(func(tx *Tx) string {
		dm := tx.QBaseUniq(sess.Table, key)
		dm.SetVal(SESSION_VALUE_KEY, val)
		dm.SetVal(SESSION_EXPIRY_KEY, T.EpochAfter(time.Second*time.Duration(sec)))
		dm.Save(SESSION_DBACTOR_ID)
		return ``
	})
}

func (sess PostgreSession) FadeStr(key, val string, sec int64) {
	sess.FadeVal(key, val, sec)
}

func (sess PostgreSession) FadeInt(key string, val int64, sec int64) {
	sess.FadeVal(key, val, sec)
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

func (sess PostgreSession) GetInt(key string) int64 {
	dm := sess.Pool.QBaseUniq(sess.Table, key)
	if dm.Id < 1 || dm.IsDeleted || dm.XData == nil {
		return 0
	}
	return dm.GetInt(SESSION_VALUE_KEY)
}

func (sess PostgreSession) GetMSX(key string) M.SX {
	dm := sess.Pool.QBaseUniq(sess.Table, key)
	if dm.Id < 1 || dm.IsDeleted || dm.XData == nil {
		return M.SX{}
	}
	return dm.GetMSX(SESSION_VALUE_KEY)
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
	k2 := ZZ(SESSION_VALUE_KEY)
	k1 := Z(SESSION_VALUE_KEY)
	table := ZZ(sess.Table)
	uniq := Z(key)
	query := `
			INSERT INTO ` + table + `(unique_id,data) VALUES(` + uniq + `,'{` + k2 + `:1}')
			ON CONFLICT(unique_id) DO
			UPDATE SET data=jsonb_merge(` + table + `.data,('{` + k2 + `:' || COALESCE((` + table + `.data->>` + k1 + `)::BIGINT+1,1) || '}')::JSONB)
				, ` + table + `.updated_by=` + I.ToS(SESSION_DBACTOR_ID) + ` 
			WHERE ` + table + `.unique_id = ` + uniq + `
			RETURNING (` + table + `.data->>` + k1 + `)::BIGINT
	`
	tx, err := sess.Pool.Adapter.Beginx()
	if err != nil {
		return 0, err
	}
	if err = tx.QueryRow(query).Scan(&ival); err != nil {
		_ = tx.Rollback()
		return 0, err
	}
	if err = tx.Commit(); err != nil {
		return 0, err
	}
	return ival, nil
}

func (sess PostgreSession) SetVal(key string, val any) {
	sess.Pool.DoTransaction(func(tx *Tx) string {
		dm := tx.QBaseUniq(sess.Table, key)
		dm.SetVal(SESSION_VALUE_KEY, val)
		dm.Save(SESSION_DBACTOR_ID)
		return ``
	})
}

func (sess PostgreSession) SetStr(key, val string) {
	sess.SetVal(key, val)
}

func (sess PostgreSession) SetInt(key string, val int64) {
	sess.SetVal(key, val)
}

func (sess PostgreSession) SetMSX(key string, val M.SX) {
	sess.SetVal(key, val)
}
