@tool
class_name ClaudeRequest
extends RefCounted
## Handle of one `ClaudeClient.ask`: lets the caller cancel it (`ClaudeClient.cancel`) and follow
## its attempts. One handle per call; it is not reusable.

## Set by `ClaudeClient.cancel`; `ask` then answers with ERR_CANCELLED and never caches.
var cancelled := false
## 1 on the first send, 2 on the second try of a json_object provider (not on the resend without effort).
signal attempt_started(n: int)
## Tokens of one send that reached the model, as `TokenUsage.read` gives them; {} when unknown
## (cancelled, timed out, or not reported). Never emitted for an answer served from the cache.
signal used(tokens: Dictionary)

## Client internals: the request in flight, the signal `_send` waits on, and whether `ask` has returned.
var _http: HTTPRequest = null
var _finished := false
signal _done(res: Array)
