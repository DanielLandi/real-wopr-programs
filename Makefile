# real-wopr-programs — build, test, package and run the period-language programs.
.PHONY: play build deps test pack clean up map host terminal
play:                  ## the W.O.P.R. and Joshua in your browser (local only)
	@tools/build.sh --keep-going
	@tools/deps.sh
	@tools/terminal.sh
	@node emulator/cli/src/main.ts play --pack .
build:                 ## build every program (needs the per-language toolchains)
	@tools/build.sh
test: build            ## build then golden-test every program + behavior checks
	@tools/test.sh
	@tools/behavior.sh
pack:                  ## produce dist/real-wopr-programs.woprpack
	@tools/pack.sh
deps:                  ## install what the harness needs to run (node + python)
	@tools/deps.sh
terminal: deps         ## build the home terminal that `make play` serves
	@tools/terminal.sh
up: deps               ## the federation: one relay per network, one process per program
	@tools/build.sh --keep-going
	@node emulator/cli/src/main.ts up --pack .
map: deps              ## print the topology without starting anything
	@node emulator/cli/src/main.ts map --pack .
host: deps             ## as `make play`, listed in the realwopr.ai phone book
	@tools/build.sh --keep-going
	@tools/host.sh
clean:                 ## remove build output and packages
	@rm -rf $(foreach c,$(shell tools/categories.sh),$(c)/harness/bin $(c)/*/harness/bin $(c)/*/*/harness/bin) dist
