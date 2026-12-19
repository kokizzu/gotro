package Rd

import (
	"context"
	"errors"
	"strings"

	json "github.com/goccy/go-json"
	"github.com/kokizzu/gotro/D"
	"github.com/kokizzu/gotro/I"
	"github.com/kokizzu/gotro/L"
	"github.com/kokizzu/gotro/M"
	"github.com/kokizzu/gotro/S"

	"github.com/redis/rueidis"
)

const DEFAULT_HOST = `127.0.0.1:6379`

type RedisSession struct {
	Pool   rueidis.Client
	Prefix string
}

// Close releases the Rueidis client owned by this session. Rueidis permits
// repeated calls and rejects later operations with its closed-client error.
func (sess RedisSession) Close() {
	if sess.Pool != nil {
		sess.Pool.Close()
	}
}

func (sess RedisSession) Product() string {
	return D.REDIS
}

// TryRedisSession non panic version, returns error if failed to connect
func TryRedisSession(host, pass string, dbNum int, prefix string) (*RedisSession, error) {
	host = S.IfEmpty(host, DEFAULT_HOST)
	conn, err := rueidis.NewClient(rueidis.ClientOption{
		InitAddress: []string{host},
		Password:    pass,
		SelectDB:    dbNum,
	})
	return &RedisSession{
		Pool:   conn,
		Prefix: prefix,
	}, err
}

// NewRedisSession panic version
func NewRedisSession(host, pass string, dbNum int, prefix string) *RedisSession {
	host = S.IfEmpty(host, DEFAULT_HOST)
	conn, err := rueidis.NewClient(rueidis.ClientOption{
		InitAddress: []string{host},
		Password:    pass,
		SelectDB:    dbNum,
	})
	L.PanicIf(err, `redis.NewClient`)
	return &RedisSession{
		Pool:   conn,
		Prefix: prefix,
	}
}

func (sess RedisSession) Del(key string) {
	L.IsError(sess.DelChecked(key), `failed to DEL`, key)
}

// DelChecked deletes a key and returns Redis or transport errors to the caller.
func (sess RedisSession) DelChecked(key string) error {
	return sess.Pool.Do(context.Background(), sess.Pool.B().Del().Key(sess.Prefix+key).Build()).Error()
}

// Expiry check the expiry time in second
func (sess RedisSession) Expiry(key string) int64 {
	val, err := sess.ExpiryChecked(key)
	if err != nil {
		return -1
	}
	return val
}

// ExpiryChecked returns Redis TTL semantics (-2 for missing, -1 for persistent)
// and an error for command or transport failures.
func (sess RedisSession) ExpiryChecked(key string) (int64, error) {
	return sess.Pool.Do(context.Background(), sess.Pool.B().Ttl().Key(sess.Prefix+key).Build()).AsInt64()
}

func (sess RedisSession) FadeStr(key, val string, sec int64) {
	L.IsError(sess.FadeStrChecked(key, val, sec), `failed to SETEX`, key, sec, val)
}

// FadeStrChecked sets a string with a TTL and returns Redis or transport errors.
func (sess RedisSession) FadeStrChecked(key, val string, sec int64) error {
	return sess.Pool.Do(context.Background(), sess.Pool.B().Setex().Key(sess.Prefix+key).Seconds(sec).Value(val).Build()).Error()
}

func (sess RedisSession) FadeInt(key string, val int64, sec int64) {
	sess.FadeStr(key, I.ToS(val), sec)
}

// FadeIntChecked stores an integer with a TTL and returns Redis or transport errors.
func (sess RedisSession) FadeIntChecked(key string, val int64, sec int64) error {
	return sess.FadeStrChecked(key, I.ToS(val), sec)
}

func (sess RedisSession) FadeMSX(key string, val M.SX, sec int64) {
	sess.FadeStr(key, M.ToJson(val), sec)
}

// FadeMSXChecked stores a JSON map with a TTL and returns Redis or transport errors.
func (sess RedisSession) FadeMSXChecked(key string, val M.SX, sec int64) error {
	return sess.FadeStrChecked(key, M.ToJson(val), sec)
}

func (sess RedisSession) GetStr(key string) string {
	val, err := sess.GetStrChecked(key)
	if err != nil {
		L.IsError(err, `failed to GET`, key)
		return ""
	}
	return val
}

// GetStrChecked returns an empty string for a missing key, matching GetStr,
// and propagates all other Redis or transport errors.
func (sess RedisSession) GetStrChecked(key string) (string, error) {
	val, err := sess.Pool.Do(context.Background(), sess.Pool.B().Get().Key(sess.Prefix+key).Build()).ToString()
	if rueidis.IsRedisNil(err) {
		return "", nil
	}
	if err != nil {
		return "", err
	}
	return strings.Trim(val, `"`), nil
}

func (sess RedisSession) GetInt(key string) int64 {
	return S.ToI(sess.GetStr(key))
}

// GetIntChecked propagates Redis errors while preserving ToI's zero-on-invalid-text behavior.
func (sess RedisSession) GetIntChecked(key string) (int64, error) {
	val, err := sess.GetStrChecked(key)
	if err != nil {
		return 0, err
	}
	return S.ToI(val), nil
}

func (sess RedisSession) GetMSX(key string) M.SX {
	return S.JsonToMap(sess.GetStr(key))
}

// GetMSXChecked returns an empty map for a missing/empty key, decodes JSON
// objects, and reports malformed JSON or non-object roots instead of logging.
func (sess RedisSession) GetMSXChecked(key string) (M.SX, error) {
	text, err := sess.GetStrChecked(key)
	if err != nil {
		return nil, err
	}
	if text == "" {
		return M.SX{}, nil
	}
	var value M.SX
	if err := json.Unmarshal([]byte(text), &value); err != nil {
		return nil, err
	}
	if value == nil {
		return nil, errors.New("redis value is not a JSON object")
	}
	return value, nil
}

func (sess RedisSession) Inc(key string) int64 {
	val, err := sess.IncChecked(key)
	L.IsError(err, `failed to INCR`, key)
	return val
}

// IncChecked increments an integer key and returns Redis or transport errors.
func (sess RedisSession) IncChecked(key string) (int64, error) {
	return sess.Pool.Do(context.Background(), sess.Pool.B().Incr().Key(sess.Prefix+key).Build()).AsInt64()
}

func (sess RedisSession) Dec(key string) int64 {
	val, err := sess.DecChecked(key)
	L.IsError(err, `failed to DECR`, key)
	return val
}

// DecChecked decrements an integer key and returns Redis or transport errors.
func (sess RedisSession) DecChecked(key string) (int64, error) {
	return sess.Pool.Do(context.Background(), sess.Pool.B().Decr().Key(sess.Prefix+key).Build()).AsInt64()
}

func (sess RedisSession) SetStr(key, val string) {
	L.IsError(sess.SetStrChecked(key, val), `failed to SET`, key, val)
}

// SetStrChecked stores a string and returns Redis or transport errors.
func (sess RedisSession) SetStrChecked(key, val string) error {
	return sess.Pool.Do(context.Background(), sess.Pool.B().Set().Key(sess.Prefix+key).Value(val).Build()).Error()
}

func (sess RedisSession) SetInt(key string, val int64) {
	sess.SetStr(key, I.ToS(val))
}

// SetIntChecked stores an integer and returns Redis or transport errors.
func (sess RedisSession) SetIntChecked(key string, val int64) error {
	return sess.SetStrChecked(key, I.ToS(val))
}

func (sess RedisSession) SetMSX(key string, val M.SX) {
	sess.SetStr(key, val.ToJson())
}

// SetMSXChecked stores a JSON map and returns Redis or transport errors.
func (sess RedisSession) SetMSXChecked(key string, val M.SX) error {
	return sess.SetStrChecked(key, val.ToJson())
}

func (sess RedisSession) SetMSS(key string, val M.SS) {
	sess.SetStr(key, val.ToJson())
}

// SetMSSChecked stores a string map as JSON and returns Redis or transport errors.
func (sess RedisSession) SetMSSChecked(key string, val M.SS) error {
	return sess.SetStrChecked(key, val.ToJson())
}

func (sess RedisSession) Lpush(key string, val string) {
	sess.Pool.Do(context.Background(), sess.Pool.B().Lpush().Key(sess.Prefix+key).Element(val).Build())
}

// LpushChecked prepends a list element and returns Redis or transport errors.
func (sess RedisSession) LpushChecked(key string, val string) error {
	return sess.Pool.Do(context.Background(), sess.Pool.B().Lpush().Key(sess.Prefix+key).Element(val).Build()).Error()
}

func (sess RedisSession) Rpush(key string, val string) {
	sess.Pool.Do(context.Background(), sess.Pool.B().Rpush().Key(sess.Prefix+key).Element(val).Build())
}

// RpushChecked appends a list element and returns Redis or transport errors.
func (sess RedisSession) RpushChecked(key string, val string) error {
	return sess.Pool.Do(context.Background(), sess.Pool.B().Rpush().Key(sess.Prefix+key).Element(val).Build()).Error()
}

func (sess RedisSession) Lrange(key string, start, end int64) []string {
	res, err := sess.Pool.Do(context.Background(), sess.Pool.B().Lrange().Key(sess.Prefix+key).Start(start).Stop(end).Build()).ToArray()
	if err != nil {
		return []string{}
	}
	str := make([]string, 0)
	for _, item := range res {
		value, _ := item.ToString()
		str = append(str, value)
	}
	return str
}

// LrangeChecked returns list elements and propagates Redis or transport errors.
func (sess RedisSession) LrangeChecked(key string, start, end int64) ([]string, error) {
	res, err := sess.Pool.Do(context.Background(), sess.Pool.B().Lrange().Key(sess.Prefix+key).Start(start).Stop(end).Build()).ToArray()
	if err != nil {
		return nil, err
	}
	str := make([]string, 0, len(res))
	for _, item := range res {
		value, err := item.ToString()
		if err != nil {
			return nil, err
		}
		str = append(str, value)
	}
	return str, nil
}
