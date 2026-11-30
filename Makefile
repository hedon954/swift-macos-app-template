.DEFAULT_GOAL := help
.PHONY: help upgrade setup env generate build run test format format-check lint check verify dmg release clean

help:
	@printf '%s\n' \
	  'upgrade       Build arm64 Release and update /Applications (INSTALL_DIR overrides)' \
	  'setup         Install development tools and hooks, generate the Xcode project' \
	  'build / run   Build arm64 Debug / launch this checkout' \
	  'test          Run arm64 unit tests (optional TEST_FILTER=SwiftAppTests/...)' \
	  'format        Apply SwiftFormat' \
	  'check         Run env, format-check and lint without rewriting sources' \
	  'verify        Run check, build and tests' \
	  'dmg           Package and check a Universal 2 release image' \
	  'release       Verify this revision and build the release DMG' \
	  'env / generate / format-check / lint / clean'

setup:
	@command -v brew >/dev/null 2>&1 || (echo "Homebrew is required: https://brew.sh" >&2; exit 1)
	@./scripts/check-env.sh >/dev/null 2>&1 || brew bundle install --no-upgrade
	@$(MAKE) env
	pre-commit install
	$(MAKE) generate
	@echo "Ready. Open SwiftApp.xcodeproj or run make verify."

env:
	./scripts/check-env.sh

generate:
	xcodegen generate --spec project.yml --quiet

build: generate
	./scripts/xcodebuild.sh build

test: generate
	./scripts/xcodebuild.sh test

run: build
	./scripts/run-local.sh

format:
	swiftformat App Tests scripts

format-check:
	swiftformat App Tests scripts --lint

lint:
	swiftlint lint --strict --quiet --config .swiftlint.yml
	shellcheck scripts/*.sh Resources/*.sh
	actionlint

check:
	@$(MAKE) env
	@$(MAKE) format-check
	@$(MAKE) lint

verify:
	@$(MAKE) check
	@$(MAKE) build
	@$(MAKE) test

release:
	$(MAKE) verify TEST_FILTER=
	$(MAKE) dmg

dmg: generate
	./scripts/package-dmg.sh

upgrade: generate
	./scripts/xcodebuild.sh local-release
	./scripts/upgrade-local.sh

clean:
	rm -rf SwiftApp.xcodeproj build
