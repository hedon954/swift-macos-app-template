.DEFAULT_GOAL := help
.PHONY: docs-check release-notes help upgrade init setup env generate build run test format format-check lint check verify dmg release clean

help:
	@printf '%s\n' \
	  'upgrade       Build arm64 Release and update /Applications (INSTALL_DIR overrides)' \
	  'init          Personalize this checkout with the interactive product wizard' \
	  'setup         Install development tools and hooks, generate the Xcode project' \
	  'build / run   Build arm64 Debug / launch this checkout' \
	  'test          Run arm64 unit tests (optional TEST_FILTER=SwiftAppTests/...)' \
	  'format        Apply SwiftFormat' \
	  'check         Check documents, environment, formatting and lint' \
	  'verify        Run check, build and tests' \
	  'dmg           Package and check a Universal 2 release image' \
	  'release       Verify this revision and build the release DMG' \
	  'docs-check     Validate document indexes, versions and lifecycle links' \
	  'release-notes  Extract reviewed changelog Markdown (RELEASE_TAG=vX.Y.Z)' \
	  'env / generate / format-check / lint / clean'

init:
	@python3 -B scripts/init_product.py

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

docs-check:
	python3 -B scripts/check_docs.py
	python3 -B -m unittest discover -s scripts/tests -p test_documents.py

check: docs-check
	python3 -B -m unittest discover -s scripts/tests -p test_init_product.py
	@$(MAKE) env
	@$(MAKE) format-check
	@$(MAKE) lint

verify:
	@$(MAKE) check
	@$(MAKE) build
	@$(MAKE) test

release-notes:
	python3 -B scripts/release_notes.py "$$RELEASE_TAG"

release:
	@if test -n "$$RELEASE_TAG"; then $(MAKE) release-notes; fi
	$(MAKE) verify TEST_FILTER=
	$(MAKE) dmg

dmg: generate
	./scripts/package-dmg.sh

upgrade: generate
	./scripts/xcodebuild.sh local-release
	./scripts/upgrade-local.sh

clean:
	rm -rf SwiftApp.xcodeproj build
