package main

import (
	"os"

	"example1/conf"
	"example1/domain"
	"example1/model"

	"github.com/joho/godotenv"
	"github.com/kokizzu/gotro/B"
	"github.com/kokizzu/gotro/L"
	"github.com/rs/zerolog"
	//"github.com/lightstep/otel-launcher-go/launcher"
)

var VERSION = ``
var log *zerolog.Logger

func main() {
	conf.VERSION = VERSION
	log = conf.InitLogger()

	err := godotenv.Overload(`.env`)
	L.PanicIf(err, `godotenv.Load .env`)
	err = godotenv.Overload(`.env.override`)
	L.PanicIf(err, `godotenv.Load .env.override`)

	args := os.Args
	if len(args) < 2 || args[1] == `help` {
		L.Print(`must start with: run, web/rest, grpc, or cron as first argument`)
		return
	}
	cliMode := args[1] == `run` || args[1] == `cmd` || args[1] == `cli`

	conf.SERVICE_MODE = B.ToS(cliMode)
	conf.LoadFromEnv(cliMode)

	started := dispatchApplication(args, applicationEntrypoints{
		migrate: model.RunMigration,
		cli:     cliArgsRunner,
		rest:    NewWebApi,
		grpc:    func() {}, // TODO: implement gRPC with Twirp
		cron: func() {
			d := domain.NewDomain()
			runCron(d)
			d.WaitInterrupt()
		},
	})
	if !started {
		L.Print(`unknown mode: ` + args[1] + `; must start with: run, web/rest, grpc, or cron`)
	}

	//if !cliMode {
	//	// telemetry
	//	//ls := launcher.ConfigureOpentelemetry(
	//	//	launcher.WithAccessToken(conf.LIGHTSTEP_ACCESS_TOKEN),
	//	//	launcher.WithServiceName(conf.PROJECT_NAME),
	//	//	launcher.WithServiceVersion("v0.0.1"), // TODO: get from command line $(git rev-parse --verify HEAD)
	//	//	launcher.WithResourceAttributes(map[string]string{
	//	//		"service.mode":           conf.SERVICE_MODE,
	//	//		"deployment.environment": conf.ENV,
	//	//	}),
	//	//)
	//	//defer ls.Shutdown()
	//
	//	// gops
	//	err := agent.Listen(agent.Options{})
	//	L.IsError(err, `gops agent.Listen`)
	//}
	//
}

type applicationEntrypoints struct {
	migrate func()
	cli     func([]string)
	rest    func()
	grpc    func()
	cron    func()
}

func dispatchApplication(args []string, entrypoints applicationEntrypoints) bool {
	if len(args) < 2 {
		return false
	}

	switch args[1] {
	case `run`, `cli`, `cmd`:
		entrypoints.migrate()
		entrypoints.cli(args)
	case `web`, `rest`:
		entrypoints.migrate()
		entrypoints.rest()
	case `grpc`:
		entrypoints.migrate()
		entrypoints.grpc()
	case `cron`:
		entrypoints.migrate()
		entrypoints.cron()
	default:
		return false
	}
	return true
}
