package main

import (
	"log"
	"os"

	"github.com/kokizzu/gotro/W2"
)

const projectName = "github.com/kokizzu/gotro/W2/breeze"

func main() {
	if err := os.Chdir("domain"); err != nil {
		log.Fatal(err)
	}
	if err := W2.GenerateBreezeRoutes(&W2.BreezeGeneratorConfig{
		ProjectName:   projectName,
		ModelPath:     ".",
		WebRoutesFile: "../main_restApi_breeze_routes.GEN.go",
		InlineRoutes:  []string{"Echo"},
	}); err != nil {
		log.Fatal(err)
	}
	routes := (&W2.GeneratorConfig{ProjectName: projectName, ModelPath: "."}).ParseRoutes(true)
	routes.WriteWebRoutes("../main_restApi_fiber_routes.GEN.go")
}
