package Rd

import (
	"testing"

	"github.com/redis/rueidis"
)

type closeTrackingRedisClient struct {
	rueidis.Client
	closed     bool
	closeCalls int
}

func (client *closeTrackingRedisClient) Close() {
	if client.closed {
		return
	}
	client.closed = true
	client.closeCalls++
}

func TestRedisSessionClose(t *testing.T) {
	client := &closeTrackingRedisClient{}
	session := RedisSession{Pool: client}

	session.Close()
	if !client.closed || client.closeCalls != 1 {
		t.Fatalf("Close did not close the Rueidis client once: closed=%t calls=%d", client.closed, client.closeCalls)
	}

	session.Close()
	if client.closeCalls != 1 {
		t.Fatalf("repeated Close was not idempotent: calls=%d", client.closeCalls)
	}

	RedisSession{}.Close()
}
