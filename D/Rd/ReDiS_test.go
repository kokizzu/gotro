package Rd

import (
	"context"
	"fmt"
	"log"
	"os"
	"testing"

	"github.com/kokizzu/gotro/M"
	"github.com/ory/dockertest/v3"
	"github.com/redis/rueidis"
	"github.com/stretchr/testify/assert"
)

var globalPool *dockertest.Pool

func prepareDb(onReady func(rd rueidis.Client) int) {
	const dockerRepo = `redis`
	const dockerVer = `7.0.4`
	const rdPort = `6379/tcp`
	const connStr = `127.0.0.1:%s`
	var err error
	if globalPool == nil {
		globalPool, err = dockertest.NewPool(``)
		if err != nil {
			log.Printf("Could not connect to docker: %s\n", err)
			return
		}
	}

	resource, err := globalPool.RunWithOptions(&dockertest.RunOptions{
		Repository: dockerRepo,
		Tag:        dockerVer,
		// Cmd:        []string{`-p 6379:6379`},
	})
	if err != nil {
		log.Printf("Could not start resource: %s\n", err)
		return
	}
	var rd rueidis.Client

	retries := 0
	if err := globalPool.Retry(func() (err error) {
		// m, _ := resource.Container.NetworkSettings.Ports[docker.Port(rdPort+`/tcp`)]
		// log.Println(m)
		// return errors.New(`nothing`)

		s := fmt.Sprintf(connStr, resource.GetPort(rdPort))

		reconnect = func() (*RedisSession, error) {
			retries++
			return TryRedisSession(s, `kl234j23095125125125`, 0, `prefix1`)
		}
		var rc *RedisSession
		rc, err = reconnect()
		if err != nil {
			log.Printf("attempt %d %s\n", retries, err)
			return err
		}
		rd = rc.Pool
		return err
	}); err != nil {
		log.Printf("Could not connect to docker: %s\n", err)
		return
	}

	code := onReady(rd)
	if err := globalPool.Purge(resource); err != nil {
		log.Fatalf("Could not purge resource: %s", err)
	}
	os.Exit(code)
}

var reconnect func() (*RedisSession, error)
var redisConn rueidis.Client

func TestMain(m *testing.M) {
	prepareDb(func(db rueidis.Client) int {
		redisConn = db
		if db != nil {
			return m.Run()
		}
		log.Println(`failed when init db`)
		return 0
	})
}

func TestBasic_Operation(t *testing.T) {
	rds := RedisSession{Pool: redisConn, Prefix: `duar`}
	must := assert.New(t)
	const key1 = `esteh`
	const val1 = `panas`
	t.Run(`setStr`, func(t *testing.T) {
		rds.SetStr(key1, val1)
		must.Equal(val1, rds.GetStr(key1))
	})
	t.Run(`setInt`, func(t *testing.T) {
		const val2 int64 = 123
		rds.SetInt(key1, val2)
		must.Equal(val2, rds.GetInt(key1))
	})
	t.Run(`getInt invalid text`, func(t *testing.T) {
		rds.SetStr(key1, `not-an-int`)
		must.Equal(int64(0), rds.GetInt(key1))
	})
}

func TestListOperationsRespectPrefix(t *testing.T) {
	const key = `list-prefix-parity`
	rds := RedisSession{Pool: redisConn, Prefix: `gotro-test:`}
	ctx := context.Background()
	_ = redisConn.Do(ctx, redisConn.B().Del().Key(key, rds.Prefix+key).Build()).Error()
	defer func() {
		_ = redisConn.Do(ctx, redisConn.B().Del().Key(key, rds.Prefix+key).Build()).Error()
	}()

	rds.Lpush(key, `left`)
	rds.Rpush(key, `right`)

	prefixed, err := redisConn.Do(ctx, redisConn.B().Lrange().Key(rds.Prefix+key).Start(0).Stop(-1).Build()).ToArray()
	assert.NoError(t, err)
	assert.Len(t, prefixed, 2)
	assert.Equal(t, []string{`left`, `right`}, rds.Lrange(key, 0, -1))

	unprefixed, err := redisConn.Do(ctx, redisConn.B().Lrange().Key(key).Start(0).Stop(-1).Build()).ToArray()
	assert.NoError(t, err)
	assert.Empty(t, unprefixed)
}

func TestRedisCheckedOperationErrors(t *testing.T) {
	rds := RedisSession{Pool: redisConn, Prefix: `checked:`}
	keys := []string{
		"scalar", "quoted", "invalid-ttl", "ttl", "integer", "invalid-integer",
		"map", "invalid-json", "list", "counter",
	}
	t.Cleanup(func() {
		for _, key := range keys {
			_ = rds.DelChecked(key)
		}
	})

	if err := rds.SetStrChecked("scalar", "value"); err != nil {
		t.Fatal(err)
	}
	if got, err := rds.GetStrChecked("scalar"); err != nil || got != "value" {
		t.Fatalf("GetStrChecked = %q, %v; want value, nil", got, err)
	}
	if got, err := rds.GetStrChecked("missing"); err != nil || got != "" {
		t.Fatalf("GetStrChecked missing = %q, %v; want empty, nil", got, err)
	}
	if got, err := rds.GetMSXChecked("missing"); err != nil || len(got) != 0 {
		t.Fatalf("GetMSXChecked missing = %#v, %v; want empty map, nil", got, err)
	}
	if got, err := rds.ExpiryChecked("scalar"); err != nil || got != -1 {
		t.Fatalf("ExpiryChecked persistent = %d, %v; want -1, nil", got, err)
	}
	if got, err := rds.ExpiryChecked("missing"); err != nil || got != -2 {
		t.Fatalf("ExpiryChecked missing = %d, %v; want -2, nil", got, err)
	}
	if err := rds.SetStrChecked("quoted", `"inside"`); err != nil {
		t.Fatal(err)
	}
	if got, err := rds.GetStrChecked("quoted"); err != nil || got != "inside" {
		t.Fatalf("GetStrChecked quoted = %q, %v; want inside, nil", got, err)
	}
	if err := rds.LpushChecked("scalar", "item"); err == nil {
		t.Fatal("LpushChecked on a string key did not return WRONGTYPE")
	}
	if err := rds.RpushChecked("scalar", "item"); err == nil {
		t.Fatal("RpushChecked on a string key did not return WRONGTYPE")
	}
	if _, err := rds.LrangeChecked("scalar", 0, -1); err == nil {
		t.Fatal("LrangeChecked on a string key did not return WRONGTYPE")
	}
	if err := rds.FadeStrChecked("invalid-ttl", "value", 0); err == nil {
		t.Fatal("FadeStrChecked with a zero TTL did not return Redis's error")
	}

	if err := rds.SetIntChecked("integer", 42); err != nil {
		t.Fatal(err)
	}
	if got, err := rds.GetIntChecked("integer"); err != nil || got != 42 {
		t.Fatalf("GetIntChecked = %d, %v; want 42, nil", got, err)
	}
	if err := rds.SetStrChecked("invalid-integer", "bad"); err != nil {
		t.Fatal(err)
	}
	if got, err := rds.GetIntChecked("invalid-integer"); err != nil || got != 0 {
		t.Fatalf("GetIntChecked invalid text = %d, %v; want 0, nil", got, err)
	}

	if err := rds.SetMSXChecked("map", M.SX{"count": int64(7)}); err != nil {
		t.Fatal(err)
	}
	if got, err := rds.GetMSXChecked("map"); err != nil || got["count"] != float64(7) {
		t.Fatalf("GetMSXChecked = %#v, %v; want count 7, nil", got, err)
	}
	if err := rds.SetStrChecked("invalid-json", "{"); err != nil {
		t.Fatal(err)
	}
	if _, err := rds.GetMSXChecked("invalid-json"); err == nil {
		t.Fatal("GetMSXChecked accepted malformed JSON")
	}
	if err := rds.SetStrChecked("invalid-json", "[1]"); err != nil {
		t.Fatal(err)
	}
	if _, err := rds.GetMSXChecked("invalid-json"); err == nil {
		t.Fatal("GetMSXChecked accepted a non-object JSON root")
	}

	if err := rds.FadeStrChecked("ttl", "value", 30); err != nil {
		t.Fatal(err)
	}
	if got, err := rds.ExpiryChecked("ttl"); err != nil || got <= 0 || got > 30 {
		t.Fatalf("ExpiryChecked = %d, %v; want a positive TTL <= 30", got, err)
	}
	if err := rds.FadeIntChecked("ttl", 8, 30); err != nil {
		t.Fatal(err)
	}
	if err := rds.FadeMSXChecked("ttl", M.SX{"ok": true}, 30); err != nil {
		t.Fatal(err)
	}
	if err := rds.SetMSSChecked("map", M.SS{"name": "Ada"}); err != nil {
		t.Fatal(err)
	}

	if err := rds.LpushChecked("list", "left"); err != nil {
		t.Fatal(err)
	}
	if err := rds.RpushChecked("list", "right"); err != nil {
		t.Fatal(err)
	}
	got, err := rds.LrangeChecked("list", 0, -1)
	if err != nil {
		t.Fatal(err)
	}
	assert.Equal(t, []string{"left", "right"}, got)
	if got, err := rds.IncChecked("counter"); err != nil || got != 1 {
		t.Fatalf("IncChecked = %d, %v; want 1, nil", got, err)
	}
	if got, err := rds.DecChecked("counter"); err != nil || got != 0 {
		t.Fatalf("DecChecked = %d, %v; want 0, nil", got, err)
	}
	if err := rds.DelChecked("scalar"); err != nil {
		t.Fatal(err)
	}
	if got, err := rds.GetStrChecked("scalar"); err != nil || got != "" {
		t.Fatalf("GetStrChecked after deletion = %q, %v; want empty, nil", got, err)
	}
}
