.PHONY: test test-unit test-integration update-snapshots install-parsers build-parsers check-parsers format lint check-format clean install-dev-tools help

# Development tools installation
install-dev-tools:
	@echo "Installing development tools..."
	@echo "Installing StyLua (requires Cargo)..."
	@if command -v cargo > /dev/null; then \
		cargo install stylua; \
	else \
		echo "Cargo not found. Install Rust from https://rustup.rs/"; \
	fi
	@echo "Installing Luacheck (requires Luarocks)..."
	@if command -v luarocks > /dev/null; then \
		luarocks install --local luacheck; \
	else \
		echo "Luarocks not found. Install with: brew install luarocks (macOS) or apt-get install luarocks (Linux)"; \
	fi
	@echo "Done! You may need to add ~/.luarocks/bin to your PATH"

# Test targets
test: test-unit test-integration

test-unit:
	@echo "Running unit tests..."
	nvim --headless --noplugin -u test/minimal_init.lua \
		-c "lua require('plenary.test_harness').test_directory('test/unit', { minimal_init = 'test/minimal_init.lua' })"

test-integration:
	@echo "Running integration tests..."
	nvim --headless --noplugin -u test/minimal_init.lua \
		-c "lua require('plenary.test_harness').test_directory('test/integration', { minimal_init = 'test/minimal_init.lua' })"

# Rewrite test/snapshots/ from test/fixtures/highlight/ (see test/snapshot.lua).
# Run it after an intended change to how MyST files are highlighted, and review
# the diff before committing it.
update-snapshots:
	nvim --headless --noplugin -u test/minimal_init.lua \
		-c "lua require('snapshot').update_all()"

# Install the parsers the tests need (test/helpers.lua), at the revisions the
# nvim-treesitter commit in test/nvim-treesitter.rev pins; needs that commit,
# the tree-sitter CLI and a C compiler
install-parsers:
	nvim --headless -l test/install_parsers.lua

# The same on Neovim 0.11, without nvim-treesitter on 'runtimepath': build the
# parsers Neovim doesn't ship at the revisions the checkout in $NVIM_TREESITTER
# pins; needs that checkout at the pinned commit, git, the tree-sitter CLI and
# a C compiler
build-parsers:
	nvim --clean --headless -l test/build_parsers.lua

# Fail unless every parser the tests need loads, and nvim-treesitter and the
# parsers are at the pinned revisions
check-parsers:
	nvim --headless -l test/check_parsers.lua

# Format code with StyLua
format:
	@echo "Formatting Lua code..."
	@if command -v stylua > /dev/null; then \
		stylua lua/ plugin/ ftdetect/ ftplugin/ test/; \
	else \
		echo "StyLua not found. Install with: cargo install stylua"; \
		exit 1; \
	fi

# Lint code
lint:
	@echo "Linting Lua code..."
	@if command -v luacheck > /dev/null; then \
		luacheck lua/ plugin/ ftdetect/ ftplugin/; \
	else \
		echo "Luacheck not found. Install with: luarocks install luacheck"; \
		exit 1; \
	fi

# Check formatting without modifying files
check-format:
	@echo "Checking code formatting..."
	@if command -v stylua > /dev/null; then \
		stylua --check lua/ plugin/ ftdetect/ ftplugin/ test/; \
	else \
		echo "StyLua not found. Install with: cargo install stylua"; \
		exit 1; \
	fi

# Clean test artifacts
clean:
	@echo "Cleaning test artifacts..."
	rm -rf test/output/
	rm -rf test/tmp/
	find . -name "*.log" -delete

# Help
help:
	@echo "Available targets:"
	@echo "  make test              - Run all tests"
	@echo "  make test-unit         - Run unit tests only"
	@echo "  make test-integration  - Run integration tests only"
	@echo "  make update-snapshots  - Rewrite the highlight snapshots in test/snapshots/"
	@echo "  make install-parsers   - Install the parsers the tests need, at the pinned revisions"
	@echo "  make build-parsers     - The same on Neovim 0.11, from the checkout in \$$NVIM_TREESITTER"
	@echo "  make check-parsers     - Fail unless every parser loads, at the pinned revisions"
	@echo "  make format            - Format code with StyLua"
	@echo "  make lint              - Lint code with Luacheck"
	@echo "  make check-format      - Check if code is formatted"
	@echo "  make clean             - Clean test artifacts"
	@echo "  make install-dev-tools - Install development tools (StyLua, Luacheck)"
	@echo "  make help              - Show this help message"
