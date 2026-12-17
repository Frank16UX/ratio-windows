# Ratio Windows developer commands. Run `make help` for the list.

APP := build/Ratio Windows.app

.PHONY: help build test app debug-app run dmg release ci-secrets cert icon clean

help: ## Show this help
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "}; {printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'

build: ## Compile (debug)
	swift build

test: ## Check the sizing math
	swift run ratio-selftest

app: ## Build release .app into build/
	bash scripts/bundle.sh

debug-app: ## Build debug .app into build/
	CONFIG=debug bash scripts/bundle.sh

run: app ## Build and (re)launch the app
	-pkill -x RatioWindows
	open "$(APP)"

dmg: ## Build release .app and package build/RatioWindows.dmg
	bash scripts/package-dmg.sh

release: test ## Publish a GitHub release now (pushes to main do this automatically)
	bash scripts/release.sh

ci-secrets: ## Give the release workflow the signing identity (once)
	bash scripts/ci-secrets.sh

cert: ## Create the local signing identity (once per machine)
	bash scripts/create-dev-cert.sh

icon: ## Regenerate Resources/AppIcon.icns
	swift scripts/make-icon.swift

clean: ## Remove build output
	rm -rf .build build
