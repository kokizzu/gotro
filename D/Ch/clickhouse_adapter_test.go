package Ch

import (
	"context"
	"testing"
	"time"

	"github.com/ClickHouse/clickhouse-go/v2"
)

func TestNewPoolConfigurationAndLifecycle(t *testing.T) {
	options := &clickhouse.Options{Addr: []string{"127.0.0.1:1"}}
	poolConfig := PoolConfig{
		MaxIdleConns:    2,
		MaxOpenConns:    4,
		ConnMaxLifetime: 3 * time.Minute,
	}
	adapter, err := NewPool(options, poolConfig)
	if err != nil {
		t.Fatalf("NewPool: %v", err)
	}
	if adapter == nil || adapter.DB == nil {
		t.Fatal("NewPool returned an empty adapter")
	}
	if got := adapter.Stats().MaxOpenConnections; got != poolConfig.MaxOpenConns {
		t.Fatalf("max open connections = %d, want %d", got, poolConfig.MaxOpenConns)
	}
	if got := adapter.Stats().OpenConnections; got != 0 {
		t.Fatalf("pool opened %d connections before first use, want lazy pool", got)
	}

	adapter.Close()
	if err := adapter.PingContext(context.Background()); err == nil {
		t.Fatal("PingContext succeeded after caller closed the pool")
	}
}

func TestNewPoolRejectsInvalidConfiguration(t *testing.T) {
	options := &clickhouse.Options{Addr: []string{"127.0.0.1:1"}}
	tests := []PoolConfig{
		{},
		{MaxOpenConns: 4, MaxIdleConns: -1},
		{MaxOpenConns: 2, MaxIdleConns: 3},
		{MaxOpenConns: 2, MaxIdleConns: 1, ConnMaxLifetime: -time.Second},
	}
	for _, config := range tests {
		if _, err := NewPool(options, config); err == nil {
			t.Errorf("NewPool accepted invalid config: %+v", config)
		}
	}
	if _, err := NewPool(nil, PoolConfig{MaxOpenConns: 1}); err == nil {
		t.Fatal("NewPool accepted nil ClickHouse options")
	}
}

func TestWrapPoolUsesCallerOwnedDB(t *testing.T) {
	pool, err := NewPool(
		&clickhouse.Options{Addr: []string{"127.0.0.1:1"}},
		PoolConfig{MaxOpenConns: 1},
	)
	if err != nil {
		t.Fatalf("NewPool: %v", err)
	}
	defer pool.Close()

	adapter, err := WrapPool(pool.DB)
	if err != nil {
		t.Fatalf("WrapPool: %v", err)
	}
	if adapter.DB != pool.DB {
		t.Fatal("WrapPool did not retain the caller's database pool")
	}

	pool.Close()
	if err := adapter.PingContext(context.Background()); err == nil {
		t.Fatal("wrapped pool remained open after its owner closed it")
	}
}

func TestWrapPoolRejectsNil(t *testing.T) {
	if _, err := WrapPool(nil); err == nil {
		t.Fatal("WrapPool accepted a nil database pool")
	}
}
