export SIGN_IDENTITY ?= -
contents := dist/WattMac.app/Contents
icon := Resources/WattMac.icon
swift_inputs := Package.swift Plugins Scripts Sources Tests

.PHONY: app dmg setup tools format lint analyze check previews clean

app:
	swift build -c release --product WattMac
	mkdir -p $(contents)/MacOS $(contents)/Library/LaunchDaemons $(contents)/Resources
	install -m 644 Helper/app.doda.PowerMonitor.PowerMode.plist $(contents)/Library/LaunchDaemons/
	install -m 644 Info.plist $(contents)/Info.plist
	install -m 644 LICENSE $(contents)/Resources/
	xcrun xcstringstool compile --output-directory $(contents)/Resources Resources/Localizable.xcstrings
	xcrun actool $(icon) --compile $(contents)/Resources --platform macosx --target-device mac \
		--minimum-deployment-target 14.0 --app-icon $(basename $(notdir $(icon))) \
		--output-partial-info-plist .build/WattMac-icon.plist --errors --warnings --output-format human-readable-text
	/usr/libexec/PlistBuddy -c "Merge .build/WattMac-icon.plist" $(contents)/Info.plist
	if [ -n "$$WATTMAC_UPDATE_PUBLIC_KEY" ]; then \
		plutil -insert WattMacUpdatePublicKey -string "$$WATTMAC_UPDATE_PUBLIC_KEY" $(contents)/Info.plist; \
	fi
	bin="$$(swift build -c release --show-bin-path)" && \
		install -m 755 "$$bin/WattMac" $(contents)/MacOS/WattMac
	codesign --force --options runtime --sign "$$SIGN_IDENTITY" dist/WattMac.app

dmg: app
	set -eu; \
	tmp="$$(mktemp -d dist/.dmg.XXXXXXXX)"; \
	trap 'rm -rf "$$tmp"' EXIT; \
	mkdir "$$tmp/root"; \
	ditto dist/WattMac.app "$$tmp/root/WattMac.app"; \
	ln -s /Applications "$$tmp/root/Applications"; \
	hdiutil create -volname WattMac -srcfolder "$$tmp/root" -format UDZO "$$tmp/WattMac.dmg"; \
	mv -f "$$tmp/WattMac.dmg" dist/WattMac.dmg

tools:
	@set -eu; \
	for tool in swiftlint swiftformat; do \
		command -v "$$tool" >/dev/null && continue; \
		command -v brew >/dev/null || { echo "Install Homebrew or $$tool first." >&2; exit 1; }; \
		brew install "$$tool"; \
	done

setup: tools
	@set -eu; \
	if [ "$$(git rev-parse --show-toplevel 2>/dev/null)" != "$$(pwd -P)" ]; then \
		echo "Skipping hooks: this directory is not a Git worktree root."; exit 0; \
	fi; \
	if git config --get core.hooksPath >/dev/null; then \
		echo "Keeping configured core.hooksPath: $$(git config --get core.hooksPath)"; exit 0; \
	fi; \
	for hook in "$$(git rev-parse --git-path hooks)"/*; do \
		case "$$hook" in *.sample) continue ;; esac; \
		if [ -f "$$hook" ] || [ -L "$$hook" ]; then \
			echo "Keeping existing Git hooks: $$hook"; exit 0; \
		fi; \
	done; \
	git config --local core.hooksPath .githooks

format:
	swiftformat $(swift_inputs) --cache .swiftformat.cache

lint:
	swiftformat --lint $(swift_inputs) --cache ignore
	swiftlint lint --strict --no-cache $(swift_inputs)

# SwiftLint needs compiler arguments for every file, including unchanged ones.
analyze:
	@set -eu; \
	tmp="$$(mktemp -d "$${TMPDIR:-/tmp}/WattMac.XXXXXXXX")"; \
	trap 'rm -rf "$$tmp"' EXIT; \
	swift build --build-tests --scratch-path "$$tmp/build" -v >"$$tmp/build.log" 2>&1 || \
		{ tail -50 "$$tmp/build.log"; exit 1; }; \
	swiftlint analyze --strict --compiler-log-path "$$tmp/build.log" Sources Tests

check: lint check-localizations
	swift test -Xswiftc -warnings-as-errors

.PHONY: check-localizations
check-localizations:
	set -eu; \
	dir="$$(mktemp -d "$${TMPDIR:-/tmp}/WattMac.XXXXXXXX")"; \
	trap 'rm -rf "$$dir"' EXIT; \
	xcrun xcstringstool extract --modern-localizable-strings --all-potential-swift-keys \
		-o "$$dir" $$(find Sources/WattMac -name '*.swift'); \
	swift Scripts/CheckLocalizations.swift "$$dir"

previews: Docs/Dashboard.png Docs/Popover.png Docs/MenuBar.png \
          Docs/Dashboard.en.png Docs/Popover.en.png Docs/MenuBar.en.png Resources/Brand/B6-Champagne-Dark.svg
	rsvg-convert --accept-language en Docs/Overview.svg -o Docs/Overview.en.png
	rsvg-convert --accept-language ko Docs/Overview.svg -o Docs/Overview.png
	rsvg-convert Resources/Brand/SocialPreview.svg -o Docs/SocialPreview.png

clean:
	rm -rf .build dist .swiftlint-cache .swiftformat.cache
