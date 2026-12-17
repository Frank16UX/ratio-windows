# Ratio Windows developer commands. Run `make help` for the list.

APP := build.noindex/Ratio Windows.app

# build.noindex: the .noindex suffix keeps Spotlight from listing the build
# as a second "Ratio Windows" next to the installed app.

.PHONY: help build test app debug-app run install dmg release ci-secrets cert clean

help: ## Show this help
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "}; {printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'

build: ## Compile (debug)
	swift build

test: ## Check the sizing math
	swift run ratio-selftest

app: ## Build release .app into build.noindex/
	bash scripts/bundle.sh

debug-app: ## Build debug .app into build.noindex/
	CONFIG=debug bash scripts/bundle.sh

run: app ## Build and (re)launch the app
	-pkill -x RatioWindows
	open "$(APP)"

install: app ## Build and install into /Applications (no release), then launch it
	-osascript -e 'tell application id "com.franklinperez.RatioWindows" to quit'
	-pkill -x RatioWindows
	rm -rf "/Applications/Ratio Windows.app"
	ditto "$(APP)" "/Applications/Ratio Windows.app"
	touch "/Applications/Ratio Windows.app"
	open "/Applications/Ratio Windows.app"

dmg: ## Build release .app and package build.noindex/RatioWindows.dmg
	bash scripts/package-dmg.sh

release: test ## Publish a GitHub release now (pushes to main do this automatically)
	bash scripts/release.sh

ci-secrets: ## Give the release workflow the signing identity (once)
	bash scripts/ci-secrets.sh

cert: ## Create the local signing identity (once per machine)
	bash scripts/create-dev-cert.sh

clean: ## Remove build output
	rm -rf .build build build.noindex
