package Pg

import (
	"context"
	"errors"
	"fmt"
	"strings"

	"github.com/jackc/pgx/v5/pgxpool"
)

type Adapter struct {
	*pgxpool.Pool
	Reconnect func() *pgxpool.Pool
}

// NewPool creates a PostgreSQL connection pool and returns it through Adapter.
// pgxpool opens connections on demand; the caller owns the returned pool and
// must close it when finished. Use WrapPool when the pool is configured and
// owned elsewhere.
func NewPool(ctx context.Context, connString string) (*Adapter, error) {
	if ctx == nil {
		return nil, errors.New("Pg.NewPool: context must not be nil")
	}
	if strings.TrimSpace(connString) == "" {
		return nil, errors.New("Pg.NewPool: connection string must not be empty")
	}
	pool, err := pgxpool.New(ctx, connString)
	if err != nil {
		return nil, fmt.Errorf("Pg.NewPool: create PostgreSQL pool: %w", err)
	}
	return &Adapter{Pool: pool}, nil
}

// WrapPool adapts a caller-configured pgxpool.Pool without replacing it or
// taking lifecycle responsibility away from the caller.
func WrapPool(pool *pgxpool.Pool) (*Adapter, error) {
	if pool == nil {
		return nil, errors.New("Pg.WrapPool: pool must not be nil")
	}
	return &Adapter{Pool: pool}, nil
}

// Connect1 is retained for existing callers. New code should use NewPool so
// configuration errors can be returned instead of panicking.
func Connect1(user, pass, host, dbName string, port, maxConn int) *pgxpool.Pool {
	const connTpl = `postgres://%s:%s@%s:%d/%s?sslmode=disable&pool_max_conns=%d`
	connStr := fmt.Sprintf(connTpl,
		user,
		pass,
		host,
		port,
		dbName,
		maxConn,
	)

	adapter, err := NewPool(context.Background(), connStr)
	if err != nil {
		// Preserve the legacy panic behavior without logging the credential-bearing
		// connection string or parser error.
		panic("Pg.Connect1: failed to create PostgreSQL pool")
	}
	return adapter.Pool
}
