module github.com/cribspace/proto

go 1.26.4

tool (
	connectrpc.com/connect/cmd/protoc-gen-connect-go
	google.golang.org/protobuf/cmd/protoc-gen-go
)

require (
	connectrpc.com/connect v1.20.0
	google.golang.org/genproto v0.0.0-20261202194610-22e8acf14972
	google.golang.org/protobuf v1.36.12
)
