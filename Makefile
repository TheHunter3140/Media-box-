.PHONY: bootstrap get analyze test apk ipa
bootstrap:
	./scripts/bootstrap_platforms.sh
get:
	flutter pub get
analyze:
	flutter analyze

test:
	flutter test
apk: bootstrap get
	flutter build apk --release
ipa: bootstrap get
	flutter build ipa --release --no-codesign
