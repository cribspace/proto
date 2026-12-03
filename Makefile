.DEFAULT_GOAL := gen

.PHONY: gen fmt lint build breaking check deps

## Dev loop: format, lint, regenerate
gen: fmt lint
	buf generate

fmt:
	buf format -w

lint:
	buf lint

build:
	buf build

## Update buf.lock (protovalidate etc.)
deps:
	buf dep update

## Compare against main for breaking changes
breaking:
	buf breaking --against '.git#branch=main'

## CI: read-only checks, fails if gen/ is stale
check:
	buf format --diff --exit-code
	buf lint
	buf build
	buf generate
	@test -z "$$(git status --porcelain -- gen)" || \
		(echo "gen/ is out of date: run 'make' and commit"; git status --short -- gen; exit 1)
