# Path to a Gen1Recomp source checkout, used to validate and package the mods.
GEN1RECOMP ?= .local/gen1recomp
BASE ?= imported
MODKIT := python3 -B "$(GEN1RECOMP)/tools/modkit.py"
# Papermon, and the add-on that shows battles in 3D scenes.
MOD := mods/papermon
ADDON := mods/papermon_battles
version = $(shell python3 -c 'import json; print(json.load(open("$(1)/manifest.json"))["version"])')

LUA_TESTS := actors attachments battle battlescene battleview battleview_render camera catalogue cliffedges clinic_models crystal_anim crystal_battles crystal_caves crystal_counters \
             crystal_coverage crystal_facades crystal_fixtures crystal_flash crystal_grid crystal_land crystal_objects_a crystal_objects_b \
             crystal_pipeline crystal_rooms crystal_rules crystal_shores entrances escalator facade_panes fieldfx folds furniture_models \
             idle johto lab_models lawn machine_models outdoor_models outskirts pipeline powerplant scenery shapes streaming terrain timeofday walls
PY_TESTS := shaders workspace_test

.PHONY: check check-gpu lint validate pack
check: lint
	set -e; for suite in $(LUA_TESTS); do luajit tests/$$suite.lua; done
	set -e; for suite in $(PY_TESTS); do python3 -B tests/$$suite.py; done
	if test -f "$(GEN1RECOMP)/src/mods/ModUpdate.lua"; then luajit tests/updates.lua "$(GEN1RECOMP)"; fi
	if test -f "$(GEN1RECOMP)/src/ui/game3/option_rows.lua"; then luajit tests/tilt.lua "$(GEN1RECOMP)" firered && luajit tests/tilt.lua "$(GEN1RECOMP)" leafgreen; fi

check-gpu:
	@set -e; d=$$(mktemp -d); trap 'rm -f "$$d/main.lua"; rmdir "$$d"' EXIT; \
	cp tests/cathode_gpu.lua "$$d/main.lua"; love "$$d"

lint:
	python3 -B tests/workspace.py
	luacheck $(MOD) $(ADDON) --std luajit --globals love --max-line-length 140 --quiet
	python3 -B -c 'from pathlib import Path; [compile(p.read_bytes(), str(p), "exec") for d in ("tools", "tests") for p in Path(d).glob("*.py")]'

validate: lint
	$(MODKIT) validate $(MOD) --base $(BASE)
	$(MODKIT) validate $(ADDON) --base $(BASE)

pack: validate
	mkdir -p dist
	$(MODKIT) pack $(MOD) --base $(BASE) -o dist/papermon-$(call version,$(MOD)).zip
	$(MODKIT) pack $(ADDON) --base $(BASE) -o dist/papermon_battles-$(call version,$(ADDON)).zip
	python3 -B tools/release.py papermon papermon_battles
