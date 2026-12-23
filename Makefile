# Path to a Gen1Recomp source checkout, used to validate and package the mod.
GEN1RECOMP ?= .local/gen1recomp
MODKIT := python3 -B "$(GEN1RECOMP)/tools/modkit.py"
MOD := mods/papermon
VERSION = $(shell python3 -c 'import json; print(json.load(open("$(MOD)/manifest.json"))["version"])')

LUA_TESTS := battle battleview camera catalogue cliffedges clinic_models entrances folds furniture_models \
             johto machine_models outdoor_models outskirts pipeline scenery shapes timeofday walls
PY_TESTS := shaders workspace_test

.PHONY: check lint validate pack
check: lint
	set -e; for suite in $(LUA_TESTS); do luajit tests/$$suite.lua; done
	set -e; for suite in $(PY_TESTS); do python3 -B tests/$$suite.py; done
	if test -f "$(GEN1RECOMP)/src/ui/game3/option_rows.lua"; then luajit tests/tilt.lua "$(GEN1RECOMP)"; fi

lint:
	python3 -B tests/workspace.py
	luacheck $(MOD) --std luajit --globals love --max-line-length 140 --quiet
	python3 -B -c 'from pathlib import Path; [compile(p.read_bytes(), str(p), "exec") for d in ("tools", "tests") for p in Path(d).glob("*.py")]'

validate: lint
	$(MODKIT) validate $(MOD) --base imported

pack: validate
	mkdir -p dist
	$(MODKIT) pack $(MOD) -o dist/Papermon-$(VERSION).zip
	python3 -B tools/release.py
