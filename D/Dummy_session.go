package D

import (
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
		return rec.Value
	}
	return nil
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
			next = X.ToI(rec.Value)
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
