package Pg

import (
	"context"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"
)

func TestNewPoolValidationAndLifecycle(t *testing.T) {
	if _, err := NewPool(nil, "postgres://user:pass@127.0.0.1/db"); err == nil {
		t.Fatal("NewPool accepted a nil context")
	}
	if _, err := NewPool(context.Background(), " "); err == nil {
		t.Fatal("NewPool accepted an empty connection string")
	}
	if _, err := NewPool(context.Background(), "postgres://user:pass@127.0.0.1/db?pool_max_conns=invalid"); err == nil {
		t.Fatal("NewPool accepted an invalid pool configuration")
	}

	adapter, err := NewPool(context.Background(), "postgres://user:pass@127.0.0.1:1/db?pool_max_conns=3")
	if err != nil {
		t.Fatalf("NewPool: %v", err)
	}
	if adapter == nil || adapter.Pool == nil {
		t.Fatal("NewPool returned an empty adapter")
	}
	if got := adapter.Pool.Config().MaxConns; got != 3 {
		t.Fatalf("pool max connections = %d, want 3", got)
	}

	adapter.Close()
	if _, err := adapter.Acquire(context.Background()); err == nil {
		t.Fatal("Acquire succeeded after caller closed pool")
	}
}

func TestWrapPoolPreservesCallerPoolLifecycle(t *testing.T) {
	config, err := pgxpool.ParseConfig("postgres://user:pass@127.0.0.1:1/db?pool_max_conns=2")
	if err != nil {
		t.Fatalf("ParseConfig: %v", err)
	}
	pool, err := pgxpool.NewWithConfig(context.Background(), config)
	if err != nil {
		t.Fatalf("NewWithConfig: %v", err)
	}

	adapter, err := WrapPool(pool)
	if err != nil {
		t.Fatalf("WrapPool: %v", err)
	}
	if adapter.Pool != pool {
		t.Fatal("WrapPool did not retain the caller's pool")
	}
	if got := adapter.Pool.Config().MaxConns; got != 2 {
		t.Fatalf("wrapped pool max connections = %d, want 2", got)
	}

	pool.Close()
	if _, err := adapter.Acquire(context.Background()); err == nil {
		t.Fatal("Acquire succeeded after caller closed pool")
	}
}

func TestWrapPoolRejectsNil(t *testing.T) {
	if _, err := WrapPool(nil); err == nil {
		t.Fatal("WrapPool accepted a nil pool")
	}
}
