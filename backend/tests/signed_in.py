"""Somebody to be signed in as, for tests that are not about signing in."""
import types

from passes import Who


def as_who(role="coach", academy_id="a1", **more):
    """A dependency that says who is asking, in place of access.guard."""
    from fastapi import Request

    def who(request: Request):
        request.state.who = Who(role, academy_id, **more)
    return who


def asking(role="coach", academy_id="a1", **more):
    """A request from them, for calling a route directly."""
    return types.SimpleNamespace(state=types.SimpleNamespace(who=Who(role, academy_id, **more)))


def plain(answer) -> dict:
    """What came back, without the pass: that one is different every time."""
    body = answer.json()
    assert body.pop("pass", None), "no pass was given"
    return body
