package Ch

import (
	"crypto/tls"
	"database/sql"
	"errors"
	"fmt"
	"time"

	"github.com/ClickHouse/clickhouse-go/v2"

	"github.com/kokizzu/gotro/L"
)

type Adapter struct {
	*sql.DB
	Reconnect func() *sql.DB
}

// PoolConfig controls the caller-owned database/sql pool used by ClickHouse.
type PoolConfig struct {
	MaxIdleConns    int
	MaxOpenConns    int
	ConnMaxLifetime time.Duration
}

// NewPool creates a ClickHouse database/sql pool from caller-supplied driver
// options. It does not ping the server; the caller owns the returned pool,
// should verify connectivity when appropriate, and must close it when done.
func NewPool(options *clickhouse.Options, config PoolConfig) (*Adapter, error) {
	if options == nil {
		return nil, errors.New("Ch.NewPool: ClickHouse options must not be nil")
	}
	if config.MaxOpenConns < 1 {
		return nil, errors.New("Ch.NewPool: MaxOpenConns must be positive")
	}
	if config.MaxIdleConns < 0 || config.MaxIdleConns > config.MaxOpenConns {
		return nil, errors.New("Ch.NewPool: MaxIdleConns must be between zero and MaxOpenConns")
	}
	if config.ConnMaxLifetime < 0 {
		return nil, errors.New("Ch.NewPool: ConnMaxLifetime must not be negative")
	}

	db := clickhouse.OpenDB(options)
	if db == nil {
		return nil, errors.New("Ch.NewPool: ClickHouse driver returned a nil pool")
	}
	db.SetMaxIdleConns(config.MaxIdleConns)
	db.SetMaxOpenConns(config.MaxOpenConns)
	db.SetConnMaxLifetime(config.ConnMaxLifetime)
	return &Adapter{DB: db}, nil
}

// WrapPool adapts an existing database/sql pool without replacing it. The
// caller remains responsible for closing the underlying pool.
func WrapPool(db *sql.DB) (*Adapter, error) {
	if db == nil {
		return nil, errors.New("Ch.WrapPool: database pool must not be nil")
	}
	return &Adapter{DB: db}, nil
}

func Connect1(user, pass, host, port, dbName string, debug bool) *sql.DB {
	hostPort := host + `:` + port
	options := &clickhouse.Options{
		Addr: []string{hostPort},
		Auth: clickhouse.Auth{
			Database: dbName, // `default`
			Username: user,   // `default`
			Password: pass,
		},
		TLS: &tls.Config{
			InsecureSkipVerify: true,
		},
		Settings: clickhouse.Settings{
			`max_execution_time`: 60,
		},
		DialTimeout: 5 * time.Second,
		Compression: &clickhouse.Compression{
			Method: clickhouse.CompressionLZ4,
		},
		Debug: debug,
	}
	adapter, err := NewPool(options, PoolConfig{
		MaxIdleConns:    5,
		MaxOpenConns:    10,
		ConnMaxLifetime: time.Hour,
	})
	if err != nil {
		L.PanicIf(err, `clickhouse.OpenDB `+user+`@`+hostPort)
		return nil
	}
	conn := adapter.DB
	err = conn.Ping()
	L.PanicIf(err, `clickhouse.OpenDB `+user+`@`+hostPort)
	return conn
}

func ConnectLocal(host, port string) *sql.DB {
	connStr := fmt.Sprintf("tcp://%s:%s?debug=true",
		host,
		port,
	)
	click, err := sql.Open(`clickhouse`, connStr)
	L.PanicIf(err, `sql.Open `+connStr)
	return click
}
