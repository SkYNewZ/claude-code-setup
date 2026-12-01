fmt:
	gofmt -w .
check:
	@out=$$(gofmt -l . | grep -v '^vendor/' || true); test -z "$$out" || { echo "$$out"; echo "gofmt: run make fmt"; exit 1; }
	go vet ./...
	golangci-lint run
test:
	go test ./...
build:
	go build ./...
