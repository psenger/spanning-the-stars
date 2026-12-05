.PHONY: help run build bundle clean test ladder bench

BENCH_ARGS ?= --a 4 --b 3 --games 200 --players 2 --seed 42
XCODE_DERIVED_DATA ?= $(HOME)/Library/Developer/Xcode/DerivedData

help:
	@printf '%-14s %s\n' \
		'make help' 'List available targets' \
		'make run' 'Run the macOS app from source' \
		'make build' 'Compile the Swift package in release mode' \
		'make bundle' 'Build the app bundle in build/' \
		'make clean' 'Remove .build/, build/, and project Xcode DerivedData' \
		'make test' 'Run the Swift test suite' \
		'make ladder' 'Run the short AI difficulty ladder' \
		'make bench' 'Run a headless tournament (override BENCH_ARGS to choose the matchup)'

run:
	swift run SpanningTheStars

build:
	swift build -c release

bundle:
	scripts/bundle.sh

clean:
	$(RM) -r .build build
	@if [ -d "$(XCODE_DERIVED_DATA)" ]; then \
		find "$(XCODE_DERIVED_DATA)" -mindepth 1 -maxdepth 1 -type d \
			\( -name 'SpanningTheStars-*' -o -name 'spanning-the-stars-*' \) \
			-exec $(RM) -r {} +; \
	fi

test:
	swift test

ladder:
	scripts/ladder.sh

bench:
	swift run -c release Tournament $(BENCH_ARGS)
