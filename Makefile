.PHONY: test
test:
	ruby test/rexp_test.rb
	luajit test/plugin_test.lua
