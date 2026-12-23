package main

import (
	"log"
	"os"

	"github.com/kokizzu/gotro/W2"
)

const projectName = "github.com/kokizzu/gotro/W2/breeze/v2"

func main() {
	if err := os.Chdir("domain"); err != nil {
		log.Fatal(err)
	}
	routes := (&W2.GeneratorConfig{ProjectName: projectName, ModelPath: "."}).ParseRoutes(true)
	if err := W2.GenerateBreezeV2Routes(&W2.BreezeV2GeneratorConfig{
		ProjectName:   projectName,
		ModelPath:     ".",
		WebRoutesFile: "../main_restApi_breeze_v2_routes.GEN.go",
		InlineRoutes:  []string{"Echo"},
	}); err != nil {
		log.Fatal(err)
	}
	routes.WriteWebRoutes("../main_restApi_fiber_routes.GEN.go")
}
