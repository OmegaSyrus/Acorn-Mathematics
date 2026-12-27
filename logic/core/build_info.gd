## Which game and build this is, for the play log, snapshots and the
## manifest (docs/contract). APP and CODE must match export_presets.cfg's
## version/name and version/code (tests/test_contract.gd checks).
extends RefCounted

const JsonUtil := preload("res://logic/core/json_util.gd")

## The permanent game id (docs/contract/README.md, Ids).
const GAME := "acorn-math"
const TITLE := "Acorn Math: Arithmetic"
const APP := "0.90.0"
const CODE := 111

## An export with this custom feature is a finished build for testing: it keeps
## the Debug menu, its shortcuts and its switches. A store build has none.
const TEST_TOOLS := "test_tools"

static var _cv := 0


## Is the Debug menu in this build: the editor, a debug build, or a finished
## build made for testing (the Steam Deck package, tools/desktop/build_desktop.sh).
static func test_tools() -> bool:
	return OS.is_debug_build() or OS.has_feature(TEST_TOOLS)


## The content version: content/levels.json's "version".
static func cv() -> int:
	if _cv == 0:
		var data = JsonUtil.load_file("res://content/levels.json")
		_cv = maxi(1, int(data.get("version", 1))) if data is Dictionary else 1
	return _cv
