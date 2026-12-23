package conf

import "go.opentelemetry.io/otel/trace"

const API_PREFIX = "/api"

var T = trace.NewNoopTracerProvider().Tracer("gotro-w2-breeze-v2-example")
