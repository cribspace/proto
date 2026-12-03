# Connect RPC setup

These protos replace `dto.go` and the route table in `endpoints.md`. Keep `endpoints.md` for its
"hidden logic" and "security problems" sections; `schema.go` (Ent) is unchanged.

## Layout
Entities (`user`, `property`, `booking`, `review`, `conversation`, `alert`, `roommate`, `verification`) and one `*_service.proto` per service.
Every RPC has its own `<Rpc>Request` / `<Rpc>Response`, so responses wrap their payload, e.g. `GetPropertyResponse{property}`, `ListPropertiesResponse{items}`.
This passes `buf lint` with the full STANDARD rule set and no exceptions.

## Generate
```
cd proto && buf lint && buf generate     # Go -> ../gen, TypeScript -> ../gen-ts
```
Change `go_package_prefix` in `buf.gen.yaml` to your module path first.

## Go server (connectrpc.com/connect)
- Mount each service on the chi router: `path, h := cribspacev1connect.NewPropertyServiceHandler(svc, opts); r.Mount(path, h)`.
- Serve h2c (`golang.org/x/net/http2/h2c`) so the `MessagingService.Subscribe` stream works without TLS in dev.
- **Auth interceptor**: read `Authorization: Bearer`, verify the JWT, put user id + role in the context.
  Allow-list the public procedures (match on `req.Spec().Procedure`):
  `AuthService/{SignUp,Login,GoogleLogin,Refresh}`,
  `PropertyService/{ListProperties,ListNearby,GetProperty,CompareProperties}`,
  `UnitService/{ListUnits,ListUnitBookings}`, `ReviewService/ListAgentReviews`,
  `UserService/GetAgentProfile`, `RoommateService/ListRoommates`.
  Everything else returns `CodeUnauthenticated` without a valid token.
- **Role interceptor**: every `AdminService/*` requires role=admin; `PropertyService/{CreateProperty,UpdateProperty,DeleteProperty,ListMyProperties}`,
  `UnitService/{CreateUnit,DeleteUnit}`, `VerificationService/*` and `BookingService/ListAgentBookings` require agent (ownership is checked in the handler).
- **Ownership checks live in handlers**, because RLS is gone. Rule of thumb: never read `user_id` or `agent_id` from a request.

## Error mapping
`ErrNotFound -> CodeNotFound`, bad input -> `CodeInvalidArgument` (use `protovalidate` if you want rules in the proto),
no/invalid token -> `CodeUnauthenticated`, wrong user -> `CodePermissionDenied`, duplicate -> `CodeAlreadyExists`.
The frontend then branches on `ConnectError.code` instead of parsing messages.

## Frontend (TypeScript)
```
npm i @connectrpc/connect @connectrpc/connect-web @bufbuild/protobuf @connectrpc/connect-query @tanstack/react-query
```
Create one transport with an interceptor that adds the bearer token and refreshes on `Unauthenticated`,
then each of the 13 hooks becomes a thin wrapper over a generated client. The existing React Query keys can stay.
Realtime: one `for await (const e of client.subscribe({}))` loop that calls `queryClient.invalidateQueries` per event.

## CORS
Allow your frontend origin and the headers `Authorization, Content-Type, Connect-Protocol-Version, Connect-Timeout-Ms`;
expose `Grpc-Status, Grpc-Message`. (`connectrpc.com/cors` has the right defaults.)

## Not RPC (plain HTTP, tiny)
1. The object-storage upload itself (client PUTs to the presigned URL).
2. `GET /healthz`.
3. The Google sign-in redirect/callback only if you use the server-side flow; with an ID token, `GoogleLogin` is enough.

## Build order (matches the 3-week plan)
Week 1: common, auth, property, misc (uploads, geocode). Week 2: booking, messaging, alert, roommate, admin.
Week 3: swap hooks to the generated client, remove demo data, security pass.
