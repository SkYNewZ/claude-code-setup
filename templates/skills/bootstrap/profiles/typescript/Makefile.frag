fmt:
	npx __FMT_WRITE__
check:
	npx __FMT_CHECK__
	npx tsc --noEmit
test:
	npx vitest run
build:
	npm run build --if-present
