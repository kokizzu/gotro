package D

import (
	"encoding/json"
	"time"

	"github.com/OneOfOne/cmap"

	"github.com/kokizzu/gotro/M"
	"github.com/kokizzu/gotro/T"
	"github.com/kokizzu/gotro/X"
)

// in memory data session (used when no database installed), gone when program exit
type DummySession struct {
	Pool *cmap.CMap
}

type DummyRecord struct {
	Value     any
	ExpiredAt int64
}

type dummyAnyValue struct {
	value any
}

type dummyJSONValue struct {
	text string
}

func NewDummy() *DummySession {
	return &DummySession{
		Pool: cmap.New(),
	}
}

func (sess *DummySession) Product() string {
	return DUMMY
}

func (sess DummySession) Del(key string) {
	sess.Pool.Delete(key)
}

func (sess DummySession) Delete(key string) {
	sess.Del(key)
}

// ClearAll deletes the keys present in the concurrent map's key snapshot.
// Concurrent writes after the snapshot may remain in the session.
func (sess DummySession) ClearAll() {
	for _, key := range sess.Pool.Keys() {
		sess.Pool.Delete(key)
	}
}

func (sess DummySession) Expiry(key string) int64 {
	val := sess.Pool.Get(key)
	if val == nil {
		return 0
	}
	if rec, ok := val.(DummyRecord); ok {
		if rec.ExpiredAt < 1 {
			return 0
		}
		return rec.ExpiredAt - T.Epoch()
	}
	return 0
}

func (sess DummySession) FadeVal(key string, val any, sec int64) {
	sess.Pool.Set(key, DummyRecord{
		Value:     val,
		ExpiredAt: T.EpochAfter(time.Second * time.Duration(sec)),
	})
}

// FadeAny stores an explicitly dynamic Go value with a TTL. Go keeps the
// original value in memory rather than encoding Goose's owned MessagePack copy.
func (sess DummySession) FadeAny(key string, val any, sec int64) bool {
	sess.FadeVal(key, dummyAnyValue{value: val}, sec)
	return true
}

// FadeJson stores valid JSON text with a TTL and leaves the prior value intact
// when the input is malformed.
func (sess DummySession) FadeJson(key, val string, sec int64) bool {
	if !json.Valid([]byte(val)) {
		return false
	}
	sess.Pool.Set(key, DummyRecord{
		Value:     dummyJSONValue{text: val},
		ExpiredAt: T.EpochAfter(time.Second * time.Duration(sec)),
	})
	return true
}

func (sess DummySession) FadeStr(key, val string, sec int64) {
	sess.Pool.Set(key, DummyRecord{
		Value:     val,
		ExpiredAt: T.EpochAfter(time.Second * time.Duration(sec)),
	})
}

func (sess DummySession) FadeInt(key string, val int64, sec int64) {
	sess.FadeVal(key, val, sec)
}

func (sess DummySession) FadeFloat(key string, val float64, sec int64) {
	sess.FadeVal(key, val, sec)
}

func (sess DummySession) FadeBool(key string, val bool, sec int64) {
	sess.FadeVal(key, val, sec)
}

func (sess DummySession) FadeMSX(key string, val M.SX, sec int64) {
	sess.FadeVal(key, val, sec)
}

func (sess DummySession) GetVal(key string) any {
	val := sess.Pool.Get(key)
	if val == nil {
		return nil
	}
	if rec, ok := val.(DummyRecord); ok {
		if rec.ExpiredAt > 0 && rec.ExpiredAt <= T.Epoch() {
			return nil
		}
		switch stored := rec.Value.(type) {
		case dummyAnyValue:
			return stored.value
		case dummyJSONValue:
			return stored.text
		}
		return rec.Value
	}
	return nil
}

// GetAny returns a value only when it was stored through SetAny or FadeAny.
func (sess DummySession) GetAny(key string) (any, bool) {
	val := sess.Pool.Get(key)
	if val == nil {
		return nil, false
	}
	rec, ok := val.(DummyRecord)
	if !ok || (rec.ExpiredAt > 0 && rec.ExpiredAt <= T.Epoch()) {
		return nil, false
	}
	dynamic, ok := rec.Value.(dummyAnyValue)
	if !ok {
		return nil, false
	}
	return dynamic.value, true
}

// GetJson returns validated JSON text or serializes an explicitly dynamic value.
func (sess DummySession) GetJson(key string) string {
	val := sess.Pool.Get(key)
	if val == nil {
		return ""
	}
	rec, ok := val.(DummyRecord)
	if !ok || (rec.ExpiredAt > 0 && rec.ExpiredAt <= T.Epoch()) {
		return ""
	}
	switch stored := rec.Value.(type) {
	case dummyJSONValue:
		return stored.text
	case dummyAnyValue:
		encoded, err := json.Marshal(stored.value)
		if err != nil {
			return ""
		}
		return string(encoded)
	default:
		return ""
	}
}

func (sess DummySession) GetStr(key string) string {
	return X.ToS(sess.GetVal(key))
}

func (sess DummySession) GetInt(key string) int64 {
	return X.ToI(sess.GetVal(key))
}

func (sess DummySession) GetFloat(key string) float64 {
	return X.ToF(sess.GetVal(key))
}

func (sess DummySession) GetBool(key string) bool {
	return X.ToBool(sess.GetVal(key))
}

func (sess DummySession) GetMSX(key string) M.SX {
	val := sess.GetVal(key)
	if val == nil {
		return M.SX{}
	}
	if m, ok := val.(M.SX); ok {
		return m
	}
	return M.SX{}
}

func (sess DummySession) Inc(key string) int64 {
	var next int64
	sess.Pool.Update(key, func(old any) any {
		if rec, ok := old.(DummyRecord); ok && (rec.ExpiredAt <= 0 || rec.ExpiredAt > T.Epoch()) {
			value := rec.Value
			switch stored := value.(type) {
			case dummyAnyValue:
				value = stored.value
			case dummyJSONValue:
				value = stored.text
			}
			next = X.ToI(value)
		}
		next++
		return DummyRecord{Value: next}
	})
	return next
}

func (sess DummySession) SetStr(key, val string) {
	sess.SetVal(key, val)
}

func (sess DummySession) SetVal(key string, val any) {
	sess.Pool.Set(key, DummyRecord{Value: val})
}

// SetAny stores an explicitly dynamic Go value without restricting the native
// value to a serialized representation.
func (sess DummySession) SetAny(key string, val any) bool {
	sess.SetVal(key, dummyAnyValue{value: val})
	return true
}

// SetJsonChecked stores valid JSON text and leaves the prior value intact when
// the input is malformed.
func (sess DummySession) SetJsonChecked(key, val string) bool {
	if !json.Valid([]byte(val)) {
		return false
	}
	sess.Pool.Set(key, DummyRecord{Value: dummyJSONValue{text: val}})
	return true
}

// SetJson stores valid JSON text without an expiry.
func (sess DummySession) SetJson(key, val string) {
	sess.SetJsonChecked(key, val)
}

func (sess DummySession) SetInt(key string, val int64) {
	sess.SetVal(key, val)
}

func (sess DummySession) SetFloat(key string, val float64) {
	sess.SetVal(key, val)
}

func (sess DummySession) SetBool(key string, val bool) {
	sess.SetVal(key, val)
}

func (sess DummySession) SetMSX(key string, val M.SX) {
	sess.SetVal(key, val)
}
